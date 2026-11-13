# Loop 3.14.12 升级执行记录

当前状态：已保存原版本并建立隔离升级分支；源码迁移尚未开始，应用仍为 3.3.0 / 131。不得将本分支视为已升级或已验收的版本。

## 工作副本和基线

- 原目录：`/Volumes/SAMSUNG/APS/newLoop/LoopWorkspace`，保留在 `dev`。
- 升级工作副本：`/Volumes/SAMSUNG/APS/newLoop/LoopWorkspace/.upgrade-backups/worktree-3.14.12`。
- 升级分支：`codex/upgrade-loop-3.14.12`；26 个顶层子模块各有同名分支。
- 保存后的主仓库基线：`3a7e678`；此前主仓库提交为 `4484cf0`。
- 本地状态保存提交：ApexKitBLE `93d981d`、WTScoutRemoteCGM `492ce56`、TrueTime.swift `47d5fe2`。
- 保存了已有 `.DS_Store` 和 WTScoutRemoteCGM 的用户 Scheme 状态；这些不是新增业务功能。
- `baseline.json` 记录保存前状态；`baseline-after-snapshot.json` 记录保存后的完整 SHA。
- 本地补丁和未提交文件归档位于原目录 `.upgrade-backups/pre-3.14.12/`，该目录不进入版本提交。
- 隔离副本的子模块使用本地共享对象克隆，依赖原仓库 `.git/modules`；暂不可删除原目录或将工作副本作为独立备份移动。子模块 origin 已恢复为原远程地址，没有推送。

## 计划执行状态

| 阶段 | 状态 | 证据 / 后续门槛 |
|---|---|---|
| 1 保存基线与回退材料 | 备份、提交、隔离完成；旧版构建基线未通过 | Xcode 工作区列举在依赖解析阶段失败，尚未进入编译 |
| 2 定制功能审计 | 四个核心 fork 的精确补丁已提取；全量功能审计未完成 | custom-divergence.json、各模块 custom.diff；插件协议及其他 fork 仍需源码对照 |
| 3 固定目标版本与依赖 | 发行版提交和 21 个 gitlink 已通过 API 锁定；Git 对象未取得 | upstream-lock.json、official-tree.json、official.gitmodules |
| 4 分层迁移 | 未开始 | 需先恢复源码获取并完成上述审计 |
| 5 回归与数据迁移验证 | 未开始 | 未运行成功的构建或功能测试，不声称功能不变 |
| 6 交付与设备验收 | 未开始 | 不发布、不推送、不安装到日常设备 |

## 目标版本来源

官方仓库：https://github.com/LoopKit/LoopWorkspace

- 标签：`v3.14.12`
- annotated tag 对象：`9f1d5cbc688cb5d8011b913c5ed1575796a2961e`
- 实际 workspace 提交：`913a8254202369d6c54e48f24801d79a7ecfc0dc`
- Loop：`813f07cb18bf0d31c2dbd720b68703e454d9691e`
- LoopKit：`a7b43f4d8e3cfcafe287c96303be13aff23492cd`

API 返回该 tag 对象本身未签名；此处锁定的是精确对象和 commit，不声称已完成密码学签名验证。目标全量 gitlink 以 upstream-lock.json 为准，文件哈希清单保存在 SHA256SUMS。

## 已确认的定制差异

| 模块 | 共同祖先后的本地 / 上游提交数 | 本地变更规模 |
|---|---|---|
| Loop | 43 / 106 | 28 文件，1918 行新增、249 行删除 |
| LoopKit | 9 / 81 | 13 文件，853 行新增、14 行删除 |
| LoopOnboarding | 2 / 20 | 2 文件，54 行新增、10 行删除 |
| LoopSupport | 1 / 27 | 1 文件，15 行新增、12 行删除 |

计数来自 GitHub compare API；共同祖先在本地存在，补丁由本地 git diff 生成。custom-commit-candidates.tsv 仅为作者筛选候选列表，不作为共同祖先或完整差异的判据。

