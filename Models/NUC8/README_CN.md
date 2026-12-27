# Intel NUC8（Alpine Ridge 雷电 3 ICM）驱动配置指南

本目录收录 NUC8 上 OpenUSB4 达到**完整功能基线**所需的全部 ACPI 补丁与 OpenCore 配置。适用于 Bean Canyon（NUC8i5BEK / i7BEH / i3BEH，JHL6340，`8086:15d9` / `15da`）与 Hades Canyon（NUC8i7HVK / i7HNK，JHL6540，`8086:15d2` / `15d3`）。实测机型：NUC8i5BEK，macOS 15.8.2 (24H232)，对端 Mac mini M4。

英文版：[README.md](README.md)。

## 已验证功能（实机通过）

- **不接雷电设备也能识别雷电芯片**：无设备冷启动后，NHI `8086:15d9`、雷电桥与 USB3 控制器均正常枚举，「系统信息 → 雷雳/USB4」显示雷电总线。
- **无「推出/关闭 USB 控制器」菜单**：PCI 子树无 `IOPCIEjectable = Yes`，系统不再出现可弹出的 USB 控制器。
- **冷启动正常**：带线或不带线开机均能正常进入系统并识别雷电。
- **热插拔正常**：反复插线、拔线、再插线均可稳定重新识别。
- **睡眠唤醒正常**：S0 → 睡眠 → 唤醒后雷电及网桥恢复正常。
- **Type-C 硬盘正常**：USB3 / Type-C 移动硬盘读写正常。
- **Type-C 扩展坞正常**：Type-C 扩展坞的 USB、供电与下游设备正常。
- **Type-C DP 视频输出正常**：经 Type-C 的 DisplayPort 视频输出正常。
- **原生雷雳网桥正常**：`bridge0` 正常建立，与 Mac mini M4 互通（XDomain 授权与 DMA 路径正常）。
  - 空闲/常规延迟：`0.5 ms`
  - `iperf3` 4 路并发测试：**发送 16.2 G/S、接收 19.1 G/S**
- **链路速率**：20 Gb/s（雷电 3 双通道 10 Gb/s/lane），符合硬件上限。

## 未测试的设备

以下两类设备尚未在本机实测，不保证行为完全一致：

- 雷电移动硬盘盒（Thunderbolt 3 存储）
- 外接雷电显卡坞（eGPU）

## 已知限制

- **静态功耗增加**：常驻强制上电会使雷电芯片在 S0 空闲时多消耗约 **1–2 W**。这是换取不接设备即可枚举、反复热插拔、睡眠唤醒与 Type-C 全功能稳定的必要代价；关闭强制上电会导致拔插后整棵 PCI 树 `busy 2` 卡死并连带 Type-C 设备失效。

## 为什么 NUC8 必须打补丁

NUC8 的 JHL6340/6540 是 **Alpine Ridge 2C/4C ICM**，与 Tiger Lake 及后续集成雷电控制器的架构不同：

