. (Join-Path $PSScriptRoot 'test-helpers.ps1')

$RepoRoot = Split-Path -Parent $PSScriptRoot
$InstallPath = Join-Path $RepoRoot 'install.ps1'
$TempParent = Join-Path $PSScriptRoot '.tmp'
$TestRoot = Join-Path $TempParent ([guid]::NewGuid().ToString('N'))

function Get-Hash {
    param([string]$LiteralPath)

    return (Get-FileHash -LiteralPath $LiteralPath -Algorithm SHA256).Hash
}

function Write-AsciiFile {
    param(
        [string]$LiteralPath,
        [string]$Content
    )

    $parent = Split-Path -Parent $LiteralPath
    [IO.Directory]::CreateDirectory($parent) | Out-Null
    [IO.File]::WriteAllText($LiteralPath, $Content, [Text.Encoding]::ASCII)
}

function Get-FileSnapshot {
    param([string]$LiteralPath)

    $item = Get-Item -LiteralPath $LiteralPath
    return "$(Get-Hash $LiteralPath)|$($item.LastWriteTimeUtc.Ticks)"
}

function Get-DirectoryManifest {
    param([string]$LiteralPath)

    if (-not (Test-Path -LiteralPath $LiteralPath -PathType Container)) {
        return '<missing>'
    }

    $root = [IO.Path]::GetFullPath($LiteralPath).TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )
    $rows = @(
        Get-ChildItem -LiteralPath $root -File -Recurse -Force |
            ForEach-Object {
                $relative = $_.FullName.Substring($root.Length + 1).Replace('\', '/')
                "$relative|$($_.Length)|$(Get-Hash $_.FullName)"
            } |
            Sort-Object
    )
    return ($rows -join ';')
}

function Assert-NoManagedContent {
    param(
        [string]$Target,
        [string]$Message
    )

    Assert-True (-not (Test-Path -LiteralPath (Join-Path $Target 'AGENTS.md'))) "$Message AGENTS.md exists"
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $Target 'languages'))) "$Message languages exists"
}

function Restore-EnvironmentValue {
    param(
        [string]$Name,
        [AllowNull()]
        [string]$Value
    )

    if ($null -eq $Value) {
        Remove-Item -LiteralPath "Env:$Name" -ErrorAction SilentlyContinue
    }
    else {
        Set-Item -LiteralPath "Env:$Name" -Value $Value
    }
}

function Invoke-IsolatedInstall {
    param(
        [AllowNull()]
        [string]$Language,
        [string[]]$Destinations = @(),
        [string]$HomePath
    )

    $hostPath = (Get-Process -Id $PID).Path
    $oldHome = $env:HOME
    $oldUserProfile = $env:USERPROFILE

    try {
        [IO.Directory]::CreateDirectory($HomePath) | Out-Null
        $env:HOME = $HomePath
        $env:USERPROFILE = $HomePath

        $arguments = @('-NoProfile')
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            $arguments += @('-ExecutionPolicy', 'Bypass')
        }
        $arguments += @('-File', $InstallPath)
        if (-not [string]::IsNullOrEmpty($Language)) {
            $arguments += $Language
        }
        $arguments += $Destinations

        & $hostPath @arguments
        if ($LASTEXITCODE -ne 0) {
            throw "Child installer exited $LASTEXITCODE"
        }
    }
    finally {
        Restore-EnvironmentValue -Name 'HOME' -Value $oldHome
        Restore-EnvironmentValue -Name 'USERPROFILE' -Value $oldUserProfile
    }
}

[IO.Directory]::CreateDirectory($TestRoot) | Out-Null

