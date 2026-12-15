<#
.SYNOPSIS
    Deploys every Terraform layer, in dependency order.

.DESCRIPTION
    1. Lists the layers in deploy order: bootstrap (only with -IncludeBootstrap),
       platform layers from 10- up to 30-, landing zones, and then workloads.
    2. Gives every layer the shared values in examples/demo/shared.tfvars.
       Skips landing zones and workloads without their own terraform.tfvars.
    3. Asks one time for confirmation.
    4. Plans and applies each layer in turn. A layer can't be planned before
       the layers it looks up exist, so the plans can't all run up front.
    5. Stops at the first failure, and at the first plan that would destroy or
       replace a resource, unless -AllowDestroy is set.

    A rerun is safe: layers that are already deployed show NoChanges.

.PARAMETER IncludeBootstrap
    Also deploy examples/demo/bootstrap/, the CI/CD identities, as the first layer.

.PARAMETER AllowDestroy
    Apply plans that destroy or replace resources. Without it, such a plan
    stops the run so that you can review it.

.PARAMETER PlanOnly
    Plan every layer and apply nothing. On a deployed environment, this is a
    drift check. On an empty one, layers after the first fail to plan, because
    their lookups find nothing yet.

.EXAMPLE
    ./scripts/deploy-all.ps1 -PlanOnly

.EXAMPLE
    ./scripts/deploy-all.ps1
#>
#Requires -Version 7.3
[CmdletBinding()]
param(
    [switch]$IncludeBootstrap,

    [switch]$AllowDestroy,

    [switch]$PlanOnly
)

$ErrorActionPreference = 'Stop'
# Stop on a non-zero exit code from terraform, not only on PowerShell errors.
$PSNativeCommandUseErrorActionPreference = $true

Import-Module (Join-Path $PSScriptRoot 'Layers.psm1') -Force

$planFile = 'deploy.tfplan'
$started = Get-Date

function Show-Status($Layers) {
    $format = '{0,-30} {1,5} {2,6} {3,7} {4,-10} {5,8}'
    Write-Host ''
    Write-Host ($format -f 'Layer', 'Add', 'Change', 'Destroy', 'Status', 'Time')
    Write-Host ($format -f ('-' * 30), ('-' * 5), ('-' * 6), ('-' * 7), ('-' * 10), ('-' * 8))
    foreach ($l in $Layers) {
        $time = if ($l.Duration) { '{0:mm\:ss}' -f $l.Duration } else { '' }
        Write-Host ($format -f $l.Name, $l.Add, $l.Change, $l.Destroy, $l.Status, $time) -ForegroundColor (Get-StatusColor $l.Status)
    }
}

# Runs terraform and returns its exit code instead of throwing, for the calls
# where a non-zero code isn't always an error. Output goes to the console.
function Invoke-Terraform([string[]]$Arguments) {
    $PSNativeCommandUseErrorActionPreference = $false
    terraform @Arguments | Out-Host
    $LASTEXITCODE
}

# Fails early when shared.tfvars is missing or repeats a layer's value.
$layers = @(
    Get-Layer -Order Deploy -IncludeBootstrap:$IncludeBootstrap | ForEach-Object {
        # shared.tfvars can hold every value a platform layer needs, so only
        # landing zones and workloads must have their own file.
        $hasTfvars = $_.Group -in 'bootstrap', 'platform' -or (Test-Path (Join-Path $_.Path 'terraform.tfvars'))
        $varFile = Get-VarFileArgument -LayerPath $_.Path
        [pscustomobject]@{
            Name     = $_.Name
            Path     = $_.Path
            VarFile  = $varFile
            Backend  = @(Get-BackendArgument -Group $_.Group)
            Add      = ''
            Change   = ''
            Destroy  = ''
            Status   = if ($hasTfvars) { 'Pending' } else { 'NoTfvars' }
            Duration = $null
        }
    }
)

Write-Step 'Layers to deploy, in order'
if (-not $IncludeBootstrap) {
    Write-Host 'Skipping bootstrap. Add -IncludeBootstrap to deploy it too.'
}
Show-Status $layers

$missing = @($layers | Where-Object Status -EQ 'NoTfvars')
if ($missing) {
    Write-Host "`nThese layers have no terraform.tfvars and will be skipped. Copy terraform.tfvars.example to create one:" -ForegroundColor Yellow
    $missing | ForEach-Object { Write-Host "  $($_.Name)" }
}

