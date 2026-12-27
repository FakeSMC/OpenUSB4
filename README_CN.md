<h1 align="center">OpenUSB4</h1>

<p align="center"><b>Intel 集成雷电 3 / 雷电 4 / USB4 的 macOS 原生驱动</b><br>macOS 15 Sequoia &amp; 26 Tahoe · 40 Gb/s PCIe 隧道 · 原生雷雳网桥 · S0ix 深度休眠 · Intel NUC8 与 11 代至酷睿 Ultra</p>

<p align="center"><a href="https://github.com/yuanshuai2017/OpenUSB4/releases/latest"><img src="https://img.shields.io/github/v/release/yuanshuai2017/OpenUSB4?label=release"></a> <img src="https://img.shields.io/badge/macOS-15%20%26%2026-blue"> <img src="https://img.shields.io/badge/arch-x86__64-lightgrey"> <img src="https://img.shields.io/badge/license-BSD--3--Clause-green"></p>

<p align="center"><a href="README.md">English</a></p>

如果对你有帮助，欢迎在 [GitHub](https://github.com/yuanshuai2017/OpenUSB4) 点个 ⭐ Star，让更多用户看到。

---

OpenUSB4 是面向 Intel 集成雷电 3 / 雷电 4 / USB4 控制器的 macOS 原生内核驱动，同时支持软件连接管理器（SW CM）与固件 ICM 模式（含 NUC8 的 Alpine Ridge ICM）。在 SW CM 与 Tiger Lake ICM 平台上无需修改 DSDT 或 `SSDT-XOSI`，自动接管控制权、建立 40 Gb/s 双通道 PCIe 隧道、在「系统信息」原生显示雷雳总线，并自动注册原生「雷雳网桥 (`bridge0`)」。

**NUC8（Alpine Ridge 雷电 3 ICM）例外**：该机未插线时控制器被 power gate，必须在 PCI 枚举前通过少量 OpenCore ACPI 补丁完成强制加电与 OEM `OSUP` 寄存器握手。完整、已实机验证的配置见 [Models/NUC8/README_CN.md](Models/NUC8/README_CN.md)（英文版：[Models/NUC8/README.md](Models/NUC8/README.md)）。

## 功能

| 功能 | 适用平台 | 状态 |
| --- | --- | --- |
| 40 Gb/s 双通道绑定与双向 PCIe 隧道（NVMe 硬盘盒、扩展坞等） | SW CM（12 代 ～ 酷睿 Ultra） | ✅ 可用 |
| 热插拔、双口换插、冷启动 / 重启免拔插 | SW CM | ✅ 可用 |
| 不接设备识别雷电芯片、冷启动、热插拔、睡眠唤醒、Type-C 硬盘/扩展坞/DP 视频输出与 `bridge0` 网桥（`0.5 ms`，iperf3 4 路发送 16.2 G/S / 接收 19.1 G/S） | NUC8 Alpine Ridge ICM（需配套 [ACPI 补丁](Models/NUC8/README_CN.md)） | ✅ 可用 |
| 原生「系统信息 → 雷雳/USB4」显示（`SPThunderboltDataType`） | SW CM & ICM | ✅ 可用 |
| 纯 MSI 事件驱动零冗余中断 & S0ix 深度睡眠唤醒（`D3hot` + `TDM0._PS3` + TRP LTR 清理） | Lunar Lake / SW CM | ✅ 可用 |
| 原生「雷雳网桥 (`bridge0`)」（64 KB IPv4 TSO + `TBNET_E2E` 硬件流控） | Tiger Lake ICM | ✅ 可用 |
| 原生「雷雳网桥 (`bridge0`)」（SW CM XDomain + 双向 DMA Hop 隧道） | SW CM（12 代 ～ 酷睿 Ultra） | 🧪 实验性 — 单机 `bridge0` 已验，欢迎双机直连实测 |
| USB4 内部 DisplayPort 隧道（注：Type-C DP Alt Mode 走独立物理通道不受影响） | 全部 | ⏳ 暂未实现 |
| 多级菊花链（`Depth >= 2`） | 全部 | ⏳ 暂未实现 |

**40 Gb/s 链路 · 1802 MB/s 外置 NVMe 读取 · 18.3 Gbps 雷雳网桥 · 99.7% S0ix `SLP_S0`**

实测环境：H3C MegaBook 14（Lunar Lake 酷睿 Ultra 5 228V、macOS 26.7.3、`ASM2464PD` + 128 GB OEM SK hynix 盘、`S0ixStandby`）与 Tiger Lake ICM（`9a1b`/`9a1d`、macOS 15.8.2）经原生 `bridge0` 直连 M4 Mac mini。

<p align="center">
  <img width="820" alt="系统信息 雷雳/USB4" src="https://github.com/user-attachments/assets/d7ca8cf9-f2ee-4108-bafa-255f9c9306ad" />
  <br>
  <img width="517" alt="PCIe NVMe 8.0 GT/s x4" src="https://github.com/user-attachments/assets/9d1fddd7-812f-4eca-bfff-21cde795149a" />
</p>

## 支持的控制器

| 平台代际 | NHI PCI ID（`8086:xxxx`） | 对应雷电根端口（TRP） | 验证状态 |
| --- | --- | --- | --- |
| **Intel NUC8**（Bean Canyon / Hades Canyon，Alpine Ridge C 雷电 3 ICM） | `15d9`（JHL6340 2C）、`15d2`（JHL6540 4C） | `15da`、`15d3` | ✅ 已实机验证（`15d9`，NUC8i5BEK ↔ Mac mini M4 雷雳网桥；不接设备识别芯片、无弹出 USB 控制器菜单、冷启动、热插拔、睡眠唤醒、Type-C 硬盘/扩展坞/DP 视频输出均正常，需 [NUC8 ACPI 补丁](Models/NUC8/README_CN.md)） |
| **Lunar Lake-M**（酷睿 Ultra 200V） | `a833`、`a834` | `a84e`、`a84f`、`a860`、`a837` | ✅ 已实机验证（`a833`，macOS 26.7.3） |
| **Arrow Lake-S/H & Meteor Lake-P/H** | `7ec2`、`7ec3` | `7ec4`、`7ec5`、`7ec6`、`7ec7` | ✅ 已实机验证（`7ec2`，Z890，macOS 15.8.1） |
| **Alder Lake**（12 代） | `463e`、`466d` | `466e`、`463f`、`462f`、`461f` | ✅ 已实机验证（`463e`，i7-12700H，macOS 26.7.3） |
| **Tiger Lake**（11 代 UP3/UP4/H） | `9a1b`、`9a1d`、`9a1f`、`9a21` | `9a23`～`9a29`、`9a2b`～`9a31` | ✅ 已实机验证（`9a1b`/`9a1d` PR #4；`9a1f` Issue #5，ICM + `bridge0`） |
| **Meteor Lake-M** | `7eb2` | `7eb4`、`7eb5` | 🧪 已内置（待实机反馈） |
| **Raptor Lake**（13/14 代） | `a73e`、`a76d` | `a76e`、`a73f`、`a72f`、`a71f` | 🧪 已内置（待实机反馈） |
| **Panther Lake-M/P**（酷睿 Ultra 3 代） | `e333`、`e334`、`e433`、`e434` | `e34e`/`e34f`/`e360`/`e337`、`e44e`/`e44f`/`e460`/`e437` | 🧪 已内置（待实机反馈） |

暂不支持：**10 代 Ice Lake**（`8a17`/`8a0d`，苹果原生 `IOThunderboltFamily.kext` 已支持，主动排除以免冲突）以及**其他独立雷电芯片**（Alpine Ridge 非 NUC8 ID、Titan Ridge、Maple Ridge `1137`/`1134`）。NUC8 板载 Alpine Ridge C 已按 Linux `icm_ar_ops` 协议单独适配（FR/AR 版 ICM 消息 + 无 ICL VSEC 电源寄存器）。

## 安装

1. 在 [Releases](https://github.com/yuanshuai2017/OpenUSB4/releases) 下载 `OpenUSB4.kext`（或自行编译）。
2. 复制到 `EFI/OC/Kexts/`，并在 `EFI/OC/config.plist` 的 `Kernel → Add` 中添加启用（从旧版 `LNLUSB4.kext` 升级请直接替换旧条目）。
3. **不要**安装到 `/Library/Extensions`，也不要用 `kmutil load` 写入 AuxKC。
4. 保留一份可启动的 EFI 备份；安装前可用 `kextstat | grep IOThunderbolt` 确认系统未加载官方 `IOThunderboltFamily.kext`（避免类名冲突）。本驱动 `IOProbeScore=1000` 可在 `0x15xx` 上优先于 `AppleThunderboltNHI` 胜出。
5. **仅 NUC8 需要**：按 [Models/NUC8/README_CN.md](Models/NUC8/README_CN.md)（英文版：[Models/NUC8/README.md](Models/NUC8/README.md)）应用配套 ACPI 补丁与 OpenCore 配置；Tiger Lake 及更新平台无需此步骤。

### 启动参数

| 参数 | 作用 |
| --- | --- |
| `-openusb4_off` | 应急关闭开关，完全跳过驱动加载（同时兼容旧参数 `-lnlusb4_off`）。 |
| `-openusb4_nonet` | 仅关闭雷雳网桥（`bridge0`）虚拟网卡，保留 USB4 PCIe 隧道功能。 |
| `-openusb4_noe2e` | 关闭 ThunderboltIP 接收环的 NHI 硬件端到端流控（`TBNET_E2E`，默认开启）。 |

## 已知说明

- **NUC8 / Alpine Ridge 雷电 3 ICM**：建议 BIOS 中关闭「Thunderbolt BIOS Assist Mode」并将安全级别设为 `No Security` / `Legacy`，以便 ICM 固件自动放行设备（驱动会发送 `NHI_MAILBOX_ALLOW_ALL_DEVS`）。该机板载控制器默认被 power gate；强加电后 PCI 侧仍为 `0xFFFFFFFF`（cloaked），必须再完成 OEM `OSUP` 寄存器握手才会暴露 `8086:15d9`。[NUC8 ACPI 补丁](Models/NUC8/README_CN.md) 在 `RP05._INI` 中执行 `TBFP(One,One)` + `TINI/OSUP`；驱动则在运行时清除整棵 RP05 子树的 `IOPCIEjectable`（来源于 PCIe Slot Capabilities，而非 `_RMV`），消除「推出 USB 控制器」菜单。S0 期间强制上电常驻（空闲静态功耗增加约 1–2 W）：Linux 与 Windows 的 AR 驱动均无对应的动态 RTD3/D3 路径，关闭强加电会导致反复热插拔及 Type-C USB3 失效。链路上限 `20 Gb/s`（双通道 10 Gb/s/lane）；带线冷启动时驱动按 Linux `icm_firmware_init()` 做一次 `PHY_PORT_CS1` 重训以重建 XDomain 数据通道。已验证：不接雷电设备识别芯片、无「推出/关闭 USB 控制器」菜单、冷启动、热插拔、睡眠唤醒、Type-C 硬盘/扩展坞/DP 视频输出、原生雷雳网桥（延迟 `0.5 ms`，`iperf3` 4 路并发发送 `16.2 G/S` / 接收 `19.1 G/S`）。未测试：雷电移动硬盘盒、外接雷电显卡坞。ACPI 补丁全部以 `_OSI("Darwin")` 守卫，经 OpenCore 引导 Windows 时保持原厂 ACPI 行为。
- **Tiger Lake ICM 首次建链空闲延迟**：11 代 Tiger Lake（ICM 固件模式）开机后首次连接雷雳网络，空闲单包 `ping` 约 `5.5 ms`（0% 丢包，有并发流量时约 `0.4 ms` / 满速 `18.3 Gbps`）；物理拔插一次雷电线后空闲延迟稳定在 `~0.5 ms`。12 代及以上 SW CM 平台无此现象。
- **NullMoth NVIDIA 驱动兼容**：若独显使用 NullMoth 且与雷电口同属 `PC00`，热插拔或唤醒触发 `IOPCIFamily` 重配置桥时可能导致显卡 CE 超时挂死，上游跟踪见 [nullmoth/nvidia-macos-driver#769](https://github.com/nullmoth/nvidia-macos-driver/issues/769)。
- **菜单栏 ExpressCard 图标**：在 NUC8 以外的平台上，外置 NVMe 走原生热插拔 PCIe 根端口，macOS 自动显示安全弹出图标属正常现象；按住 `⌘` 拖出菜单栏即可隐藏。

## 反馈问题

提交 [GitHub Issue](https://github.com/yuanshuai2017/OpenUSB4/issues) 时请附上 CPU / 主板型号、macOS 版本、外接设备，以及以下两条命令的输出：

```sh
ioreg -l -w0 -c OpenUSB4 | grep -E "Stage|Probe"
system_profiler SPThunderboltDataType
```

## 编译

需要安装 Xcode Command Line Tools（含 `Kernel.framework`）。默认 `MACOS_MIN=15.5`（兼容 macOS 15 Sequoia 与 macOS 26 Tahoe，也可按需执行 `make MACOS_MIN=26.5`）。

```sh
make clean && make
```

产物位于 `build/OpenUSB4.kext`。如需扩展新的 Intel 集成控制器，只需在 `Info.plist`（`IOPCIMatch`）和 [USB4Regs.hpp](USB4Regs.hpp) 的 `kUSB4PlatformTable` 中各加一条记录。

## 致谢

- [@qqaoshi888](https://github.com/qqaoshi888) — Tiger Lake 固件 ICM 适配、参照 Linux 移植的 ThunderboltIP 雷雳网络实现及双机 `18.3 Gbps` `bridge0` 实机联调（PR #4）
- [@daliansky](https://github.com/daliansky) — Arrow Lake-S（Z890）实机适配、macOS 15 prelink `-fno-use-cxa-atexit` 修复、TX IRQ 清理及下游热插拔 `NOTIFY_ACK` 防风暴修复（PR #2）
- [@bmwisbmw](https://github.com/bmwisbmw) — 12 代 Alder Lake（`8086:463e`）实机验证与 NullMoth 兼容性排查（Issue #1）
- [@yimaochem](https://github.com/yimaochem) — 11 代 Tiger Lake-H（`8086:9a1f`）ICM 与原生 `bridge0` 实机验证（Issue #5）
- Linux `drivers/thunderbolt` 与 `thunderbolt-net` — 协议与硬件寄存器行为参考

## 许可证

BSD 3-Clause，详见 [LICENSE](LICENSE)。
