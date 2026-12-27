# Intel NUC8 (Alpine Ridge Thunderbolt 3 ICM) Driver Setup Guide

This directory contains all ACPI patches and OpenCore settings needed for OpenUSB4 to reach its **fully verified baseline** on NUC8. Applies to Bean Canyon (NUC8i5BEK / i7BEH / i3BEH, JHL6340, `8086:15d9` / `15da`) and Hades Canyon (NUC8i7HVK / i7HNK, JHL6540, `8086:15d2` / `15d3`). Verified on NUC8i5BEK, macOS 15.8.2 (24H232), peer Mac mini M4.

For the Chinese version of this guide, see [README_CN.md](README_CN.md).

## Verified Functionality (Tested on Real Hardware)

- **Thunderbolt controller recognized with no Thunderbolt device attached**: after a no-cable boot, NHI `8086:15d9`, the Thunderbolt bridge and the USB3 controller all enumerate normally, and "System Information → Thunderbolt / USB4" shows the Thunderbolt bus.
- **No "Eject / Remove USB Controller" menu**: no `IOPCIEjectable = Yes` anywhere in the PCI subtree, so macOS no longer offers an ejectable USB controller.
- **Cold boot**: boots cleanly and recognizes Thunderbolt both with and without a cable attached.
- **Hot-plug**: repeated plug / unplug / replug cycles are recognized reliably.
- **Sleep / wake**: Thunderbolt and the Thunderbolt Bridge recover normally after S0 → sleep → wake.
- **Type-C drive**: USB3 / Type-C portable drives work normally.
- **Type-C dock**: Type-C dock USB, power delivery and downstream devices work normally.
- **Type-C DisplayPort video output**: DP video output over Type-C works normally.
- **Native Thunderbolt Bridge (`bridge0`)**: establishes normally and communicates with Mac mini M4 (XDomain authorization and DMA path working).
  - Latency: `0.5 ms`
  - `iperf3` 4-stream test: **send 16.2 G/S, receive 19.1 G/S**
- **Link speed**: `20 Gb/s` (Thunderbolt 3, 2 × 10 Gb/s per lane), matching the hardware limit.

## Not Tested

The following device classes have not been tested on this machine, so behavior is not guaranteed:

- Thunderbolt 3 storage enclosure (Thunderbolt drive box)
- External Thunderbolt GPU dock (eGPU)

## Known Limitations

- **Increased static idle power**: keeping force power asserted adds roughly **1–2 W** of idle consumption in S0. This is the necessary trade-off for no-cable enumeration, reliable repeated hot-plugging, sleep/wake, and full Type-C functionality. Disabling force power causes the whole `PXSX/TBL1/NHI0/OpenUSB4` subtree to get stuck in `busy 2` after unplug/replug and takes Type-C USB3 devices down with it.

## Why NUC8 Needs Patches

The JHL6340/6540 on NUC8 is **Alpine Ridge 2C/4C ICM**, architecturally different from Tiger Lake and later integrated Thunderbolt controllers:

