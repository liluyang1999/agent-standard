# TypeScript — 语言层（按需加载）

仅当任务涉及 TypeScript 时使用本指南。它扩展通用 `AGENTS.md`，并以正常 JavaScript runtime
语义为基础；平台、用户、仓库及更就近的指令仍然优先。

## 运行时、编译器与工具链

- 选择依赖或编译设置前，先识别真实 runtime 与构建 runtime：Node、browser、Worker、Deno、Bun
  和 bundler 驱动应用有不同 API 契约。
- 既有工作遵守已声明的 TypeScript 版本、target、engine/browser 矩阵、包管理器、锁文件与 scripts，
  不把迁移这些内容当作无关的现代化清理。
- TypeScript 没有 LTS 渠道；全新工作以当前 stable 编译器为基准——截至 2026-07 即 7.0 原生编译器
  版本线，6.x 作为迁移桥梁继续维护。把 6 到 7 的切换当作有意且经测试的工具链变更：在原生
  programmatic API 稳定之前，构建集成与 API 消费方可能仍需要 6.x。
- 固定 CI 使用的编译器与 runtime。维护一棵有意设计的 `tsconfig` 继承图，不在工具、package、测试
  与生产构建之间复制 flags。
- 使用符合部署策略、目前仍受支持的生产 runtime 版本线——server 目标以最新 Node Active LTS 为基准，
  截至 2026-07 即 Node 24；不要把短期 Node 主版本不等式写成永久准则。

## 类型与运行时边界

- 全新代码从 `strict` 开始；既有仓库依据有范围的基线渐进收紧，避免局部任务要求全仓 suppression
  或无关修复。
- 优先 `unknown` 加基于证据的 narrowing，而非 `any`。把无法避免的 `any` 隔离在命名边界；非空
  断言与 `as` cast 保持局部，并说明证明它们成立的不变量。
- 只有项目接受 API 与迁移影响时才启用 `noUncheckedIndexedAccess`、
  `exactOptionalPropertyTypes` 等检查，不能在局部改动中顺手切换。
- 在 runtime 校验网络、环境、文件、存储、用户与解码输入。TypeScript 类型会在编译后消失；只有
  schema 库的收益配得上依赖成本时才引入。
- 用 discriminated union、`satisfies`、literal type 与穷尽 `never` 检查建模状态。公共接口要
  区分缺失、optional property、显式 `undefined` 与 `null`。

## 模块与公共契约

- 让 `module` 与 `moduleResolution` 匹配真实 runtime 或 bundler。保持 TypeScript、测试工具、
  editor resolution 及输出/runtime resolution 一致。
- 保持仓库的 CommonJS 或 ESM 契约。迁移、双发布或扩展名变化需要消费方测试；新增 `exports` 可能
  封闭原先可访问的子路径。
- 有意设计 package 入口。验证 JavaScript runtime 文件、source map、`types`、declaration map 与
  生成的 `.d.ts` declaration 能通过相同公共路径解析。
- 只有 project reference 提供真实构建或所有权边界时才使用。避免 barrel file 产生循环、隐藏巨大
  依赖面或改变 tree-shaking 行为。

## 错误、异步与资源

- 抛出 `Error` 实例或有含义的子类并保留 `cause`。可预期领域结果用 typed result/discriminated
  union 往往比异常更清晰。
- 每个 promise 都要 await 或被有意观察。当代码库能正确区分后台工作时，配置 no-floating-promises，
  而不是到处用 `void` 隐藏 promise。
- 只有顺序允许时才并发运行独立操作。对集合应用 bounded concurrency；`Promise.all` 会快速失败，
  但不会取消已经启动的工作。
- 将 `AbortSignal` 传过每个声称支持取消的 API。把取消与真实 timeout 结合，并在 `finally` 释放
  timer、listener、stream、socket、worker 与 handle。
- 为 server、queue、worker 与后台任务定义 shutdown 和部分失败语义；必要任务失败必须进入应用失败策略。

## 测试与验证

- 测试 runtime 行为，而不只测试编译通过。使用受控单元测试，并为 serialization、module resolution、
  package exports 与平台 API 保留真实集成测试。
- 公共 generic 或 declaration 行为无法由 runtime assertion 表达时，增加 compile-time/type test，
  并让它们固定在受支持编译器范围内。
- 前端关键流程在真实受支持 browser 中验证，包括 accessibility 与键盘行为；Node/Worker 目标针对
  实际构建产物做 smoke test。
- 测试穷尽状态、边界拒绝、取消、timeout、bounded concurrency、shutdown 与未处理失败。确定性重要时
  注入 clock/随机源。
- 运行仓库的格式化/静态检查、`tsc --noEmit` 或既有 type-check、测试与生产构建 scripts。bundler
  成功不代表 declaration 或类型有效。

## 依赖、构建与发布

- 使用既有包管理器，CI 采用 frozen/immutable 锁文件安装。正确区分 runtime 与 development 依赖；
  公共库有意设计 peer/consumer 范围，而不是照搬应用 pin。
- 让 transform 与 polyfill 匹配 runtime/browser 矩阵；未经语义和 bundle size 测试，不随意 downlevel
  或 polyfill API。
- 用 `tsc` 或理解 declaration 的工具生成声明；许多快速 transpiler/bundler 只擦除类型，不能产出
  有效 declaration surface。
- 只有明确授权后才发布。发布前检查 packed 文件、`exports`、declaration 路径、runtime 格式、
  元数据、source map、provenance 支持与干净消费方安装。

## 常见陷阱

- 在无关编辑中全局开启 strict flags，再用 `any` 掩盖失败。
- 把 TypeScript 类型当作 runtime 校验，或让一个无类型依赖把 `any` 传播到核心。
- `moduleResolution`、编译器、test runner、bundler 与 Node/browser 行为不一致。
- 用未经测试的 `exports` map 或扩展名变化破坏 CommonJS/ESM 消费者。
- floating promise、无界并发、缺少 AbortSignal 传播与 handle 泄漏。
- 错误 optional property 语义、不安全断言、环境默认时区与浮点金额。
