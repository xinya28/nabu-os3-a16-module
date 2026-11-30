<div align="center">

# nabu-battery-fix

### 小米平板 5（nabu）HyperOS 3 / Android 16 的电池容量显示修正

![powered by dsh](https://img.shields.io/badge/powered_by-dsh-4D6BFE?style=flat-square&logo=deepseek&logoColor=white)
![device](https://img.shields.io/badge/device-nabu_%2F_Xiaomi_Pad_5-orange?style=flat-square)
![source](https://img.shields.io/badge/source-HyperOS_3_%2F_Android_16-blue?style=flat-square)
![CI](https://img.shields.io/badge/CI-GitHub_Actions-green?style=flat-square)
![license](https://img.shields.io/badge/license-GPL--2.0--only-orange?style=flat-square)

</div>

小米平板 5（nabu）跑移植版 HyperOS 3 / Android 16 时，系统会把电池容量报成 **1000 mAh**：
`framework-res.apk` 里带的是 AOSP 默认的 power profile。

```
res/xml/power_profile.xml: <item name="battery.capacity">1000</item>
```

真实电芯是 **8720 mAh**（`charge_full_design = 8,720,000 µAh`，约 5% / 天待机电流对应的容量）。
本仓库针对这一个 XML 资源构建**静态 runtime resource overlay（RRO）**，并打进一个 KSU 模块，
`framework-res.apk` 本体不做任何替换、打补丁或 bind mount。

## 产物

| 文件 | 说明 |
|---|---|
| `BatteryCapacity.apk` | 静态 RRO，`targetPackage="android"`、`isStatic="true"`、`hasCode="false"` |
| `battery_capacity_fix-1.0.zip` | KSU 模块，内含上面的 APK 与挂载脚本 |
| `sha256sums.txt` | 上述两个文件的校验和 |

## 目录结构

| 路径 | 用途 |
|---|---|
| `res/xml/power_profile.xml` | 设备 power profile，仅 `battery.capacity` 改为 8720 |
| `AndroidManifest.xml` | RRO 清单：`targetPackage="android"`、`isStatic="true"`、`hasCode="false"` |
| `framework-res-stub.apk` | 2 MB 的 `resources.arsc`-only 存根，仅作 `aapt2 -I` |
| `module/` | KSU 模块载荷（`module.prop`、`customize.sh`、`post-fs-data.sh`、`skip_mount`） |
| `keystore/ksu-manager.jks` | 固定签名密钥库（公开的个人项目密钥，仅用于本项目 APK） |
| `.github/workflows/build-battery-overlay.yml` | 构建 / 签名 / 打包流水线 |

## 为什么需要存根 APK

`<overlay android:targetPackage=... android:isStatic=...>` 用的是 framework 私有属性
（`0x01010021`、`0x0101055a`），不在公开的 `android.jar` 里。如果拿
`platforms/android-XX/android.jar` 去链接，`<overlay>` 标签会丢掉可用的属性 id，
PackageManager 会**静默忽略**这个 overlay。存根就是设备自己的资源表，里面才有这些属性。

## 为什么 post-fs-data.sh 要挂 /product/overlay

ROM 没有 `/system/overlay`，而 KernelSU 的模块挂载无法在只读的 `/system` 上新建顶层目录。
`/product/overlay` 存在、会被 PackageManager 当作 preload overlay 目录扫描，本身又是挂载点，
所以模块在它上面叠一层只读 overlayfs：

```
mount -t overlay overlay -o lowerdir=$MODDIR/overlay:/product/overlay /product/overlay
```

ROM 自带的 overlay 留在下层继续生效，只额外加入 `BatteryCapacity.apk`。这一步在
`system_server` 启动之前完成。

## 为什么不能 `pm install`

直接安装 APK 会失败，而且是设计如此：

```
INSTALL_FAILED_INTERNAL_ERROR: Overlay com.nabu.batterycap and target android
signed with different certificates, and the overlay lacks
<overlay android:targetName>
```

`InstallPackageHelper.assertOverlayIsValid` 只对**非 preload** 的 overlay 做证书校验；
放在系统分区、被当作 preload overlay 的包会跳过该校验，所以走模块路径可行，用户安装不可行。

## 安装

1. 从 [Releases](https://github.com/xinya28/nabu-battery-fix/releases) 下载
   `battery_capacity_fix-1.0.zip`（同一文件也作为 Actions artifact 保留 30 天）。
2. 在 KSU 管理器里刷入该 zip，或解压到 `/data/adb/modules/battery_capacity_fix` 后重启。
3. 重启后查看设置里的电池容量应为 8720 mAh。

## 回滚

删除 `/data/adb/modules/battery_capacity_fix` 并重启：overlayfs 挂载随模块消失，
`/product/overlay` 回到 ROM 原始内容，容量显示恢复为 1000 mAh。

## 构建

`.github/workflows/build-battery-overlay.yml`，`workflow_dispatch` 或 push 到 `main` 触发，
独立的 concurrency group `battery-overlay`（`cancel-in-progress: false`）。流程：

1. 找到 runner 上最新的 Android build-tools（`aapt2` / `apksigner` / `zipalign`）；
2. 校验 `power_profile.xml` 的容量值、清单的 `targetPackage` / `isStatic`；
3. `aapt2 compile` + `aapt2 link`（`-I framework-res-stub.apk`）；
4. `zipalign` 后仅用 **v2** 签名（ROM 的 overlay 加载不依赖 v1，v1 反而会干扰其他流程）；
5. 校验签名方案与资源表，打进 KSU 模块 zip，上传 artifact。

单次构建约 2-4 分钟。

## 许可

以 **GPL-2.0-only** 发布，全文见 [LICENSE](LICENSE)；第三方组件与存根来源见
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

## 相关仓库

- [nabu-HyperOS3-A16](https://github.com/xinya28/nabu-HyperOS3-A16) —— 同设备的内核构建与管理器配方
- [nabu-adb-enable](https://github.com/xinya28/nabu-adb-enable) —— 同设备的 ADB 常驻开启模块

## 免责声明

修改系统资源与安装模块存在风险。本项目仅供个人研究与自用，与小米、Google 均无隶属关系。
