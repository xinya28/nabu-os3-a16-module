<div align="center">

# nabu-sched-tuning

### 小米平板 5（nabu）的调度与核心分配固化 KSU 模块

![powered by dsh](https://img.shields.io/badge/powered_by-dsh-4D6BFE?style=flat-square&logo=deepseek&logoColor=white)
![device](https://img.shields.io/badge/device-nabu_%2F_Xiaomi_Pad_5-orange?style=flat-square)
![source](https://img.shields.io/badge/source-HyperOS_3_%2F_Android_16-blue?style=flat-square)
![CI](https://img.shields.io/badge/CI-GitHub_Actions-green?style=flat-square)
![license](https://img.shields.io/badge/license-GPL--2.0--only-orange?style=flat-square)

</div>

内核里能固化的调度参数已经编进内核（`nabu-HyperOS3-A16` 的 `kernel` 分支，
`patches/0004-sched-energy-margins.patch`）。但**内核默认值在运行时会被 ROM 覆盖**，
这一点在 2026-11-29 的真机上确认过：

```
/vendor/bin/init.qcom.post_boot.sh:4820:  echo 95 95 > /proc/sys/kernel/sched_upmigrate
/vendor/bin/init.qcom.post_boot.sh:4821:  echo 85 85 > /proc/sys/kernel/sched_downmigrate
```

也就是说，即使内核编译进去的是 98/90，开机后读到的仍是 95/85。此外 perf HAL 也把该节点
列入可调资源（`/vendor/etc/perf/commonresourceconfigs.xml`，minor opcode `0x7`），
运行期还可能再改。本模块在 `sys.boot_completed=1` 之后写入，晚于 vendor 脚本，因此能盖住它。

模块 id：`nabu_tuning`，版本 `1.0.0`（versionCode 1）。

## 数值从哪来

同一台设备上做的能效测量：固定工作量（20 × 256 MB 数据做 md5，数据放在 tmpfs 内存盘），
每个工况锁频并 `taskset` 绑定单核，用 `current_now`/`voltage_now` 每秒采样积分功率，
扣掉亮屏空闲基线。

| 工况 | 频率 | 吞吐 | 相对空闲净增电流 | 每 GB 耗电 |
|---|---|---|---|---|
| 小核 CPU0 | 1785 MHz | 182 MB/s | +35 mA | 0.85 J |
| 大核 CPU4-6 | 1805 MHz | 262 MB/s | +117 mA | 1.97 J |
| 大核 CPU4-6 | 2419 MHz | 347 MB/s | +169 mA | 2.16 J |

结论：**小核每单位工作约大核的 1/2.5**；大核提频到 2.4 GHz 只快 29%，功耗却高 45%。
所以中等负载不该随便上大核，后台任务更不该占大核。

> 说明：md5 是串行依赖链，天然偏向小核（大核的宽度优势用不上），真实混合负载下大核会好看
> 一些，但小核更省电这个排序不会变。`current_now` 有 ±50 mA 噪声，绝对值的误差约 ±20%。

## 它改了什么

| 参数 | ROM 启动后的值 | 本模块写入 | 理由 |
|---|---|---|---|
| `sched_upmigrate` | 95 | 98 | 更难上迁移，中等负载留小核 |
| `sched_downmigrate` | 85 | 90 | 更早回落小核 |
| `sched_walt_rotate_big_tasks` | 1 | 0 | 不把重负载在三个大核间轮转，保住 cache 局部性 |
| schedutil `up_rate_limit_us` | 0 | 20000 | 抑制频率抖动 |
| schedutil `down_rate_limit_us` | 1000 | 30000 | 同上 |
| `/dev/cpuset/background/cpus` | 0-2 | 0-1 | 后台任务压到两颗小核 |
| `/dev/cpuset/system-background/cpus` | 0-3 | 0-2 | 系统常驻服务让出一颗小核给前台 |

已刷入带 `0004` 补丁的内核时，前两项的**内核默认值**本来就是 98/90（可直接扫描镜像常量确认），
但开机后会被上述 vendor 脚本改成 95/85 —— 本模块的意义就是在这个覆盖之后再把值写回去。
没刷内核的老设备同样能拿到效果。

## 工作原理

`service.sh` 由 KernelSU / BakaSU 在开机 `late_start` 阶段启动：

1. 轮询 `getprop sys.boot_completed` 直到为 `1`（最多等 2 分钟），避免被 init 稍后的写入覆盖；
2. 应用上表的全部参数；
3. 等 20 秒再应用一遍 —— ActivityManager 拉起常驻进程期间 cpuset 可能被重设；
4. 把实际读回的值写进日志。

日志：`/data/adb/nabu_tuning.log`，每次开机重写。

## 安装

前置条件：设备已用 KernelSU（BakaSU / ReSukiSU 系）取得 root，内核支持模块。

1. 从 [Releases](https://github.com/xinya28/nabu-sched-tuning/releases) 下载
   `nabu_tuning-1.0.0.zip`；
2. 在 KSU 管理器里刷入该 zip（或解压到 `/data/adb/modules/nabu_tuning`）；
3. 重启。

## 验证

```sh
# 模块是否启用
su -c '/data/adb/ksu/bin/ksud module list | grep -A1 nabu_tuning'
# 日志（含每个参数读回值）
su -c 'cat /data/adb/nabu_tuning.log'
# cpuset 分配
su -c 'cat /dev/cpuset/background/cpus /dev/cpuset/system-background/cpus'
```

正常输出应包含 `upmigrate = 98 98`、`rotate_big = 0`、`background 0-1`、`0-2`。

## 卸载与回滚

在 KSU 管理器里删除模块（或 `rm -rf /data/adb/modules/nabu_tuning`）后重启即可。
模块只写运行时参数，不做任何持久化改动，删除后所有值回到 ROM 默认，无需额外恢复。

## 构建

`.github/workflows/build-module.yml`：

- 触发：`workflow_dispatch`、push 到 `main`、push `v*` 标签；
- 独立 concurrency group `sched-tuning`（`cancel-in-progress: false`），与内核构建互不影响；
- 步骤：校验 `module.prop` 字段 → `sh -n` 检查所有脚本 → 以**模块根目录**结构打包 zip
  （`module.prop` 必须在 zip 根，KSU 才能识别）→ 生成 sha256 → 上传 artifact；
- push `v*` 标签时自动创建 Release 并附上 zip 与校验和。

## 注意

- 这些参数都只在**本次开机**有效；模块没启用、被删除或脚本执行失败时，重启即回到 ROM 默认值。
- 改 cpuset 会改变后台任务可用的核数：极端情况下（后台跑 dex2oat、安装大应用）后台任务会比
  默认慢一点。这是用"少用核"换"少耗电"的取舍，不是 bug。
- 不要同时用其他模块/脚本写同样的 sysfs 节点，否则谁最后写谁赢。

## 许可

以 **GPL-2.0-only** 发布，全文见 [LICENSE](LICENSE)；第三方组件见
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

## 相关仓库

- [nabu-HyperOS3-A16](https://github.com/xinya28/nabu-HyperOS3-A16) —— 同设备的内核构建与管理器配方
- [nabu-battery-fix](https://github.com/xinya28/nabu-battery-fix) —— 同设备的电池容量显示修正
- [nabu-adb-enable](https://github.com/xinya28/nabu-adb-enable) —— 同设备的 ADB 常驻开启

## 鸣谢

- [KernelSU](https://github.com/tiann/KernelSU) —— 模块机制与 `service.sh` 生命周期
- [ReSukiSU](https://github.com/ReSukiSU/ReSukiSU) / BakaSU —— 本机所用内核态 root 实现
- [PerezChilli/android_kernel_xiaomi_nabu](https://github.com/PerezChilli/android_kernel_xiaomi_nabu) —— nabu 开源内核树
- [Qualcomm WALT](https://source.codeaurora.org/) —— sched 迁移门限与 rotate_big_tasks 的原始实现

## 免责声明

修改系统设置与安装模块存在风险。本项目仅供个人研究与自用，与小米、Google、KernelSU 上游维护者均无隶属关系。
