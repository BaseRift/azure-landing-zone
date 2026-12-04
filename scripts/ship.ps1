<#
.SYNOPSIS
    Ships the current feature branch: commit, push, pull request, squash merge, and cleanup.

.DESCRIPTION
    1. Stages all changes and shows what will ship.
    2. Runs terraform fmt -check, tflint, and Vale on the changed files. When
       the branch changes a module that has tests, it runs terraform test there.
       When it changes the governance archetypes or docs/policies.md, it checks
       that the two agree. When it changes the docs, site/, a landing zone, or
       a workload, it also builds the documentation site, which checks links
       and diagrams.
    3. Asks for confirmation (skip with -Yes).
    4. Commits (if there's anything to commit) and pushes the branch.
    5. Opens a pull request, or reuses the open one for this branch.
    6. Squash-merges the pull request and deletes the remote branch.
    7. Switches to the default branch, pulls it, and deletes the local branch.

    It merges without waiting for a review, so use it only for changes you've
    already reviewed yourself. The /ship-pr skill in .claude/skills/ calls this
    script with -Yes after it writes the messages.

.PARAMETER Message
    Commit message and pull request title, for example "feat(bootstrap): add identities".

.PARAMETER Body
    Optional extra paragraph for the commit message.

.PARAMETER PrBody
    Optional pull request description in Markdown. Without it, the description
    lists the branch's commits.

.PARAMETER Yes
    Skip the confirmation prompt. Needed when no one can type an answer.

.EXAMPLE
    ./scripts/ship.ps1 -Message "docs: fix typo in README"
#>
#Requires -Version 7.3
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Message,

    [string]$Body = '',

    [string]$PrBody = '',

    [switch]$Yes
)

$ErrorActionPreference = 'Stop'
# Stop on a non-zero exit code from git or gh, not only on PowerShell errors.
$PSNativeCommandUseErrorActionPreference = $true

function Write-Step([string]$Text) {
    Write-Host "`n==> $Text" -ForegroundColor Cyan
}

$branch = git branch --show-current
$default = gh repo view --json defaultBranchRef --jq '.defaultBranchRef.name'

if (-not $branch) {
    throw 'You are not on a branch (detached HEAD).'
}
if ($branch -eq $default) {
    throw "You're on '$default'. Create a feature branch first: git switch -c feat/<name>"
}

Write-Step "What will ship from '$branch' to '$default'"
git fetch --quiet origin
git add --all
$staged = @(git diff --cached --name-only)

# .gitignore already excludes these. This is a second line of defense,
# because a committed state or tfvars file can leak secrets.
$blocked = $staged | Where-Object { $_ -match '(\.tfvars|\.tfstate(\..*)?|tfplan|\.tfplan|backend\.hcl|settings\.local\.json)$' }
if ($blocked) {
    throw "Refusing to commit secrets-prone files: $($blocked -join ', ')"
}

if ($staged.Count -gt 0) {
    Write-Host 'New changes to commit:'
    git --no-pager diff --cached --stat
}
else {
    Write-Host 'No new changes to commit.'
}

$existingCommits = @(git log --oneline "origin/$default..HEAD")
if ($existingCommits.Count -gt 0) {
    Write-Host "`nCommits already on the branch:"
    $existingCommits | ForEach-Object { Write-Host "  $_" }
}

if ($staged.Count -eq 0 -and $existingCommits.Count -eq 0) {
    Write-Host "`nNothing to ship."
    return
}

