# 更新记录

## v1.0.3

- 互斥锁记录持有者 pid：进程被杀后不会留下死锁（否则所有开关会静默失效）。
- 发现重复的 `penbtnd` 时自动清理并只保留一个。

## v1.0.2

- `apply.sh` 加互斥锁：WebUI 保存与 `service.sh` 监督循环并发调用时不再拉起重复的
  `penbtnd` / `adb_keep.sh`（重复守护进程会导致侧键动作被触发两次）。

## v1.0.1

- **WebUI 重做**：改为 Miuix 风格，首页只放四个功能开关与运行状态；调度参数、电池容量说明、
  ADB 保活说明、侧键映射各自独立成页，不再堆在一起。
- **支持管理器内检查更新**：`module.prop` 增加 `updateJson`，指向本仓库的 `update.json`。
- 修复守护进程判活在 toybox 下误匹配自身的问题（改用 `ps` + 自排除匹配）。

## v1.0.0

- 首个版本：把 `sched-tuning`、`battery-fix`、`adb-enable`、`pen-buttons` 四个模块合并为
  `nabu_toolbox`，用 WebUI 里的四个开关分别控制。
- 安装时自动停用旧模块（保留数据），卸载时恢复；自动导入旧的侧键配置。
