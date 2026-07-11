. (Join-Path $PSScriptRoot 'test-helpers.ps1')

$RepoRoot = Split-Path -Parent $PSScriptRoot

Invoke-TestCase 'Java guides are explicit and safe' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/java.md"
        Assert-PathExists $path "Missing $path"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8

        foreach ($pattern in @(
            'LTS',
            '--release',
            'record',
            'sealed',
            'Optional',
            'virtual thread',
            'preview',
            'wrapper',
            'InterruptedException|中断',
            'serializ'
        )) {
            Assert-Match $text $pattern "Java guide $path is missing [$pattern]"
        }

        Assert-NotMatch $text 'Optional.*,?\s*never\s+null|Optional.*绝不.*null' 'Optional guidance is too absolute'
    }
}

Complete-TestRun
