# Rust — 语言层（按需加载）

仅当任务涉及 Rust 时使用本指南。它扩展通用 `AGENTS.md`；平台、用户、仓库及更就近的指令仍然优先。

## Edition、MSRV 与工具链

- 既有工作遵守 `Cargo.toml` 的 `edition`、`rust-version`、已记录 MSRV 及 workspace 的 target/feature
  策略。不要在无关任务中迁移 edition 或提高 MSRV。
- Rust 没有 LTS 渠道；持久基准是 edition 加固定工具链。全新工作以 2024 edition 加当前 stable
  工具链（截至 2026-07 即 1.97）为基准，并与 MSRV 策略一致。依赖可以使用不同 edition，因为
  edition 之间能够互操作；edition 本身也不是部署 target 契约，target 行为应另行验证。确定性
  lint/build 重要时，依据仓库策略用 `rust-toolchain.toml` 固定开发/CI 工具链，而非依赖不断移动的
  环境 `stable`。
- 库测试声明的 MSRV 与一个当前受支持 stable toolchain；应用测试实际部署的精确工具链与 targets。
  consumer compatibility 是独立于本地 CI 的契约。
- 集中 workspace resolver、profiles、target 配置与 feature 策略。edition 迁移使用
  `cargo fix --edition`，审查 diff，并把它作为有意变更测试。

## 所有权、类型与 unsafe 代码

- 不需要所有权时先借用；参数用 `&str`/`&[T]`，只有契约转移所有权时才返回 owned data。不要只为
  安抚 borrow checker 就 `.clone()`，应先检查成本与所有权设计。
- 用 newtype 表达领域含义、enum 表达状态，并让 match 穷尽。无失败转换实现 `From`，可失败转换实现
  `TryFrom`；相应 `Into`/`TryInto` 会自然获得。
- 默认使用 safe Rust。把每个必要 `unsafe` 块压到最小，并在操作处放置 `// SAFETY:` 注释，写明
  caller obligations 及该块维护的不变量。
- 把 unsafe 实现封装在能够执行前置条件的 safe API 后。FFI 明确定义所有权、生命周期、布局、aliasing、
  unwind、thread 与错误契约。
- 用命名所需语义的整数操作（`checked_*`、`saturating_*`、`wrapping_*`），不依赖 profile-specific
  overflow 行为。

## 错误与边界

- 可失败 API 返回 `Result<T, E>`，用 `?` 传播并添加有用操作上下文。库暴露稳定结构化错误；应用可
  使用以 context 为主的 error type。
- `panic!` 表示不变量违反或不可恢复 bug，而不是预期输入或控制流。生产路径避免 `unwrap()`/`expect()`，
  除非附近有证明该不变量的依据。
- 在分配或 unsafe 访问前校验不可信 bytes、length、index、path、encoding 与 decoded value。对递归、
  压缩、frame 或 attacker-controlled 输入设置明确上限。
- 不通过 `Debug`、error、tracing field、panic payload 或 serialized diagnostic 泄露机密。保留 source
  error，但不暴露边界契约认定为敏感的数据。
- 由 RAII 所有权获取资源并保持 drop 行为可预测。在外部边界明确 partial write、retryability、
  idempotency 与 cleanup 语义。

## 并发与异步

- 把所有权和 `Send`/`Sync` 当作设计反馈。优先 channel 或分区所有权；共享状态时选择最窄的 lock，
  不要误以为一个锁会自动让复合协议原子化。
- 沿用仓库 async runtime。runtime-neutral 库保持 executor-neutral，除非绑定就是公共契约；Tokio 是
  应用可选项，而非通用库默认。
- 不跨 `.await` 持有同步锁，也不以文件/网络 IO 或重 CPU 阻塞 executor。使用 runtime blocking
  facility 或 bounded worker pool 并传播失败。
- spawn 前定义 bounded concurrency、queue capacity、backpressure、timeout、cancel safety、task
  ownership 与 shutdown。future 被 drop 时可能在任一 await 点取消，不能让不容 partial progress 的
  协议暴露在不安全取消中。
- join 或 supervise 必要任务。detached task 必须有明确 error channel 与 lifecycle，否则失败和资源
  泄漏会变得不可见。

## 测试与验证

- 小型 unit test 放模块旁，公共 integration test 放 `tests/`，示例做 doctest。代数/round-trip
  不变量用 property test；只有实测路径才增加 benchmark。
- 运行 `cargo fmt --check`、固定工具链的
  `cargo clippy --workspace --all-targets -- -D warnings`，再运行 workspace tests 与 `cargo doc`。
  只有 features 本就可组合时才用 `--all-features`，否则测试受支持矩阵。
- 测试 MSRV、stable、相关 features 与部署 targets。只有 compile matrix 成功不能证明 target-specific
  文件系统、网络、FFI 或 packaging 行为正确。
- 对适用的 unsafe/aliasing 检查使用 Miri，在支持处用 sanitizer，并为 parser、decoder、protocol state
  machine 与 unsafe boundary 建立 fuzz target，同时记录工具限制。
- 用确定性协调测试 async cancellation、bounded queue、shutdown、lock ordering 与 race-sensitive
  不变量，而不是任意 sleep。

## 依赖、构建与发布

- 当 `Cargo.lock` 有助于复现本仓库 CI 与构建时提交它。对于发布库，该 lock 不约束 consumer 的依赖
  resolution；`Cargo.toml` 范围与 MSRV/API 策略仍是 consumer contract。
- 保持依赖和 default feature 精简。使用 `cargo audit`、`cargo deny` 等检查许可证、advisory、provenance、
  native build script、target 支持与 feature unification。
- 记录公共 API，并用仓库既有工具检查 semver/API 变化。测试项目真正承诺的最小依赖/feature 组合。
- 在真实 targets 上构建并测试。`musl` binary、static link、container、WASM module 或 cross-compiled
  executable 只能在其依赖支持的环境范围内称为可移植。
- 只有明确授权后才发布。先检查 `cargo package`、included files、元数据、文档、feature defaults、
  MSRV、provenance/signing 策略及干净 consumer build。

## 常见陷阱

- 在局部任务中提高 MSRV、更改 edition 或让工具链浮动。
- 习惯性 clone、过早 trait object，或用 `Rc<RefCell<_>>` 逃避所有权重构。
- unsafe 代码没有本地 `// SAFETY:` 证明，或 FFI wrapper 无法执行自身契约。
- 生产 `unwrap`、隐藏 panic、未检查算术与无界 attacker-controlled 分配。
- 阻塞 executor、跨 `.await` 持锁、丢失 cancel safety，或 detach 必要任务。
- 误以为 `Cargo.lock` 控制下游 consumer，或一个静态 target 能普遍可移植。
