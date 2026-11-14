# Apex / Embecta 分阶段心跳适配

本次承接 `7c7c5a0`，同时覆盖 Apex、Embecta。用户已确认两款泵均搭配 Nightscout；软件接口仍按 CGM 管理器报告的间隔处理，不限制于单一数据源。软件适配默认停留在观测阶段；真实设备唤醒、网络延迟与锁屏验收完成前，不自动开启对时模式。新代码不会主动增加蓝牙连接、泵命令或输注操作。

## 阶段 1：后台启动

- AppDelegate 在启动时初始化并启动管理器，不再依赖 scene 首次连接。AppDelegate 作为稳定的窗口提供者，SceneDelegate 连接时只接入窗口并继续 UI 阶段。
- 受保护数据尚不可读取时保持等待；管理器尚未就绪或首次配置未完成时，后台任务结束为失败并提交后续请求。系统是否、何时执行请求仍由 iOS 决定。
- 后台已完成配置的用户可在没有窗口时刷新设备；首次配置、主页与 Siri 授权请求等待界面连接。管理器没有就绪时，前台恢复检查不会访问空的 reset/alert manager。
- BGProcessingTask 到达后立即刷新 CGM 和泵数据，回调后才报告任务完成；到期、重复或晚到回调使用一次性完成保护。保留原有辅助定时器，但不把它作为后台唤醒保证。
- 这不改变原有崩溃恢复确认 guard 被注释的定制行为。该既有差异仍需人工验收。

## 阶段 2：默认观测

两款泵显式实现 `setBLEHeartbeatRequest`，通过 LoopKit 共用的 `CGMHeartbeatScheduler` 接收最近血糖时间与预计采样间隔。默认 `observe` 模式保留既有规则：现有事件到达且距离上次通知超过 120 秒时才通知 Loop，首次事件可立即通知。

日志使用 `[heartbeat]` 前缀，包括请求开关、模式、血糖年龄、预计间隔、目标时间距离、是否原本会等待，以及 bootstrap / throttled / recovery / observe / fallback / before-target / target-due / disabled 等决策原因。日志不新增血糖值或输注剂量字段。

`wouldDefer` 仅是软件调度的观测值，不能作为“实际蓝牙唤醒成功”的证据。同步事件、连接回调、网络取数和闭环完成时间仍需结合设备日志核对。

## 阶段 3：可选对时

以下 UserDefaults 键默认不存在或为 false，彼此独立：

- `ApexKitBLE.cgmAlignedHeartbeatEnabled`
- `EmbectaKitBLE.cgmAlignedHeartbeatEnabled`

只有在测试设备确认后台事件来源与读数延迟后，才通过测试配置设为 true。关闭即可恢复观测模式，不修改已保存泵状态。没有新增面向日常用户的设置入口。

开启后的规则：

1. 普通现有事件的通知目标为“最近血糖时间 + CGM 报告的间隔 + 20 秒”。20 秒是当前软件试验参数，不代表已验证适合任一远程服务；启用前必须核对实际上传延迟。
2. 首次通知保留；连接恢复标记保留到下一次满足原 120 秒间隔的通知，绕过对时等待。Embecta 原有强制恢复路径也绕过对时等待。
3. 无血糖、未来时间戳、无效间隔，以及血糖年龄超过“两个采样间隔 + 20 秒”时，按旧间隔回退。有效间隔范围为大于 0 且不超过 3600 秒，范围外不用于延后通知。
4. 目标过期且血糖还未更新时，保留每次现有事件上的旧间隔重试，不不断向后推迟目标。请求重复更新不会重置通知间隔。
5. 启停不重置通知节流；并发事件只允许一次通知；系统时钟回拨不会造成无限等待。
6. 仍保留原有 120 秒最小通知间隔。因此，这次没有把一分钟 CGM 改造成每分钟泵通知。

该实现只决定**现有事件上的通知时机**。不增加 Timer 唤醒，不承诺固定时刻执行，也不复制 OmnipodKit 特有的延迟连接方案。连接恢复被保守地优先处理，频繁重新连接的设备可能很少进入等待；需要日志确认实际收益。

CGM 若声明自己提供 BLE 心跳，Loop 通常会传 nil；两款泵随之停用此类心跳通知。其他 CGM 使用其 `expectedGlucoseSampleInterval`，未自行实现该属性的 CGM 仍使用 LoopKit 默认 5 分钟，需在验收中核对与实际采样周期一致。

## 软件验证

- `python3 Scripts/test_cgm_heartbeat.py`：直接编译实际生产调度器、启动状态与一次性完成保护，21 项回归通过，包括并发和时钟变化。
- 最终固定源码的无签名 iOS Release 全工作区构建通过。
- 完整 LoopUpgradeVerification 诊断集：1769 项，1766 通过、3 个上游已有跳过、0 失败。包含新增启动/完成保护测试 7 项及两款插件动态加载测试 2 项。详见 staged-heartbeat-diagnostic-summary.json 与 staged-heartbeat-validation.json。
- 初次诊断未执行测试：旧工作区遗留的 EagerLinkingTBDs 缺少新版 LoopKit 符号，而实际二进制含有符号。隔离该生成缓存后，以未修改的最终源码重跑通过；失败日志保留，见 staged-heartbeat-cache-analysis.json。
- 9 项 Apex 报文回归再次通过；staged-heartbeat-tested-sources.json 记录实际验证的源码与工程文件哈希。
- 既有 Apex 真实报文回归仍独立保留。原 Apex / Embecta 完整旧协议测试 API 阻塞未在本次绕过或改写。

## 阶段 4：实机验收（尚未执行）

验收组合已确定为 Apex + Nightscout Remote CGM、Embecta + Nightscout Remote CGM。NightscoutRemoteCGM 声明 providesBLEHeartbeat=false，默认预计采样间隔为 5 分钟；若其上游 CGM 实际周期不同，需要先核对并正确报告间隔。当前 NightscoutRemoteCGM 在最近血糖不足 4.5 分钟时直接返回 noData。新对时门控可减少过早通知，但不会制造新的后台执行机会。分别测量 Nightscout 血糖时间戳与服务端实际可查询时间之间的延迟，然后先观测、再单独启用对时进行比较：

- 前台、锁屏、长时间后台；系统回收后的后台启动，以及重启后首次解锁前后。
- 连接中断和恢复、网络断开和恢复、血糖迟到/停止上传、切换 CGM、时钟变化。
- 对比血糖时间、服务端可获取时间、BLE 回调、心跳通知、实际取数与闭环完成时间。
- 检查命令完成、恢复通知、既有读取路径、连接稳定性和耗电是否出现退化。

实机数据不足时继续使用默认观测模式，不能将软件回归和模拟器结果表述为两款泵的后台唤醒或输注验收通过。