try {
    Invoke-TestCase 'Explicit English and Chinese destinations receive the selected tree' {
        $enTarget = Join-Path $TestRoot 'explicit en'
        $zhTarget = Join-Path $TestRoot 'explicit zh'

        & $InstallPath en $enTarget
        & $InstallPath zh $zhTarget

        Assert-Equal (Get-Hash (Join-Path $RepoRoot 'en/AGENTS.md')) (Get-Hash (Join-Path $enTarget 'AGENTS.md')) 'English AGENTS hash differs'
        Assert-Equal (Get-Hash (Join-Path $RepoRoot 'zh/AGENTS.md')) (Get-Hash (Join-Path $zhTarget 'AGENTS.md')) 'Chinese AGENTS hash differs'
        Assert-PathExists (Join-Path $enTarget 'languages/java.md') 'English language tree missing'
        Assert-PathExists (Join-Path $zhTarget 'languages/java.md') 'Chinese language tree missing'
    }

    Invoke-TestCase 'No arguments installs English in all default directories' {
        $isolatedHome = Join-Path $TestRoot 'default en home'
        Invoke-IsolatedInstall -Language $null -HomePath $isolatedHome

        foreach ($name in @('.claude', '.codex', '.copilot')) {
            $target = Join-Path $isolatedHome $name
            Assert-Equal (Get-Hash (Join-Path $RepoRoot 'en/AGENTS.md')) (Get-Hash (Join-Path $target 'AGENTS.md')) "$name did not receive English"
            Assert-PathExists (Join-Path $target 'languages/javascript.md') "$name language tree missing"
        }
    }

    Invoke-TestCase 'A zh selector installs Chinese in all default directories' {
        $isolatedHome = Join-Path $TestRoot 'default zh home'
        Invoke-IsolatedInstall -Language 'zh' -HomePath $isolatedHome

        foreach ($name in @('.claude', '.codex', '.copilot')) {
            $target = Join-Path $isolatedHome $name
            Assert-Equal (Get-Hash (Join-Path $RepoRoot 'zh/AGENTS.md')) (Get-Hash (Join-Path $target 'AGENTS.md')) "$name did not receive Chinese"
            Assert-PathExists (Join-Path $target 'languages/javascript.md') "$name language tree missing"
        }
    }

    Invoke-TestCase 'Custom destinations replace the default list' {
        $isolatedHome = Join-Path $TestRoot 'custom home'
        $one = Join-Path $TestRoot 'custom one'
        $two = Join-Path $TestRoot 'custom two'
        Invoke-IsolatedInstall -Language 'en' -Destinations @($one, $two) -HomePath $isolatedHome

        Assert-PathExists (Join-Path $one 'AGENTS.md') 'First target missing'
        Assert-PathExists (Join-Path $two 'AGENTS.md') 'Second target missing'
        foreach ($name in @('.claude', '.codex', '.copilot')) {
            Assert-True (-not (Test-Path -LiteralPath (Join-Path $isolatedHome $name))) "Custom invocation touched $name"
        }
    }

    Invoke-TestCase 'Invalid language fails before destination creation' {
        $target = Join-Path $TestRoot 'invalid'
        Assert-Throws { & $InstallPath cn $target } 'ValidateSet|en,\s*zh|valid values' 'Invalid language did not fail'
        Assert-True (-not (Test-Path -LiteralPath $target)) 'Invalid invocation wrote a target'
    }

    Invoke-TestCase 'Languages is replaced exactly and unrelated files are untouched' {
        $target = Join-Path $TestRoot 'managed replacement'
        $settings = Join-Path $target 'settings.json'
        $cache = Join-Path $target 'cache/data.bin'
        $notes = Join-Path $target 'notes.txt'
        Write-AsciiFile (Join-Path $target 'AGENTS.md') 'old agents'
        Write-AsciiFile (Join-Path $target 'languages/stale.md') 'stale'
        Write-AsciiFile (Join-Path $target 'languages/nested/old.md') 'old nested'
        Write-AsciiFile $settings '{"keep":true}'
        Write-AsciiFile $cache 'cache-data'
        Write-AsciiFile $notes 'keep notes'

        $fixedTime = [DateTime]::SpecifyKind([DateTime]'2020-01-02T03:04:05', [DateTimeKind]::Utc)
        foreach ($path in @($settings, $cache, $notes)) {
            [IO.File]::SetLastWriteTimeUtc($path, $fixedTime)
        }
        $before = @{}
        foreach ($path in @($settings, $cache, $notes)) {
            $before[$path] = Get-FileSnapshot $path
        }

        & $InstallPath en $target

        Assert-Equal (Get-Hash (Join-Path $RepoRoot 'en/AGENTS.md')) (Get-Hash (Join-Path $target 'AGENTS.md')) 'AGENTS.md was not replaced'
        $languagesRoot = Join-Path $target 'languages'
        $actualFiles = @(
            Get-ChildItem -LiteralPath $languagesRoot -File -Recurse |
                ForEach-Object { $_.FullName.Substring($languagesRoot.Length + 1).Replace('\', '/') } |
                Sort-Object
        )
        Assert-Equal 'java.md|javascript.md|python.md|rust.md|scala.md|typescript.md' ($actualFiles -join '|') 'languages was not replaced exactly'
        foreach ($file in $actualFiles) {
            Assert-Equal (Get-Hash (Join-Path $RepoRoot "en/languages/$file")) (Get-Hash (Join-Path $languagesRoot $file)) "Hash differs for $file"
        }
        foreach ($path in @($settings, $cache, $notes)) {
            Assert-Equal $before[$path] (Get-FileSnapshot $path) "Unrelated file changed: $path"
        }
    }

    Invoke-TestCase 'AGENTS replacement does not mutate an external hard-link peer' {
        $target = Join-Path $TestRoot 'hard link target'
        $sentinel = Join-Path $TestRoot 'hard link external sentinel.txt'
        $agents = Join-Path $target 'AGENTS.md'
        Write-AsciiFile $sentinel 'external sentinel content'
        [IO.Directory]::CreateDirectory($target) | Out-Null
        Write-AsciiFile (Join-Path $target 'languages/legacy.md') 'legacy'

        try {
            New-Item -ItemType HardLink -Path $agents -Target $sentinel -ErrorAction Stop | Out-Null
        }
        catch {
            Write-Host "SKIP: Cannot create a hard link on this host: $($_.Exception.Message)"
            return
        }

        $fixedTime = [DateTime]::SpecifyKind([DateTime]'2020-02-03T04:05:06', [DateTimeKind]::Utc)
        [IO.File]::SetLastWriteTimeUtc($sentinel, $fixedTime)
        $before = Get-FileSnapshot $sentinel

        & $InstallPath en $target

        Assert-Equal $before (Get-FileSnapshot $sentinel) 'Replacing target AGENTS.md mutated its external hard-link peer'
        Assert-Equal (Get-Hash (Join-Path $RepoRoot 'en/AGENTS.md')) (Get-Hash $agents) 'Target AGENTS.md was not installed after unlinking'
    }

    Invoke-TestCase 'All targets are validated before the first write' {
        $valid = Join-Path $TestRoot 'preflight valid'
        $invalidFile = Join-Path $TestRoot 'preflight invalid file'
        Write-AsciiFile $invalidFile 'not a directory'

        Assert-Throws { & $InstallPath en $valid $invalidFile } 'directory|target|path' 'Invalid target set did not fail'
        Assert-True (-not (Test-Path -LiteralPath $valid)) 'A valid target was written before later validation failed'

        $validBeforeFileAncestor = Join-Path $TestRoot 'preflight valid before file ancestor'
        $fileAncestor = Join-Path $TestRoot 'preflight file ancestor'
        Write-AsciiFile $fileAncestor 'not a directory'
        $childOfFile = Join-Path $fileAncestor 'child target'

        Assert-Throws { & $InstallPath en $validBeforeFileAncestor $childOfFile } 'ancestor|directory|path' 'A file ancestor was accepted'
        Assert-True (-not (Test-Path -LiteralPath $validBeforeFileAncestor)) 'A valid target was written before a file ancestor failed'
    }

    Invoke-TestCase 'Duplicate and nested targets are rejected before writes' {
        $duplicate = Join-Path $TestRoot 'duplicate target'
        Assert-Throws { & $InstallPath en $duplicate $duplicate } 'duplicate|same|overlap' 'Duplicate targets were accepted'
        Assert-NoManagedContent $duplicate 'Duplicate validation wrote content.'

        $parent = Join-Path $TestRoot 'parent target'
        $child = Join-Path $parent 'nested target'
        Assert-Throws { & $InstallPath en $parent $child } 'nested|overlap|ancestor|descendant' 'Nested targets were accepted'
        Assert-NoManagedContent $parent 'Nested validation wrote content.'
    }

    Invoke-TestCase 'Dangerous roots and source overlap are rejected during dry run' {
        $fileSystemRoot = [IO.Path]::GetPathRoot($TestRoot)
        Assert-Throws { & $InstallPath en $fileSystemRoot -WhatIf } 'root|unsafe' 'Filesystem root was accepted'
        Assert-Throws { & $InstallPath en $RepoRoot -WhatIf } 'source|repository|overlap' 'Repository root was accepted'
        Assert-Throws { & $InstallPath en (Join-Path $RepoRoot 'en') -WhatIf } 'source|overlap' 'Locale source root was accepted'
        Assert-Throws { & $InstallPath en 'Env:\AGENT_STANDARD_TARGET' -WhatIf } 'FileSystem' 'Non-filesystem provider was accepted'

        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            $uncTarget = "\\localhost\C$\agent-standard-$([guid]::NewGuid().ToString('N'))"
            $deviceTarget = '\\?\' + $TestRoot
            Assert-Throws { & $InstallPath en $uncTarget -WhatIf } 'UNC|device|network' 'A UNC destination was not rejected explicitly'
            Assert-Throws { & $InstallPath en $deviceTarget -WhatIf } 'UNC|device' 'A device-path destination was not rejected explicitly'

            $substPath = Join-Path $env:SystemRoot 'System32/subst.exe'
            $usedDrives = @([IO.DriveInfo]::GetDrives() | ForEach-Object { $_.Name.Substring(0, 2).ToUpperInvariant() })
            $substDrive = @('Z:', 'Y:', 'X:', 'W:', 'V:') |
                Where-Object { $usedDrives -notcontains $_ } |
                Select-Object -First 1
            if ([IO.File]::Exists($substPath) -and $null -ne $substDrive) {
                $mapped = $false
                try {
                    & $substPath $substDrive $RepoRoot | Out-Null
                    if ($LASTEXITCODE -ne 0) {
                        Write-Host "SKIP: Cannot create a subst mapping on this host (exit $LASTEXITCODE)."
                        return
                    }
                    $mapped = $true
                    Assert-Throws { & $InstallPath en (Join-Path "$substDrive\" 'en') -WhatIf } 'alias|subst|mapped|drive' 'A subst alias to the source locale was accepted'
                }
                finally {
                    if ($mapped) {
                        & $substPath $substDrive /D | Out-Null
                    }
                }
            }
        }
    }

    Invoke-TestCase 'Path safety does not enumerate unmanaged destination siblings' {
        $scriptText = Get-Content -LiteralPath $InstallPath -Raw
        Assert-NotMatch $scriptText 'Get-LiteralChildItem|Get-ChildItem\s+-LiteralPath\s+\$Parent' 'Path preflight enumerates unmanaged destination siblings'
    }

    Invoke-TestCase 'Target and managed path type conflicts fail without unrelated changes' {
        $targetFile = Join-Path $TestRoot 'target is file'
        Write-AsciiFile $targetFile 'keep'
        $targetFileBefore = Get-FileSnapshot $targetFile
        Assert-Throws { & $InstallPath en $targetFile } 'directory|target|path' 'File target was accepted'
        Assert-Equal $targetFileBefore (Get-FileSnapshot $targetFile) 'Target file changed'

        $target = Join-Path $TestRoot 'languages is file'
        $sentinel = Join-Path $target 'keep.txt'
        Write-AsciiFile (Join-Path $target 'languages') 'not a directory'
        Write-AsciiFile $sentinel 'keep'
        $sentinelBefore = Get-FileSnapshot $sentinel
        Assert-Throws { & $InstallPath en $target } 'languages|directory|path' 'languages file was accepted'
        Assert-Equal $sentinelBefore (Get-FileSnapshot $sentinel) 'Unrelated sentinel changed'
    }

    Invoke-TestCase 'Literal paths with spaces Unicode and brackets are supported' {
        $unicode = ([string][char]0x6D4B) + ([string][char]0x8BD5)
        $target = Join-Path $TestRoot "literal [$unicode] target"
        & $InstallPath zh $target
        Assert-Equal (Get-Hash (Join-Path $RepoRoot 'zh/AGENTS.md')) (Get-Hash (Join-Path $target 'AGENTS.md')) 'Literal target received wrong content'
    }

    Invoke-TestCase 'WhatIf performs zero filesystem writes' {
        $target = Join-Path $TestRoot 'what if target'
        & $InstallPath en $target -WhatIf
        Assert-True (-not (Test-Path -LiteralPath $target)) 'WhatIf created a target'
    }

    Invoke-TestCase 'WhatIf succeeds through the public child-process interface' {
        $target = Join-Path $TestRoot 'child process what if target'
        $hostPath = (Get-Process -Id $PID).Path
        $arguments = @('-NoProfile')
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            $arguments += @('-ExecutionPolicy', 'Bypass')
        }
        $arguments += @('-File', $InstallPath, 'en', $target, '-WhatIf')

        $output = @(& $hostPath @arguments 2>&1)
        $exitCode = $LASTEXITCODE
        $outputText = $output -join [Environment]::NewLine

        Assert-Equal 0 $exitCode "Child-process WhatIf failed: $outputText"
        Assert-True (-not (Test-Path -LiteralPath $target)) 'Child-process WhatIf created a target'
        Assert-Match $outputText 'AGENTS\.md.*languages/' 'Child-process WhatIf did not report the managed action'
        Assert-NotMatch $outputText 'ProviderPath|property.*Hash|Hash.*property' 'Child-process WhatIf leaked an internal hashing failure'
    }

    Invoke-TestCase 'Reparse point targets fail closed when the host can create them' {
        $realTarget = Join-Path $TestRoot 'junction real target'
        $linkTarget = Join-Path $TestRoot 'junction target'
        [IO.Directory]::CreateDirectory($realTarget) | Out-Null

        try {
            if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
                New-Item -ItemType Junction -Path $linkTarget -Target $realTarget -ErrorAction Stop | Out-Null
            }
            else {
                New-Item -ItemType SymbolicLink -Path $linkTarget -Target $realTarget -ErrorAction Stop | Out-Null
            }
        }
        catch {
            Write-Host "SKIP: Cannot create a reparse point on this host: $($_.Exception.Message)"
            return
        }

        Assert-Throws { & $InstallPath en $linkTarget } 'reparse|symbolic|link' 'Reparse point target was accepted'
        Assert-NoManagedContent $realTarget 'Reparse validation wrote through the link.'

        $managedTarget = Join-Path $TestRoot 'managed junction target'
        $realLanguages = Join-Path $TestRoot 'junction real languages'
        [IO.Directory]::CreateDirectory($managedTarget) | Out-Null
        [IO.Directory]::CreateDirectory($realLanguages) | Out-Null
        $languagesLink = Join-Path $managedTarget 'languages'
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            New-Item -ItemType Junction -Path $languagesLink -Target $realLanguages -ErrorAction Stop | Out-Null
        }
        else {
            New-Item -ItemType SymbolicLink -Path $languagesLink -Target $realLanguages -ErrorAction Stop | Out-Null
        }
        Assert-Throws { & $InstallPath en $managedTarget } 'reparse|symbolic|link' 'Managed reparse point was accepted'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $realLanguages 'java.md'))) 'Installer wrote through managed link'

        $nestedTarget = Join-Path $TestRoot 'nested managed junction target'
        $nestedLanguages = Join-Path $nestedTarget 'languages'
        $nestedExternal = Join-Path $TestRoot 'nested managed junction external'
        [IO.Directory]::CreateDirectory($nestedLanguages) | Out-Null
        [IO.Directory]::CreateDirectory($nestedExternal) | Out-Null
        Write-AsciiFile (Join-Path $nestedExternal 'sentinel.txt') 'keep external'
        $nestedLink = Join-Path $nestedLanguages 'linked directory'
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            New-Item -ItemType Junction -Path $nestedLink -Target $nestedExternal -ErrorAction Stop | Out-Null
        }
        else {
            New-Item -ItemType SymbolicLink -Path $nestedLink -Target $nestedExternal -ErrorAction Stop | Out-Null
        }
        $validBeforeNested = Join-Path $TestRoot 'preflight valid before nested managed junction'
        $nestedExternalBefore = Get-FileSnapshot (Join-Path $nestedExternal 'sentinel.txt')
        Assert-Throws { & $InstallPath en $validBeforeNested $nestedTarget } 'reparse|symbolic|link' 'A nested managed reparse point was accepted'
        Assert-NoManagedContent $validBeforeNested 'A valid target was written before nested managed link validation failed.'
        Assert-Equal $nestedExternalBefore (Get-FileSnapshot (Join-Path $nestedExternal 'sentinel.txt')) 'Nested managed link validation changed external content'

        $realAncestor = Join-Path $TestRoot 'junction real ancestor'
        $linkAncestor = Join-Path $TestRoot 'junction ancestor'
        [IO.Directory]::CreateDirectory($realAncestor) | Out-Null
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            New-Item -ItemType Junction -Path $linkAncestor -Target $realAncestor -ErrorAction Stop | Out-Null
        }
        else {
            New-Item -ItemType SymbolicLink -Path $linkAncestor -Target $realAncestor -ErrorAction Stop | Out-Null
        }
        $childThroughLink = Join-Path $linkAncestor 'child target'
        Assert-Throws { & $InstallPath en $childThroughLink } 'reparse|symbolic|link|ancestor' 'A reparse point ancestor was accepted'
        Assert-NoManagedContent (Join-Path $realAncestor 'child target') 'Installer wrote through a reparse point ancestor.'

        $danglingReal = Join-Path $TestRoot 'dangling real ancestor'
        $danglingLink = Join-Path $TestRoot 'dangling ancestor'
        [IO.Directory]::CreateDirectory($danglingReal) | Out-Null
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            New-Item -ItemType Junction -Path $danglingLink -Target $danglingReal -ErrorAction Stop | Out-Null
        }
        else {
            New-Item -ItemType SymbolicLink -Path $danglingLink -Target $danglingReal -ErrorAction Stop | Out-Null
        }
        Remove-Item -LiteralPath $danglingReal -Recurse -Force
        $validBeforeDangling = Join-Path $TestRoot 'preflight valid before dangling ancestor'
        $childThroughDangling = Join-Path $danglingLink 'child target'
        Assert-Throws { & $InstallPath en $validBeforeDangling $childThroughDangling } 'reparse|symbolic|link|ancestor' 'A dangling reparse point ancestor was accepted'
        Assert-NoManagedContent $validBeforeDangling 'A valid target was written before a dangling ancestor failed.'

        $realSource = Join-Path $TestRoot 'junction real source'
        $linkedSource = Join-Path $TestRoot 'junction source alias'
        [IO.Directory]::CreateDirectory($realSource) | Out-Null
        Copy-Item -LiteralPath $InstallPath -Destination (Join-Path $realSource 'install.ps1') -Force
        Copy-Item -LiteralPath (Join-Path $RepoRoot 'en') -Destination (Join-Path $realSource 'en') -Recurse -Force
        Copy-Item -LiteralPath (Join-Path $RepoRoot 'zh') -Destination (Join-Path $realSource 'zh') -Recurse -Force
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            New-Item -ItemType Junction -Path $linkedSource -Target $realSource -ErrorAction Stop | Out-Null
        }
        else {
            New-Item -ItemType SymbolicLink -Path $linkedSource -Target $realSource -ErrorAction Stop | Out-Null
        }
        $aliasedInstall = Join-Path $linkedSource 'install.ps1'
        Assert-Throws { & $aliasedInstall en (Join-Path $realSource 'en') -WhatIf } 'reparse|symbolic|source|overlap' 'A linked source path allowed its physical source as a target'

        $nestedSource = Join-Path $TestRoot 'nested source fixture'
        [IO.Directory]::CreateDirectory($nestedSource) | Out-Null
        Copy-Item -LiteralPath $InstallPath -Destination (Join-Path $nestedSource 'install.ps1') -Force
        Copy-Item -LiteralPath (Join-Path $RepoRoot 'en') -Destination (Join-Path $nestedSource 'en') -Recurse -Force
        Copy-Item -LiteralPath (Join-Path $RepoRoot 'zh') -Destination (Join-Path $nestedSource 'zh') -Recurse -Force
        $nestedSourceExternal = Join-Path $TestRoot 'nested source external'
        [IO.Directory]::CreateDirectory($nestedSourceExternal) | Out-Null
        Write-AsciiFile (Join-Path $nestedSourceExternal 'sentinel.txt') 'source external'
        $nestedSourceLink = Join-Path $nestedSource 'en/languages/linked directory'
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            New-Item -ItemType Junction -Path $nestedSourceLink -Target $nestedSourceExternal -ErrorAction Stop | Out-Null
        }
        else {
            New-Item -ItemType SymbolicLink -Path $nestedSourceLink -Target $nestedSourceExternal -ErrorAction Stop | Out-Null
        }
        $nestedSourceInstall = Join-Path $nestedSource 'install.ps1'
        Assert-Throws { & $nestedSourceInstall en (Join-Path $TestRoot 'nested source dry target') -WhatIf } 'reparse|symbolic|link' 'A nested source reparse point was accepted'
    }

    Invoke-TestCase 'Managed transaction failures restore or retain recoverable content' {
        $fixture = Join-Path $TestRoot 'rollback fixture'
        [IO.Directory]::CreateDirectory($fixture) | Out-Null
        Copy-Item -LiteralPath (Join-Path $RepoRoot 'en') -Destination (Join-Path $fixture 'en') -Recurse -Force
        Copy-Item -LiteralPath (Join-Path $RepoRoot 'zh') -Destination (Join-Path $fixture 'zh') -Recurse -Force

        $instrumentedInstall = Join-Path $fixture 'install.ps1'
        $scriptText = Get-Content -LiteralPath $InstallPath -Raw
        $marker = '        # Commit AGENTS.md last so it never points at an incomplete language tree.'
        Assert-Match $scriptText ([regex]::Escape($marker)) 'Rollback injection marker is missing'
        $replacement = "        throw 'Injected failure after languages replacement'`n$marker"
        $scriptText = $scriptText.Replace($marker, $replacement)
        [IO.File]::WriteAllText($instrumentedInstall, $scriptText, [Text.Encoding]::ASCII)

        $target = Join-Path $TestRoot 'rollback target'
        $agents = Join-Path $target 'AGENTS.md'
        $languages = Join-Path $target 'languages'
        $sentinel = Join-Path $target 'settings.json'
        Write-AsciiFile $agents 'original agents'
        Write-AsciiFile (Join-Path $languages 'legacy.md') 'original language'
        Write-AsciiFile $sentinel '{"keep":true}'
        $agentsBefore = Get-Hash $agents
        $languagesBefore = Get-DirectoryManifest $languages
        $sentinelBefore = Get-FileSnapshot $sentinel

        Assert-Throws { & $instrumentedInstall en $target } 'Injected failure' 'Injected transaction did not fail'
        Assert-Equal $agentsBefore (Get-Hash $agents) 'AGENTS.md was not restored'
        Assert-Equal $languagesBefore (Get-DirectoryManifest $languages) 'languages was not restored'
        Assert-Equal $sentinelBefore (Get-FileSnapshot $sentinel) 'Unrelated sentinel changed during rollback'

        $newTarget = Join-Path $TestRoot 'rollback new target'
        Assert-Throws { & $instrumentedInstall en $newTarget } 'Injected failure' 'New-target rollback injection did not fail'
        Assert-True (-not (Test-Path -LiteralPath $newTarget)) 'A failed installation left a newly created target behind'

        $afterAgentsInstall = Join-Path $fixture 'install-after-agents.ps1'
        $afterAgentsMarker = '        # Verify committed content before discarding rollback state.'
        $afterAgentsText = Get-Content -LiteralPath $InstallPath -Raw
        Assert-Match $afterAgentsText ([regex]::Escape($afterAgentsMarker)) 'After-AGENTS injection marker is missing'
        $afterAgentsReplacement = "        throw 'Injected failure after AGENTS replacement'`n$afterAgentsMarker"
        $afterAgentsText = $afterAgentsText.Replace($afterAgentsMarker, $afterAgentsReplacement)
        [IO.File]::WriteAllText($afterAgentsInstall, $afterAgentsText, [Text.Encoding]::ASCII)

        Assert-Throws { & $afterAgentsInstall en $target } 'Injected failure after AGENTS' 'After-AGENTS transaction did not fail'
        Assert-Equal $agentsBefore (Get-Hash $agents) 'AGENTS.md was not restored after its replacement'
        Assert-Equal $languagesBefore (Get-DirectoryManifest $languages) 'languages was not restored after AGENTS replacement'
        Assert-Equal $sentinelBefore (Get-FileSnapshot $sentinel) 'Unrelated sentinel changed after AGENTS replacement'

        $rollbackFailureInstall = Join-Path $fixture 'install-rollback-failure.ps1'
        $restoreMarker = '    # Recreate the target only from managed backup content.'
        $rollbackFailureText = Get-Content -LiteralPath $InstallPath -Raw
        Assert-Match $rollbackFailureText ([regex]::Escape($marker)) 'Commit injection marker is missing for rollback-failure test'
        Assert-Match $rollbackFailureText ([regex]::Escape($restoreMarker)) 'Restore injection marker is missing'
        $rollbackFailureText = $rollbackFailureText.Replace($marker, $replacement)
        $restoreReplacement = "    throw 'Injected rollback failure'`n$restoreMarker"
        $rollbackFailureText = $rollbackFailureText.Replace($restoreMarker, $restoreReplacement)
        [IO.File]::WriteAllText($rollbackFailureInstall, $rollbackFailureText, [Text.Encoding]::ASCII)

        $rollbackFailureTarget = Join-Path $TestRoot 'rollback failure target'
        $rollbackFailureAgents = Join-Path $rollbackFailureTarget 'AGENTS.md'
        $rollbackFailureLanguages = Join-Path $rollbackFailureTarget 'languages'
        $rollbackFailureSentinel = Join-Path $rollbackFailureTarget 'settings.json'
        Write-AsciiFile $rollbackFailureAgents 'recovery agents'
        Write-AsciiFile (Join-Path $rollbackFailureLanguages 'recovery.md') 'recovery language'
        Write-AsciiFile $rollbackFailureSentinel '{"keep":true}'
        $recoveryAgentsHash = Get-Hash $rollbackFailureAgents
        $recoveryLanguagesManifest = Get-DirectoryManifest $rollbackFailureLanguages
        $recoverySentinelSnapshot = Get-FileSnapshot $rollbackFailureSentinel

        $rollbackMessage = $null
        try {
            & $rollbackFailureInstall en $rollbackFailureTarget
        }
        catch {
            $rollbackMessage = $_.Exception.Message
        }
        Assert-True (-not [string]::IsNullOrEmpty($rollbackMessage)) 'Rollback-failure injection did not fail'
        Assert-Match $rollbackMessage 'Injected failure after languages replacement' 'Original install failure was not preserved'
        Assert-Match $rollbackMessage 'Rollback failed.*Injected rollback failure' 'Rollback failure context was not preserved'
        $recoveryMatch = [regex]::Match($rollbackMessage, 'Recovery backup: (?<path>.+)$')
        Assert-True $recoveryMatch.Success 'Rollback failure did not report a recovery backup path'
        $recoveryBackup = $recoveryMatch.Groups['path'].Value.Trim()

        $recoveryWorkRoot = [IO.Path]::GetFullPath((Split-Path -Parent $recoveryBackup))
        $systemTempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd(
            [IO.Path]::DirectorySeparatorChar,
            [IO.Path]::AltDirectorySeparatorChar
        )
        $tempPrefix = $systemTempRoot + [IO.Path]::DirectorySeparatorChar
        $pathComparison = [StringComparison]::Ordinal
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            $pathComparison = [StringComparison]::OrdinalIgnoreCase
        }
        Assert-True ($recoveryWorkRoot.StartsWith($tempPrefix, $pathComparison)) 'Recovery cleanup path is outside system temp'
        Assert-Match ([IO.Path]::GetFileName($recoveryWorkRoot)) '^agent-standard-[0-9a-f]{32}$' 'Recovery cleanup path has an unexpected name'
        try {
            Assert-PathExists $recoveryBackup 'Recovery backup directory was not retained'
            Assert-Equal $recoveryAgentsHash (Get-Hash (Join-Path $recoveryBackup 'AGENTS.md')) 'Recovery AGENTS.md differs from the original'
            Assert-Equal $recoveryLanguagesManifest (Get-DirectoryManifest (Join-Path $recoveryBackup 'languages')) 'Recovery languages differ from the original'
            Assert-Equal $recoverySentinelSnapshot (Get-FileSnapshot $rollbackFailureSentinel) 'Rollback failure changed an unrelated sentinel'
        }
        finally {
            if (Test-Path -LiteralPath $recoveryWorkRoot) {
                Remove-Item -LiteralPath $recoveryWorkRoot -Recurse -Force
            }
        }
    }
}
finally {
    $canonicalParent = [IO.Path]::GetFullPath($TempParent).TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
    $canonicalTest = [IO.Path]::GetFullPath($TestRoot)
    $prefix = $canonicalParent + [IO.Path]::DirectorySeparatorChar
    $comparison = [StringComparison]::Ordinal
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $comparison = [StringComparison]::OrdinalIgnoreCase
    }
    if (-not $canonicalTest.StartsWith($prefix, $comparison)) {
        throw "Refusing unsafe test cleanup: $canonicalTest"
    }
    if (Test-Path -LiteralPath $canonicalTest) {
        Remove-Item -LiteralPath $canonicalTest -Recurse -Force
    }
}

Complete-TestRun
