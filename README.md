<div align="center">

# nabu-adb-enable

### 小米平板 5（nabu）的 ADB 常驻开启 KSU 模块

![powered by dsh](https://img.shields.io/badge/powered_by-dsh-4D6BFE?style=flat-square&logo=deepseek&logoColor=white)
![device](https://img.shields.io/badge/device-nabu_%2F_Xiaomi_Pad_5-orange?style=flat-square)
![source](https://img.shields.io/badge/source-HyperOS_3_%2F_Android_16-blue?style=flat-square)
![CI](https://img.shields.io/badge/CI-GitHub_Actions-green?style=flat-square)
![license](https://img.shields.io/badge/license-GPL--2.0--only-orange?style=flat-square)

</div>

小米平板 5（nabu）跑移植版 HyperOS 3 / Android 16 时，**每次重启都会把"USB 调试"开关关掉**，
插线连电脑要重新进开发者选项打开，很烦。本模块在开机完成后把**上次的开关状态**恢复回去，
并在启动后的一段时间内反复确认，防止 ROM 稍后又把它重置。

模块 id：`adb_keep_enabled`，版本 `1.0.0`（versionCode 1）。

## 工作原理

`service.sh` 由 KernelSU 在开机时启动，流程是：

1. 轮询 `getprop sys.boot_completed` 直到为 `1`（最多等 3 分钟），再等 5 秒；
2. 读状态文件 `/data/adb/adb_keep_enabled.state`（`0`=上次关闭，`1`=上次开启，缺失按 `1` 处理）；
3. 应用状态：`settings put global development_settings_enabled 1` 和
   `settings put global adb_enabled <0|1>`；需要打开时若 `sys.usb.config` 不含 `adb`，
   再补 `persist.sys.usb.config=adb`、`sys.usb.config=mtp,adb` 并 `ctl.start adbd`；
4. 之后 9 轮、每轮间隔 10 秒重复应用并核对 `adb_enabled`，连续两轮一致就提前退出；
5. 此后每 30 秒把当前 `adb_enabled` 写回状态文件，供下次开机恢复。

日志：`/data/local/tmp/adb_keep.log`（用 `adb shell su -c 'tail -n 50 /data/local/tmp/adb_keep.log'` 查看）。

## 安装

前置条件：设备已用 KernelSU（BakaSU / ReSukiSU 系）取得 root，内核支持模块。

1. 从 [Releases](https://github.com/xinya28/nabu-adb-enable/releases) 下载
   `adb_keep_enabled-1.0.0.zip`；
2. 在 KSU 管理器里刷入该 zip（或解压到 `/data/adb/modules/adb_keep_enabled`）；
3. 重启。

模块目录与你设备上原来那份完全一致（`module.prop` + `service.sh`），另加了
`customize.sh`（安装时补执行权限）与 `uninstall.sh`（卸载时清理状态文件和日志）。

## 验证

```sh
# 模块是否启用
su -c 'ls /data/adb/modules/adb_keep_enabled'
# 开关状态（1 = 已开启）
su -c 'settings get global adb_enabled'
# 模块日志
su -c 'tail -n 30 /data/local/tmp/adb_keep.log'
```

## 卸载与回滚

在 KSU 管理器里删除模块（或 `rm -rf /data/adb/modules/adb_keep_enabled`）后重启即可，
`uninstall.sh` 会顺带清掉 `/data/adb/adb_keep_enabled.state` 与日志。

## 构建

`.github/workflows/build-adb-enable.yml`：

- 触发：`workflow_dispatch`、push 到 `main`、push `v*` 标签；
- 独立 concurrency group `adb-enable`（`cancel-in-progress: false`），与内核构建互不影响；
- 步骤：校验 `module.prop` 字段 → `sh -n` 检查所有脚本 → 以**模块根目录**结构打包 zip
  （`module.prop` 必须在 zip 根，KSU 才能识别）→ 生成 sha256 → 上传 artifact；
- push `v*` 标签时用 `gh release create` 自动创建 Release 并附上 zip 与校验和。

## 注意

- 本模块只翻转系统的 USB 调试**开关**，不添加任何 ADB 授权公钥；如果电脑是第一次连接，
  手机上的"允许 USB 调试"弹窗仍需手动确认一次（授权结果由 `adb_keys` 保存）。
- 状态文件记录的是**最后一次**的开关状态：如果你主动关掉 USB 调试后立刻重启，
  模块会尊重这个"关闭"状态，不会强行打开。
- 需要 root 才能写 `settings` 全局项，因此本模块只在已 root 的设备上有意义。

## 许可

以 **GPL-2.0-only** 发布，全文见 [LICENSE](LICENSE)；第三方组件见
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

## 相关仓库

- [nabu-HyperOS3-A16](https://github.com/xinya28/nabu-HyperOS3-A16) —— 同设备的内核构建与管理器配方
- [nabu-battery-fix](https://github.com/xinya28/nabu-battery-fix) —— 同设备的电池容量显示修正

## 免责声明

修改系统设置与安装模块存在风险。本项目仅供个人研究与自用，与小米、Google、KernelSU 上游维护者均无隶属关系。
