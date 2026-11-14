# Apex / Embecta 与 Loop 3.14.12 接口核查

## 结论范围

两款模块均实现新版 PumpManager、PumpManagerUI 协议，已进入 Debug 和 Release 构建并打包。真实设备通信、输注、重连、后台恢复仍未验收，原协议测试的 API 不匹配仍未解决。

## 本次发现与修复

Embecta 的 NSPrincipalClass 原为 `EmbecetaKitBLEPlugin.EmbectaKitBLEPlugin`；实际编译模块及运行时类名为 `EmbectaKitBLEPlugin.EmbectaKitBLEPlugin`。Loop 插件管理器依赖此字段找到入口类，原拼写不匹配可触发 PrincipalClass not found。

已将该配置修正为 `$(PRODUCT_MODULE_NAME).EmbectaKitBLEPlugin`，由构建系统展开正确模块名。此错误存在于旧基线，先前“已打包”检查未覆盖入口类能否动态解析；不能据先前构建结果推断已完成加载对接。

新增 PumpPluginCompatibilityTests，通过实际 Loop 测试宿主中的 Frameworks 路径加载两款插件，核对 PumpManagerIdentifier，解析并实例化入口类，验证 PumpManagerUIPlugin 协议及返回的管理器类型/静态标识。测试不实例化泵管理器、不连接设备、不发送输注命令。结果以 pump-plugin-interface-summary.json 为准；首次错误目标归属导致的零测试运行不计入通过。

## 接口对应关系

- 插件工厂：ApexKitBLEPlugin → ApexKitPumpManager；EmbectaKitBLEPlugin → EmbectaKitPumpManager。
- 管理器与 UI：PumpManager、PumpManagerUI 的协议符合性由本次编译验证，初始化/设置界面工厂保持原实现。
- 指令入口：ensureCurrentPumpData、enactBolus、cancelBolus、enactTempBasal、suspendDelivery、resumeDelivery 均保留原实现和接口。
- 回传入口：状态、储药量、NewPumpEvent、输注不确定性及心跳通知的 delegate 调用保持原实现。
- 新心跳接口：Loop 调用 setBLEHeartbeatRequest；LoopKit 的默认实现桥接到 setMustProvideBLEHeartbeat(request != nil)，两款泵继续使用原有布尔开关。
- 两款泵没有自行实现 setBLEHeartbeatRequest，尚未利用 lastCGMReadingDate / expectedCGMReadingInterval 做精确对时调度。保留的是原心跳行为，不应描述为已实现所有新版心跳特性。
- 标识保持 Apex / Embecta，未更改现有泵状态保存键或通信 Swift 实现。

“插件可加载、协议可调用”与“真实泵端到端已验收”是不同结论。本次补足前者的验证，后者仍需有效协议向量和实际设备验收。

## 实测结果

- Apex 插件动态加载并返回管理器类型：通过。
- Embecta 修正后的插件动态加载并返回管理器类型：通过。
- 合计 2 项测试，0 失败；并非仅校验 plist 字符串。
- 修正后真机平台 Release 全工作区再次构建通过，实际打包的入口类名为 `EmbectaKitBLEPlugin.EmbectaKitBLEPlugin`。
- 未执行连接或输注命令；旧协议测试阻塞及实泵验收缺口仍保留。