Write-Step 'Checks'
# Run the checks before anything leaves this machine. A failure stops here,
# with the changes still staged and nothing committed.
foreach ($tool in 'terraform', 'tflint', 'vale') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        throw "'$tool' isn't on PATH. Install it, or ship by hand."
    }
}
try {
    terraform fmt -check -recursive
    tflint --recursive

    # Only the files this branch changes, so old suggestions elsewhere don't
    # block the change. --diff-filter=d skips deleted files, which Vale can't read.
    $lintFiles = @(git diff --cached --name-only --diff-filter=d "origin/$default" -- '*.md' '*.tf')
    if ($lintFiles.Count -gt 0) {
        vale @lintFiles
    }

    $changed = @(git diff --cached --name-only "origin/$default")

    # Offline tests with mocked providers. They need no Azure sign-in. A change
    # to modules/naming can break any module that uses it, so it runs them all.
    $testedModules = @(Get-ChildItem (Join-Path $PSScriptRoot '../modules') -Directory |
        Where-Object { Test-Path (Join-Path $_.FullName 'tests') })
    foreach ($module in $testedModules) {
        $relative = "modules/$($module.Name)/"
        if ($changed | Where-Object { $_.StartsWith($relative) -or $_.StartsWith('modules/naming/') }) {
            Write-Host "terraform test in $relative"
            terraform "-chdir=$($module.FullName)" init -backend=false -input=false | Out-Null
            terraform "-chdir=$($module.FullName)" test
        }
    }

    # docs/policies.md is written by hand. This fails when it lists different
    # assignments from the archetypes that 30-governance deploys.
    if ($changed | Where-Object { $_ -match '^examples/demo/platform/30-governance/lib/|^docs/policies\.md$' }) {
        python (Join-Path $PSScriptRoot 'check-policy-docs.py')
    }

    # The site build fails on broken links, unpublished READMEs, and landing
    # zones or workloads missing from the diagrams. Run it when the branch
    # changes something the site describes. Deleted files count too.
    $siteChanges = @(git diff --cached --name-only "origin/$default" |
        Where-Object { $_ -match '\.md$|^site/|^scripts/build-site\.ps1$|^examples/demo/(landing-zones|workloads)/' })
    if ($siteChanges.Count -gt 0) {
        # A temporary folder, so a preview server on site/dist can't lock it.
        $siteOut = Join-Path ([System.IO.Path]::GetTempPath()) "baserift-site-$PID"
        try {
            & (Join-Path $PSScriptRoot 'build-site.ps1') -OutDir $siteOut
        }
        finally {
            Remove-Item -Recurse -Force $siteOut -ErrorAction SilentlyContinue
        }
    }
}
catch {
    throw "A check failed, so nothing was committed. Fix the problem, and run the script again. $_"
}
Write-Host 'terraform fmt, TFLint, Vale, the tests, and the site checks passed.'

if (-not $Yes) {
    $answer = Read-Host "`nCommit, push, open a PR, and squash-merge into '$default'? Type yes to continue"
    if ($answer -ne 'yes') {
        Write-Host 'Cancelled. Your changes are still staged, and nothing was committed or pushed.'
        return
    }
}

if ($staged.Count -gt 0) {
    Write-Step 'Commit'
    if ($Body) {
        git commit --quiet -m $Message -m $Body
    }
    else {
        git commit --quiet -m $Message
    }
    git --no-pager log --oneline -1
}

Write-Step 'Push'
git push --quiet -u origin $branch

Write-Step 'Pull request'
$pr = gh pr list --head $branch --state open --json number --jq '.[].number'
if ($pr) {
    Write-Host "Reusing open pull request #$pr."
}
else {
    if (-not $PrBody) {
        $commitList = (git log --format='- %s' "origin/$default..HEAD") -join "`n"
        $PrBody = "## Commits`n`n$commitList"
    }
    $url = gh pr create --base $default --head $branch --title $Message --body $PrBody
    $pr = gh pr view $url --json number --jq '.number'
    Write-Host "Created $url"
}

Write-Step "Squash-merge #$pr"
gh pr merge $pr --squash --delete-branch

$state = gh pr view $pr --json state --jq '.state'
if ($state -ne 'MERGED') {
    throw "Pull request #$pr is '$state', not merged. Stopping before cleanup."
}

Write-Step "Update '$default' and clean up"
git switch --quiet $default
git pull --quiet --ff-only
git fetch --quiet --prune

# A squash merge creates a new commit on the default branch, so Git doesn't see
# the feature branch as merged. -D is safe here because the PR is confirmed merged.
if (git branch --list $branch) {
    git branch -D $branch
}

Write-Host "`nDone. '$default' is up to date:" -ForegroundColor Green
git --no-pager log --oneline -3
