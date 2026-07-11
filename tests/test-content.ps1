. (Join-Path $PSScriptRoot 'test-helpers.ps1')

$RepoRoot = Split-Path -Parent $PSScriptRoot

function Get-StrictUtf8Text {
    param([string]$LiteralPath)

    $bytes = [IO.File]::ReadAllBytes($LiteralPath)
    if ($bytes.Length -ge 3 -and
        $bytes[0] -eq 0xEF -and
        $bytes[1] -eq 0xBB -and
        $bytes[2] -eq 0xBF) {
        throw "$LiteralPath must use UTF-8 without a BOM"
    }

    $decoder = New-Object Text.UTF8Encoding($false, $true)
    try {
        return $decoder.GetString($bytes)
    }
    catch {
        throw "$LiteralPath is not valid UTF-8: $($_.Exception.Message)"
    }
}

function Get-PublishedMarkdownPaths {
    $paths = @(
        (Join-Path $RepoRoot 'README.md'),
        (Join-Path $RepoRoot 'CHANGELOG.md')
    )
    foreach ($locale in @('en', 'zh')) {
        $paths += Get-ChildItem -LiteralPath (Join-Path $RepoRoot $locale) -Filter '*.md' -File -Recurse |
            ForEach-Object { $_.FullName }
    }
    return @($paths | Sort-Object -Unique)
}

function Get-MarkdownLinkSurface {
    param([string]$Text)

    $mask = {
        param($match)
        return ' ' * $match.Length
    }
    $surface = [regex]::Replace(
        $Text,
        '(?ms)^ {0,3}(?:```|~~~)[^\r\n]*\r?\n.*?^ {0,3}(?:```|~~~)[ \t]*$',
        $mask
    )
    $surface = [regex]::Replace($surface, '(?s)<!--.*?-->', $mask)
    $surface = [regex]::Replace($surface, '(?s)``[^`]*``|`[^`\r\n]*`', $mask)
    return $surface
}

function Get-MarkdownProseText {
    param([string]$Text)

    $prose = Get-MarkdownLinkSurface $Text
    $prose = [regex]::Replace($prose, 'https?://[^\s)>]+', ' ')
    return [regex]::Replace($prose, '\s+', ' ').Trim()
}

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

        Assert-Match $text '(?s)Structured concurrency.{0,220}preview.{0,220}--enable-preview' 'Java structured-concurrency status lacks an explicit preview contract'
        Assert-Match $text '(?s)JDK 24.{0,260}synchronized' 'Java virtual-thread pinning guidance is not JDK-version-aware'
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
            'Scala 2\.13',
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

        Assert-Match $text '(?s)Scala 3.{0,240}LTS' 'Scala version guidance lacks an application/library LTS distinction'
        Assert-Match $text '(?s)(Scala 3.{0,180}enum|enum.{0,180}Scala 3)' 'Scala 3-only enum guidance is not version-qualified'
        Assert-Match $text '(?s)(Scala 3.{0,180}given.{0,20}using|given.{0,20}using.{0,180}Scala 3)' 'Scala 3-only contextual-feature guidance is not version-qualified'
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

        Assert-Match $text '(?s)(Active|Maintenance).{0,40}LTS.{0,240}EOL' 'JavaScript Node policy does not distinguish supported LTS from numeric ranges'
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

        Assert-Match $text '(?s)moduleResolution.{0,220}(runtime|bundler)' 'TypeScript module resolution is not tied to the deployment model'
        Assert-NotMatch $text 'baseline for all frontend|plain JavaScript.*legacy|ESM everywhere|Node LTS \(22\+\)' 'TypeScript guidance contains an absolute or stale rule'
    }
}

