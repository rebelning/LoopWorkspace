# Loop 3.14.12 升级执行记录

日期：2026-11-14（Asia/Shanghai）。**已完成 3.14.12 / Build 132 升级候选代码及可执行的软件验证；完整协议和实际设备验收尚未完成。** 初版升级代码已推送；未发布安装包或安装到实际设备。

## 工作副本与基线

- 升级前基线保存在 `dev` / `3a7e678`。当前主目录已切换到 `codex/upgrade-loop-3.14.12`；旧版需要按基线与对应子模块提交在独立副本中恢复。
- 先前隔离目录 `/Volumes/SAMSUNG/APS/newLoop/LoopWorkspace/.upgrade-backups/worktree-3.14.12` 保留在 `9413831` detached HEAD；当前继续开发使用主目录。
- `baseline.json` 记录保存前状态，`baseline-after-snapshot.json` 记录保存后完整 SHA；`final-submodule-revisions.json` 记录升级后的依赖组合。
- `.upgrade-backups/pre-3.14.12/` 保存本地改动归档、全部构建日志与 xcresult。旧版已提交状态及原工作副本仍可用于重新构建。
- `.upgrade-backups/upgrade-git-bundles/` 保存已校验的自包含 Git bundle，含全部 28 个顶层子模块及 1 个嵌套依赖；主仓库 bundle 在报告提交后生成。
- 工作副本本身使用共享对象及 Git worktree，依赖原目录 `.git`；不要单独移动或删除原目录。需要独立恢复时使用 bundle，并按 manifest 核对 SHA。

## 六阶段执行结果

| 阶段 | 结果 | 证据 |
|---|---|---|
| 1 基线保存 | 已备份并提交；旧版全工作区 Debug 构建通过 | baseline-after-snapshot.json、baseline-build-retry.log |
| 2 定制审计 | 已按共同祖先提取 fork 差异，核对插件、资源及配置 | custom-divergence.json、module-migration.json、custom.diff |
| 3 锁定依赖 | 已获取目标标签、21 个官方子模块完整历史及锁文件 | upstream-lock.json、package-lock-comparison.json |
| 4 分层迁移 | 工作区、核心、服务、设备插件及资源已分层提交 | Git 提交历史、COMPATIBILITY.md |
| 5 软件回归 | Debug、真机平台 Release 通过；诊断集 1757 通过、3 跳过、0 失败 | upgrade-final-summary.json；完整入口仍受下述旧协议测试阻断 |
| 6 最终设备验收 | 未执行真实数据、泵、CGM、Watch 和签名覆盖安装验收 | ACCEPTANCE.md；候选版尚不能标记为全面无回归 |

## 版本与功能保留

- 官方 tag `v3.14.12` 对象 `9f1d5cbc688cb5d8011b913c5ed1575796a2961e`，实际 workspace 提交 `913a8254202369d6c54e48f24801d79a7ecfc0dc`。
- Loop 官方基线 `813f07cb18bf0d31c2dbd720b68703e454d9691e`，LoopKit 官方基线 `a7b43f4d8e3cfcafe287c96303be13aff23492cd`。所有官方目标 SHA 均为相应迁移分支祖先。
- annotated tag 对象未签名；不声称完成了 tag 的密码学签名验证。Git 下载后的提交已与 API 锁定值核对。
- 旧版实际打包的 **20 个插件全部保留**，新增 EversenseKitPlugin、MedtrumKitPlugin、OmnipodKitPlugin，总计 23 个。保留 Apex、Embecta、WTScoutRemoteCGM、OmniBLE、OmniKit 插件；Dana 源码与测试保留，但插件与 WTScoutService 插件一样原本停用，本次未启用。
- WTScoutService 源码及测试保留；其服务插件在原 Scheme 中全部构建标志为 NO，本次保持停用，没有擅自开启服务。
- 保留原 Bundle ID、签名 Team 配置、功能开关、整点基础率编辑、胰岛素图标映射；644 个定制翻译值逐项与旧版核对一致。
- 主程序、Watch、Widget、状态及意图扩展的实际产物版本均为 **3.14.12 / 132**。
- 七个原有定制/旧设备模块的生产 Swift 源码没有改变；兼容修复主要为显式构建依赖。核心后台生命周期按新版 SceneDelegate 适配，需纳入设备验收。
- 官方锁文件包含第三方依赖变化，例如 CryptoSwift 1.9.0 → 1.7.1。保留官方版本组合，差异完整记录于 package-lock-comparison.json；不把源码未变等同所有依赖行为均已验证。

## 软件验证结果及边界

| 验证 | 最终结果 |
|---|---|
| 原版全工作区 Debug | 构建通过 |
| 原版剂量数学 | 57 项通过，0 失败 |
| 原版闭环算法 | 1 项通过，0 失败 |
| 升级版全工作区 Debug | 构建通过 |
| 升级版真机平台 Release | 构建通过；无正式签名，不可视为已发布安装包 |
| 五项失败定向复查 | 5 项通过，0 失败 |
| 最终完整诊断集 | 1760 项：1757 通过、3 上游已有跳过、0 失败 |
| 完整 LoopWorkspace 测试入口 | 被已有 Apex / Embecta 测试 API 不匹配阻断，未宣称通过 |

