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
$script:VerifiedWindowsDriveRoots = @{}

function Get-PathComparison {
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        return [StringComparison]::OrdinalIgnoreCase
    }
    return [StringComparison]::Ordinal
}

function Assert-LocalFileSystemPath {
    param(
        [string]$Path,
        [string]$Description
    )

    if ($Path.StartsWith('//', [StringComparison]::Ordinal) -or
        ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT -and
            $Path.StartsWith('\\', [StringComparison]::Ordinal))) {
        throw "$Description cannot use UNC, network-share, or device paths: $Path"
    }

    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or
        -not [IO.Path]::IsPathRooted($Path)) {
        return
    }

    $root = [IO.Path]::GetPathRoot($Path)
    if ([string]::IsNullOrEmpty($root) -or $root.Length -lt 3) {
        return
    }
    $rootKey = $root.ToUpperInvariant()
    if ($script:VerifiedWindowsDriveRoots.ContainsKey($rootKey)) {
        return
    }

    try {
        $drive = New-Object IO.DriveInfo($root)
        if (-not $drive.IsReady) {
            throw 'Drive is not ready.'
        }
        if ($drive.DriveType -eq [IO.DriveType]::Network) {
            throw 'Mapped network drives are not supported.'
        }
        if ($drive.DriveType -ne [IO.DriveType]::Fixed -and
            $drive.DriveType -ne [IO.DriveType]::Removable -and
            $drive.DriveType -ne [IO.DriveType]::Ram) {
            throw "Unsupported drive type: $($drive.DriveType)"
        }
    }
    catch {
        throw "Unable to verify a local drive for $Description`: $root $($_.Exception.Message)"
    }

    $substPath = Join-Path $env:SystemRoot 'System32/subst.exe'
    if (-not [IO.File]::Exists($substPath)) {
        throw "Unable to verify drive aliases for $Description`: subst.exe is unavailable."
    }
    $substMappings = @(& $substPath 2>&1)
    $substExitCode = $LASTEXITCODE
    if ($substExitCode -ne 0) {
        throw "Unable to verify drive aliases for $Description`: subst.exe exited $substExitCode."
    }

    $mappingPrefix = $root.Substring(0, 2) + '\:'
    foreach ($mapping in $substMappings) {
        if (([string]$mapping).TrimStart().StartsWith($mappingPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "$Description cannot use a subst drive alias: $root"
        }
    }

    $script:VerifiedWindowsDriveRoots[$rootKey] = $true
}

function Resolve-FileSystemPath {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw 'A destination path cannot be empty.'
    }
    Assert-LocalFileSystemPath -Path $Path -Description 'A destination'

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
    Assert-LocalFileSystemPath -Path $fullPath -Description 'A destination'
    $root = [IO.Path]::GetPathRoot($fullPath)
    if ([string]::Equals($fullPath, $root, (Get-PathComparison))) {
        return $fullPath
    }

    return $fullPath.TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )
}

function Test-IsSameOrDescendant {
    param(
        [string]$Candidate,
        [string]$Ancestor
    )

    $comparison = Get-PathComparison
    if ([string]::Equals($Candidate, $Ancestor, $comparison)) {
        return $true
    }

    $prefix = $Ancestor.TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    ) + [IO.Path]::DirectorySeparatorChar
    return $Candidate.StartsWith($prefix, $comparison)
}

function Test-PathsOverlap {
    param(
        [string]$First,
        [string]$Second
    )

    return (Test-IsSameOrDescendant -Candidate $First -Ancestor $Second) -or
        (Test-IsSameOrDescendant -Candidate $Second -Ancestor $First)
}

