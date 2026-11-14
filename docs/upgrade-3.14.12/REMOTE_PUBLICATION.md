# 升级分支远程发布

2026-11-14：当前主工作目录已切换到 `codex/upgrade-loop-3.14.12`。先前隔离升级工作区保留在提交 `9413831`（detached HEAD），原 `dev` 分支仍保留升级前基线。

主仓库发布目标：`https://github.com/rebelning/LoopWorkspace` 的 `codex/upgrade-loop-3.14.12`。

## 子模块发布核验

- 13 个包含本地提交的子模块已推送至 rebelning 账号仓库的同名升级分支，每个远程分支的 SHA 均通过 `git ls-remote` 与本地 HEAD 核对一致。
- 15 个保持上游版本的子模块及 1 个嵌套子模块已通过 GitHub commit API 核验锁定提交可访问。
- 全部 29 个递归子模块的检出提交与主仓库锁定提交一致。详细 URL、SHA 和核验方式见 `remote-publication-manifest.json`。

为使远程克隆能够获取本地修改，`.gitmodules` 中 NightscoutService、TrueTime.swift、OmniBLE、OmniKit、DanaKit 改为 rebelning 账号下的 fork。GitHub 将 OmniBLE 的 fork 请求关联到已有的 `rebelning/ApexBLE`，因此 OmniBLE 的 URL 使用该仓库；其升级分支保存 OmniBLE 本次锁定提交。未强制覆盖分支，未合并到默认分支。

## 拉取

```sh
git clone --recurse-submodules --branch codex/upgrade-loop-3.14.12 https://github.com/rebelning/LoopWorkspace.git
```

已有克隆切换后执行：

```sh
git submodule sync --recursive
git submodule update --init --recursive
```

本次发布准备仅修改子模块远程地址与核验文档，没有再次修改生产 Swift 源码；此前的报文回归和 Release 构建结果见 `APEX_SHORT_HISTORY.md`。

## 后续后台与心跳适配

Loop、LoopKit、ApexKitBLE、EmbectaKitBLE 的后续适配提交已推送至同名升级分支并重新核对远程 SHA；remote-publication-manifest.json 已同步当前依赖。后台与心跳分阶段的验证结果及默认观测策略见 STAGED_HEARTBEAT.md。
