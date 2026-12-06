; doc_demo.asm - the demo program from "8bit computer documention_part2.pdf",
; page 12 ("HOW TO USE THE COMPUTER WITH THE DE2 BOARD"), entered at the same
; addresses. Two typos in the document are fixed here:
;   * "LDA from address 15: 0001 0001111" is missing a bit; LDA 15 = 0001 1111.
;   * "In address 11, store the number 23: 1110 00010111" - the binary address
;     1110 is 14, which is where ADD 14 reads it, so 23 goes to address 14.
; The program has no HLT, exactly as documented. Address 0 is empty (0x00,
; a 16-step no-op), and after address 4 the PC runs through empty memory and
; the data bytes (0x17 = LDA 7, 0x14 = LDA 4), wraps to 0 and repeats, so the
; display keeps alternating 20, 43.

        .org 1
        LDA 15          ; A = RAM[15] = 20
        OUT             ; OUT = 20
        ADD 14          ; A = 20 + 23 = 43
        OUT             ; OUT = 43

        .org 14
        .byte 23        ; 0001 0111
        .byte 20        ; 0001 0100

        .cycles 230
        .expect out 20 43 20 43
        .expect halted 0
        .expect ram 14 23
        .expect ram 15 20