$toDeploy = @($layers | Where-Object Status -EQ 'Pending')
if ($toDeploy.Count -eq 0) {
    Write-Host "`nNo layers to deploy."
    return
}

if (-not $PlanOnly) {
    Write-Host "`nThis creates or updates Azure resources, and some of them add monthly cost. See each layer's README.md." -ForegroundColor Yellow
    $answer = Read-Host 'Type yes to plan and apply every layer listed above'
    if ($answer -ne 'yes') {
        Write-Host 'Cancelled. Nothing was changed.'
        return
    }
}

$i = 0
foreach ($l in $toDeploy) {
    $i++
    Write-Progress -Activity 'Deploying layers' -Status $l.Name -PercentComplete (100 * ($i - 1) / $toDeploy.Count)
    Write-Step "[$i/$($toDeploy.Count)] $($l.Name)"
    $timer = [Diagnostics.Stopwatch]::StartNew()
    Push-Location $l.Path
    try {
        Write-Host 'terraform init'
        if ((Invoke-Terraform (@('init', '-input=false') + $l.Backend)) -ne 0) {
            throw 'terraform init failed.'
        }

        # -detailed-exitcode: 0 is no changes, 1 is an error, 2 is changes.
        $code = Invoke-Terraform @('plan', '-input=false', '-compact-warnings', '-detailed-exitcode', $l.VarFile, '-out', $planFile)
        if ($code -eq 1) { throw 'terraform plan failed.' }

        $deletes = @()
        if ($code -eq 0) {
            $l.Add, $l.Change, $l.Destroy = 0, 0, 0
        }
        else {
            $changes = @((terraform show -json $planFile | ConvertFrom-Json).resource_changes)
            $l.Add = @($changes | Where-Object { $_.change.actions -contains 'create' }).Count
            $l.Change = @($changes | Where-Object { $_.change.actions -contains 'update' }).Count
            $deletes = @($changes | Where-Object { $_.change.actions -contains 'delete' })
            $l.Destroy = $deletes.Count
        }

        if ($code -eq 0) {
            $l.Status = 'NoChanges'
        }
        elseif ($deletes -and -not $AllowDestroy) {
            $l.Status = 'Blocked'
            Write-Host "`nThis plan destroys or replaces $($deletes.Count) resources:" -ForegroundColor Red
            $deletes | ForEach-Object { Write-Host "  $($_.address)" -ForegroundColor Red }
        }
        elseif ($PlanOnly) {
            $l.Status = 'Planned'
        }
        else {
            $l.Status = 'Applying'
            terraform apply -input=false -compact-warnings $planFile | Out-Host
            $l.Status = 'Applied'
        }
    }
    catch {
        $l.Status = 'Failed'
        Write-Host $_ -ForegroundColor Red
    }
    finally {
        Remove-Item $planFile -ErrorAction SilentlyContinue
        $l.Duration = $timer.Elapsed
        Pop-Location
    }

    # A plan-only run keeps going, so you see every layer's drift in one go.
    if ($l.Status -in 'Failed', 'Blocked' -and -not $PlanOnly) {
        $toDeploy | Where-Object Status -EQ 'Pending' | ForEach-Object { $_.Status = 'NotRun' }
        Write-Progress -Activity 'Deploying layers' -Completed
        Show-Status $layers
        if ($l.Status -eq 'Blocked') {
            Write-Host "`n$($l.Name) would destroy resources, so the run stopped there. Review its plan, and rerun with -AllowDestroy if that's what you want." -ForegroundColor Red
        }
        else {
            Write-Host "`n$($l.Name) failed. Later layers weren't touched. Fix the error above and run the script again." -ForegroundColor Red
        }
        exit 1
    }
}
Write-Progress -Activity 'Deploying layers' -Completed

Show-Status $layers
Write-Host ("`nDone in {0:hh\:mm\:ss}." -f ((Get-Date) - $started)) -ForegroundColor Green

if ($PlanOnly) {
    Write-Host '-PlanOnly is set. Nothing was applied.'
}
elseif ($layers | Where-Object { $_.Name -eq 'examples/demo/platform/30-governance' -and $_.Status -eq 'Applied' }) {
    Write-Host @'

Next: remediate resources that existed before the policies. Wait about 30 minutes for
the first compliance scan, and then run this from examples/demo/platform/30-governance:

  ./scripts/policy-remediation.ps1 -WhatIf
  ./scripts/policy-remediation.ps1
'@
}
