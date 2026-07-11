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

Invoke-TestCase 'JavaScript is first-class across runtime targets' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/javascript.md"
        Assert-PathExists $path "Missing $path"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8

        foreach ($pattern in @(
            'Node',
            'browser',
            'Worker',
            'Deno',
            'Bun',
            'CommonJS',
            'ESM',
            '@ts-check',
            'JSDoc',
            'AbortSignal|AbortController',
            'bounded',
            'accessib'
        )) {
            Assert-Match $text $pattern "JavaScript guide $path is missing [$pattern]"
        }

        Assert-NotMatch $text 'legacy subset|must migrate' 'JavaScript must not be dismissed as legacy'
    }
}

Invoke-TestCase 'TypeScript guidance is strict but compatibility-aware' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/typescript.md"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8

        foreach ($pattern in @(
            'strict',
            'unknown',
            'runtime',
            'moduleResolution',
            'CommonJS',
            'ESM',
            'declaration',
            'AbortSignal|AbortController',
            'bounded'
        )) {
            Assert-Match $text $pattern "TypeScript guide $path is missing [$pattern]"
        }

        Assert-NotMatch $text 'baseline for all frontend|plain JavaScript.*legacy|ESM everywhere|Node LTS \(22\+\)' 'TypeScript guidance contains an absolute or stale rule'
    }
}

Complete-TestRun
