# Python — 语言层（按需加载）

仅当任务涉及 Python 时使用本指南。它扩展通用 `AGENTS.md`；平台、用户、仓库及更就近的指令仍然
优先。

## 版本与工具链

- 既有工作遵守 `requires-python`、classifiers、CI 与已记录的部署支持矩阵。只要某版本仍属于仓库
  契约，就不能在无关改动中提高 minimum Python 版本。
- CPython 没有 LTS 渠道；每个次版本线约有五年支持期，因此全新工作以最新 stable 版本线为基准——
  截至 2026-07 即 3.14。固定本地/CI 的精确版本。库同时测试声明的 minimum 与 latest supported
  版本；应用测试每个实际部署版本。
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
- 适合时使用不可变值对象（`@dataclass(frozen=True, slots=True)`），但不要把不可变性强加给身份与
  生命周期本就有意变化的 entity。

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

- 当声明的 minimum 为 Python 3.11 或更高版本时，异步代码使用 `asyncio.TaskGroup` 等结构化生命
  周期、显式 `asyncio.timeout` 与明确 shutdown 规则，并处理 `ExceptionGroup`，不能静默丢弃兄弟
  任务失败。如果仍支持更旧版本，应沿用仓库兼容的生命周期与 timeout 模式或经过验证的 backport，
  不得无保护地 import 仅 3.11 提供的 API。所有版本都要传播 cancellation，并在 `finally` 清理。
- 不用同步 IO 或 CPU 工作阻塞 event loop。无法避免的阻塞调用移到合适 executor，并对并发和 queue
  增长都设置上限。
- 在标准 GIL-enabled CPython 中，CPU-bound Python 并行通常优先进程；线程仍适合阻塞 IO 与会释放
  GIL 的 native 工作。
- free-threaded CPython 可以并行运行 Python 线程，并自 3.14 起获得正式支持，但它仍是独立且非默认
  的部署选择。依赖它之前验证 extension/dependency 兼容性、thread safety、内存成本与基准收益。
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
- 使用项目需要的 backend 通过 PEP 517 构建。检查 sdist 与 wheel，在干净环境安装；typed library
  承诺 inline types 时包含 `py.typed`。
- Native extension 测试受支持的 interpreter/ABI 与操作系统矩阵，并产出所需 wheels；本地源码构建
  成功不能证明发布制品可移植。
- 只有明确授权后才发布。上传前验证元数据、文件清单、许可证、签名或 provenance 策略，以及干净的
  消费方安装。

## 常见陷阱

- 在局部任务中提高 `requires-python`、替换项目管理器，或对全仓开启 strict checks。
- 可变默认参数、迟绑定 loop closure、import-time 副作用与循环导入。
- 混淆 `is` 与相等、吞掉 traceback、过宽捕获 `Exception`，或在日志中泄露机密。
- 阻塞 event loop、丢失 cancellation、泄漏 task/executor，或让 queue 无界增长。
- 未检查部署解释器就假定 GIL-enabled 或 free-threaded 行为。
- 发布未经测试的 sdist/wheel，或跨机器复制 virtual environment。
