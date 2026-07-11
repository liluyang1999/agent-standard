. (Join-Path $PSScriptRoot 'test-helpers.ps1')

$RepoRoot = Split-Path -Parent $PSScriptRoot
$InstallPath = Join-Path $RepoRoot 'install.ps1'
$TempParent = Join-Path $PSScriptRoot '.tmp'
$TestRoot = Join-Path $TempParent ([guid]::NewGuid().ToString('N'))

function Get-Hash {
    param([string]$LiteralPath)

    return (Get-FileHash -LiteralPath $LiteralPath -Algorithm SHA256).Hash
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
