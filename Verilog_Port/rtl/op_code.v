// op_code.v - instruction decoder (IR[7:4] -> one line per instruction).
// Port of Op_Code.bdf: four NOTs and nine AND4s. Opcodes 0000 and 1000-1101
// decode to nothing, so they run as no-ops (see control_unit.v).
//
// Schematic pin names: IR_1 = IR[4] (LSB of the opcode) ... IR_4 = IR[7].
`timescale 1ns / 1ps
`default_nettype none

module op_code (
    input  wire [3:0] ir,      // {IR_4, IR_3, IR_2, IR_1} = IR[7:4]
    output wire       lda,     // 0001  LDA_instruction
    output wire       add,     // 0010  ADD_instruction
    output wire       sub,     // 0011  SUB_instruction
    output wire       sta,     // 0100  STA_instruction
    output wire       ldi,     // 0101  LDI_instruction
    output wire       jmc,     // 0110  JMC_instruction
    output wire       jmz,     // 0111  JMZ_instruction
    output wire       out,     // 1110  OUT_instruction
    output wire       hlt      // 1111  HLT_instruction
);
    wire i1 = ir[0], i2 = ir[1], i3 = ir[2], i4 = ir[3];

    assign lda =  i1 & ~i2 & ~i3 & ~i4;   // AND4 inst13
    assign add = ~i1 &  i2 & ~i3 & ~i4;   // AND4 inst14
    assign sub =  i1 &  i2 & ~i3 & ~i4;   // AND4 inst15
    assign sta = ~i1 & ~i2 &  i3 & ~i4;   // AND4 inst18
    assign ldi =  i1 & ~i2 &  i3 & ~i4;   // AND4 inst19
    assign jmc = ~i1 &  i2 &  i3 & ~i4;   // AND4 inst20
    assign jmz =  i1 &  i2 &  i3 & ~i4;   // AND4 inst21
    assign out = ~i1 &  i2 &  i3 &  i4;   // AND4 inst16
    assign hlt =  i1 &  i2 &  i3 &  i4;   // AND4 inst17
endmodule

`default_nettype wire
