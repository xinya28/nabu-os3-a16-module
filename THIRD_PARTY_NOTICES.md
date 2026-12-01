# 第三方声明

> **AI 声明**：本文档由 AI 智能体（DeepSeek Harness）撰写与维护，可能包含错误、过时或未经复核的内容。
> 文中涉及刷写分区、替换内核、修改系统文件等不可逆操作，执行前请自行核对设备型号与命令，并做好备份；据此操作的风险由操作者承担。

本模块自身代码（`src/penbtnd.c`、`service.sh`、`uninstall.sh`、`webroot/index.html`）为本项目原创，以 GPL-2.0-only 发布。

## 依赖与参考

- [KernelSU](https://github.com/tiann/KernelSU)：模块生命周期（`service.sh` / `post-fs-data.sh`）与 WebUI 的 `ksu.exec` 桥接。本模块不包含其代码。
- [alpha-liu-01/StylusCtrl](https://github.com/alpha-liu-01/StylusCtrl)：采用"模块内置 daemon 处理输入、设置界面与模块分离"的架构思路，仅作设计参考。
- [kaeawc/auto-mobile](https://github.com/kaeawc/auto-mobile)：`BTN_STYLUS` / `BTN_STYLUS2` 事件观测与注入的参考实现，仅作参考。
- Android NDK r29 提供的 `aarch64-linux-android21-clang` 用于交叉编译守护进程；产物为静态链接，不包含运行时依赖。

## 商标

Android 是 Google LLC 的商标；KernelSU 及相关管理器归其各自作者所有。本项目与小米、Google、KernelSU 上游维护者均无隶属关系。
