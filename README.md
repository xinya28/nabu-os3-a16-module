# 侧键自定义 · `nabu_pen_buttons`

把 Dell PN7522W 触控笔的两个侧键映射成自定义动作：前键 `BTN_STYLUS`、后键 `BTN_STYLUS2`，各支持**单击 / 双击 / 长按**，动作可设为按键、启动应用、执行 shell 命令或截屏。

配置在 KernelSU 管理器的模块页里（WebUI）修改，保存后约 1 秒生效，不需要重启。

## 前置条件

1. **内核必须已经带上笔侧键的固件修复**，否则 `/dev/input/eventX` 上根本不会出现 `BTN_STYLUS`：

   - 使用本仓库 `nabu-os3-a16` 的 `v1.2.0` 及之后的内核（`kernel-src` 已内置补丁），或
   - 使用 `pen/` 里的脚本给现有 boot 镜像打过 25 字节固件补丁。

   确认方法：`getevent -pl /dev/input/event4` 的设备能力里应列出 `BTN_STYLUS` 与 `BTN_STYLUS2`。

2. **在「完美横屏应用计划」模块里打开触控笔相关开关**：模块 → **（水龙）第三方触控笔管理和二代笔驱动** → 打开。
   不打开这一项时，侧键事件不会产生，本模块也就收不到按键——这是实际使用中必须满足的前提。

## 安装

在 KernelSU / BakaSU / ReSukiSU 管理器里刷入 Releases 页面最新的 `nabu_pen_buttons-<版本号>.zip`，或解压到 `/data/adb/modules/nabu_pen_buttons`，然后重启。

重启后守护进程 `penbtnd` 会等 `sys.boot_completed=1` 再启动。

## 配置

打开管理器 → 模块 → 侧键自定义 → 打开 WebUI。

| 字段 | 说明 |
|---|---|
| 前/后 × 单击/双击/长按 | 六种组合各配一个动作 |
| 长按阈值 `long_ms` | 按住超过该时长算长按，默认 500 ms |
| 双击间隔 `double_ms` | 两次按下的最大间隔，默认 300 ms |

动作语法（也可直接编辑 `/data/adb/pen-buttons/config.conf`）：

| 写法 | 作用 |
|---|---|
| `none` | 禁用 |
| `key:BACK` | 注入按键，值为 `KEYCODE_` 之后的部分（`BACK`、`HOME`、`APP_SWITCH`、`MENU`、`ENTER`、`VOLUME_UP`、`VOLUME_DOWN`、`POWER` 等） |
| `app:com.android.settings` | 启动指定包名的应用 |
| `cmd:sh -c '...'` | 以 root 执行命令 |
| `shot:` | 截屏到 `/sdcard/Pictures/Screenshots/` |

默认配置为全部禁用，安装后不会有任何动作，必须先在 WebUI 里设置。

## 行为说明

- 单击动作在**松手后**延迟 `double_ms` 才触发，用来区分双击；双击与长按不受此延迟影响。
- 长按在**松手时**触发（按满 `long_ms` 后再松开）。
- 守护进程只读事件，不抓取（不 grab）设备，因此原有笔触、压感、倾斜数据不受影响，`BTN_STYLUS` 同时仍会送到前台应用。
- 配置文件改动通过 `inotify` 监听，守护进程自动重载，平时不轮询。

## 注意

- **耗电还没有测试**：守护进程平时阻塞在 `poll()` 上，笔不动时不占 CPU，但它对续航的实际影响（尤其长时间连续用笔）尚无实测数据。
- 侧键要工作，前置条件里的两项缺一不可：内核带 25 字节固件补丁，且「完美横屏应用计划」模块中的「（水龙）第三方触控笔管理和二代笔驱动」处于打开状态。

## 日志

`/data/local/tmp/pen_buttons.log`，超过 1 MB 时在下次开机轮转为 `.log.1`。

## 卸载

管理器里删除模块并重启，或在 root shell 里：

```sh
rm -rf /data/adb/modules/nabu_pen_buttons /data/adb/pen-buttons
pkill -f penbtnd
```

## 构建

守护进程是单文件 C 程序，静态链接。**构建在 CI 完成**：`.github/workflows/build.yml` 在 `ubuntu-latest` 上安装
`gcc-aarch64-linux-gnu`，交叉编译 `src/penbtnd.c`，然后打包 zip；打 `v*` 标签时自动发布。仓库不提交二进制，
`bin/penbtnd` 由流水线生成（见 `.gitignore`）。

本地复现（可选，二者择一）：

```sh
# Android NDK（bionic 静态链接，与 CI 产物略有差异）
aarch64-linux-android21-clang -O2 -static -o bin/penbtnd src/penbtnd.c
# 或 gcc 交叉工具链（与 CI 一致）
aarch64-linux-gnu-gcc -O2 -static -o bin/penbtnd src/penbtnd.c
```

## 致谢

- [alpha-liu-01/StylusCtrl](https://github.com/alpha-liu-01/StylusCtrl)："模块 + daemon + 设置界面"这一架构的参考
- [kaeawc/auto-mobile](https://github.com/kaeawc/auto-mobile)：`BTN_STYLUS` / `BTN_STYLUS2` 注入与观测的参考实现
- [tiann/KernelSU](https://github.com/tiann/KernelSU)：模块机制与 WebUI

## 许可

[GPL-2.0-only](LICENSE)。