1. **默认 power gate**：不插线时芯片断电，PCI 侧读不到 NHI。BIOS/Windows 靠 `\_SB.TBFP(One, One)`（OEM DSDT 中仅由 ACPI-WMI `WMTF` 暴露，Windows 驱动主动调用）拉高 FPG0/FP0L 强制上电；Darwin 没有这条 WMI 链。
2. **上电后仍是 cloaked**：拉高 force power 后 PCI 侧默认返回 `0xFFFFFFFF`，**并非设备已就绪**。必须再执行 OEM `\_GPE.TINI(...)` → `\_GPE.OSUP(...)` 寄存器握手：写 NHI BAR0 `DP2T(0x54C) = 0x0D`，轮询 `DT2P(0x548) bit0` 直到 ACK（最多 100 × 50 ms），随后清 `DP2T`。只有走完这一步，`8086:15d9` 才会从 cloaked 状态暴露，PCIe 枚举才能注册。
3. **同名 `_INI` 覆盖问题**：OEM `RP05._INI` 调用 `TBFP` 的时机早于南桥电源就绪。必须在 `RP05._INI` 内重新执行 `TBFP + TINI/OSUP`；由于 SSDT 与 DSDT 同名 `_INI` 会发生覆盖而非合并，因此需要一条 OpenCore DSDT 二进制补丁把 OEM `RP05._INI` 改名为 `XINI`，让 SSDT 中唯一定义的 `_INI` 生效。
4. **可弹出 USB 控制器来源**：`IOPCIHPType=33 / IOPCIEjectable` 由 RP05/下游 PCIe **Slot Capabilities** 硬件位推导，**不是** ACPI `_RMV` 或 `_DSM "PCIHotplugCapable"` 造成的。`_RMV=Zero` 与 `_DSM` 修正单靠自己不能消除菜单；最终由 OpenUSB4 驱动在运行时清除整棵 RP05 子树的 `IOPCIEjectable/Ejectable/Removable` 属性。
5. **为什么常驻强制上电**：S0 下 `TBFP(One, One)` 保持有效，空闲功耗增加约 +1–2 W。Linux `drivers/thunderbolt` 的 AR 分支（`pci_nhi_default_ops`）和 Windows 2018 AR 驱动 `tbt100x.sys` 均无 AR 专属的 force-power/RTD3 开关（Windows 写 VSEC `0xFC` bit1 的 RTD3 属于 2021 版 ICL/TGL+ 路径）；断电后芯片不再产生 ICM 热插拔事件，macOS 也不执行 OEM 的 `0xBC` SW SMI。实测关闭 force power 会导致拔插后整棵 `PXSX/TBL1/NHI0/OpenUSB4` 树 `busy 2` 卡死，并连带 Type-C 移动硬盘失效。因此 **2 W 是获得稳定雷电与热插拔的必要代价**。

## 文件清单

| 文件 | 大小 | 作用 |
| --- | --- | --- |
| `SSDT-NUC8-TBT-ForcePower.aml` | 569 B | **核心补丁（仅 macOS）**。定义唯一的 `RP05._INI`：Darwin 下执行 `If(TBTS==One){ TBFP(One,One); Sleep(0x64); Acquire(OSUM); _GPE.TINI(Zero,RPS0,RPT0,Zero); Release(OSUM) }`，随后 `If(PRES())` 保留 OEM 的 `LTRZ/LMSL/LNSL/PINI` 初始化，并把 `PXSX._RMV` 改为 `Return(Zero)`；非 Darwin 下调用改名后的 OEM `XINI()`，且 `PXSX._RMV` 返回 OEM 原值 `One`。TableID `NUC8TBFP`，checksum `0x00`，SHA256 `1f70d40c693e5842b4a28eb391c7807b185a5a40b32b19e71e319f44f3bd52f6`。 |
| `SSDT-NUC8-TBT-ForcePower.dsl` | — | 上式 AML 的 ASL 源码，仅引用 OEM 对象，无硬编码 GPIO/MMIO 地址。用 `iasl -tc` 重编译应得到与 `.aml` 完全一致的 SHA256。 |
| `SSDT-NUC8-TBT.aml` | 1991 B | **非热插拔补丁（仅 macOS）**。基于 OEM `SSDT8 (TBTALPIN)` 反编译修改，全部对象定义包在 `If (_OSI("Darwin"))` 内，Windows 下完全使用原厂 SSDT8：给 `TBL2 / TBL3 / TBTU` 补 `_DSM`（UUID `a0b5b7c6-1318-441c-b0c9-fe695eaf949b` → `"PCIHotplugCapable", Zero`），给 `TBTU` 补 `_RMV → Zero`。checksum `0x00`，SHA256 `d0af967dbb031b0682711066471c9f3904ebe3e209d8f01c6848cc509f72cbd2`。 |
| `SSDT-NUC8-TBT.dsl` | — | 对应的 ASL 源码（开发时名 `SSDT-NUC8-TBT-NonHotplug.dsl`）。 |
| `SSDT-NUC8-BC.aml` | 310 B | 原有电池补丁（`_NUC8-BC`），与雷电无关，列出仅为完整还原当前生效的 `ACPI→Add` 顺序。SHA256 `0370ad6a6de0823ccec5c174779e30029a1aaaa5f6c62d0610a63166d2acd775`。 |

> 补丁可在 `iasl -tc <file>.dsl` 下 0 error / 0 warning 重编译。实验性的 `SSDT-NUC8-TBT-ForcePower-OFF.aml`、`SSDT-NUC8-GPE69-Probe.aml` 与诊断 kext 均已从 EFI 移除，不应部署。

