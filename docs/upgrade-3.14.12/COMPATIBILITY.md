# 兼容性与行为审查

- 目标版本要求 iOS 17.6、watchOS 9.0。实际设备版本仍待用户提供；没有通过降低 deployment target 绕过官方要求。
- 保留原应用配置、Bundle ID、编译开关及原有设备模块；所有旧模块的基线提交均为升级提交祖先。原先实际打包的 20 个插件均在 Release 产物中，新增 3 个官方插件。WTScoutServiceKitPlugin 的构建标志原本全部为 NO，本次保持该停用状态，并非悄然开启服务。
- 新版增加 HealthKit background-delivery entitlement，原有 App Groups / Keychain 等数据访问配置未删除。后续真机签名需包含该能力；本次验证使用无签名模拟器构建。
- LoopKit 的核心计算文件（DoseMath、LoopAlgorithm、InsulinMath 等）未改变。LoopPredictionOutput 修复 JSON 编码键：预测血糖从错误的 doseRecommendation 键改为 predictedGlucose；此为序列化变化，不是剂量公式变化。
- 缓存数据库由 Modelv4 升级为 Modelv8；原 Modelv4 定义未修改，官方通过 v4 → v6 显式映射和 v6 → v8 推断迁移。必须通过 PersistenceControllerMigrationTests 等数据保留测试。升级后的数据库不能假定可被旧版直接读取，安装前需保留设备数据备份。
- 新版设置解码允许跳过无法读取的单个 override preset，避免整组治疗设置读取失败；需结合 SettingsStore / TherapySettings 回归验证。
- 新版泵心跳接口携带 CGM 上次读数时间；LoopKit 为旧泵管理器提供默认桥接，保留原有布尔接口。真实后台连接节奏需设备验收。
- 保留 OmniBLE、OmniKit，新增官方 OmnipodKit。旧 managerIdentifier 能匹配原管理器时继续使用原管理器；只有找不到旧管理器时才走新版官方 Omni fallback。没有主动迁移或删除用户现有泵状态。
- 保留定制的 BGProcessing、后台取数、音频和重复计时器；适配新版 SceneDelegate，将后台任务调度移到 sceneDidEnterBackground。任务启动前确认 app manager 完成初始化，并在后台队列调用原有处理函数以满足其队列前置条件。
- 推注界面的旧滚动偏移方案由官方新版 FocusState / 键盘工具栏承接；本地提示翻译继续保留。SimpleBolusView 保留原 safeAreaInset 输入入口修复。HUD 保留本地安全检查，避免强制访问不存在的进度子图层。
- 旧定制 c051ceba 已注释崩溃恢复确认 guard，本次保留此行为。它没有由本次升级新增或启用，但必须作为闭环恢复的人工验收项；不能只凭数学测试通过判定此路径验证完成。
- 中文资源迁移核对 644 个定制值：Loop 364、LoopKit 254、Onboarding 15、Support 11。其他语言和上游新增翻译保留。
- 补齐 WTScoutRemoteCGM 和 OmniKit 的显式框架依赖，修复新建构建目录时的编译顺序问题；未删除插件或关闭功能绕过错误。
- OmniBLE 的 MessagePacketTests 改用 Data 的 Sequence 字节转换，避开新 SDK 的 Data.bytes / RawSpan 名称冲突，预期字节内容保持不变。

本次未取得用户真实数据库、泵和 CGM，不能据此声明真实数据迁移、蓝牙通信、输注和后台恢复已验收。

## 已有测试阻塞

完整 LoopWorkspace 测试入口仍包含 Apex、Embecta 测试。这两组测试的加密/报文调用与各自当前 API 不匹配；实现和测试文件均与旧版基线相同，不是升级新增的通信实现变更。没有更改通信协议或预期字节来强行使其通过。诊断入口 LoopUpgradeVerification 明确排除这两组编译阻塞，结果不能称为全量测试通过。需要有效协议向量或设备回归资料后继续补齐。

WTScout 测试桥接头路径从旧 Nightscout 目录修正为实际 WTScout 目录；Dana 历史报文测试显式使用 UTC，以匹配其原有 UTC 字节向量。上述变更均只影响测试或构建配置。
