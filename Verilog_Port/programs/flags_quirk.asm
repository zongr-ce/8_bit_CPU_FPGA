; flags_quirk.asm - shows when the schematic latches the flags.
; ControlUnit.bdf loads the flags register at ADD/SUB step T3, the same clock
; edge that loads B, so CF/ZF come from A + (the PREVIOUS B), not from the sum
; written to A at T4. This program checks the port does exactly that.
;
; First ADD: 200 + 56 = 256 -> A = 0 with a carry, but B was still 0 at T3, so
; the flags are from 200 + 0: CF = 0, ZF = 0, and the JMC is NOT taken.
; Second ADD with the same B: the flags are from 200 + 56: CF = 1, ZF = 1, and
; the JMC is taken. A CPU with "fixed" flags would take the first JMC and halt
; at address 8 without writing OUT, which fails this test.

        LDA x           ; A = 200
        ADD y           ; A = 0   (flags from 200 + 0: no carry, not zero)
        JMC bad         ; not taken in the schematic
        OUT             ; OUT = 0
        LDA x           ; A = 200
        ADD y           ; A = 0   (flags from 200 + 56: carry, zero)
        JMC good        ; taken
        HLT             ; not reached
bad:    HLT             ; address 8: only reached if the flags were "fixed"
good:   LDI 7           ; A = 7
        OUT             ; OUT = 7
        HLT

        .org 14
y:      .byte 56
x:      .byte 200

        .cycles 200
        .expect out 0 7
        .expect a 7
        .expect b 56
        .expect zf 1
        .expect cf 1
        .expect pc 12
        .expect halted 1
