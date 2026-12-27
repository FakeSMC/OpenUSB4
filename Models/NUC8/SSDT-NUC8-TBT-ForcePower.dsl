/*
 * NUC8 (Bean Canyon / Hades Canyon) Alpine Ridge Thunderbolt 3 force-power patch
 *
 * Purpose:
 *   1) Assert OEM force-power GPIO before RP05/PXSX PCI enumeration via \_SB.TBFP(One, One)
 *      (Windows-only WMTF path in OEM DSDT; never called on Darwin), then run the OEM
 *      TINI -> OSUP mailbox handshake so NHI 8086:15d9 is exposed instead of cloaked.
 *   2) Provide the sole RP05._INI (OEM DSDT _INI is renamed to XINI) while preserving
 *      OEM LTR initialization, and keep PXSX._RMV returning Zero for compatibility.
 *      Note: IOPCIEjectable / "Eject USB controller" is derived from PCIe Slot
 *      Capabilities, not _RMV; OpenUSB4.kext strips those properties at runtime.
 *
 * Reuses OEM DSDT objects exclusively; no hardcoded GPIO/MMIO addresses.
 * OpenCore ACPI.Add: load AFTER SSDT-NUC8-TBT.aml so _RMV override wins.
 */
DefinitionBlock ("", "SSDT", 2, "OUSB4", "NUC8TBFP", 0x00000001)
{
    External (\_SB.TBFP, MethodObj)                     // 2 Arguments
    External (\_SB.TBTS, FieldUnitObj)
    External (\_SB.RPS0, FieldUnitObj)
    External (\_SB.RPT0, FieldUnitObj)
    External (\_GPE.TINI, MethodObj)                    // 4 Arguments
    External (\OSUM, MutexObj)
    External (\LTR5, FieldUnitObj)
    External (\PML5, FieldUnitObj)
    External (\PNL5, FieldUnitObj)
    External (\_SB.PCI0.RP05, DeviceObj)
    External (\_SB.PCI0.RP05.PXSX, DeviceObj)
    External (\_SB.PCI0.RP05.LTRZ, IntObj)
    External (\_SB.PCI0.RP05.LMSL, IntObj)
    External (\_SB.PCI0.RP05.LNSL, IntObj)
    External (\_SB.PCI0.RP05.PRES, MethodObj)           // 0 Arguments
    External (\_SB.PCI0.RP05.PINI, MethodObj)           // 0 Arguments

    Scope (\_SB.PCI0.RP05)
    {
        Method (_INI, 0, NotSerialized)  // _INI: Initialize
        {
            /* Force-power Alpine Ridge before downstream PCI enumeration,
             * then re-run OEM TINI -> OSUP mailbox handshake now that the
             * controller is powered (OEM _SB.PCI0._INI ran it too early).
             * DSDT RP05._INI is renamed to XINI by OpenCore ACPI Patch so
             * this is the sole _INI definition on RP05. */
            If ((TBTS == One))
            {
                If (CondRefOf (\_SB.TBFP))
                {
                    \_SB.TBFP (One, One)
                    Sleep (0x64)
                    Acquire (OSUM, 0xFFFF)
                    \_GPE.TINI (Zero, \_SB.RPS0, \_SB.RPT0, Zero)
                    Release (OSUM)
                }
            }

            /* Preserve OEM RP05._INI LTR initialization */
            If (PRES ())
            {
                LTRZ = LTR5 /* \LTR5 */
                LMSL = PML5 /* \PML5 */
                LNSL = PNL5 /* \PNL5 */
                If (CondRefOf (PINI))
                {
                    PINI ()
                }
            }
        }
    }

    If (CondRefOf (\_SB.PCI0.RP05.PXSX))
    {
        Scope (\_SB.PCI0.RP05.PXSX)
        {
            Method (_RMV, 0, NotSerialized)  // _RMV: Removal Status
            {
                Return (Zero)
            }
        }
    }
}