1. **Power-gated by default**: with no cable attached the chip is powered down and the NHI is invisible on PCI. BIOS/Windows assert `\_SB.TBFP(One, One)` (exposed only via ACPI-WMI `WMTF` in OEM DSDT and invoked by Windows software) to pull FPG0/FP0L high; Darwin has no such WMI chain.
2. **Cloaked even after force power**: asserting force power leaves the PCI side returning `0xFFFFFFFF`, **which does not mean the device is ready**. The OEM `\_GPE.TINI(...)` → `\_GPE.OSUP(...)` register handshake must follow: write NHI BAR0 `DP2T(0x54C) = 0x0D`, poll `DT2P(0x548) bit0` for ACK (up to 100 × 50 ms), then clear `DP2T`. Only then does `8086:15d9` emerge from the cloaked state and register on PCIe.
3. **Same-name `_INI` override**: OEM `RP05._INI` calls `TBFP` before the southbridge power rails are ready. `TBFP + TINI/OSUP` must run inside `RP05._INI` again; because an SSDT `_INI` with the same name overrides rather than merges with the DSDT one, an OpenCore binary DSDT patch renames the OEM `RP05._INI` to `XINI` so the SSDT's single `_INI` takes effect.
4. **Origin of the ejectable USB controller**: `IOPCIHPType=33 / IOPCIEjectable` is derived from the **PCIe Slot Capabilities** hardware bits of RP05/downstream ports, **not** from ACPI `_RMV` or `_DSM "PCIHotplugCapable"`. `_RMV=Zero` and `_DSM` fixes alone cannot remove the menu; OpenUSB4 clears `IOPCIEjectable/Ejectable/Removable` across the whole RP05 subtree at runtime.
5. **Why force power stays asserted**: Linux `drivers/thunderbolt` AR branch (`pci_nhi_default_ops`) and the 2018 Windows AR driver `tbt100x.sys` have no AR-specific force-power/RTD3 switch (the Windows VSEC `0xFC` bit1 RTD3 path belongs to the 2021 ICL/TGL+ driver). Once powered down, the chip stops generating ICM hot-plug events and macOS does not execute the OEM `0xBC` SW SMI. Disabling force power was measured to leave the `PXSX/TBL1/NHI0/OpenUSB4` subtree stuck in `busy 2` and break Type-C USB3. Hence **1–2 W is the necessary cost of stable Thunderbolt and hot-plug**.

## File List

| File | Size | Purpose |
| --- | --- | --- |
| `SSDT-NUC8-TBT-ForcePower.aml` | 569 B | **Core patch (macOS only)**. Defines the sole `RP05._INI`; on Darwin it runs `If(TBTS==One){ TBFP(One,One); Sleep(0x64); Acquire(OSUM); _GPE.TINI(Zero,RPS0,RPT0,Zero); Release(OSUM) }` then `If(PRES())` to preserve OEM `LTRZ/LMSL/LNSL/PINI`, and sets `PXSX._RMV → Zero`. On non-Darwin it calls the renamed OEM `XINI()` and returns OEM `PXSX._RMV = One`. TableID `NUC8TBFP`, checksum `0x00`, SHA256 `1f70d40c693e5842b4a28eb391c7807b185a5a40b32b19e71e319f44f3bd52f6`. |
| `SSDT-NUC8-TBT-ForcePower.dsl` | — | ASL source of the above; references only OEM objects, no hardcoded GPIO/MMIO addresses. Recompiling with `iasl -tc` reproduces the `.aml` SHA256 exactly. |
| `SSDT-NUC8-TBT.aml` | 1991 B | **Non-hot-plug patch (macOS only)**. Based on OEM `SSDT8 (TBTALPIN)`: wrapped in `If (_OSI("Darwin"))` so Windows sees the stock OEM table; adds `_DSM` to `TBL2 / TBL3 / TBTU` (UUID `a0b5b7c6-1318-441c-b0c9-fe695eaf949b` → `"PCIHotplugCapable", Zero`) and `_RMV → Zero` to `TBTU`. Checksum `0x00`, SHA256 `d0af967dbb031b0682711066471c9f3904ebe3e209d8f01c6848cc509f72cbd2`. |
| `SSDT-NUC8-TBT.dsl` | — | ASL source (named `SSDT-NUC8-TBT-NonHotplug.dsl` during development). |
| `SSDT-NUC8-BC.aml` | 310 B | Pre-existing battery patch (`_NUC8-BC`), unrelated to Thunderbolt; listed only to reproduce the current `ACPI → Add` ordering. SHA256 `0370ad6a6de0823ccec5c174779e30029a1aaaa5f6c62d0610a63166d2acd775`. |

> All DSL files recompile with `iasl -tc <file>.dsl` at 0 errors / 0 warnings. Experimental `SSDT-NUC8-TBT-ForcePower-OFF.aml`, `SSDT-NUC8-GPE69-Probe.aml` and the diagnostic kext have been removed from EFI and must not be deployed.

## macOS-only patches / Windows dual-boot safety

