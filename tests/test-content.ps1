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

Invoke-TestCase 'Python guidance is version-aware and free-threading-aware' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/python.md"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8

        foreach ($pattern in @(
            'requires-python',
            'supported',
            'minimum',
            'latest',
            'pyproject.toml',
            'Any',
            'TaskGroup',
            'timeout',
            'cancel',
            'ExceptionGroup',
            'free-thread',
            'py.typed',
            'wheel'
        )) {
            Assert-Match $text $pattern "Python guide $path is missing [$pattern]"
        }

        Assert-NotMatch $text '3\.12\+|never use print|threads buy little under the GIL|uv-built virtual environment' 'Python guide contains a stale or absolute rule'
    }
}

Invoke-TestCase 'Rust guidance is explicit about MSRV safety and resolution' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/rust.md"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8

        foreach ($pattern in @(
            'edition',
            'rust-version|MSRV',
            'rust-toolchain',
            'SAFETY',
            'TryFrom',
            'Cargo.lock',
            'consumer',
            'cancel',
            'bounded',
            'Miri',
            'fuzz',
            'workspace',
            'all-targets'
        )) {
            Assert-Match $text $pattern "Rust guide $path is missing [$pattern]"
        }

        Assert-NotMatch $text 'tokio is the default|libraries leave it flexible|it wraps in release' 'Rust guide contains an absolute or obsolete rule'
    }
}

$ExpectedGuides = @(
    'java.md',
    'scala.md',
    'python.md',
    'javascript.md',
    'typescript.md',
    'rust.md'
)

Invoke-TestCase 'Universal cores are compact and route all six languages' {
    foreach ($locale in @('en', 'zh')) {
        $agents = Join-Path $RepoRoot "$locale/AGENTS.md"
        $bytes = [IO.File]::ReadAllBytes($agents)
        $text = New-Object Text.UTF8Encoding($false, $true)
        $text = $text.GetString($bytes)

        Assert-True ($bytes.Length -le 16384) "$agents exceeds 16 KiB"
        Assert-True (([regex]::Matches($text, "`n").Count + 1) -le 200) "$agents exceeds 200 lines"
        Assert-NotMatch $text "`r" "$agents must use LF"

        foreach ($guide in $ExpectedGuides) {
            Assert-Match $text ([regex]::Escape("languages/$guide")) "$agents does not route $guide"
            Assert-PathExists (Join-Path $RepoRoot "$locale/languages/$guide") "Missing routed guide $guide"
        }

        foreach ($pattern in @(
            'platform',
            'untrusted',
            'review',
            'diagnos',
            'release',
            'evidence',
            'user changes'
        )) {
            Assert-Match $text $pattern "$agents is missing [$pattern]"
        }

        foreach ($extension in @(
            '*.java',
            '*.scala',
            '*.py',
            '*.js',
            '*.jsx',
            '*.mjs',
            '*.cjs',
            '*.ts',
            '*.tsx',
            '*.mts',
            '*.cts',
            '*.rs'
        )) {
            Assert-Match $text ([regex]::Escape($extension)) "$agents does not route extension $extension"
        }

        Assert-NotMatch $text 'user.*win over everything|only the user can authorize crossing|skip no phase|work on a branch' "$agents retains an unsafe absolute"
    }
}

Invoke-TestCase 'Locale trees and heading levels are parallel' {
    $enRoot = Join-Path $RepoRoot 'en'
    $zhRoot = Join-Path $RepoRoot 'zh'
    $enFiles = Get-ChildItem -LiteralPath $enRoot -File -Recurse |
        ForEach-Object { $_.FullName.Substring($enRoot.Length + 1).Replace('\', '/') } |
        Sort-Object
    $zhFiles = Get-ChildItem -LiteralPath $zhRoot -File -Recurse |
        ForEach-Object { $_.FullName.Substring($zhRoot.Length + 1).Replace('\', '/') } |
        Sort-Object

    Assert-Equal ($enFiles -join '|') ($zhFiles -join '|') 'Locale file sets differ'

    foreach ($relative in $enFiles) {
        $enHeadings = Get-Content -LiteralPath (Join-Path $enRoot $relative) -Encoding UTF8 |
            Where-Object { $_ -match '^#{1,6} ' } |
            ForEach-Object { ([regex]::Match($_, '^#+')).Value.Length }
        $zhHeadings = Get-Content -LiteralPath (Join-Path $zhRoot $relative) -Encoding UTF8 |
            Where-Object { $_ -match '^#{1,6} ' } |
            ForEach-Object { ([regex]::Match($_, '^#+')).Value.Length }

        Assert-Equal ($enHeadings -join ',') ($zhHeadings -join ',') "Heading structure differs for $relative"
    }
}

Complete-TestRun
