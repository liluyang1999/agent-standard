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
            'InterruptedException',
            'serializ'
        )) {
            Assert-Match $text $pattern "Java guide $path is missing [$pattern]"
        }

        Assert-NotMatch $text 'Optional.*,?\s*never\s+null' 'Optional guidance is too absolute'
    }
}

Invoke-TestCase 'Scala guides are separate from Java guidance' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/scala.md"
        Assert-PathExists $path "Missing $path"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8

        foreach ($pattern in @(
            'Scala 3',
            'LTS',
            'sbt|Mill|Scala CLI|Gradle',
            'Option',
            'Either',
            'Future',
            'cats-effect|ZIO',
            'Resource|Scope|Using',
            'binary',
            'cross-publish'
        )) {
            Assert-Match $text $pattern "Scala guide $path is missing [$pattern]"
        }

        Assert-NotMatch $text 'all Scala.*BOM|Scala.*virtual threads' 'Java-only guidance leaked into Scala'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $RepoRoot "$locale/languages/jvm.md"))) 'jvm.md must be removed'
    }
}

Complete-TestRun
