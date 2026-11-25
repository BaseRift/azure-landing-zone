<#
.SYNOPSIS
    Creates Azure Policy remediation tasks for noncompliant resources under a management group.

.DESCRIPTION
    DeployIfNotExists and Modify policies fix resources that are created or
    updated after the policy is assigned. Resources that existed before need a
    remediation task. Run this script after each governance apply, and after you
    move a subscription into a management group.

    1. Reads the compliance summary for the management group and everything below it.
    2. Finds each DeployIfNotExists or Modify policy that has noncompliant
       resources. For an initiative, it checks each policy inside it.
    3. Checks each policy's current effect in the live assignment, because
       compliance data can be older than the last governance apply.
    4. Creates one remediation task for each policy, unless its effect is no
       longer DeployIfNotExists or Modify, or a task for it is still running or
       succeeded within the cooldown.

    The script is idempotent. Running it again creates only the tasks that are
    still needed, so it's safe to run as often as you like.

    Compliance data lags. Wait about 30 minutes after a governance apply before
    the first run, so that Azure Policy finishes its first scan.

.PARAMETER ManagementGroup
    ID of the management group to remediate, including everything below it.

.PARAMETER CooldownMinutes
    Skip a policy whose last task succeeded within this many minutes. Compliance
    data takes a while to catch up after a task, and the cooldown stops the
    script from starting the same work again.

.EXAMPLE
    ./scripts/policy-remediation.ps1 -WhatIf

    Run from platform/20-governance. Lists the tasks the script would create, without creating them.

.EXAMPLE
    ./scripts/policy-remediation.ps1

    Creates the remediation tasks under the alz management group.
#>
#Requires -Version 7.3
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9._()-]{1,90}$')]
    [string]$ManagementGroup = 'alz',

    [ValidateRange(0, 10080)]
    [int]$CooldownMinutes = 120
)

$ErrorActionPreference = 'Stop'
# Stop on a non-zero exit code from az, not only on PowerShell errors.
$PSNativeCommandUseErrorActionPreference = $true

$remediableEffects = @('deployifnotexists', 'modify')
# A task in one of these states is still working, so a new one would duplicate it.
$activeStates = @('Accepted', 'Evaluating', 'Running')

function Write-Step([string]$Text) {
    Write-Host "`n==> $Text" -ForegroundColor Cyan
}

# One key per remediation target. IDs from Azure Policy come back in mixed case.
function Get-TargetKey([string]$AssignmentId, [string]$ReferenceId) {
    "$($AssignmentId.ToLowerInvariant())|$("$ReferenceId".ToLowerInvariant())"
}

# Remediation names must be unique in the scope. A hash keeps long reference IDs
# short, and the timestamp keeps each run's name new.
function New-TaskName([string]$AssignmentName, [string]$ReferenceId) {
    $suffix = ''
    if ($ReferenceId) {
        $bytes = [Text.Encoding]::UTF8.GetBytes($ReferenceId.ToLowerInvariant())
        $hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes))
        $suffix = '-' + $hash.Substring(0, 8).ToLowerInvariant()
    }
    $stamp = [DateTime]::UtcNow.ToString('yyyyMMddHHmmss')
    $name = "$AssignmentName$suffix-$stamp".ToLowerInvariant()
    return $name.Substring(0, [Math]::Min($name.Length, 64))
}

$definitionCache = @{}
function Get-PolicyResource([string]$Id) {
    if (-not $definitionCache.ContainsKey($Id)) {
        $url = "https://management.azure.com$($Id)?api-version=2023-04-01"
        $definitionCache[$Id] = (az rest --method get --url $url --output json | ConvertFrom-Json).properties
    }
    return $definitionCache[$Id]
}

# Resolves "[parameters('name')]" against the values passed in, then the defaults.
function Resolve-PolicyValue($Value, $Passed, $Defaults) {
    if ("$Value" -notmatch "^\[parameters\('([^']+)'\)\]$") { return $Value }
    $name = $Matches[1]
    $passedValue = $Passed.PSObject.Properties[$name]
    if ($passedValue) { return $passedValue.Value.value }
    return $Defaults.PSObject.Properties[$name].Value.defaultValue
}