## 仅应用于 macOS / Windows 双系统兼容

OpenCore 的 `ACPI → Patch` 与 `ACPI → Add` 没有按操作系统开关的机制，因此经 OpenCore 引导 Windows 时同样会注入这些表。NUC8 雷电补丁全部在 AML 层用 `_OSI("Darwin")` 做了隔离：

- `SSDT-NUC8-TBT-ForcePower`：仅当 `_OSI("Darwin")` 为真时，`RP05._INI` 才执行 `TBFP + TINI/OSUP` 强加电链与 LTR 初始化、`PXSX._RMV` 才返回 `Zero`。DSDT 的 `RP05._INI → XINI` 二进制改名是无条件的，因此在非 Darwin 下 `_INI` 会转调 `XINI()`，原封不动执行 OEM `_INI`；`PXSX._RMV` 返回 OEM 原值 `One`。
- `SSDT-NUC8-TBT`：所有命名对象定义都包在 `If (_OSI("Darwin"))` 中，Windows 下不定义任何非热插拔 `_DSM`/`_RMV` 覆盖，直接使用原厂 `SSDT8 (TBTALPIN)`。
- `SSDT-NUC8-BC`（电池/电源补丁）本身已全程带 `_OSI("Darwin")` 守卫。

这样 Windows 看到的是原厂 ACPI 行为，可以正常启动；macOS 则保持已验证的完整功能基线。

## BIOS 设置

- **Thunderbolt BIOS Assist Mode**：`Disabled`
- **Thunderbolt Security Level**：`No Security` / `Legacy`（驱动在 `NVM_AUTH_DONE` 后发送 `NHI_MAILBOX_ALLOW_ALL_DEVS` 自动放行设备）

## OpenCore 配置

### 1. `ACPI → Patch`（仅启用这一条）

| 字段 | 值 |
| --- | --- |
| `Enabled` | `True` |
| `TableSignature` | `DSDT` |
| `Count` | `1` |
| `Find` | `084c4e534c0008534c4f540a0514345f494e4900` |
| `Replace` | `084c4e534c0008534c4f540a05143458494e4900` |

差异仅在 `5F 49 4E 49`（`_INI`）→ `58 49 4E 49`（`XINI`），即把 OEM `RP05._INI` 改名，避免与 `SSDT-NUC8-TBT-ForcePower.aml` 的 `_INI` 重名覆盖。其余历史实验 `_L69 → XL69` 等补丁必须禁用/移除。

### 2. `ACPI → Add`（按此顺序）

| 顺序 | Enabled | Path | 说明 |
| --- | --- | --- | --- |
| 0 | `True` | `SSDT-NUC8-BC.aml` | 原有电池补丁 |
| 1 | `True` | `SSDT-NUC8-TBT.aml` | 非热插拔 `_DSM` / `_RMV` |
| 2 | `True` | `SSDT-NUC8-TBT-ForcePower.aml` | **必须排在 `SSDT-NUC8-TBT.aml` 之后**，保证 `PXSX._RMV → Zero` 覆盖生效 |
| 3 | `False` | `SSDT-NUC8-TBT-ForcePower-OFF.aml` | 实验用，禁用 |
| 4 | `False` | `SSDT-NUC8-TBT-ForcePower_ON.aml` | 备份，禁用 |

### 3. `Kernel → Add`

- `OpenUSB4.kext`：`Enabled = True`，`Arch = Any`，`MinKernel/MaxKernel` 留空。同类驱动二进制 SHA256 为 `568ec6767fad756ff3587e58b90d24b857ca411ec092cea242b69017a7befae2`。
- `Info.plist` 已含 `0x15d98086`（JHL6340）与 `0x15d28086`（JHL6540），`IOProbeScore = 1000`，优先于同样匹配 `0x15xx` 的 `AppleThunderboltNHI`。
- 不要在 `Info.plist` 中添加 `IOThunderboltFamily` 依赖，会导致 OpenUSB4 不加载。

## 驱动侧配套行为

OpenUSB4 通过 `kUSB4IcmOpsAlpineRidge` 将 AR 与 Tiger Lake/ICL 分支完全隔离：