诊断 Scheme 为 `LoopUpgradeVerification`，明确隔离 ApexKitBLETests、EmbectaKitBLETests 两个编译阻塞。原 `LoopWorkspace` 测试入口仍保留这两个目标。缺少对应协议测试向量时，不能更改通信协议或编造预期数据来使其通过；已向用户请求可用资料。

3 个跳过项均来自上游 Omnipod 5 完整消息包装测试，未由本次新增跳过。数据库 Modelv1 / Modelv4 → 当前模型的数据保留测试通过；剂量数学测试定义与旧版一致。

首次诊断执行为 1752 通过、5 失败、3 跳过；完整保留原结果。修复了测试对 12/24 小时显示、本地时区和测试启动耗时的假设，没有修改生产计算或存储查询来迎合断言。V1 迁移首次超过 10 秒预算，定向复查及最终整轮分别在 2.540 秒、1.344 秒通过，原超时预算没有放宽。

失败/无效尝试（零测试筛选、旧独立项目链接问题、未签名宿主缺少 Siri 权限、并发 Xcode build.db 锁竞争、旧测试接口错误）均保留为历史证据，不计为通过。

静态检查包括：目标/基线祖先关系、原配置及各 target Bundle ID、644 个翻译值、28 个工程对象引用、实际打包插件和版本信息，均通过。

## 使用与回退

打开当前主目录中的 `LoopWorkspace.xcworkspace`，构建使用 `LoopWorkspace` Scheme；诊断验证使用上述独立 Scheme。实际命令和原始结果位于日志目录。

本机 Xcode 26.5 已完成上述验证；官方 GitHub 工作流指定 Xcode 27.1。最低要求 **iOS 17.6、watchOS 9.0**，实际设备版本尚待确认。

网络重试使用系统已启用的 `127.0.0.1:7897` 代理，仅对命令传入参数，没有更改全局 Git 或系统代理配置。

`dev` 基线可在独立副本恢复并重新构建旧版；恢复其他副本需同时恢复主仓库和全部子模块 SHA。升级缓存由 Modelv4 迁至 Modelv8，代码回退不等于数据库可降级。实际覆盖安装前，需保留设备数据备份并验证恢复路径；本次没有操作手机数据，不以卸载应用作为默认回退方式。

初版升级代码及依赖已发布到远程升级分支，详见 REMOTE_PUBLICATION.md。协议缺口、真实设备验收与最终安装包发布不包含在“构建通过”的结论中。

## 后续泵接口专项核查

后续检查发现旧 Embecta 插件入口类名拼写与实际编译模块不匹配，先前构建/打包检查没有覆盖该问题。已修正 NSPrincipalClass，并新增两项真实插件动态加载测试，Apex、Embecta 均通过；修正后的真机平台 Release 再次构建通过。

上述 1757 项诊断通过记录属于修正前的批量验证；修正后新增的 2 项接口加载测试单独记录于 pump-plugin-interface-summary.json，不混称为重新跑过全部测试。详情见 PUMP_INTERFACE_REVIEW.md。

最新接口修正的独立备份位于 `.upgrade-backups/upgrade-git-bundles-interface/`；原 `upgrade-git-bundles/` 仍保留上一候选版备份。接口加载完成不代表真实泵输注、重连及后台恢复已验收。

## 后续 Apex 短历史包兼容

根据用户提供的 10 字节真实结束帧，修改 Apex 历史解析与批次完成路径，解决移除 CRC 后只有 8 字节仍按普通记录读取的问题。新增 9 项真实报文回归全部通过，真机平台 Release 再次构建通过。结束标记不会写入历史事件；普通记录的解析保持原结果。

本次是用户明确要求的 Apex 生产逻辑变更，初次升级阶段“旧设备模块生产 Swift 未改变”的描述不适用于此后续补丁。详情见 APEX_SHORT_HISTORY.md。

## 远程发布准备（2026-11-14）

当前主工作目录已切换到升级分支，13 个定制子模块已推送并核验，16 个上游依赖（含嵌套）锁定提交可访问。五个子模块 URL 改为可承载本地修改的 rebelning fork。详见 `REMOTE_PUBLICATION.md` 与 `remote-publication-manifest.json`。

## 后续分阶段心跳适配

Apex、Embecta 已增加显式新版心跳接口、共用调度器及观测日志，默认保留旧通知时机；对时模式为测试配置可选。后台管理器启动与界面启动分离，后台任务增加实际刷新和一次性完成保护。软件检查与实机边界见 STAGED_HEARTBEAT.md。此前批量测试结果不代表这批新代码已重新执行全部测试。

本轮最终软件验证：Release 全工作区通过；诊断集 1769 项中 1766 通过、3 个上游已有跳过、0 失败；独立心跳/启动回归 21 项与 Apex 报文回归 9 项通过。两款泵实际数据源已确认是 Nightscout，默认仅观测，实机验收尚未进行。
