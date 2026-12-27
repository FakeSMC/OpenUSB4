/*
 * Intel ACPI Component Architecture
 * AML/ASL+ Disassembler version 20250807 (64-bit version)
 * Copyright (c) 2000 - 2025 Intel Corporation
 * 
 * Disassembling to symbolic ASL+ operators
 *
 * Disassembly of /Users/lyndon/Github/OpenUSB4/Models/NUC8/SSDT-NUC8-TBT-ForcePower.aml
 *
 * Original Table Header:
 *     Signature        "SSDT"
 *     Length           0x00000239 (569)
 *     Revision         0x02
 *     Checksum         0x2E
 *     OEM ID           "OUSB4"
 *     OEM Table ID     "NUC8TBFP"
 *     OEM Revision     0x00000001 (1)
 *     Compiler ID      "INTL"
 *     Compiler Version 0x20250807 (539297799)
 */
DefinitionBlock ("", "SSDT", 2, "OUSB4", "NUC8TBFP", 0x00000001)
{
    External (_GPE.TINI, MethodObj)    // 4 Arguments
    External (_SB_.PCI0.RP05, DeviceObj)
    External (_SB_.PCI0.RP05.LMSL, IntObj)
    External (_SB_.PCI0.RP05.LNSL, IntObj)
    External (_SB_.PCI0.RP05.LTRZ, IntObj)
    External (_SB_.PCI0.RP05.PINI, MethodObj)    // 0 Arguments
    External (_SB_.PCI0.RP05.PRES, MethodObj)    // 0 Arguments
    External (_SB_.PCI0.RP05.PXSX, DeviceObj)
    External (_SB_.PCI0.RP05.XINI, MethodObj)    // 0 Arguments
    External (_SB_.RPS0, FieldUnitObj)
    External (_SB_.RPT0, FieldUnitObj)
    External (_SB_.TBFP, MethodObj)    // 2 Arguments
    External (_SB_.TBTS, FieldUnitObj)
    External (LTR5, FieldUnitObj)
    External (OSUM, MutexObj)
    External (PML5, FieldUnitObj)
    External (PNL5, FieldUnitObj)

    Scope (\_SB.PCI0.RP05)
    {
        Method (_INI, 0, NotSerialized)  // _INI: Initialize
        {
            If (_OSI ("Darwin"))
            {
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

                If (PRES ())
                {
                    LTRZ = LTR5 /* External reference */
                    LMSL = PML5 /* External reference */
                    LNSL = PNL5 /* External reference */
                    If (CondRefOf (PINI))
                    {
                        PINI ()
                    }
                }
            }
            ElseIf (CondRefOf (XINI))
            {
                XINI ()
            }
        }
    }

    If (CondRefOf (\_SB.PCI0.RP05.PXSX))
    {
        Scope (\_SB.PCI0.RP05.PXSX)
        {
            Method (_RMV, 0, NotSerialized)  // _RMV: Removal Status
            {
                If (_OSI ("Darwin"))
                {
                    Return (Zero)
                }

                Return (One)
            }
        }
    }
}

