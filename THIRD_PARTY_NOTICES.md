# 第三方组件声明

本仓库的模块**不包含**任何第三方二进制文件，只包含两个 shell 脚本与一份 `module.prop`。
脚本运行时调用的都是设备上已有的系统组件，以及内核导出的 sysfs / procfs 接口。

| 组件 | 出处 | 许可 | 在本项目中的作用 |
|---|---|---|---|
| KernelSU 模块机制 | [tiann/KernelSU](https://github.com/tiann/KernelSU) | GPL-2.0-only | 提供 `service.sh` / `customize.sh` / `uninstall.sh` 的安装与开机执行框架 |
| WALT 调度器 | Qualcomm，见 [PerezChilli/android_kernel_xiaomi_nabu](https://github.com/PerezChilli/android_kernel_xiaomi_nabu) | GPL-2.0-only | 提供 `/proc/sys/kernel/sched_walt_*` 与 cpuset 接口 |
| schedutil | Linux 内核主线 | GPL-2.0-only | 提供 `up_rate_limit_us` / `down_rate_limit_us` |
| toybox | [landley/toybox](https://github.com/landley/toybox) | 0BSD | 设备上的 `sh`、`cat`、`date` 等基础命令 |

## 数值来源

README 中的能效数据来自本人在小米平板 5（nabu）上的实测，测量脚本不随仓库分发：

- 固定工作量：`md5sum` 计算 20 × 256 MB 数据，数据放在 `/dev/shm`（tmpfs）；
- 锁核锁频：`taskset` 十六进制掩码绑定单核 + 写 `scaling_min_freq`/`scaling_max_freq`；
- 功率：1 Hz 采样 `/sys/class/power_supply/battery/current_now` 与 `voltage_now`，乘积积分；
- 计时：`/proc/uptime`（单调时钟，避免系统时钟跳变把耗时算成负数）。

测量方法本身不含任何第三方代码。