function Assert-SafePathComponents {
    param(
        [string]$LiteralPath,
        [string]$Description,
        [ValidateSet('Directory', 'File')]
        [string]$LeafType
    )

    $fullPath = [IO.Path]::GetFullPath($LiteralPath)
    Assert-LocalFileSystemPath -Path $fullPath -Description $Description
    $root = [IO.Path]::GetPathRoot($fullPath)
    try {
        $rootAttributes = [IO.File]::GetAttributes($root)
    }
    catch {
        throw "Unable to inspect the filesystem root for $Description`: $root"
    }
    if (($rootAttributes -band [IO.FileAttributes]::Directory) -eq 0) {
        throw "The filesystem root for $Description is not a directory: $root"
    }
    if (($rootAttributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "The filesystem root for $Description is a reparse point: $root"
    }

    $separators = [char[]]@(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )
    $segments = @(
        $fullPath.Substring($root.Length).Split(
            $separators,
            [StringSplitOptions]::RemoveEmptyEntries
        )
    )
    $current = $root

    for ($index = 0; $index -lt $segments.Count; $index++) {
        $segment = $segments[$index]
        $candidate = [IO.Path]::Combine($current, $segment)

        try {
            $attributes = [IO.File]::GetAttributes($candidate)
        }
        catch {
            $failure = $_.Exception
            while ($null -ne $failure.InnerException) {
                $failure = $failure.InnerException
            }
            if ($failure -is [IO.FileNotFoundException] -or
                $failure -is [IO.DirectoryNotFoundException]) {
                return
            }
            throw
        }

        if (($attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "$Description contains a reparse point or symbolic link: $candidate"
        }

        $isLeaf = $index -eq ($segments.Count - 1)
        $isDirectory = ($attributes -band [IO.FileAttributes]::Directory) -ne 0
        if (-not $isLeaf -and -not $isDirectory) {
            throw "$Description has a non-directory ancestor: $candidate"
        }
        if ($isLeaf -and $LeafType -eq 'Directory' -and -not $isDirectory) {
            throw "$Description must be a directory: $candidate"
        }
        if ($isLeaf -and $LeafType -eq 'File' -and $isDirectory) {
            throw "$Description must be a file: $candidate"
        }

        $current = $candidate
    }
}

function Get-SafeDirectoryEntries {
    param(
        [string]$Root,
        [string]$Description
    )

    $rootPath = [IO.Path]::GetFullPath($Root).TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )
    $rootAttributes = [IO.File]::GetAttributes($rootPath)
    if (($rootAttributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "$Description is a reparse point or symbolic link: $rootPath"
    }
    if (($rootAttributes -band [IO.FileAttributes]::Directory) -eq 0) {
        throw "$Description is not a directory: $rootPath"
    }

    $pending = New-Object 'System.Collections.Generic.Stack[string]'
    $pending.Push($rootPath)
    while ($pending.Count -gt 0) {
        $directory = $pending.Pop()
        foreach ($entryPath in [IO.Directory]::EnumerateFileSystemEntries($directory)) {
            $attributes = [IO.File]::GetAttributes($entryPath)
            if (($attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "$Description contains a reparse point or symbolic link: $entryPath"
            }

            $isDirectory = ($attributes -band [IO.FileAttributes]::Directory) -ne 0
            [pscustomobject]@{
                FullName = $entryPath
                IsDirectory = $isDirectory
            }
            if ($isDirectory) {
                $pending.Push($entryPath)
            }
        }
    }
}

function Get-FileFingerprint {
    param([string]$LiteralPath)

    $stream = $null
    $sha256 = $null
    try {
        $stream = [IO.File]::Open(
            $LiteralPath,
            [IO.FileMode]::Open,
            [IO.FileAccess]::Read,
            [IO.FileShare]::Read
        )
        $length = $stream.Length
        $sha256 = [Security.Cryptography.SHA256]::Create()
        $hashBytes = $sha256.ComputeHash($stream)
        return [pscustomobject]@{
            Length = $length
            Sha256 = ([BitConverter]::ToString($hashBytes)).Replace('-', '')
        }
    }
    finally {
        if ($null -ne $sha256) {
            $sha256.Dispose()
        }
        if ($null -ne $stream) {
            $stream.Dispose()
        }
    }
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

function Get-ManagedManifest {
    param([string]$Root)

    $rows = @()
    $agentsPath = Join-Path $Root 'AGENTS.md'
    if ([IO.File]::Exists($agentsPath)) {
        $fingerprint = Get-FileFingerprint -LiteralPath $agentsPath
        $rows += [pscustomobject]@{
            RelativePath = 'AGENTS.md'
            Length = $fingerprint.Length
            Sha256 = $fingerprint.Sha256
        }
    }

    $languagesPath = Join-Path $Root 'languages'
    if ([IO.Directory]::Exists($languagesPath)) {
        $languageRoot = [IO.Path]::GetFullPath($languagesPath).TrimEnd(
            [IO.Path]::DirectorySeparatorChar,
            [IO.Path]::AltDirectorySeparatorChar
        )
        foreach ($entry in Get-SafeDirectoryEntries -Root $languageRoot -Description 'Managed languages tree') {
            if ($entry.IsDirectory) {
                continue
            }
            $fingerprint = Get-FileFingerprint -LiteralPath $entry.FullName
            $relative = $entry.FullName.Substring($languageRoot.Length + 1).Replace('\', '/')
            $rows += [pscustomobject]@{
                RelativePath = "languages/$relative"
                Length = $fingerprint.Length
                Sha256 = $fingerprint.Sha256
            }
        }
    }

    return @($rows | Sort-Object -Property RelativePath)
}

function ConvertTo-ManifestString {
    param([object[]]$Manifest)

    $rows = @(
        $Manifest | ForEach-Object {
            "$($_.RelativePath)|$($_.Length)|$($_.Sha256)"
        }
    )
    return ($rows -join ';')
}

function Get-SourceDescriptor {
    param([string]$SelectedLanguage)

    $repoRoot = [IO.Path]::GetFullPath($PSScriptRoot)
    $root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot $SelectedLanguage))
    $agentsPath = Join-Path $root 'AGENTS.md'
    $languagesPath = Join-Path $root 'languages'

    Assert-SafePathComponents -LiteralPath $repoRoot -Description 'Repository source root' -LeafType 'Directory'
    Assert-SafePathComponents -LiteralPath $root -Description 'Locale source root' -LeafType 'Directory'
    if (-not (Test-Path -LiteralPath $agentsPath -PathType Leaf)) {
        throw "Source AGENTS.md is missing: $agentsPath"
    }
    if (-not (Test-Path -LiteralPath $languagesPath -PathType Container)) {
        throw "Source languages directory is missing: $languagesPath"
    }
    Assert-SafePathComponents -LiteralPath $agentsPath -Description 'Source AGENTS.md' -LeafType 'File'
    Assert-SafePathComponents -LiteralPath $languagesPath -Description 'Source languages directory' -LeafType 'Directory'

    $manifest = @(Get-ManagedManifest -Root $root)
    if ($manifest.Count -lt 2) {
        throw "Source guidance tree is incomplete: $root"
    }

    return [pscustomobject]@{
        Language = $SelectedLanguage
        Root = $root
        AgentsPath = $agentsPath
        LanguagesPath = $languagesPath
        Manifest = $manifest
    }
}

function Assert-DestinationPath {
    param([string]$Target)

    Assert-SafePathComponents -LiteralPath $Target -Description 'Target path' -LeafType 'Directory'
    if (-not (Test-Path -LiteralPath $Target -PathType Container)) {
        return
    }

    $agentsPath = Join-Path $Target 'AGENTS.md'
    Assert-SafePathComponents -LiteralPath $agentsPath -Description 'Managed AGENTS.md path' -LeafType 'File'

    $languagesPath = Join-Path $Target 'languages'
    Assert-SafePathComponents -LiteralPath $languagesPath -Description 'Managed languages path' -LeafType 'Directory'
    if ([IO.Directory]::Exists($languagesPath)) {
        $null = @(Get-SafeDirectoryEntries -Root $languagesPath -Description 'Managed languages tree')
    }
}

function Assert-DestinationSet {
    param(
        [string[]]$Paths,
        [pscustomobject]$Source
    )

    if ($Paths.Count -eq 0) {
        throw 'At least one destination is required.'
    }

    $repoRoot = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )
    $protectedSources = @()
    foreach ($locale in @('en', 'zh')) {
        $localePath = Join-Path $PSScriptRoot $locale
        if (Test-Path -LiteralPath $localePath -PathType Container) {
            $protectedSources += [IO.Path]::GetFullPath($localePath).TrimEnd(
                [IO.Path]::DirectorySeparatorChar,
                [IO.Path]::AltDirectorySeparatorChar
            )
        }
    }

    $resolved = @()
    foreach ($path in $Paths) {
        $target = Resolve-FileSystemPath $path
        $root = [IO.Path]::GetPathRoot($target)
        if ([string]::Equals($target, $root, (Get-PathComparison))) {
            throw "A filesystem root is an unsafe destination: $target"
        }
        if ([string]::Equals($target, $repoRoot, (Get-PathComparison)) -or
            (Test-IsSameOrDescendant -Candidate $repoRoot -Ancestor $target)) {
            throw "Destination overlaps the repository source root: $target"
        }
        foreach ($sourceRoot in $protectedSources) {
            if (Test-PathsOverlap -First $target -Second $sourceRoot) {
                throw "Destination overlaps a source locale: $target"
            }
        }
        Assert-DestinationPath -Target $target
        $resolved += $target
    }

    for ($firstIndex = 0; $firstIndex -lt $resolved.Count; $firstIndex++) {
        for ($secondIndex = $firstIndex + 1; $secondIndex -lt $resolved.Count; $secondIndex++) {
            if (Test-PathsOverlap -First $resolved[$firstIndex] -Second $resolved[$secondIndex]) {
                throw "Duplicate, nested, or overlapping destinations are not allowed: $($resolved[$firstIndex]) ; $($resolved[$secondIndex])"
            }
        }
    }

    return $resolved
}

function Copy-DirectoryExact {
    param(
        [string]$Source,
        [string]$DestinationPath
    )

    $sourceRoot = [IO.Path]::GetFullPath($Source).TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )
    [IO.Directory]::CreateDirectory($DestinationPath) | Out-Null

    foreach ($entry in Get-SafeDirectoryEntries -Root $sourceRoot -Description 'Copied language tree') {
        $relative = $entry.FullName.Substring($sourceRoot.Length + 1)
        $target = Join-Path $DestinationPath $relative
        if ($entry.IsDirectory) {
            [IO.Directory]::CreateDirectory($target) | Out-Null
        }
        else {
            $parent = Split-Path -Parent $target
            [IO.Directory]::CreateDirectory($parent) | Out-Null
            Copy-Item -LiteralPath $entry.FullName -Destination $target -Force
        }
    }
}

function Remove-ManagedContent {
    param([string]$Target)

    $agentsPath = Join-Path $Target 'AGENTS.md'
    $languagesPath = Join-Path $Target 'languages'
    if (Test-Path -LiteralPath $agentsPath) {
        Remove-Item -LiteralPath $agentsPath -Force
    }
    if (Test-Path -LiteralPath $languagesPath) {
        Remove-Item -LiteralPath $languagesPath -Recurse -Force
    }
}

function Restore-ManagedContent {
    param(
        [string]$Target,
        [string]$Backup,
        [bool]$HadAgents,
        [bool]$HadLanguages
    )

    # Recreate the target only from managed backup content.
    [IO.Directory]::CreateDirectory($Target) | Out-Null
    Remove-ManagedContent -Target $Target

    if ($HadLanguages) {
        Copy-DirectoryExact -Source (Join-Path $Backup 'languages') -DestinationPath (Join-Path $Target 'languages')
    }
    if ($HadAgents) {
        Copy-Item -LiteralPath (Join-Path $Backup 'AGENTS.md') -Destination (Join-Path $Target 'AGENTS.md') -Force
    }
}

function Install-ManagedTarget {
    param(
        [pscustomobject]$Source,
        [string]$Target
    )

    Assert-SafePathComponents -LiteralPath $Source.Root -Description 'Locale source root' -LeafType 'Directory'
    Assert-SafePathComponents -LiteralPath $Source.AgentsPath -Description 'Source AGENTS.md' -LeafType 'File'
    Assert-SafePathComponents -LiteralPath $Source.LanguagesPath -Description 'Source languages directory' -LeafType 'Directory'
    $currentSourceManifest = ConvertTo-ManifestString @(Get-ManagedManifest -Root $Source.Root)
    $sourceManifest = ConvertTo-ManifestString @($Source.Manifest)
    if ($currentSourceManifest -ne $sourceManifest) {
        throw 'The selected source changed after preflight.'
    }

    Assert-DestinationPath -Target $Target
    $workRoot = Join-Path ([IO.Path]::GetTempPath()) ("agent-standard-" + [guid]::NewGuid().ToString('N'))
    $stageRoot = Join-Path $workRoot 'stage'
    $backupRoot = Join-Path $workRoot 'backup'
    $targetExisted = Test-Path -LiteralPath $Target -PathType Container
    $agentsPath = Join-Path $Target 'AGENTS.md'
    $languagesPath = Join-Path $Target 'languages'
    $hadAgents = Test-Path -LiteralPath $agentsPath -PathType Leaf
    $hadLanguages = Test-Path -LiteralPath $languagesPath -PathType Container
    $originalManifest = ConvertTo-ManifestString @(Get-ManagedManifest -Root $Target)
    $commitStarted = $false

    try {
        [IO.Directory]::CreateDirectory($stageRoot) | Out-Null
        [IO.Directory]::CreateDirectory($backupRoot) | Out-Null

        Copy-DirectoryExact -Source $Source.LanguagesPath -DestinationPath (Join-Path $stageRoot 'languages')
        Copy-Item -LiteralPath $Source.AgentsPath -Destination (Join-Path $stageRoot 'AGENTS.md') -Force
        $stagedManifest = ConvertTo-ManifestString @(Get-ManagedManifest -Root $stageRoot)
        if ($stagedManifest -ne $sourceManifest) {
            throw 'Staged guidance does not match the selected source.'
        }

        if ($hadLanguages) {
            Copy-DirectoryExact -Source $languagesPath -DestinationPath (Join-Path $backupRoot 'languages')
        }
        if ($hadAgents) {
            Copy-Item -LiteralPath $agentsPath -Destination (Join-Path $backupRoot 'AGENTS.md') -Force
        }
        $backupManifest = ConvertTo-ManifestString @(Get-ManagedManifest -Root $backupRoot)
        if ($backupManifest -ne $originalManifest) {
            throw 'Managed-content backup verification failed.'
        }

        Assert-DestinationPath -Target $Target
        $preCommitManifest = ConvertTo-ManifestString @(Get-ManagedManifest -Root $Target)
        if ($preCommitManifest -ne $originalManifest) {
            throw 'Managed destination content changed during staging.'
        }

        $commitStarted = $true
        [IO.Directory]::CreateDirectory($Target) | Out-Null
        if (Test-Path -LiteralPath $languagesPath) {
            Remove-Item -LiteralPath $languagesPath -Recurse -Force
        }
        Copy-DirectoryExact -Source (Join-Path $stageRoot 'languages') -DestinationPath $languagesPath

        Assert-DestinationPath -Target $Target
        # Commit AGENTS.md last so it never points at an incomplete language tree.
        if ([IO.File]::Exists($agentsPath)) {
            Remove-Item -LiteralPath $agentsPath -Force
        }
        Copy-Item -LiteralPath (Join-Path $stageRoot 'AGENTS.md') -Destination $agentsPath -Force

        # Verify committed content before discarding rollback state.
        $installedManifest = ConvertTo-ManifestString @(Get-ManagedManifest -Root $Target)
        if ($installedManifest -ne $sourceManifest) {
            throw 'Installed guidance failed manifest verification.'
        }

        Remove-Item -LiteralPath $workRoot -Recurse -Force

        # Report whether managed content was overwritten or written for the first time.
        if ($hadAgents -or $hadLanguages) {
            return 'replaced'
        }
        return 'created'
    }
    catch {
        $originalError = $_
        if (-not $commitStarted) {
            if (Test-Path -LiteralPath $workRoot) {
                Remove-Item -LiteralPath $workRoot -Recurse -Force
            }
            throw $originalError
        }

        try {
            Restore-ManagedContent -Target $Target -Backup $backupRoot -HadAgents $hadAgents -HadLanguages $hadLanguages
            $restoredManifest = ConvertTo-ManifestString @(Get-ManagedManifest -Root $Target)
            if ($restoredManifest -ne $originalManifest) {
                throw 'Restored managed content does not match the original manifest.'
            }
            if (-not $targetExisted) {
                try {
                    [IO.Directory]::Delete($Target, $false)
                }
                catch {
                    Write-Verbose "The newly created target is not empty and was retained: $Target"
                }
            }
            Remove-Item -LiteralPath $workRoot -Recurse -Force
        }
        catch {
            $rollbackError = $_
            throw "Install failed for '$Target': $($originalError.Exception.Message) Rollback failed: $($rollbackError.Exception.Message) Recovery backup: $backupRoot"
        }

        throw $originalError
    }
}

$source = Get-SourceDescriptor -SelectedLanguage $Language
$requestedDestinations = $Destination
if ($requestedDestinations.Count -eq 0) {
    $requestedDestinations = Get-DefaultDestinations
}
$targets = @(Assert-DestinationSet -Paths $requestedDestinations -Source $source)

$separator = [IO.Path]::DirectorySeparatorChar
Write-Host "Source: $($source.Root) (locale $($source.Language), $($source.Manifest.Count) managed files)"
Write-Host "Deploy: AGENTS.md + languages$separator -> $($targets.Count) destination(s)"
Write-Host ''

$deployed = 0
foreach ($target in $targets) {
    if ($PSCmdlet.ShouldProcess($target, "Replace AGENTS.md and languages/ from $Language")) {
        $status = Install-ManagedTarget -Source $source -Target $target
        $deployed++
    }
    else {
        $status = 'skipped'
    }
    # Print per destination as it commits: a later failure still leaves this record.
    Write-Host ("  {0}  {1}{2}" -f $status.PadRight(8), $target, $separator)
}

Write-Host ''
Write-Host "Done: deployed to $deployed of $($targets.Count) destination(s)."
