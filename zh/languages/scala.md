# Scala — 语言层（按需加载）

仅当任务涉及 Scala 时使用本指南。它扩展通用 `AGENTS.md`；平台、用户、仓库及更就近的指令仍然
优先。

## 版本与工具链

- 既有工作遵守仓库的 Scala、JDK 与 binary compatibility（二进制兼容）策略。未经授权，不把局部
  改动变成 Scala 2.13 到 Scala 3 的迁移，也不提高 JDK 下限。
- 全新工作以最新可用 LTS 版本线为基准——截至 2026-07 即 3.3，继任的 3.9 LTS 尚处 release
  candidate 阶段且要求 JDK 17+。应用可为新特性采用更新的 Scala Next 版本线；发布库在较长兼容
  窗口符合发布策略时优先选择 LTS 线，并把 LTS 换代当作有计划的独立工作。
- 沿用已提交的 sbt、Mill、Scala CLI 或 Gradle 入口及其版本声明。在开发与 CI 中固定受支持的
  JDK/toolchain，让本地和自动化构建采用相同解析结果。
- 建立 warning 基线，让当前范围内的新告警使门禁失败。在 Scala 3 中，explicit nulls、
  `-Wsafe-init` 等选项有引入成本，应经过决策后渐进采用。

## 类型、数据与效果

- 优先 `val`、不可变集合、case class 与 sealed 代数数据类型。在 Scala 3 中可用 enum 表达封闭
  sum type；Scala 2.13 则使用等价的 sealed 层级。让模式匹配穷尽；只有当偏性就是显式契约时才
  使用 partial function。
- 普通缺失与可预期领域失败用 `Option`、`Either`（或项目既有 typed error channel）建模。异常保留
  给 defect、基础设施失败，以及异常语义属于依赖契约的 Java 互操作边界。
- Scala 3 的 `given`/`using`、extension、opaque type 与运算符应保持可发现；Scala 2.13 的既有
  implicit、value class 与 extension method 模式遵守同一原则。类型类机制应消除重复或编码定律，
  不能把控制流埋进搜索图。
- 在函数式代码中，`F[A]` 等效果可以诚实描述核心中的工作；把解释和 unsafe 执行留在应用边界。
  不要为了包裹简单同步代码而无谓引入 cats-effect 或 ZIO。

## 边界、错误与资源

- 在信任边界校验并归一化网络、配置、持久化与解码输入。除非有可执行契约证明，否则把 Java 平台
  类型视为可能为 null。
- 转换 Java 异常或第三方失败时保留上下文。不要捕获 `Throwable`；JVM 致命错误、中断和取消要保持
  其既定语义。
- 同步 closeable 资源用 `scala.util.Using`，效果生命周期用 cats-effect `Resource`，ZIO 获取过程
  用 `Scope`。返回延迟流或会活过创建方法的资源时，说明所有权。
- 时间使用明确时区；耗时用单调 duration；依赖时间的行为注入 clock 或 test scheduler。

## 并发

- Execution context 是资源也是策略。不要阻塞全局 `Future` execution context；无法避免的阻塞调用
  放在有界、受生命周期管理的专用 executor 上，并正确传播失败。
- 使用 cats-effect 或 ZIO 时，遵循其 fiber、取消、bracket、监督与结构化生命周期模型。不要把阻塞
  工作藏进 `map`，也不要跨异步边界持锁。
- 对并行 traverse 与 queue 设置上限。引入并发前定义 timeout、取消、shutdown 与部分结果语义，
  并让测试覆盖这些契约。
- Java virtual threads 不是通用 Scala 并发基线。只有依赖、runtime model 与部署 JDK 一起验证通过后，
  才经由相应集成采用。

## 测试与验证

- 沿用仓库的 munit 或 ScalaTest 栈。当生成样例比固定表更能发现边界时，用 ScalaCheck 测试定律与转换。
- fiber 与时间使用效果库的确定性 test runtime 或 scheduler；为 Java 互操作、serialization、数据库及
  runtime 取消行为保留少量真实集成测试。
- 本地和 CI 运行已提交的构建入口，例如 `sbt test`、`mill __.test` 或仓库的 Scala CLI/Gradle
  命令。纳入 scalafmt、已配置的 scalafix 规则、编译告警、测试、文档及真实打包路径。

## 依赖、构建与发布

- 使用所选构建工具的既有依赖与版本机制。Maven BOM 可在互操作中发挥作用，但不是通用 Scala 依赖
  或锁定模型。
- 让 cross-built 依赖处在兼容的 Scala binary 版本线上。记录仓库适用的解析状态以复现开发与 CI；
  发布的版本范围则保持为有意设计的消费者契约。
- 应用依据部署模型交付 classpath、native package、容器或 assembled JAR；fat JAR 既不是库格式，
  也不是所有应用的必选项。
- 只有发布已获明确授权时，才运行 MiMa 或既有 version-policy 工具做 binary/API compatibility 检查，
  生成 scaladoc 与 sources，检查元数据并运行消费方测试。只为项目承诺支持的 Scala 版本线 cross-publish。

## 常见陷阱

- 在局部功能或修复中启动 Scala/JDK 迁移。
- 非穷尽匹配、意外 `null`、隐藏的 partial function 与无界 implicit 搜索。
- 阻塞 `Future` 或效果 runtime，泄漏 fiber/资源，或丢失取消。
- 把每个失败都做成异常；或反过来，把不可恢复 defect 变成调用方会静默忽略的普通 `Either`。
- 未做 binary compatibility 检查就发布，或假设所有 Scala 应用都需要 fat JAR。
