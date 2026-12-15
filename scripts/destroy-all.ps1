<#
.SYNOPSIS
    Destroys every deployed Terraform layer, in reverse dependency order.

.DESCRIPTION
    1. Finds each layer, reads its state from examples/demo/backend.hcl
       (bootstrap: its local terraform.tfstate), and sorts the layers so
       that dependents go first: workloads, landing zones, platform layers from
       30- down to 10-, and then bootstrap (only with -IncludeBootstrap).
    2. Skips layers whose state has no resources.
    3. Runs terraform plan -destroy in every layer and saves each plan as
       destroy.tfplan. If any plan fails, nothing is destroyed.
    4. Shows a summary and asks one time for confirmation.
    5. Applies the saved plans in order and stops at the first failure.

    Layers that are already empty are skipped, so you can fix a failure and
    run the script again.

.PARAMETER IncludeBootstrap
    Also destroy examples/demo/bootstrap/, the CI/CD identities, as the last layer.

.PARAMETER PlanOnly
    Plan and summarize, then stop without destroying anything.

.EXAMPLE
    ./scripts/destroy-all.ps1 -PlanOnly

.EXAMPLE
    ./scripts/destroy-all.ps1 -IncludeBootstrap
#>
#Requires -Version 7.3
[CmdletBinding()]
param(
    [switch]$IncludeBootstrap,

    [switch]$PlanOnly
)

$ErrorActionPreference = 'Stop'
# Stop on a non-zero exit code from terraform, not only on PowerShell errors.
$PSNativeCommandUseErrorActionPreference = $true

Import-Module (Join-Path $PSScriptRoot 'Layers.psm1') -Force

$planFile = 'destroy.tfplan'
$started = Get-Date

function Show-Status($Layers) {
    $format = '{0,-30} {1,9} {2,10} {3,-11} {4,8}'
    Write-Host ''
    Write-Host ($format -f 'Layer', 'Resources', 'To destroy', 'Status', 'Time')
    Write-Host ($format -f ('-' * 30), ('-' * 9), ('-' * 10), ('-' * 11), ('-' * 8))
    foreach ($l in $Layers) {
        $time = if ($l.Duration) { '{0:mm\:ss}' -f $l.Duration } else { '' }
        $toDestroy = if ($null -ne $l.ToDestroy) { $l.ToDestroy } else { '' }
        Write-Host ($format -f $l.Name, $l.Resources, $toDestroy, $l.Status, $time) -ForegroundColor (Get-StatusColor $l.Status)
    }
}

function Remove-PlanFiles($Layers) {
    foreach ($l in $Layers) {
        Remove-Item -Path (Join-Path $l.Path $planFile) -ErrorAction SilentlyContinue
    }
}

Write-Step 'Find layers with state'
if (-not $IncludeBootstrap) {
    Write-Host 'Skipping bootstrap. Add -IncludeBootstrap to destroy it too.'
}

# Dependents go first: the reverse of the deploy order in Layers.psm1.
$layers = @(
    Get-Layer -Order Destroy -IncludeBootstrap:$IncludeBootstrap |
        # Bootstrap keeps local state. Every other layer's state is remote,
        # so check it after init, and skip it there if it's empty.
        Where-Object { $_.Group -ne 'bootstrap' -or (Test-Path (Join-Path $_.Path 'terraform.tfstate')) } |
        ForEach-Object {
            [pscustomobject]@{
                Name      = $_.Name
                Path      = $_.Path
                # A destroy plan still needs every required variable.
                VarFile   = Get-VarFileArgument -LayerPath $_.Path
                Backend   = @(Get-BackendArgument -Group $_.Group)
                Resources = 0
                ToDestroy = $null
                Status    = 'Pending'
                Duration  = $null
            }
        }
)

if ($layers.Count -eq 0) {
    Write-Host 'No layers with state. Nothing to destroy.'
    return
}

foreach ($l in $layers) {
    Push-Location $l.Path
    try {
        # Always init: a folder first initialized with local state must
        # switch to the backend before state list can read it.
        Write-Host "Initializing $($l.Name)..."
        $backend = $l.Backend
        terraform init -input=false @backend | Out-Null
        # Data sources are in state too, but there's nothing to destroy for them.
        $l.Resources = @(terraform state list | Where-Object { $_ -notmatch '(^|\.)data\.' }).Count
        if ($l.Resources -eq 0) { $l.Status = 'Empty' }
    }
    finally {
        Pop-Location
    }
}
Show-Status $layers