OpenCore's `ACPI → Patch` and `ACPI → Add` have no per-OS switch, so when Windows is booted through OpenCore it also receives the injected tables. All NUC8 Thunderbolt overrides are therefore guarded at the AML level with `_OSI("Darwin")`:

- `SSDT-NUC8-TBT-ForcePower`: `RP05._INI` runs the `TBFP + TINI/OSUP` force-power path and LTR init only when `_OSI("Darwin")` is true. The DSDT binary patch renaming OEM `RP05._INI → XINI` is unconditional, so on non-Darwin `_INI` forwards to `XINI()` — executing the exact OEM `_INI` body. `PXSX._RMV` returns `Zero` on Darwin and the OEM value `One` otherwise.
- `SSDT-NUC8-TBT`: every named object definition is inside `If (_OSI("Darwin"))`, so Windows defines none of the non-hot-plug `_DSM`/`_RMV` overrides and uses the unmodified OEM `SSDT8 (TBTALPIN)`.
- `SSDT-NUC8-BC` (battery/power patch) already uses `_OSI("Darwin")` guards throughout.

As a result Windows sees the stock ACPI behavior and no longer fails to boot, while macOS keeps the full verified baseline.

## BIOS Settings

- **Thunderbolt BIOS Assist Mode**: `Disabled`
- **Thunderbolt Security Level**: `No Security` / `Legacy` (the driver sends `NHI_MAILBOX_ALLOW_ALL_DEVS` after `NVM_AUTH_DONE` to authorize devices automatically)

## OpenCore Configuration

### 1. `ACPI → Patch` (only this entry enabled)

| Field | Value |
| --- | --- |
| `Enabled` | `True` |
| `TableSignature` | `DSDT` |
| `Count` | `1` |
| `Find` | `084c4e534c0008534c4f540a0514345f494e4900` |
| `Replace` | `084c4e534c0008534c4f540a05143458494e4900` |

The only difference is `5F 49 4E 49` (`_INI`) → `58 49 4E 49` (`XINI`), renaming OEM `RP05._INI` to avoid a same-name collision with `SSDT-NUC8-TBT-ForcePower.aml`. Other historical experiment patches such as `_L69 → XL69` must be disabled/removed.

### 2. `ACPI → Add` (in this order)

| Order | Enabled | Path | Purpose |
| --- | --- | --- | --- |
| 0 | `True` | `SSDT-NUC8-BC.aml` | Pre-existing battery patch |
| 1 | `True` | `SSDT-NUC8-TBT.aml` | Non-hot-plug `_DSM` / `_RMV` |
| 2 | `True` | `SSDT-NUC8-TBT-ForcePower.aml` | **Must come after `SSDT-NUC8-TBT.aml`** so `PXSX._RMV → Zero` takes effect |
| 3 | `False` | `SSDT-NUC8-TBT-ForcePower-OFF.aml` | Experiment, disabled |
| 4 | `False` | `SSDT-NUC8-TBT-ForcePower_ON.aml` | Backup, disabled |

### 3. `Kernel → Add`

- `OpenUSB4.kext`: `Enabled = True`, `Arch = Any`, `MinKernel/MaxKernel` empty. Driver binary SHA256: `568ec6767fad756ff3587e58b90d24b857ca411ec092cea242b69017a7befae2`.
- `Info.plist` includes `0x15d98086` (JHL6340) and `0x15d28086` (JHL6540) with `IOProbeScore = 1000`, taking priority over `AppleThunderboltNHI` which also matches `0x15xx`.
- Do not add an `IOThunderboltFamily` dependency in `Info.plist` — it prevents OpenUSB4 from loading.

## Driver-Side Behavior

OpenUSB4 isolates the AR branch from Tiger Lake/ICL via `kUSB4IcmOpsAlpineRidge`:

