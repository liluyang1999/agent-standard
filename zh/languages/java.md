# Java — 语言层（按需加载）

仅当任务涉及 Java 时使用本指南。它扩展通用 `AGENTS.md`；平台、用户、仓库及更就近的指令仍然
优先。

## 版本与工具链

- 既有工作遵守仓库的源码/目标兼容性及部署厂商支持的 JDK 版本线，不把提高下限当作顺手清理。
- 全新生产项目以部署平台支持的最新 LTS 版本线为基准——截至 2026-07 即 JDK 25，JDK 26 属短期
  版本。固定发行版和开发/CI 的精确版本，不依赖 `PATH` 上碰巧出现的 `java`。
- 使用已提交的 Gradle 或 Maven wrapper。配置 toolchain，并用 `--release`（或构建工具的等价
  设置）让编译期 API 与输出字节码共用一个明确目标。
- preview 功能是需要主动接受的兼容性决策；只有项目接受其编译、测试、运行和迁移要求时才启用。

## 类型与数据模型

- 透明不可变数据优先用 record，封闭领域用 sealed 类型与穷尽的模式匹配 `switch`；这些特性自
  JDK 21 起全部转正，在当前 LTS 基准上仅当仓库配置了更低源码级别时才需要受限。
- `Optional` 主要表达公共返回值确实可能缺失的语义。不要机械地把它放进字段、参数、持久化实体或
  serialization 模型；在边界处归一化互操作产生的 nullable 值。
- 让可变性显式。用 `List.copyOf`、`Set.copyOf` 或真正的防御性复制返回不可变快照，而不是在
  可变 backing collection 外只包一层不可修改视图。
- 一致地使用可空性注解，并运行理解这些注解的检查器；只有注解并不会执行契约。保持 `equals`、
  `hashCode` 与排序语义一致。

## 边界、错误与资源

- 在信任边界校验并归一化网络、文件、环境、数据库和反序列化输入。不得用原生 Java serialization
  处理不可信数据。
- 抛出保留领域含义与原始 cause 的异常。只有调用方能够合理恢复时才使用受检异常；契约违反或不可
  恢复失败可用非受检异常，但不能借此隐藏可预期结果。
- 对每个自有资源使用 try-with-resources。方法接收或返回 stream、channel、executor 或其他
  closeable 值时，记录其所有权。
- 时间逻辑使用带明确 zone 或 offset 的 `java.time` 类型。不要依赖环境默认时区；行为依赖时间时
  注入 `Clock`。

## 并发

- 根据实测负载选择并发模型。共享可变状态必须有明确的同步与生命周期策略；优先所有权转移、不可变
  消息或并发安全组件，而非临时拼凑锁。
- 当所选 JDK 与依赖支持时，virtual threads（虚拟线程）适合大量阻塞 IO 任务。它不会让 CPU 密集
  工作更快，也不应被池化成稀缺资源。pinning 行为取决于 JDK 版本：JDK 24 及更高版本中，阻塞在
  `synchronized` monitor 内不再 pin 虚拟线程，但 native 或 foreign-function 调用仍可能造成 pinning。
  使用与所选 JDK 匹配的诊断手段，并减少长时间阻塞与锁竞争，不要保留过时的一刀切规则。
- Structured concurrency（结构化并发）必须服从所选 JDK 中的实际状态：截至 2026-07，它在
  JDK 25 LTS 与 JDK 26 中仍是 preview API。将其视为项目显式选择，并在编译、测试、运行中一致
  启用 `--enable-preview`；绝不把它写成 Java 基线要求。
- 契约允许时向上传播 `InterruptedException`；否则在返回或转换错误前，用
  `Thread.currentThread().interrupt()` 恢复中断标志。

## 测试与验证

- 沿用仓库支持的 JUnit Jupiter 代际和断言栈。测试公共行为、值语义、边界校验、取消和并发不变量；
  只在真实组件不适合时 mock 自己拥有的边界。
- 单元测试保持确定性；当契约需要时，对数据库、网络、时钟、serialization 兼容性与真实并发行为
  使用受控集成测试。
- 本地与 CI 运行已提交的 wrapper 命令，例如 `./gradlew test check` 或 `./mvnw verify`。
  纳入仓库适用的格式化、编译器告警、可空性/静态分析、测试及生产打包路径。

## 依赖、构建与发布

- 保持既有 Gradle 或 Maven 约定。使用生态支持的版本目录、platform 或 BOM 集中版本；不要假设
  所有构建工具都有相同锁文件模型。
- 提交 wrapper 以及仓库适用的依赖校验或解析状态。新增依赖前检查许可证、来源、已知漏洞与传递体量。
- 按每个可发布模块产出可复现制品。在其支持的 JDK 与操作系统矩阵上测试真实运行时镜像、容器、
  模块化镜像、native image 或 JAR。
- 只有明确授权后才发布。发布库前验证公共 API 与兼容策略、生成文档、sources、元数据、签名及消费方
  smoke test。

## 常见陷阱

- 在无关改动中提高 JDK 下限或启用 preview 功能。
- 把每个 nullable 值都包装成 `Optional`，或通过视图暴露可变集合。
- 吞掉 cause 或中断；泄漏资源、executor 或 thread-local 状态。
- 误以为 virtual threads 能提高 CPU 吞吐，或让锁内阻塞变得无害。
- 破坏 `equals`/`hashCode`、依赖默认时区，或接收不安全的 serialization 输入。
- 在循环更清晰处硬用 stream，或在经测量的热路径引入隐式装箱。
