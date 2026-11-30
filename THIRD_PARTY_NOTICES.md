# 第三方组件与许可声明

本仓库（KSU 模块脚本与打包流水线）以 **GPL-2.0-only** 发布，全文见 [LICENSE](LICENSE)。

该模块及其脚本取自作者本人在小米平板 5（nabu）上的实际使用版本，无第三方源代码引入。

## 依赖组件

| 项目 | 许可 | 用途 |
|---|---|---|
| [KernelSU](https://github.com/tiann/KernelSU) | GPL-2.0 | 模块格式、`service.sh` / `customize.sh` / `uninstall.sh` 钩子 |
| [Baka-SU/BakaSU](https://github.com/Baka-SU/BakaSU) | GPL-2.0 | 本机实际使用的 KernelSU 下游实现（uapi 6，非 GKI） |

## 其他

- Android 是 Google LLC 的商标。本项目与小米、Google、KernelSU 上游维护者均无隶属关系。
- 本项目仅供个人设备研究与自用；修改系统调试开关可能导致无法通过 ADB 连回设备，风险自负。