- `assertForcePower()` on AR **does not write** PCI config `0xFC` (that is an ICL VSEC register and would hit an unrelated capability on AR); it only performs an idempotent `arOsupHandshake()` and publishes `Stage2_ForcePower = oem_tbfp_acpi` (an informational label, not a record of the driver calling `TBFP`).
- `arOsupHandshake()` replicates the OEM OSUP handshake after BAR0 is mapped, publishing `Stage2_AR_OSUP` (`ack` / `dev_cloaked` / `timeout`) and the poll count.
- ICM messages use the FR/AR layout: `APPROVE_XDOMAIN` `link_info` is at offset 6 (offset 4 is reserved as 0), and unlink uses `NHI_MAILBOX_DISCONNECT_PA/PB` (`0x10`/`0x11`).
- `clearArPciEjectableChain()` + `clearArPciEjectableTree()` clear `IOPCIEjectable/Ejectable/Removable` across the RP05 subtree during `start()` and in a bounded 20-tick recheck on ICM events, with the count published in `Stage1_AR_PciEjectableCleared`.
- On cold boot with a cable attached, one `PHY_PORT_CS1` link retrain is performed on already-UP physical ports (matching Linux `icm_firmware_init()`) to rebuild the XDomain data path without replugging.
- `didTerminate()` does not proactively `close()` the PCI device, avoiding IOPCIFamily teardown deadlocks / native driver panics.

## Verification Commands

```sh
# 1) Driver and platform branch
ioreg -l -w0 -c OpenUSB4 | grep -E "Stage1_Platform|Stage2_ForcePower|Stage2_AR_OSUP|Stage2_ICM_DriverReady|Stage7_|Stage1_AR_PciEjectableCleared"

# 2) NHI and downstream PCI tree
ioreg -r -l -w0 -p IOPCI | grep -E "15d9|15da|15db|NHI0|RP05@"

# 3) System Information Thunderbolt entry
system_profiler SPThunderboltDataType

# 4) Confirm no ejectable flags system-wide
ioreg -rc IOPCIDevice -l | grep "IOPCIEjectable = Yes"
```

Expected key values:

```
Stage1_Platform = "NUC8 Bean Canyon Alpine Ridge 2C Thunderbolt 3 Host Router"
Stage2_ForcePower = "oem_tbfp_acpi"
Stage2_AR_OSUP = "ack"
Stage2_ICM_DriverReady = "ok ar flags=0xa2"
Stage1_AR_PciEjectableCleared = 6
```

Command 4 should produce no output; `system_profiler SPThunderboltDataType` should show JHL6340 and any connected Thunderbolt device.

## Disproved Approaches (Do Not Repeat)

| Approach | Result |
| --- | --- |
| Only `_RMV → Zero` or `_DSM PCIHotplugCapable = 0` | `IOPCIHPType=33 / IOPCIEjectable` comes from PCIe Slot Capabilities; eject menu remains |
| Defining `RP05._INI` in SSDT without renaming OEM `_INI` | Same-name override is unreliable; `TBFP + OSUP` does not consistently run |
| Disabling force power (`SSDT-NUC8-TBT-ForcePower-OFF.aml`) | No Thunderbolt info without a cable; first plug works, unplug/replug permanently fails (`busy 2`), Type-C USB3 disappears too |
| Preempting external PME/GPE on `_GPE._L69` to assert power later | No reliable wake notification chain once cloaked; diagnostic kext experiment rolled back |
| Adding an `IOThunderboltFamily` dependency in `Info.plist` | OpenUSB4 fails to load |
| Calling `close()` on the PCI device in `didTerminate()` | Triggers `IOThunderboltFamily` sysctl slot 153 panic |
| Porting Windows/ICL VSEC `0xFC` bit1 RTD3 | Only applies to 2021 ICL/TGL+ drivers; NUC8 AR has no equivalent mechanism |

## Rollback

1. Select a backup EFI in the OpenCore boot menu, or restore a `config.plist` backup.
2. Disable/remove `SSDT-NUC8-TBT-ForcePower.aml`, `SSDT-NUC8-TBT.aml` and the `_INI → XINI` entry under `ACPI → Patch` to return to the unpatched NUC8 state (no Thunderbolt enumeration without a cable).