# Compliance data lags behind assignment changes, so work out the effect from
# the live assignment. A policy switched to Disabled after the last scan must
# not get a task.
function Get-CurrentEffect([string]$AssignmentId, [string]$ReferenceId) {
    $assignment = Get-PolicyResource $AssignmentId
    $passed = $assignment.parameters

    if ($ReferenceId) {
        $set = Get-PolicyResource $assignment.policyDefinitionId
        $reference = $set.policyDefinitions | Where-Object { $_.policyDefinitionReferenceId -eq $ReferenceId }
        $definition = Get-PolicyResource $reference.policyDefinitionId
        # Values the initiative passes to the policy, resolved against the assignment.
        $resolved = [pscustomobject]@{}
        foreach ($property in $reference.parameters.PSObject.Properties) {
            $value = Resolve-PolicyValue $property.Value.value $passed $set.parameters
            $resolved | Add-Member -NotePropertyName $property.Name -NotePropertyValue @{ value = $value }
        }
        $passed = $resolved
    }
    else {
        $definition = Get-PolicyResource $assignment.policyDefinitionId
    }

    $effect = Resolve-PolicyValue $definition.policyRule.then.effect $passed $definition.parameters
    return "$effect".ToLowerInvariant()
}

Write-Step "Reading compliance for management group '$ManagementGroup'"
$summary = az policy state summarize --management-group $ManagementGroup --output json | ConvertFrom-Json
if ($summary.value) { $summary = $summary.value[0] }

$targets = foreach ($assignment in $summary.policyAssignments) {
    # Only assignments made at management group scope. Defender for Cloud also
    # creates its own assignment on each subscription, which isn't ours to fix.
    if ($assignment.policyAssignmentId -notmatch '^/providers/microsoft\.management/managementgroups/([^/]+)/') {
        continue
    }
    $scope = $Matches[1]
    $assignmentName = ($assignment.policyAssignmentId -split '/')[-1]
    $isInitiative = [bool]$assignment.policySetDefinitionId

    foreach ($definition in $assignment.policyDefinitions) {
        if ($definition.effect -notin $remediableEffects) { continue }
        if ($definition.results.nonCompliantResources -lt 1) { continue }

        [pscustomobject]@{
            Scope          = $scope
            AssignmentId   = $assignment.policyAssignmentId
            AssignmentName = $assignmentName
            ReferenceId    = if ($isInitiative) { $definition.policyDefinitionReferenceId } else { '' }
            NonCompliant   = $definition.results.nonCompliantResources
        }
    }
}
$targets = @($targets)

if ($targets.Count -eq 0) {
    Write-Host 'Nothing to remediate. Every DeployIfNotExists and Modify policy is compliant.'
    return
}

Write-Step 'Reading existing remediation tasks'
$cutoff = [DateTime]::UtcNow.AddMinutes(-$CooldownMinutes)
$existing = @{}
foreach ($scope in ($targets.Scope | Sort-Object -Unique)) {
    $tasks = az policy remediation list --management-group $scope --output json | ConvertFrom-Json
    foreach ($task in $tasks) {
        $key = Get-TargetKey $task.policyAssignmentId $task.policyDefinitionReferenceId
        $created = ([DateTimeOffset]$task.createdOn).UtcDateTime
        $blocks = ($task.provisioningState -in $activeStates) -or
            ($task.provisioningState -eq 'Succeeded' -and $created -gt $cutoff)
        if ($blocks) { $existing[$key] = $task }
    }
}

Write-Step 'Creating remediation tasks'
$results = foreach ($target in $targets) {
    $label = if ($target.ReferenceId) { "$($target.AssignmentName) / $($target.ReferenceId)" } else { $target.AssignmentName }
    $key = Get-TargetKey $target.AssignmentId $target.ReferenceId

    $effect = Get-CurrentEffect $target.AssignmentId $target.ReferenceId

    if ($effect -notin $remediableEffects) {
        $action = "Skipped: the effect is now $effect"
    }
    elseif ($existing.ContainsKey($key)) {
        $task = $existing[$key]
        $action = "Skipped: task '$($task.name)' is $($task.provisioningState.ToLowerInvariant())"
    }
    elseif ($PSCmdlet.ShouldProcess($label, 'Create remediation task')) {
        $name = New-TaskName $target.AssignmentName $target.ReferenceId
        $arguments = @(
            'policy', 'remediation', 'create',
            '--management-group', $target.Scope,
            '--name', $name,
            '--policy-assignment', $target.AssignmentId,
            '--resource-discovery-mode', 'ExistingNonCompliant',
            '--output', 'none'
        )
        if ($target.ReferenceId) { $arguments += @('--definition-reference-id', $target.ReferenceId) }
        az @arguments
        $action = "Created: task '$name'"
    }
    else {
        $action = 'Would create a task'
    }

    [pscustomobject]@{
        Policy       = $label
        Scope        = $target.Scope
        NonCompliant = $target.NonCompliant
        Action       = $action
    }
}

$results | Format-Table -AutoSize -Wrap | Out-Host
Write-Host 'Follow the tasks in the Azure portal under Policy > Remediation > Remediation tasks.'