- `assertForcePower()` 在 AR 分支**不写** PCI config `0xFC`（那是 ICL VSEC，AR 上会命中无关能力），只做幂等 `arOsupHandshake()` 并发布 `Stage2_ForcePower = oem_tbfp_acpi`（信息标签，不代表驱动调用过 `TBFP`）。
- `arOsupHandshake()` 复刻 OEM OSUP，作为 BAR0 映射后的补握，发布 `Stage2_AR_OSUP`（`ack` / `dev_cloaked` / `timeout`）与轮询次数。
- ICM 消息按 FR/AR 布局处理：`APPROVE_XDOMAIN` 的 `link_info` 在 offset 6（offset 4 保留为 0），断链使用 `NHI_MAILBOX_DISCONNECT_PA/PB`（`0x10`/`0x11`）。
- `clearArPciEjectableChain()` + `clearArPciEjectableTree()` 在 `start()` 与 ICM 事件/有界 20 tick 复查中清除 RP05 整棵子树的 `IOPCIEjectable/Ejectable/Removable`，计数发布在 `Stage1_AR_PciEjectableCleared`。
- 带线冷启动时对已 UP 的物理端口做一次 `PHY_PORT_CS1` 链路重训（对应 Linux `icm_firmware_init()`），重建 XDomain 数据路径，无需开机后拔插。
- `didTerminate()` 不主动 `close()` PCI 设备，避免 IOPCIFamily 终止链死锁/原生驱动 panic。

## 验证命令

```sh
# 1) 驱动与平台分支
ioreg -l -w0 -c OpenUSB4 | grep -E "Stage1_Platform|Stage2_ForcePower|Stage2_AR_OSUP|Stage2_ICM_DriverReady|Stage7_|Stage1_AR_PciEjectableCleared"

# 2) NHI 与下游 PCI 树
ioreg -r -l -w0 -p IOPCI | grep -E "15d9|15da|15db|NHI0|RP05@"

# 3) 系统信息雷电条目
system_profiler SPThunderboltDataType

# 4) 全系统确认无弹出标记
ioreg -rc IOPCIDevice -l | grep "IOPCIEjectable = Yes"
```

预期关键值：

```
Stage1_Platform = "NUC8 Bean Canyon Alpine Ridge 2C Thunderbolt 3 Host Router"
Stage2_ForcePower = "oem_tbfp_acpi"
Stage2_AR_OSUP = "ack"
Stage2_ICM_DriverReady = "ok ar flags=0xa2"
Stage1_AR_PciEjectableCleared = 6
```

第 4 条应无输出；`system_profiler SPThunderboltDataType` 应显示 JHL6340 及已连接的雷电设备。

## 已证伪的方案（不要重复尝试）

| 方案 | 结果 |
| --- | --- |
| 仅修改 `_RMV → Zero` 或 `_DSM PCIHotplugCapable = 0` | `IOPCIHPType=33 / IOPCIEjectable` 来自 PCIe Slot Capabilities，弹出菜单仍在 |
| SSDT 中重复定义 `RP05._INI` 而不改名 OEM `_INI` | 同名覆盖不稳定，未能可靠执行 `TBFP + OSUP` |
| 关闭强制加电（`SSDT-NUC8-TBT-ForcePower-OFF.aml`） | 不插线无雷电信息；首次插线可识别，拔下再插彻底失效（`busy 2` 卡死），Type-C USB3 也一起消失 |
| 在 `_GPE._L69` 上抢占外部 PME/GPE 再上电 | 断电 cloaked 后无可靠唤醒通知链；诊断 kext 实验已回滚 |
| 在 `Info.plist` 中添加 `IOThunderboltFamily` 依赖 | 导致 OpenUSB4 不加载 |
| 在 `didTerminate()` 主动 `close()` PCI 设备 | 触发 `IOThunderboltFamily` sysctl slot 153 panic |
| 照搬 Windows/ICL 的 VSEC `0xFC` bit1 RTD3 | 仅适用于 2021 代 ICL/TGL+ 驱动，NUC8 AR 无对应机制 |

## 回滚

1. 在 OpenCore 引导菜单选择备份 EFI，或恢复 `config.plist` 备份。
2. 禁用/移除本目录的 `SSDT-NUC8-TBT-ForcePower.aml`、`SSDT-NUC8-TBT.aml` 与 `ACPI→Patch` 中的 `_INI → XINI` 条目即可回到 NUC8 未适配状态（此时不插线无雷电枚举）。