$toPlan = @($layers | Where-Object Status -EQ 'Pending')
if ($toPlan.Count -eq 0) {
    Write-Host "`nEvery layer is already empty. Nothing to destroy." -ForegroundColor Green
    return
}

# Plan everything before destroying anything, so a broken layer stops the run
# while the platform is still intact.
$i = 0
foreach ($l in $toPlan) {
    $i++
    Write-Progress -Activity 'Planning destroy' -Status $l.Name -PercentComplete (100 * ($i - 1) / $toPlan.Count)
    Write-Step "[$i/$($toPlan.Count)] $($l.Name): plan destroy ($($l.Resources) resources)"
    Push-Location $l.Path
    try {
        terraform plan -destroy -input=false -compact-warnings $l.VarFile -out $planFile | Out-Host
        $plan = terraform show -json $planFile | ConvertFrom-Json
        $l.ToDestroy = @($plan.resource_changes | Where-Object { $_.change.actions -contains 'delete' }).Count
        $l.Status = 'Planned'
    }
    catch {
        $l.Status = 'Failed'
        Write-Progress -Activity 'Planning destroy' -Completed
        Show-Status $layers
        Remove-PlanFiles $toPlan
        Write-Host "`nThe plan for $($l.Name) failed. Nothing was destroyed." -ForegroundColor Red
        throw
    }
    finally {
        Pop-Location
    }
}
Write-Progress -Activity 'Planning destroy' -Completed

Write-Step 'Destroy plan summary'
Show-Status $layers
$total = ($toPlan | Measure-Object ToDestroy -Sum).Sum
Write-Host "`n$total resources across $($toPlan.Count) layers will be destroyed, in the order shown." -ForegroundColor Yellow

if ($PlanOnly) {
    Remove-PlanFiles $toPlan
    Write-Host "`n-PlanOnly is set. Nothing was destroyed."
    return
}

Write-Host "`nWARNING: This can't be undone." -ForegroundColor Red
$answer = Read-Host 'Type yes to destroy every layer listed above'
if ($answer -ne 'yes') {
    Remove-PlanFiles $toPlan
    Write-Host 'Cancelled. Nothing was destroyed.'
    return
}

$i = 0
foreach ($l in $toPlan) {
    $i++
    Write-Progress -Activity 'Destroying layers' -Status $l.Name -PercentComplete (100 * ($i - 1) / $toPlan.Count)
    Write-Step "[$i/$($toPlan.Count)] $($l.Name): destroying ($($l.ToDestroy) resources)"
    $l.Status = 'Destroying'
    $timer = [Diagnostics.Stopwatch]::StartNew()
    Push-Location $l.Path
    try {
        terraform apply -input=false -compact-warnings $planFile | Out-Host
        $l.Status = 'Destroyed'
        Remove-Item $planFile
    }
    catch {
        $l.Status = 'Failed'
        $toPlan | Where-Object Status -EQ 'Planned' | ForEach-Object { $_.Status = 'NotRun' }
    }
    finally {
        $l.Duration = $timer.Elapsed
        Pop-Location
    }

    if ($l.Status -eq 'Failed') {
        Write-Progress -Activity 'Destroying layers' -Completed
        Remove-PlanFiles $toPlan
        Show-Status $layers
        Write-Host "`n$($l.Name) failed. Later layers weren't touched. Fix the error above and run the script again; empty layers are skipped." -ForegroundColor Red
        exit 1
    }
}
Write-Progress -Activity 'Destroying layers' -Completed

Show-Status $layers
Write-Host ("`nDone in {0:hh\:mm\:ss}." -f ((Get-Date) - $started)) -ForegroundColor Green
Write-Host @'

Check these by hand:
- Policy remediation (DeployIfNotExists) creates resources that no state file tracks, for
  example the Defender for Cloud export resource group. Look for leftovers in the portal.
- Unless permanently_delete_workspace_on_destroy is true in 10-management, the Log
  Analytics workspace stays soft-deleted for 14 days, and its name can't be reused
  until then. See examples/demo/platform/10-management/README.md.
'@
