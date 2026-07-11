Set-StrictMode -Version 2.0

$script:TestCount = 0
$script:FailureCount = 0

function Invoke-TestCase {
    param(
        [string]$Name,
        [scriptblock]$Body
    )

    $script:TestCount++
    try {
        & $Body
        Write-Host "PASS: $Name"
    }
    catch {
        $script:FailureCount++
        Write-Host "FAIL: $Name`n$($_.Exception.Message)`n$($_.ScriptStackTrace)" -ForegroundColor Red
    }
}

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

function Assert-Equal {
    param(
        $Expected,
        $Actual,
        [string]$Message
    )

    if ($Expected -ne $Actual) {
        throw "$Message Expected=[$Expected] Actual=[$Actual]"
    }
}

function Assert-Match {
    param(
        [string]$Value,
        [string]$Pattern,
        [string]$Message
    )

    if ($Value -notmatch $Pattern) {
        throw $Message
    }
}

function Assert-NotMatch {
    param(
        [string]$Value,
        [string]$Pattern,
        [string]$Message
    )

    if ($Value -match $Pattern) {
        throw $Message
    }
}

function Assert-PathExists {
    param(
        [string]$LiteralPath,
        [string]$Message
    )

    if (-not (Test-Path -LiteralPath $LiteralPath)) {
        throw $Message
    }
}

function Assert-Throws {
    param(
        [scriptblock]$Body,
        [string]$Pattern,
        [string]$Message
    )

    try {
        & $Body
    }
    catch {
        if ($_.Exception.Message -notmatch $Pattern) {
            throw "$Message Actual=[$($_.Exception.Message)]"
        }
        return
    }

    throw $Message
}

function Complete-TestRun {
    if ($script:FailureCount -gt 0) {
        Write-Host "$script:FailureCount of $script:TestCount tests failed." -ForegroundColor Red
        exit 1
    }

    Write-Host "All $script:TestCount tests passed."
}