迁移验收必须包含：

- ApexKitBLE、EmbectaKitBLE、WTScoutService、WTScoutRemoteCGM 的注册、构建、状态持久化、连接和异常恢复。
- Loop 的后台任务、RepeatingTimer、静音音频资源、后台执行和闭环触发逻辑。
- DeviceDataManager 中 c051ceba 对崩溃恢复确认 guard 的注释：必须审查与上游的安全恢复语义冲突，不可在机械合并时悄然处理。
- 推注入口 / SimpleBolusView / HUD 修复，碳水输入、收藏食物、设置菜单和中文本地化。
- LoopKit 的自定义 InsulinType、InsulinTypeChooser、基础率 ScheduleEditor、ScheduleItemPicker 与日期选择。
- 应用身份、签名、App Groups、Keychain、Watch、Widget、设置和历史数据访问。
- 当前编译开关 EXPERIMENTAL_FEATURES_ENABLED、SIMULATORS_ENABLED、ALLOW_ALGORITHM_EXPERIMENTS、DEBUG_FEATURES_ENABLED。

新版官方工作区包含 OmnipodKit、MedtrumKit、EversenseKit；不再列入当前工作区中的 OmniBLE、OmniKit、DanaKit，也不含本地四个定制插件。不能直接用官方 .gitmodules 或 Scheme 覆盖现有工程。需验证旧设备管理器状态迁移和原有设备能力的保留方式。

## 当前阻塞与验证结论

1. 默认沙箱网络请求出现 github.com DNS 失败。
2. 扩权联网后的 Git ls-remote / fetch 仍阻塞；HTTP/2 获取失败（低速超时），HTTP/1.1 获取失败（443 端口连接超时）。smart HTTP curl 探测同样连接超时。
3. GitHub API 请求可用，因此取得标签对象、依赖树和 compare 证据；raw.githubusercontent.com 请求也出现超时，尚不能稳定获取完整源码。
4. Xcode 26.5 执行 `xcodebuild -list -workspace LoopWorkspace.xcworkspace -disableAutomaticPackageResolution`，退出码 74。OneTimePassword 的 Base32 / xcconfigs 子依赖获取失败；不是编译错误，也不能据此认定旧版代码不兼容。
5. 未成功完成旧版编译、测试或目标版本编译。没有修改版本号、算法或设备实现。

这是网络 / 依赖来源阻塞，不是等待用户再次授权。恢复 GitHub Git 和依赖源连接后，从阶段 1 的旧版构建验证继续，不重复进行业务迁移授权。不得通过升级全部依赖到最新、删除插件或关闭功能绕过阻塞。

## 恢复执行顺序

1. 在原目录验证旧版依赖解析和 LoopWorkspace 的构建及可用测试，记录现有失败。
2. 在隔离工作副本 fetch 官方 v3.14.12 完整历史（审计阶段不使用浅历史作为共同祖先依据），核对 commit 与 upstream-lock.json 一致。
3. 获取目标子模块精确提交，完成插件和其余依赖差异审计；确认最低 iOS / watchOS / Xcode 要求。
4. 按工作区 → LoopKit → Loop → 设备插件 → WTScout → 界面资源 → 扩展的顺序迁移，每层单独提交；不可丢弃定制。
5. 对算法 / 输注 / 崩溃恢复的行为冲突形成具体处理方案，测试解释差异。
6. 完成数据迁移、自动化和人工回归后，形成设备验收清单。

## 回退边界

原目录仍停留在保存后的旧版基线，当前无需回退。升级目录可留作后续继续工作。

源码恢复以 baseline-after-snapshot.json 的主仓库和全部子模块 SHA 为准，不能只恢复主仓库。恢复操作前先保存之后新增的改动，不自动执行 hard reset、clean 或删除工作副本。

目前没有操作手机数据。后续应用安装回退必须先验证数据格式向后兼容；代码回退不能保证数据库降级兼容，不以卸载应用作为默认回退方式。
