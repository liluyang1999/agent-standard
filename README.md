# Agent Standard

Agent Standard is portable, tool-agnostic engineering guidance for AI coding agents. It defines
how an agent should reason about scope, safety, implementation, verification, and delivery, while
leaving repository-specific rules close to the code they govern.

This repository is guidance, not enforcement: a host must load the files, and technical controls
such as permissions, CI, policy engines, and human review remain necessary.

The English universal standard is [en/AGENTS.md](en/AGENTS.md); the complete Chinese counterpart
is [zh/AGENTS.md](zh/AGENTS.md). Change history lives in the repository's git log.

## Two-layer architecture

The distribution uses a two-layer architecture so the always-loaded context stays compact:

| Layer | Content | Loading rule |
| --- | --- | --- |
| Universal | One `AGENTS.md` per locale | Load for every task. It defines precedence, authorization, task modes, execution, verification, and cross-cutting engineering rules. |
| Language | Six files under `languages/` per locale | Use on-demand loading only when the current task touches that language. Do not preload all guides. |

The two locale trees are structurally parallel:

```text
en/
├── AGENTS.md
└── languages/
    ├── java.md
    ├── scala.md
    ├── python.md
    ├── javascript.md
    ├── typescript.md
    └── rust.md
zh/
├── AGENTS.md
└── languages/
    ├── java.md
    ├── scala.md
    ├── python.md
    ├── javascript.md
    ├── typescript.md
    └── rust.md
```

Each `AGENTS.md` contains the dispatch table. An agent first identifies the repository stack and
the smaller set touched by the current task, then loads only the matching guide or guides. Closer
repository-, directory-, and file-scoped instructions still take precedence where the host
supports scoped instructions.

## Installation

`install.ps1` supports Windows PowerShell 5.1 and PowerShell 7. The script accepts only en or zh
as an explicit locale selector; `cn` and all other selectors are rejected.

These are the four primary invocation forms:

```powershell
.\install.ps1
.\install.ps1 zh
.\install.ps1 en 'D:\Agent Config' 'E:\Team Config'
.\install.ps1 zh 'D:\Agent Config'
```

- With no arguments, the English tree is installed into all three defaults:
  `$HOME/.claude`, `$HOME/.codex`, and `$HOME/.copilot`.
- `zh` with no destinations installs the Chinese tree into those same three defaults. Explicit
  `en` does the corresponding English installation.
- After the locale, every remaining argument is one destination. Custom destinations replace the
  default list; the defaults are not also modified.
- One invocation deploys one locale, so every destination receives exactly one complete English
  or Chinese distribution.
- Add `-WhatIf` to run validation and display the managed action without creating temporary or
  destination content.

For example:

```powershell
.\install.ps1 en 'D:\Agent Config' -WhatIf
```

On PowerShell 7 outside Windows, invoke the same script with `pwsh ./install.ps1 ...` and use
platform-native destination paths.

### Manual deployment

For manual deployment, choose exactly one locale. Copy its `AGENTS.md` to
`<destination>/AGENTS.md`, and replace `<destination>/languages/` with that locale's complete
`languages/` directory. Keep the two items adjacent because `AGENTS.md` uses relative guide paths.
Do not merge English and Chinese files into one destination.

## Managed scope and safety

The managed scope only contains these two paths under each destination:

```text
<destination>/AGENTS.md
<destination>/languages/
```

Installation overwrites `AGENTS.md` and performs a whole-directory replacement of `languages/`.
That replacement is intentional: stale guides and stale nested files disappear when the source
tree removes them. Other target content remains untouched—the installer does not enumerate,
back up, write, rename, or delete any other destination child.

Before the first write, the installer validates the selected source and every destination. It
rejects filesystem roots, repository/source overlap, duplicate or nested targets, type conflicts,
symbolic links and reparse points in relevant path components or managed trees, and unsafe path
aliases. On Windows it also rejects UNC/device paths, mapped network drives, and `subst` drive
aliases. An existing hard-linked `AGENTS.md` is unlinked at the destination before the new file is
copied, so an external hard-link peer is not modified.

