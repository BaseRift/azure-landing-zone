# Shared helpers for deploy-all.ps1 and destroy-all.ps1. One ordering rule for
# both scripts, so deploy and destroy can't drift apart.

$repoRoot = Split-Path -Parent $PSScriptRoot
$demoRoot = Join-Path $repoRoot 'examples/demo'

# Values that several layers share. Each layer gets it with -var-file.
# See docs/adr/0023.
$sharedTfvars = Join-Path $demoRoot 'shared.tfvars'

# Where every layer except bootstrap keeps its state. Each layer sets its own
# key in providers.tf. See docs/adr/0024.
$backendHcl = Join-Path $demoRoot 'backend.hcl'

# Deploy order. Destroy uses the same list reversed.
$groups = @('bootstrap', 'platform', 'landing-zones', 'workloads')

function Write-Step([string]$Text) {
    Write-Host "`n==> $Text" -ForegroundColor Cyan
}

function Get-StatusColor([string]$Status) {
    switch ($Status) {
        { $_ -in 'Applied', 'Destroyed', 'NoChanges' } { 'Green' }
        { $_ -in 'Planned', 'Applying', 'Destroying' } { 'Yellow' }
        { $_ -in 'Failed', 'Blocked' } { 'Red' }
        { $_ -in 'NotRun', 'Empty', 'NoTfvars' } { 'DarkGray' }
        default { 'White' }
    }
}

<#
.SYNOPSIS
    Lists the Terraform layers in deploy or destroy order.

.DESCRIPTION
    A layer is examples/demo/bootstrap/ or a direct subfolder of platform/,
    landing-zones/, or workloads/ in examples/demo/ that contains providers.tf. Platform layers deploy in name order,
    so their number prefixes (10-, 20-, 30-) set the order.
#>
function Get-Layer {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Deploy', 'Destroy')]
        [string]$Order,

        [switch]$IncludeBootstrap
    )

    $layers = foreach ($group in $groups) {
        if ($group -eq 'bootstrap' -and -not $IncludeBootstrap) { continue }

        $groupPath = Join-Path $demoRoot $group
        if (-not (Test-Path $groupPath)) { continue }

        $folders = if ($group -eq 'bootstrap') {
            Get-Item $groupPath
        }
        else {
            Get-ChildItem -Path $groupPath -Directory | Sort-Object Name
        }

        foreach ($folder in $folders) {
            if (-not (Test-Path (Join-Path $folder.FullName 'providers.tf'))) { continue }
            [pscustomobject]@{
                Name  = [IO.Path]::GetRelativePath($repoRoot, $folder.FullName) -replace '\\', '/'
                Path  = $folder.FullName
                Group = $group
            }
        }
    }

    $layers = @($layers)
    if ($Order -eq 'Destroy') { [array]::Reverse($layers) }
    $layers
}

# Returns the top-level variable names that a .tfvars file sets. Keys inside
# a map, such as the keys of tags, aren't variables, so depth is tracked.
function Get-TfvarsKey([string]$Path) {
    $depth = 0
    foreach ($line in Get-Content -Path $Path) {
        $code = ($line -replace '\s(#|//).*$', '') -replace '^\s*(#|//).*$', ''
        if ($depth -eq 0 -and $code -match '^\s*([A-Za-z_][A-Za-z0-9_-]*)\s*=') {
            $Matches[1]
        }
        $depth += ([regex]::Matches($code, '[\[{(]')).Count - ([regex]::Matches($code, '[\]})]')).Count
    }
}

<#
.SYNOPSIS
    Returns the -var-file argument that gives a layer the shared values.

.DESCRIPTION
    Every layer reads examples/demo/shared.tfvars. Terraform loads a layer's
    own terraform.tfvars first and -var-file values last, so the shared file
    would silently win a conflict. This function refuses a variable that both
    files set, so each value lives in one place.
#>
function Get-VarFileArgument {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$LayerPath
    )

    if (-not (Test-Path $sharedTfvars)) {
        throw "examples/demo/shared.tfvars doesn't exist. Copy shared.tfvars.example to shared.tfvars, and fill in your values."
    }

    $layerTfvars = Join-Path $LayerPath 'terraform.tfvars'
    if (Test-Path $layerTfvars) {
        $shared = @(Get-TfvarsKey $sharedTfvars)
        $both = @(Get-TfvarsKey $layerTfvars | Where-Object { $_ -in $shared } | Sort-Object -Unique)
        if ($both) {
            throw "These variables are set in both examples/demo/shared.tfvars and $layerTfvars. Keep each one in one file only: $($both -join ', ')"
        }
    }

    "-var-file=$sharedTfvars"
}

<#
.SYNOPSIS
    Returns the init arguments that point a layer at its remote state.

.DESCRIPTION
    Every layer except bootstrap stores its state in the bootstrap storage
    account, and reads the account from examples/demo/backend.hcl. Bootstrap
    keeps local state, so it gets no arguments.
#>
function Get-BackendArgument {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Group
    )

    if ($Group -eq 'bootstrap') {
        return @()
    }
    if (-not (Test-Path $backendHcl)) {
        throw "examples/demo/backend.hcl doesn't exist. Copy backend.hcl.example to backend.hcl, and fill in your values."
    }
    @("-backend-config=$backendHcl")
}

Export-ModuleMember -Function Write-Step, Get-StatusColor, Get-Layer, Get-VarFileArgument, Get-BackendArgument
