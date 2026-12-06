; video_15_plus_14.asm - the "15 + 14 = 29" demo shown in the video in
; "8bit computer documention_part2.pdf" (Figure 10).

        LDA x           ; A = 15
        ADD y           ; A = 15 + 14 = 29 (flags come from A + old B = 15 + 0)
        OUT             ; display 29
        HLT

        .org 14
y:      .byte 14
x:      .byte 15

        .cycles 100
        .expect out 29
        .expect a 29
        .expect b 14
        .expect zf 0
        .expect cf 0
        .expect pc 4            ; PC has already moved past the HLT at address 3
        .expect halted 1