Each destination is then handled as its own transaction: selected content is staged in the system
temporary directory, existing managed content alone is backed up, hashes are verified, the full
language tree is replaced, and `AGENTS.md` is committed last. A failure rolls back only those two
managed items. Structural preflight covers all destinations before any write, but commits are
per-destination; a later runtime I/O failure can leave earlier destinations successfully updated.

Rollback is content-level: it restores managed relative paths and file bytes, not ACLs, ownership,
timestamps, or other filesystem metadata. Run the installer only with exclusive control of each
destination. Revalidation narrows accidental race windows, but the script is not a security
boundary against a local process that concurrently replaces destination paths or links.

## Host activation differences

Copying files and having a host load them are separate concerns:

- [Codex custom instructions](https://learn.chatgpt.com/docs/agent-configuration/agents-md) search
  the Codex home directory, which defaults to `~/.codex` but can be changed with `CODEX_HOME`.
  At that level, a non-empty `AGENTS.override.md` takes precedence over `AGENTS.md`. The default
  `~/.codex/AGENTS.md` deployment is therefore active only when the default home is in use and no
  such override masks it. When `CODEX_HOME` is set, pass its actual value as a custom destination
  and reconcile any existing override yourself.
- [Claude Code memory](https://code.claude.com/docs/en/memory) natively uses
  `~/.claude/CLAUDE.md`, not `AGENTS.md`. The installer deliberately does not modify
  `CLAUDE.md`. If desired, maintain that file yourself and import the adjacent standard with
  `@AGENTS.md`.
- [GitHub Copilot custom instructions](https://docs.github.com/en/copilot/how-tos/copilot-on-github/customize-copilot/add-custom-instructions)
  vary by product surface and repository configuration. The installer does not create or modify
  `.github/copilot-instructions.md` or any host setting.

Accordingly, installation into `.claude` or `.copilot` is a safe distribution step, not a claim
that every Claude or Copilot surface will auto-load `AGENTS.md`.

## Update, verify, and extend

To update an installed copy, update this repository and rerun the same installation command. The
whole-directory replacement makes additions and removals in `languages/` deterministic.

Before installing edited content, verify it locally:

```powershell
.\install.ps1 en 'D:\Agent Config' -WhatIf
.\install.ps1 zh 'D:\Agent Config' -WhatIf
git diff --check
```

`-WhatIf` validates the selected source tree and every destination without writing, so running it
for both locales checks both trees; `git diff --check` catches whitespace errors. Also confirm the
two locale trees stay structurally parallel: the same relative file paths, the same heading order,
and a dispatch-table row in each `AGENTS.md` for every guide.

To extend the standard with another language, add the same relative guide path to both locale
trees, keep heading structure parallel, add the route and detection signals to both `AGENTS.md`
files, and update this README. Guides stay version-neutral: no specific language or runtime
versions, dated baselines, release-status claims, or version-gated feature advice. Each guide
expresses the language's native norms, standard processes, and engineering structure; it defers to
the repository's declared toolchain for existing work and directs greenfield choices to the lines
the ecosystem's official support policy currently maintains.

## License

No license has been selected for this repository. Absence of a license does not grant permission
to copy, modify, or redistribute the content beyond rights provided by applicable law.

# Agent Standard（中文）

Agent Standard 是一套面向 AI 编码智能体、可移植且不绑定具体工具的工程指导。它约束智能体
如何处理作用域、安全、实现、验证与交付，同时把仓库专属规则留在离代码更近的位置。本项目提供
的是工程指导，并非强制执行机制：宿主必须实际加载这些文件，权限、CI、策略引擎与人工审查等
技术控制仍不可缺少。

英文通用准则位于 [en/AGENTS.md](en/AGENTS.md)，完整中文准则位于
[zh/AGENTS.md](zh/AGENTS.md)；变更历史保存在仓库的 git 提交记录中。

## 两层结构

本项目采用两层结构，使始终加载的上下文保持紧凑：

| 层级 | 内容 | 加载规则 |
| --- | --- | --- |
| 通用层 | 每个语言版本一份 `AGENTS.md` | 每个任务都加载；包含优先级、授权边界、任务模式、执行、验证及跨领域工程要求。 |
| 语言层 | 每个语言版本的 `languages/` 下有六份文件 | 仅在当前任务涉及对应语言时按需加载，严禁预先加载全部指南。 |

两个语言版本的目录结构严格对应：

```text
en/
├── AGENTS.md
└── languages/
    ├── java.md
    ├── scala.md
    ├── python.md
    ├── javascript.md
    ├── typescript.md
    └── rust.md
zh/
├── AGENTS.md
└── languages/
    ├── java.md
    ├── scala.md
    ├── python.md
    ├── javascript.md
    ├── typescript.md
    └── rust.md
```

每份 `AGENTS.md` 都包含分派表。智能体先识别仓库的整体技术栈，再识别当前任务实际触及的更小
范围，最后只加载匹配的指南。宿主支持作用域规则时，更靠近仓库、目录或文件的专属规则仍具有更
高优先级。

## 安装

`install.ps1` 同时支持 Windows PowerShell 5.1 与 PowerShell 7。显式指定语言时，参数只能为
`en` 或 `zh`；`cn` 以及其他值都会被拒绝。

四种主要调用方式如下：

```powershell
.\install.ps1
.\install.ps1 zh
.\install.ps1 en 'D:\Agent Config' 'E:\Team Config'
.\install.ps1 zh 'D:\Agent Config'
```

- 不带任何参数时，把纯英文版部署到 `$HOME/.claude`、`$HOME/.codex`、`$HOME/.copilot`
  三个默认目录。
- 只指定 `zh` 时，把纯中文版部署到同样的三个默认目录；显式指定 `en` 则部署英文版。
- 语言参数之后的每个参数都是一个目标目录。自定义目标会完全替代默认目标列表，不会同时修改
  默认目录。
- 一次调用只部署一种语言，因此每个目标目录中只会存在一份完整的英文版或中文版。
- 可以增加 `-WhatIf`，只执行验证并展示受管操作，不创建临时内容或目标内容。

例如：

```powershell
.\install.ps1 en 'D:\Agent Config' -WhatIf
```

在 Windows 以外使用 PowerShell 7 时，可执行 `pwsh ./install.ps1 ...`，并改用对应平台的原生
目标路径。

### 手动部署

手动部署时必须只选择一个语言版本：把该版本的 `AGENTS.md` 复制为
`<destination>/AGENTS.md`，再用该版本完整的 `languages/` 覆盖
`<destination>/languages/`。两者必须相邻，因为 `AGENTS.md` 使用相对路径加载语言指南。
不要在同一个目标中混合中英文文件。

## 受管边界与安全性

严格受管范围只有每个目标下的两个路径：

```text
<destination>/AGENTS.md
<destination>/languages/
```

安装会覆盖 `AGENTS.md`，并整体替换 `languages/` 目录。这是刻意设计：源目录删除指南或嵌套
文件后，重新部署会清除目标中的旧版本。目标中的其他内容保持不变；脚本不会枚举、备份、写入、
重命名或删除目标根下的其他子项。

首次写入前，脚本会验证所选源以及全部目标。文件系统根目录、与仓库或源目录重叠的路径、重复或
相互嵌套的目标、文件/目录类型冲突、相关路径组件或受管树中的符号链接与 reparse point，以及
不安全的路径别名都会被拒绝。在 Windows 上，脚本还会拒绝 UNC/设备路径、映射网络盘与 `subst`
盘符别名。如果现有 `AGENTS.md` 是硬链接，脚本会先删除目标中的链接目录项再复制新文件，因而
不会改写同一硬链接指向的外部目录项。

随后每个目标分别执行事务：在系统临时目录中暂存所选内容，只备份既有受管内容，校验哈希，完整
替换语言树，并最后提交 `AGENTS.md`。失败时也只回滚这两个受管项。所有目标都会在首次写入前完成
结构预检，但提交是逐目标进行的；如果后续目标发生预检之后的运行时 I/O 故障，前面已经成功的
目标会保持更新状态。

回滚只保证内容级恢复：恢复受管相对路径与文件字节，不承诺恢复 ACL、owner、timestamp 或其他
文件系统元数据。执行安装时应独占每个目标；重复校验会缩小意外竞态窗口，但脚本不是抵御本地进程
并发替换目标路径或链接的安全边界。

## 不同宿主的激活差异

把文件复制到目标目录，与宿主实际加载它们，是两个不同问题：

- [Codex 自定义指令](https://learn.chatgpt.com/docs/agent-configuration/agents-md)会搜索 Codex
  主目录；该目录默认是 `~/.codex`，但可由 `CODEX_HOME` 改写。在这一层级中，非空的
  `AGENTS.override.md` 优先于 `AGENTS.md`。因此，只有在使用默认主目录且没有同级 override
  遮蔽时，默认的 `~/.codex/AGENTS.md` 部署才会生效。设置了 `CODEX_HOME` 时，应把它的实际值
  作为自定义目标，并由使用者自行协调已有 override。
- [Claude Code memory](https://code.claude.com/docs/en/memory)原生读取的是
  `~/.claude/CLAUDE.md`，不是 `AGENTS.md`。安装器刻意不修改 `CLAUDE.md`；如需启用，请由
  使用者自行维护该文件，并通过 `@AGENTS.md` 导入同目录的准则。
- [GitHub Copilot 自定义指令](https://docs.github.com/en/copilot/how-tos/copilot-on-github/customize-copilot/add-custom-instructions)
  的入口取决于具体产品界面与仓库配置。安装器不会创建或修改
  `.github/copilot-instructions.md`，也不会修改任何宿主设置。

因此，把文件部署到 `.claude` 或 `.copilot` 只是安全分发步骤，并不代表所有 Claude 或 Copilot
界面都会自动加载 `AGENTS.md`。

## 更新、验证与扩展

更新已部署内容时，先更新本仓库，再重新执行原来的安装命令。由于 `languages/` 使用整个目录替换，
新增和删除指南都能得到确定性同步。

安装修改后的内容之前，先在本地验证：

```powershell
.\install.ps1 en 'D:\Agent Config' -WhatIf
.\install.ps1 zh 'D:\Agent Config' -WhatIf
git diff --check
```

`-WhatIf` 只验证所选源目录与全部目标而不写入，因此对两个语言各执行一次即可检查两棵源树；
`git diff --check` 用于发现空白字符错误。同时确认两个语言版本保持结构对应：相对文件路径一致、
标题顺序对应，且每份指南在两份 `AGENTS.md` 的分派表中都有对应行。

扩展新的编程语言时，需要在两个语言版本中增加相同相对路径的指南，保持标题结构对应，在两份
`AGENTS.md` 中补充分派规则和识别信号，并更新本 README。指南保持版本中立：不出现具体语言或
runtime 版本号、注明日期的基准、版本状态断言或与特定版本绑定的特性建议。每份指南只表达该语言
原生的规范、标准流程与工程结构；既有工作以仓库声明的工具链为准，全新选型指向生态官方支持策略
当前仍维护的版本线。

## 许可证

当前仓库尚未选择许可证。没有许可证并不表示他人自动获得复制、修改或再分发这些内容的权利；
只能依照适用法律已经授予的权利使用。
