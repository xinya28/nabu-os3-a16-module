# nabu 工具箱 · `nabu_toolbox`

> **AI 声明**：本文档由 AI 智能体（DeepSeek Harness）撰写与维护，可能包含错误、过时或未经复核的内容。
> 文中涉及刷写分区、替换内核、修改系统文件等不可逆操作，执行前请自行核对设备型号与命令，并做好备份；据此操作的风险由操作者承担。

小米平板 5（`nabu`，HyperOS 3 / Android 16）的四合一 KernelSU 模块。原先分属 `sched-tuning`、
`battery-fix`、`adb-enable`、`pen-buttons` 四个模块，现在合并成一个，在管理器的模块页（WebUI）里逐个开关。
那四个模块的分支与 release 已于 2026-12-02 删除（仓库同时从 `nabu-os3-a16-module` 改名为
`nabu-os3-a16-toolbox`），本仓库现在只维护 `nabu_toolbox`。

## 界面

WebUI 采用 Miuix 风格，按功能分区：

- **首页**：四个功能开关 + 运行状态（迁移门限、侧键守护进程、电池 overlay）。
- **调度与核心分配**：迁移门限、rotate_big、升降频限速、cpuset 分配。
- **电池容量显示修正** / **ADB 保活**：各自一页，说明作用与生效时机。
- **触控笔侧键**：时序参数与前/后键六种手势的映射。

开关改动会立即写入配置并调用 `apply.sh`；电池容量修正例外，需重启生效。

## 更新检查

`module.prop` 里的 `updateJson` 指向本仓库的 [`update.json`](update.json)，
管理器可以直接检测新版本并从 Releases 下载。发布新版本时同步更新该文件里的
`version`、`versionCode`、`zipUrl` 与 `CHANGELOG.md`。

## 功能与生效时机

| 开关 | 作用 | 生效时机 |
|---|---|---|
| 调度与核心分配 | 写 `sched_upmigrate/downmigrate`、`sched_walt_rotate_big_tasks`、schedutil 升降频限速、`/dev/cpuset` 的 background / system-background 分配；运行期被 ROM 改回时由看门狗写回 | **即时**；关闭后恢复 ROM 默认值 |
| 电池容量显示修正 | 静态 RRO 把 `framework-res` 的 `power_profile.battery.capacity` 从 1000 修正为 8720 mAh，以 `/product/overlay/BatteryCapacity.apk` 投递 | **重启后**（overlay 只能在 `post-fs-data` 阶段挂载） |
| ADB 保活 | 重启后恢复上次的 USB 调试开关，并持续记录状态 | **重启后**（脚本随开机启动） |
| 触控笔侧键 | Dell PN7522W 前/后侧键的单击、双击、长按映射为按键 / 启动应用 / 执行命令 / 截屏 | **即时**；关闭后结束守护进程 |

侧键需要两个外部前提，缺一不可：内核带侧键固件补丁（见 [nabu-os3-a16](https://github.com/xinya28/nabu-os3-a16) 的 `v1.2.0` 内核或 `pen/` 目录的补丁脚本），
且「完美横屏应用计划」模块里的**（水龙）第三方触控笔管理和二代笔驱动**开关已打开。

## 配置

WebUI 保存时整份重写 `/data/adb/nabu_toolbox/config.conf`，随后立即调用模块内的 `apply.sh`，所以除电池容量修正外都不需要重启。

```ini
sched_enabled=1              # 1=启用 0=关闭
battery_overlay_enabled=1
adb_keep_enabled=1
pen_enabled=1

sched_upmigrate=98           # 迁移门限，ROM 默认 95
sched_downmigrate=90         # ROM 默认 85
sched_rotate_big=0           # ROM 默认 1
sched_up_rate_limit_us=20000 # ROM 默认 0
sched_down_rate_limit_us=30000 # ROM 默认 1000
cpuset_background=0-1        # ROM 默认 0-2
cpuset_system_background=0-2 # ROM 默认 0-3

long_ms=500
double_ms=300
front_single=none
front_double=none
front_long=none
rear_single=none
rear_double=none
rear_long=none
```

侧键动作写法：`none`、`key:BACK`（`KEYCODE_` 之后的部分）、`app:包名`、`cmd:命令`、`shot:`。

关闭「调度」时，脚本会把上表右侧的 ROM 默认值写回去，而不是简单地停止写入。

## 安装

在 KernelSU / BakaSU / ReSukiSU 管理器里刷入 Releases 页面最新的 `nabu_toolbox-<版本号>.zip`，然后重启。

安装时 `customize.sh` 会：

1. 首次安装时导入旧的侧键配置（`/data/adb/pen-buttons/config.conf`）；
2. 给被合并的四个旧模块（`nabu_tuning`、`battery_capacity_fix`、`adb_keep_enabled`、`nabu_pen_buttons`）
   写入 `disable` 标记，**保留目录与数据**，重启后不再加载。

旧模块仍留在 `/data/adb/modules/` 下，删掉对应目录里的 `disable` 文件即可恢复（需同时关掉本模块中重复的功能）。

## 卸载

管理器里删除模块并重启。`uninstall.sh` 会结束守护进程、删除 `/data/adb/nabu_toolbox`，
并把上述四个旧模块的 `disable` 标记去掉，使它们恢复启用。

## 日志

- `/data/local/tmp/nabu_toolbox.log`：`apply.sh`、`service.sh`、看门狗与 `penbtnd` 的输出
- `/data/local/tmp/adb_keep.log`：ADB 保活

## 构建

CI 在 `ubuntu-24.04` 上完成三件事：交叉编译 `src/penbtnd.c`（`gcc-aarch64-linux-gnu`，静态链接）、
用 `aapt2` + `apksigner` 把 `res/xml/power_profile.xml` 打成静态 RRO（输出到 `overlay/BatteryCapacity.apk`）、
打包模块 zip。仓库不提交 `bin/penbtnd`。

`framework-res-stub.apk` 只提供 `resources.arsc`，用于 `aapt2 link -I` 解析 manifest 里的私有框架属性；
它不含代码与图片，也不会被安装。

本地复现（可选）：

```sh
aarch64-linux-gnu-gcc -O2 -static -o bin/penbtnd src/penbtnd.c
```

## 致谢

- [tiann/KernelSU](https://github.com/tiann/KernelSU)：模块机制与 WebUI
- [alpha-liu-01/StylusCtrl](https://github.com/alpha-liu-01/StylusCtrl)、[kaeawc/auto-mobile](https://github.com/kaeawc/auto-mobile)：侧键映射的实现参考
- Qualcomm WALT：`sched_upmigrate` / `sched_downmigrate` 的原始实现
- Android Open Source Project：`aapt2` / `apksigner` / `zipalign`

第三方组件与许可说明见 `THIRD_PARTY_NOTICES.md`。

## 许可

[GPL-2.0-only](LICENSE)。