Invoke-TestCase 'Python guidance is version-aware and free-threading-aware' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/python.md"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8

        foreach ($pattern in @(
            'requires-python',
            '3\.11',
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

        Assert-Match $text '(?s)free-threaded CPython.{0,260}(deployment|\u90E8\u7F72)' 'Python free-threading guidance lacks a deployment qualification'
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

        Assert-Match $text '(?s)Cargo\.lock.{0,420}(consumer|\u4E0B\u6E38)' 'Rust lockfile guidance lacks downstream-consumer semantics'
        Assert-Match $text '(?s)(dependencies.{0,120}other editions|\u4F9D\u8D56.{0,120}\u4E0D\u540C edition)' 'Rust edition guidance incorrectly couples dependency editions'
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

    $expectedLocaleFiles = @('AGENTS.md') + @($ExpectedGuides | ForEach-Object { "languages/$_" })
    $expectedLocaleFiles = @($expectedLocaleFiles | Sort-Object)
    Assert-Equal ($expectedLocaleFiles -join '|') ($enFiles -join '|') 'English locale tree must contain exactly AGENTS.md and six guides'
    Assert-Equal ($expectedLocaleFiles -join '|') ($zhFiles -join '|') 'Chinese locale tree must contain exactly AGENTS.md and six guides'
    Assert-Equal ($enFiles -join '|') ($zhFiles -join '|') 'Locale file sets differ'

    foreach ($relative in $enFiles) {
        $enPath = Join-Path $enRoot $relative
        $zhPath = Join-Path $zhRoot $relative
        $enText = Get-StrictUtf8Text $enPath
        $zhText = Get-StrictUtf8Text $zhPath
        Assert-True (-not [string]::Equals($enText, $zhText, [StringComparison]::Ordinal)) "Chinese content duplicates English for $relative"
        $enProse = Get-MarkdownProseText $enText
        $zhProse = Get-MarkdownProseText $zhText
        $chineseCharacterCount = [regex]::Matches($zhProse, '[\u3400-\u9FFF]').Count
        Assert-True ($chineseCharacterCount -ge 100) "Chinese content is too sparse for $relative"
        Assert-True (($chineseCharacterCount / [Math]::Max(1, $zhProse.Length)) -ge 0.20) "Chinese prose coverage is too low for $relative"
        Assert-True ($zhProse.Length -ge [Math]::Floor($enProse.Length * 0.30)) "Chinese content is only a summary for $relative"

        $enHeadings = Get-Content -LiteralPath (Join-Path $enRoot $relative) -Encoding UTF8 |
            Where-Object { $_ -match '^#{1,6} ' } |
            ForEach-Object { ([regex]::Match($_, '^#+')).Value.Length }
        $zhHeadings = Get-Content -LiteralPath (Join-Path $zhRoot $relative) -Encoding UTF8 |
            Where-Object { $_ -match '^#{1,6} ' } |
            ForEach-Object { ([regex]::Match($_, '^#+')).Value.Length }

        Assert-Equal ($enHeadings -join ',') ($zhHeadings -join ',') "Heading structure differs for $relative"
    }
}

Invoke-TestCase 'Repository distribution files are present' {
    foreach ($relative in @(
        'README.md',
        'CHANGELOG.md',
        '.editorconfig',
        '.gitattributes',
        '.github/workflows/verify.yml'
    )) {
        Assert-PathExists (Join-Path $RepoRoot $relative) "Missing repository distribution file: $relative"
    }
}

Invoke-TestCase 'README documents both locales and the exact install boundary' {
    $readmePath = Join-Path $RepoRoot 'README.md'
    $readme = Get-StrictUtf8Text $readmePath
    $chineseHeading = '# Agent Standard' +
        ([string][char]0xFF08) +
        ([string][char]0x4E2D) +
        ([string][char]0x6587) +
        ([string][char]0xFF09)

    Assert-True ($readme.StartsWith("# Agent Standard`n", [StringComparison]::Ordinal)) 'English README section must be first'
    $chineseIndex = $readme.IndexOf($chineseHeading, [StringComparison]::Ordinal)
    Assert-True ($chineseIndex -gt 0) 'Complete Chinese README section is missing'
    Assert-Equal 2 ([regex]::Matches($readme, '(?m)^# ').Count) 'README must contain exactly two top-level sections'

    $sections = @(
        $readme.Substring(0, $chineseIndex),
        $readme.Substring($chineseIndex)
    )
    $sharedPatterns = @(
        'en/AGENTS\.md',
        'zh/AGENTS\.md',
        'java\.md',
        'scala\.md',
        'python\.md',
        'javascript\.md',
        'typescript\.md',
        'rust\.md',
        'AGENTS\.md',
        'languages/',
        '\.claude',
        '\.codex',
        '\.copilot',
        '-WhatIf',
        'UNC',
        'subst',
        'CODEX_HOME',
        'AGENTS\.override\.md',
        'Codex',
        'Claude Code',
        'Copilot',
        '~/.codex/AGENTS\.md',
        '~/.claude/CLAUDE\.md',
        '@AGENTS\.md',
        '\.github/copilot-instructions\.md'
    )
    $englishPatterns = @(
        'guidance.*not enforcement|not enforcement.*guidance',
        'two-layer',
        'on-demand',
        'manual deployment',
        'only\s+en or zh',
        'managed scope only',
        'whole-directory replacement',
        'other target content remains untouched',
        'Custom destinations replace\s+the\s+default list',
        'update',
        'verify',
        'extend',
        'No license has been selected',
        'content-level',
        'exclusive control',
        'local process'
    )
    $installExamples = @(
        '(?m)^\.\\install\.ps1$',
        '(?m)^\.\\install\.ps1 zh$',
        '(?m)^\.\\install\.ps1 en ''D:\\Agent Config'' ''E:\\Team Config''$',
        '(?m)^\.\\install\.ps1 zh ''D:\\Agent Config''$'
    )

    foreach ($section in $sections) {
        foreach ($pattern in $sharedPatterns) {
            Assert-Match $section $pattern "README locale section is missing [$pattern]"
        }
        foreach ($pattern in $installExamples) {
            Assert-Match $section $pattern "README locale section is missing install example [$pattern]"
        }
    }

    foreach ($pattern in $englishPatterns) {
        Assert-Match $sections[0] $pattern "English README section is missing [$pattern]"
    }
    $englishHeadingLevels = @(
        [regex]::Matches($sections[0], '(?m)^#{2,6} ') |
            ForEach-Object { $_.Value.Trim().Length }
    )
    $chineseHeadingLevels = @(
        [regex]::Matches($sections[1], '(?m)^#{2,6} ') |
            ForEach-Object { $_.Value.Trim().Length }
    )
    Assert-Equal ($englishHeadingLevels -join ',') ($chineseHeadingLevels -join ',') 'README locale heading structures differ'
    $englishProse = Get-MarkdownProseText $sections[0]
    $chineseProse = Get-MarkdownProseText $sections[1]
    $chineseCharacterCount = [regex]::Matches($chineseProse, '[\u3400-\u9FFF]').Count
    Assert-True ($chineseCharacterCount -ge 500) 'Chinese README section lacks substantial Chinese prose'
    Assert-True (($chineseCharacterCount / [Math]::Max(1, $chineseProse.Length)) -ge 0.20) 'Chinese README prose coverage is too low'
    Assert-True ($chineseProse.Length -ge [Math]::Floor($englishProse.Length * 0.35)) 'Chinese README section is only a summary'
}

Invoke-TestCase 'Changelog and repository policies describe the distribution contract' {
    $changelog = Get-StrictUtf8Text (Join-Path $RepoRoot 'CHANGELOG.md')
    foreach ($pattern in @(
        'Unreleased',
        'compact',
        'six',
        'jvm\.md',
        'preview',
        'Node',
        'free-thread',
        'Cargo\.lock|lockfile',
        'Scala',
        'bilingual',
        'install\.ps1',
        'whole|entire',
        'test',
        'CI'
    )) {
        Assert-Match $changelog $pattern "CHANGELOG.md is missing [$pattern]"
    }

    $attributes = Get-StrictUtf8Text (Join-Path $RepoRoot '.gitattributes')
    foreach ($line in @(
        '* text=auto eol=lf',
        '*.md text eol=lf',
        '*.ps1 text eol=lf',
        '*.yml text eol=lf'
    )) {
        Assert-Match $attributes ("(?m)^" + [regex]::Escape($line) + '$') ".gitattributes is missing [$line]"
    }

    $editorConfig = Get-StrictUtf8Text (Join-Path $RepoRoot '.editorconfig')
    foreach ($pattern in @(
        '(?m)^root = true$',
        '(?m)^charset = utf-8$',
        '(?m)^end_of_line = lf$',
        '(?m)^insert_final_newline = true$',
        '(?m)^trim_trailing_whitespace = true$',
        '(?ms)^\[\*\.md\].*?trim_trailing_whitespace = false$'
    )) {
        Assert-Match $editorConfig $pattern ".editorconfig is missing [$pattern]"
    }

    $workflow = Get-StrictUtf8Text (Join-Path $RepoRoot '.github/workflows/verify.yml')
    foreach ($pattern in @(
        '(?m)^name: Verify$',
        '(?m)^on:$',
        '(?m)^  pull_request:$',
        '(?m)^  push:$',
        '(?m)^permissions:\n  contents: read$',
        '(?m)^  windows:$',
        '(?m)^    runs-on: windows-latest$',
        '(?m)^  linux:$',
        '(?m)^    runs-on: ubuntu-latest$',
        '(?m)^      - uses: actions/checkout@[0-9a-f]{40}\s+# v4\.3\.1$',
        '(?m)^          persist-credentials: false$',
        '(?m)^        shell: powershell$',
        '(?m)^        shell: pwsh$',
        '(?m)^        run: .*test-content\.ps1$',
        '(?m)^        run: .*test-install\.ps1$'
    )) {
        Assert-Match $workflow $pattern "Verification workflow is missing [$pattern]"
    }
    Assert-NotMatch $workflow "`t" 'Verification workflow must use spaces, not tabs'
    Assert-Equal 2 ([regex]::Matches($workflow, 'actions/checkout@[0-9a-f]{40}').Count) 'Every checkout action must be commit-pinned'
    Assert-Equal 2 ([regex]::Matches($workflow, 'persist-credentials: false').Count) 'Checkout credentials must never persist into untrusted test steps'
    Assert-True (([regex]::Matches($workflow, '\$PSVersionTable\.PSVersion').Count) -ge 3) 'CI must report and assert each PowerShell runtime'
}

Invoke-TestCase 'Published text is strict UTF-8 with deterministic LF endings' {
    $textPaths = @(Get-PublishedMarkdownPaths) + @(
        (Join-Path $RepoRoot '.editorconfig'),
        (Join-Path $RepoRoot '.gitattributes'),
        (Join-Path $RepoRoot '.github/workflows/verify.yml')
    )
    foreach ($path in $textPaths) {
        $text = Get-StrictUtf8Text $path
        Assert-NotMatch $text "`r" "$path contains CR line endings"
        Assert-True ($text.EndsWith("`n", [StringComparison]::Ordinal)) "$path must end with LF"
    }

    foreach ($scriptPath in Get-ChildItem -LiteralPath $RepoRoot -Filter '*.ps1' -File -Recurse) {
        $bytes = [IO.File]::ReadAllBytes($scriptPath.FullName)
        $hasNonAscii = $false
        foreach ($byte in $bytes) {
            if ($byte -gt 127) {
                $hasNonAscii = $true
                break
            }
        }
        Assert-True (-not $hasNonAscii) "$($scriptPath.FullName) must remain ASCII-compatible for Windows PowerShell 5.1"
        $scriptText = [Text.Encoding]::ASCII.GetString($bytes)
        Assert-NotMatch $scriptText "`r" "$($scriptPath.FullName) contains CR line endings"
        Assert-True ($scriptText.EndsWith("`n", [StringComparison]::Ordinal)) "$($scriptPath.FullName) must end with LF"
    }
}

Invoke-TestCase 'Published Markdown has no placeholders and all local links resolve' {
    $localLinkCount = 0
    $inlineLinkPattern = '(?<!\\)!?(?:\[[^\]\r\n]+\])\((?<target><[^>\r\n]+>|(?:[^()\s]|\([^()\r\n]*\))+)(?:\s+(?:"[^"]*"|''[^'']*''|\([^)]*\)))?\)'
    foreach ($fixture in @(
        @{ Markdown = '[space](<dir/a b.md>)'; Target = '<dir/a b.md>' },
        @{ Markdown = '[single](file.md ''title'')'; Target = 'file.md' },
        @{ Markdown = '[paren](guide_(v2).md)'; Target = 'guide_(v2).md' }
    )) {
        $fixtureMatch = [regex]::Match($fixture.Markdown, $inlineLinkPattern)
        Assert-True $fixtureMatch.Success "Inline-link parser rejected fixture: $($fixture.Markdown)"
        Assert-Equal $fixture.Target $fixtureMatch.Groups['target'].Value "Inline-link parser extracted the wrong target: $($fixture.Markdown)"
    }
    $tick = [string][char]96
    $fence = $tick + $tick + $tick
    $ignoredFixture = $fence + "text`n[x](fenced.md)`n" + $fence + "`n" +
        $tick + '[x](inline.md)' + $tick + "`n" + '\[x](escaped.md)'
    $ignoredSurface = Get-MarkdownLinkSurface $ignoredFixture
    Assert-Equal 0 ([regex]::Matches($ignoredSurface, '(?<!\\)!?(?:\[[^\]\r\n]+\])\(').Count) 'Code or escaped-link masking regressed'

    $repoPath = [IO.Path]::GetFullPath($RepoRoot).TrimEnd(
        [IO.Path]::DirectorySeparatorChar,
        [IO.Path]::AltDirectorySeparatorChar
    )
    $comparison = [StringComparison]::Ordinal
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $comparison = [StringComparison]::OrdinalIgnoreCase
    }
    $repoPrefix = $repoPath + [IO.Path]::DirectorySeparatorChar

    foreach ($markdownPath in Get-PublishedMarkdownPaths) {
        $text = Get-StrictUtf8Text $markdownPath
        Assert-NotMatch $text '(?im)\b(?:TODO|TBD|FIXME|XXX)\b|Lorem ipsum|coming soon' "$markdownPath contains a placeholder"
        $linkSurface = Get-MarkdownLinkSurface $text
        Assert-NotMatch $linkSurface '(?<!\\)!?(?:\[[^\]\r\n]+\])\[[^\]\r\n]*\]' "$markdownPath uses unsupported reference-style links; use inline links"

        $inlineStarts = [regex]::Matches($linkSurface, '(?<!\\)!?(?:\[[^\]\r\n]+\])\(').Count
        $inlineMatches = [regex]::Matches($linkSurface, $inlineLinkPattern)
        Assert-Equal $inlineStarts $inlineMatches.Count "$markdownPath contains a malformed or unsupported inline link"
        foreach ($match in $inlineMatches) {
            $target = $match.Groups['target'].Value.Trim([char[]]@('<', '>'))
            if ($target.StartsWith('#', [StringComparison]::Ordinal) -or
                $target -match '^[A-Za-z][A-Za-z0-9+.-]*:') {
                continue
            }

            $cleanTarget = ($target -split '[?#]', 2)[0]
            if ([string]::IsNullOrEmpty($cleanTarget)) {
                continue
            }
            $decodedTarget = [Uri]::UnescapeDataString($cleanTarget)
            Assert-True (-not [IO.Path]::IsPathRooted($decodedTarget)) "Local Markdown link must be relative: $target"
            $resolved = [IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $markdownPath) $decodedTarget))
            $insideRepo = [string]::Equals($resolved, $repoPath, $comparison) -or
                $resolved.StartsWith($repoPrefix, $comparison)
            Assert-True $insideRepo "Local Markdown link escapes the repository: $target"
            Assert-PathExists $resolved "Broken local Markdown link in $markdownPath`: $target"
            $localLinkCount++
        }
    }

    Assert-True ($localLinkCount -gt 0) 'At least one local relative Markdown link is required'
}

Complete-TestRun
