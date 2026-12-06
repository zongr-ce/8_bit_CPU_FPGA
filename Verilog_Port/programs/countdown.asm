; countdown.asm - counts 5 down to 0 on the display, then halts.
; Exercises LDI, STA, LDA (memory store and load), SUB (arithmetic and flags),
; OUT, both conditional jumps (taken and not taken) and HLT.
;
; There is no unconditional jump, so the loop closes with JMC: after a SUB with
; no borrow the carry flag is 1. The flags are latched at SUB step T3, when B
; still holds the previous operand; B is always 1
; here after the first pass, so the flags match each subtraction. On the first
; pass B is still 0, so the flags come from 5 - 0 (ZF=0, CF=1), which is also
; what the loop needs.

start:  LDI 5           ; A = 5
        STA count       ; count = 5
loop:   LDA count       ; A = count
        SUB one         ; A = A - 1
        STA count       ; count = A
        OUT             ; display it
        JMZ done        ; the subtraction reached 0: stop
        JMC loop        ; no borrow (CF=1): go round again
done:   HLT

        .org 14
one:    .byte 1
count:  .byte 0

        .cycles 400
        .expect out 4 3 2 1 0
        .expect a 0
        .expect b 1
        .expect zf 1
        .expect cf 1
        .expect pc 9
        .expect halted 1
        .expect ram 14 1
        .expect ram 15 0
