# Python — 语言层（按需加载）

仅当任务涉及 Python 时使用本指南。它扩展通用 `AGENTS.md`；平台、用户、仓库及更就近的指令仍然
优先。

## 工具链与环境

- 既有工作遵守 `requires-python`、classifiers、CI 与已记录的部署支持矩阵。只要某版本仍属于仓库
  契约，就不能在无关改动中提高 minimum Python 版本。
- 全新工作以生态官方支持策略下仍受支持的解释器版本线为基准，并固定本地/CI 的精确版本。库同时
  测试声明的 minimum 与最新受支持版本线；应用测试每个实际部署版本。
- 沿用仓库的环境和项目管理器（uv、Poetry、PDM、pip-tools 或其他既定选择）及其 lock/resolution
  文件。始终使用隔离环境，而非系统解释器环境。
- 新 package 在 `pyproject.toml` 集中构建元数据与工具配置。确有需要时保留既有合法 backend 或
  programmatic setup hook；不要再把 `python setup.py ...` 当作构建接口。

## 布局、类型与数据

- 根据交付物选择布局：`src/` 适合可安装 distribution，但不是单文件工具或所有应用的硬要求。
  测试应 import 与用户实际执行相同的 package 形态。
- 保持模块内聚，避免 import-time IO、注册、读取环境等隐藏副作用。通过修正所有权来消除导入环，
  不要盲目增加局部 import。
- 标注公共接口与重要内部边界。新代码可用 strict checker；既有代码采用有范围的基线。隔离 `Any`
  和无类型依赖，不让它们把核心检查全部擦除。
- 按真实契约选择类型：只读能力用 `Sequence`/`Mapping`，需要变异时用具体可变类型，结构化行为用
  `Protocol`，记录用 dataclass/`TypedDict`。使用精确 union 并显式收窄。
- 适合时优先不可变值对象（例如 frozen dataclass），但不要把不可变性强加给身份与生命周期本就
  有意变化的 entity。

## 边界、错误与资源

- 在信任边界校验并归一化网络、环境、文件、数据库、用户与解码输入。使用显式检查或既有验证库；
  不为一个简单 shape 单独增加依赖。
- 抛出具体异常并给出可操作消息。用 `raise ... from err` 保留 cause；package 异常层次要足够小，
  让调用方能够有意处理。
- 在能让成功路径更清晰时使用窄而惯用的 EAFP；不能用宽泛异常隐藏普通分支、程序错误或热路径控制流。
  绝不使用 bare `except:`。
- 用 context manager（`with`/`async with`）或 `ExitStack` 管理资源。函数接收或返回 stream、session、
  iterator、executor 或其他 closeable 对象时说明所有权。
- 诊断与 observability 使用 `logging`；有意设计的 CLI 输出仍可用 `print`。绝不记录机密、token 或
  无界敏感 payload。

## 并发

- 给异步工作结构化生命周期：每个派生 task 都有负责 await、取消或监督它的 owner；在仓库声明的
  支持下限提供的构造内实现显式 timeout 与明确 shutdown 规则，不得无保护地 import 超出该下限的
  API。并发失败聚合呈现而非静默丢弃兄弟错误；传播 cancellation，并在 `finally` 清理。
- 不用同步 IO 或 CPU 工作阻塞 event loop。无法避免的阻塞调用移到合适 executor，并对并发和 queue
  增长都设置上限。
- 并行机制依据部署解释器经验证的并发特性选择，而不是假设：解释器串行化 Python 线程时，
  CPU-bound 并行通常优先进程，线程仍适合阻塞 IO 与会释放解释器锁的 native 工作；能并行运行
  Python 线程的解释器构建是独立的部署选择，依赖它之前先验证 extension/dependency 兼容性、
  thread safety、内存成本与实测收益。
- 把 executor、process、task 与后台 thread 当作自有资源，明确 startup、cancel、join 与失败上报行为。

## 测试与验证

- 沿用仓库 pytest/unittest 栈。测试聚焦行为；fixture 管理生命周期，parametrization 覆盖有意义案例，
  生成输入更能揭示不变量时使用 property-based test。
- 在自有边界优先小型 fake，而非深层 patch 链。数据库 driver、serialization、文件系统、异步取消、
  packaging 与 native extension 契约重要时，保留真实集成测试。
- 让时间、随机性、locale、环境与并发可控。测试 timeout、cancel、cleanup 与部分失败，而不只测试成功值。
- 运行仓库的格式化/静态检查、类型检查、测试、构建与支持版本矩阵命令。CI 使用相同命令，并让约定
  基线内的新告警失败。

## 依赖、构建与发布

- 应用提交生态适用的 lock/resolution 状态，并在目标环境从中重建环境。不要把 virtual environment
  当作普遍可移植产物复制，因为其中通常嵌入解释器与绝对路径。
- 库为消费者表达有意设计的兼容范围，同时按生态需要锁定或约束仓库自身 CI。承诺 lower bound 时
  测试它，并测试能发现依赖漂移的当前 resolution。
- 使用项目需要的 backend，通过标准 pyproject 构建后端接口构建。检查 sdist 与 wheel，在干净环境
  安装；typed library 承诺 inline types 时包含 `py.typed`。
- Native extension 测试受支持的 interpreter/ABI 与操作系统矩阵，并产出所需 wheels；本地源码构建
  成功不能证明发布制品可移植。
- 只有明确授权后才发布。上传前验证元数据、文件清单、许可证、签名或 provenance 策略，以及干净的
  消费方安装。

## 常见陷阱

- 在局部任务中提高 `requires-python`、替换项目管理器，或对全仓开启 strict checks。
- 可变默认参数、迟绑定 loop closure、import-time 副作用与循环导入。
- 混淆 `is` 与相等、吞掉 traceback、过宽捕获 `Exception`，或在日志中泄露机密。
- 阻塞 event loop、丢失 cancellation、泄漏 task/executor，或让 queue 无界增长。
- 未经验证就假定部署解释器的线程与并行模型。
- 发布未经测试的 sdist/wheel，或跨机器复制 virtual environment。
