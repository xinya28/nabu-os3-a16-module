# 第三方组件与许可声明

本仓库（overlay 源码、KSU 模块脚本、构建流水线）以 **GPL-2.0-only** 发布，全文见 [LICENSE](LICENSE)。

## framework-res-stub.apk

`framework-res-stub.apk` 是从**本机设备**的 `/system/framework/framework-res.apk` 中提取
`resources.arsc` 后制作的存根，只用于 `aapt2 link -I` 解析 framework 私有属性 id。
它不含任何代码与图片，不会被安装、不会写入设备，也不随产物分发使用（仅在构建期作为链接参考）。

`framework-res.apk` 本身是 Android 系统镜像的一部分，版权归小米 / Google 及其授权方所有。

## res/xml/power_profile.xml

基于设备的 `power_profile.xml` 修改而来（仅 `battery.capacity` 一项由 1000 改为 8720）。

## KSU 模块

- [KernelSU](https://github.com/tiann/KernelSU) —— 模块格式与挂载机制（GPL-2.0）
- [Baka-SU/BakaSU](https://github.com/Baka-SU/BakaSU) —— 本机实际使用的 KernelSU 下游实现（GPL-2.0）

## 签名密钥

`keystore/ksu-manager.jks` 是与 `nabu-HyperOS3-A16` 的 KSU 管理器共用的个人项目密钥，
刻意公开以保持签名稳定（内核按证书 size + SHA-256 固定动态管理器）。它只能用于本项目产出的 APK。

## 其他

- Android 是 Google LLC 的商标。本项目与小米、Google、KernelSU 上游维护者均无隶属关系。
- 本项目仅供个人设备研究与自用；修改系统资源可能导致设备异常，风险自负。
