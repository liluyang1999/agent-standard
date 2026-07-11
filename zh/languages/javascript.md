# JavaScript — 语言层（按需加载）

仅当任务涉及 JavaScript 时使用本指南。当仓库或目标选择 JavaScript 时，它就是一等实现语言，而非
等待迁移的临时状态。本指南扩展通用 `AGENTS.md`；平台、用户、仓库及更就近的指令仍然优先。

## 运行时与工具链

- 改动语法、API、模块或依赖前，先识别每个执行目标：Node 服务/CLI、browser 应用、Web Worker 或
  service worker、边缘 Worker、Deno、Bun、嵌入式 runtime 与构建工具 runtime 都可能有不同契约。
- 既有工作遵守已声明的 engines 与支持矩阵。全新生产 Node 工作以最新 Active LTS 版本线为基准——
  截至 2026-07 即 Node 24，Node 22 处于 maintenance 阶段——并固定实际版本；`>=22` 一类数字范围
  不是 LTS 策略，因为它可能包含 EOL 版本。
- 沿用仓库的包管理器、锁文件、scripts、linter、formatter 与 test runner。不把切换 npm、pnpm、
  Yarn、Bun、ESLint 或 Biome 当作顺手清理。
- 纯 JavaScript 不要求迁移 TypeScript。确有收益时，用 JSDoc、`// @ts-check` 或 `checkJs` 提供
  局部类型反馈，不把任务扩大成语言转换。

## 语言与数据模型

- 默认 `const`，有意重新赋值时用 `let`。优先显式数据流、严格相等、提前返回，以及公共面经过设计
  的小模块。
- 在接口处区分缺失、`undefined` 与 `null` 语义。只有保持这些语义时才用 `?.` 与 `??`；不要用
  truthiness 捷径覆盖有意义的 falsy 值。
- 在信任边界校验外部 JSON、环境、请求、消息、存储与 DOM 输入。静态提示或 JSDoc 注解不会验证
  runtime 数据。
- 处理 IEEE-754、`NaN`、安全整数与 `BigInt` 互操作。金额采用约定的最小整数单位或 decimal 模型，
  不使用二进制浮点。
- 不可信键值不要进入易受 prototype 影响的字典模式；按契约使用 `Map`、null-prototype object、
  allowlist 或经过验证的安全 parser。

## 模块与包边界

- 保持既有 CommonJS 或 ESM 契约。所有目标与消费者都支持时，新包可优先 ESM；迁移或双发布必须
  有明确的兼容测试。
- 把 `package.json` 的 `exports` 当作公共 API 边界。新增它可能隐藏原先可访问的子路径；列出承诺
  支持的入口，并验证 `import`、`require`、browser 与工具路径。
- 分离 browser-only、server-only 与 build-only 模块。不得把机密或 Node built-in 泄漏进 browser
  bundle，也不得让 server 与 Worker 代码依赖 DOM global。
- 让 serialization 与消息格式显式、可版本化。prototype、路径、HTML、URL、SQL 与 shell 边界采用
  符合上下文的校验和编码。

## 错误、异步与资源

- 抛出 `Error` 实例（或有含义的子类），保留 `cause` 并补充操作上下文。当异常会掩盖控制流时，
  可预期领域结果使用显式 result 结构。
- 顺序流程默认用 `async`/`await`，但清晰的 promise 组合也合理。每个 promise 都要 await 或被有意
  观察；后台工作必须定义失败如何上报。
- 只有顺序允许时才并发启动独立工作。对数据相关或不可信集合应用 bounded concurrency（有界并发）；
  `Promise.all` 会快速失败，但不会自动取消兄弟任务。
- 把 `AbortSignal` 传过每个声称支持取消的层次，与真实 timeout 组合，并在 `finally` 释放 timer、
  listener、stream、socket、worker 与 handle。
- 尊重 stream backpressure，并定义 shutdown 行为。未处理 rejection 或必要后台任务失败应进入进程/
  应用的失败策略。

## 测试与验证

- 沿用仓库 runner 并测试公共行为。单元测试保持隔离；package exports、serialization、文件系统行为
  与 runtime-specific API 使用真实集成测试。
- 前端关键渲染与交互要在真实受支持 browser 中测试，而不只依赖 DOM emulator。按需验证
  accessibility、键盘行为、支持的 browser 与 Worker 边界。
- 确定性重要时注入或控制 clock 与随机性。测试取消、timeout、bounded concurrency、shutdown 与
  未处理失败，而不只测试成功路径。
- 运行仓库的格式化/静态检查、测试与真实生产构建 scripts。在每个承诺 runtime 中 smoke-test 构建
  产物，不能把 bundle 成功等同于可执行。

## 依赖、构建与发布

- 保留已提交锁文件，CI 使用包管理器的 frozen/immutable 安装模式。发布库的依赖范围仍是有意设计的
  消费者契约，即使仓库开发本身已锁定。
- 新增包前评估维护、许可证、provenance、install script、传递体量、browser 影响与已知漏洞。平台
  API 满足契约时优先使用。
- transform 与 bundling 要匹配真实 runtime/browser 矩阵。保留必要 source map，但不发布策略排除
  的源码、凭据或内部路径。
- 只有明确授权后才发布。发布前检查 packed 文件清单、exports、runtime 文件、元数据、provenance
  支持，以及干净的消费方安装。

## 常见陷阱

- 把每个 JavaScript 仓库都当作 TypeScript 迁移机会。
- 误以为 Node 版本不等式就代表受支持 LTS，或混淆构建与部署 runtime。
- 未经测试新增 `exports` 或更改扩展名，破坏 CommonJS/ESM 消费者。
- 未校验的 `JSON.parse`、prototype pollution、不安全 HTML/URL 构造与机密泄漏。
- floating promise、无界 `Promise.all`、缺失 AbortSignal 传播与 handle 泄漏。
- 使用环境默认时区做运算、用二进制浮点表示金额，以及依赖隐式类型转换的相等判断。
