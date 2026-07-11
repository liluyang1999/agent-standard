#requires -Version 5.1

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Position = 0)]
    [ValidateSet('en', 'zh')]
    [string]$Language = 'en',

    [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
    [string[]]$Destination = @()
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Resolve-FileSystemPath {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw 'A destination path cannot be empty.'
    }

    $provider = $null
    $drive = $null
    $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath(
        $Path,
        [ref]$provider,
        [ref]$drive
    )

    if ($null -eq $provider -or $provider.Name -ne 'FileSystem') {
        throw "Only FileSystem destinations are supported: $Path"
    }

    $fullPath = [IO.Path]::GetFullPath($resolved)
    $root = [IO.Path]::GetPathRoot($fullPath)
    if ($fullPath -eq $root) {
        return $fullPath
    }

    return $fullPath.TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )
}

function Get-DefaultDestinations {
    if ([string]::IsNullOrWhiteSpace($HOME)) {
        throw 'HOME is not available; pass one or more explicit destinations.'
    }

    return @(
        (Join-Path $HOME '.claude'),
        (Join-Path $HOME '.codex'),
        (Join-Path $HOME '.copilot')
    )
}

function Get-SourceDescriptor {
    param([string]$SelectedLanguage)

    $root = Join-Path $PSScriptRoot $SelectedLanguage
    $agentsPath = Join-Path $root 'AGENTS.md'
    $languagesPath = Join-Path $root 'languages'

    if (-not (Test-Path -LiteralPath $agentsPath -PathType Leaf)) {
        throw "Source AGENTS.md is missing: $agentsPath"
    }
    if (-not (Test-Path -LiteralPath $languagesPath -PathType Container)) {
        throw "Source languages directory is missing: $languagesPath"
    }

    return [pscustomobject]@{
        Language = $SelectedLanguage
        Root = [IO.Path]::GetFullPath($root)
        AgentsPath = [IO.Path]::GetFullPath($agentsPath)
        LanguagesPath = [IO.Path]::GetFullPath($languagesPath)
    }
}

function Assert-DestinationSet {
    param(
        [string[]]$Paths,
        [pscustomobject]$Source
    )

    $resolved = @()
    foreach ($path in $Paths) {
        $resolved += Resolve-FileSystemPath $path
    }
    return $resolved
}

function Copy-DirectoryExact {
    param(
        [string]$Source,
        [string]$DestinationPath
    )

    [IO.Directory]::CreateDirectory($DestinationPath) | Out-Null
    $sourceRoot = $Source.TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )

    foreach ($item in Get-ChildItem -LiteralPath $sourceRoot -Force -Recurse) {
        $relative = $item.FullName.Substring($sourceRoot.Length + 1)
        $target = Join-Path $DestinationPath $relative
        if ($item.PSIsContainer) {
            [IO.Directory]::CreateDirectory($target) | Out-Null
        }
        else {
            $parent = Split-Path -Parent $target
            [IO.Directory]::CreateDirectory($parent) | Out-Null
            Copy-Item -LiteralPath $item.FullName -Destination $target -Force
        }
    }
}

function Install-ManagedTarget {
    param(
        [pscustomobject]$Source,
        [string]$Target
    )

    [IO.Directory]::CreateDirectory($Target) | Out-Null
    Copy-DirectoryExact -Source $Source.LanguagesPath -DestinationPath (Join-Path $Target 'languages')

    # Commit AGENTS.md last so it never points at an incomplete language tree.
    Copy-Item -LiteralPath $Source.AgentsPath -Destination (Join-Path $Target 'AGENTS.md') -Force
}

$source = Get-SourceDescriptor -SelectedLanguage $Language
$requestedDestinations = $Destination
if ($requestedDestinations.Count -eq 0) {
    $requestedDestinations = Get-DefaultDestinations
}
$targets = @(Assert-DestinationSet -Paths $requestedDestinations -Source $source)

foreach ($target in $targets) {
    if ($PSCmdlet.ShouldProcess($target, "Install $Language AGENTS.md and languages/")) {
        Install-ManagedTarget -Source $source -Target $target
        Write-Verbose "Installed $Language guidance at $target"
    }
}
