// control_unit.v - hard-wired microcode decoder.
// Port of ControlUnit.bdf. Same sum-of-products as the schematic: a step
// decoder (AND4s on C3..C0), the Op_Code instruction decoder, flag gating for
// the conditional jumps, OR gates per control line, and a final AND2 per
// output with CTR_unit_disable.
//
// Naming follows the schematic after the Nov 2024 rename:
//   we_* = "write enable" = the block loads from the bus on the rising edge
//   re_* = "read enable"  = the block drives the bus
//
// Micro-steps (T = value of the micro-instruction counter):
//   T0  all       re_pc, we_mar                    MAR <- PC
//   T1  all       re_ram, we_ir, en_pc_clk         IR  <- RAM[MAR], PC <- PC+1
//   LDA T2        re_ir, we_mar                    MAR <- IR[3:0]
//       T3        re_ram, we_reg_a                 A   <- RAM[MAR]
//       T4        reset_counter
//   ADD T2        re_ir, we_mar                    MAR <- IR[3:0]
//       T3        re_ram, we_reg_b, we_flag_reg    B <- RAM[MAR]; flags <- ALU(A + old B)
//       T4        sum_out, we_reg_a                A <- A + B
//       T5        reset_counter
//   SUB T2        re_ir, we_mar
//       T3        re_ram, we_reg_b, alu_subtract, we_flag_reg
//       T4        sum_out, alu_subtract, we_reg_a  A <- A - B
//       T5        reset_counter
//   STA T2        re_ir, we_mar
//       T3        re_reg_a, we_ram                 RAM[MAR] <- A
//       T4        reset_counter
//   LDI T2        re_ir, we_reg_a                  A <- {0000, IR[3:0]}
//       T3        reset_counter
//   JMC T2 (CF=1) re_ir, we_pc                     PC <- IR[3:0]
//       T3 (CF=1) reset_counter
//   JMZ T2 (ZF=1) re_ir, we_pc
//       T3 (ZF=1) reset_counter
//   OUT T2        re_reg_a, we_output_reg          OUT <- A
//       T3        reset_counter
//   HLT T2        hlt                              stops the clock
//       T3        reset_counter                    (never reached)
// A conditional jump whose flag is clear, and any undefined opcode, decodes no
// signals and no reset_counter, so the counter runs on to T15 and wraps to T0:
// a 16-step no-op. That is what the schematic does.
`timescale 1ns / 1ps
`default_nettype none

module control_unit (
    input  wire [3:0] step,          // {C3, C2, C1, C0}
    input  wire [3:0] ir,            // {IR_4, IR_3, IR_2, IR_1} = IR[7:4]
    input  wire       carry_flag,    // CarryFlag
    input  wire       zero_flag,     // ZeroFlag
    input  wire       run,           // schematic pin "CTR_unit_disable"; it is
                                     // driven by NOT PROG, so 1 = control unit enabled
    output wire       clear,         // CLEAR
    output wire       we_reg_b,      // WE_REG_B
    output wire       re_reg_b,      // RE_REG_B
    output wire       we_reg_a,      // WE_REG_A
    output wire       re_reg_a,      // RE_REG_A
    output wire       sum_out,       // Sum_Out
    output wire       alu_subtract,  // ALU_Sustract
    output wire       re_ram,        // RE_RAM
    output wire       we_ram,        // WE_RAM
    output wire       re_mar,        // RE_MAR
    output wire       we_mar,        // WE_MAR
    output wire       en_pc_clk,     // EN_PC_CLK
    output wire       we_pc,         // WE_PC
    output wire       re_pc,         // RE_PC
    output wire       re_ir,         // RE_IR
    output wire       we_ir,         // WE_IR
    output wire       we_output_reg, // WE_OUTPUT_REG
    output wire       we_flag_reg,   // WE_FLAG_REG
    output wire       hlt,           // HLT
    output wire       reset_counter  // Reset_counter
);
    // ---- step decoder (AND4s on C3..C0 and their inverses) -----------------
    wire c0 = step[0], c1 = step[1], c2 = step[2], c3 = step[3];
    wire t0 = ~c0 & ~c1 & ~c2 & ~c3;   // inst65
    wire t1 =  c0 & ~c1 & ~c2 & ~c3;   // inst66
    wire t2 = ~c0 &  c1 & ~c2 & ~c3;   // inst67, 68, 88, 91-96
    wire t3 =  c0 &  c1 & ~c2 & ~c3;   // inst10, 12, 20, 25, 30, 31, 36, 39, 42
    wire t4 = ~c0 & ~c1 &  c2 & ~c3;   // inst11, 13, 21, 26
    wire t5 =  c0 & ~c1 &  c2 & ~c3;   // inst86, 89

    // ---- instruction decoder ------------------------------------------------
    wire lda, add, sub, sta, ldi, jmc, jmz, out, hlt_op;
    op_code u_op_code (
        .ir (ir), .lda (lda), .add (add), .sub (sub), .sta (sta), .ldi (ldi),
        .jmc (jmc), .jmz (jmz), .out (out), .hlt (hlt_op)
    );

    // ---- instruction x step terms (AND2 / AND3 gates) ------------------------
    wire lda_t2 = lda & t2, lda_t3 = lda & t3, lda_t4 = lda & t4;   // inst14, 15, 16
    wire add_t2 = add & t2, add_t3 = add & t3, add_t4 = add & t4;   // inst17, 18, 19
    wire add_t5 = add & t5;                                          // inst87
    wire sub_t2 = sub & t2, sub_t3 = sub & t3, sub_t4 = sub & t4;   // inst22, 23, 24
    wire sub_t5 = sub & t5;                                          // inst90
    wire sta_t2 = sta & t2, sta_t3 = sta & t3, sta_t4 = sta & t4;   // inst27, 28, 29
    wire ldi_t2 = ldi & t2, ldi_t3 = ldi & t3;                       // inst32, 33
    wire out_t2 = out & t2, out_t3 = out & t3;                       // inst40, 41
    wire hlt_t2 = hlt_op & t2, hlt_t3 = hlt_op & t3;                 // inst43, 44
    wire jmc_t2 = jmc & carry_flag & t2;                             // AND3 inst97
    wire jmc_t3 = jmc & carry_flag & t3;                             // AND3 inst98
    wire jmz_t2 = jmz & zero_flag & t2;                              // AND3 inst99
    wire jmz_t3 = jmz & zero_flag & t3;                              // AND3 inst100

    // ---- OR plane, then the AND2 with CTR_unit_disable on every output -------
    assign clear         = run & 1'b0;                                       // OR8 of GND
    assign re_reg_b      = run & 1'b0;                                       // OR8 of GND
    assign re_mar        = run & 1'b1;                                       // OR8 of VCC
    assign we_reg_b      = run & (sub_t3 | add_t3);                          // OR2 inst105
    assign we_reg_a      = run & (sub_t4 | add_t4 | lda_t3 | ldi_t2);        // OR4 inst104
    assign re_reg_a      = run & (out_t2 | sta_t3);                          // OR2 inst103
    assign sum_out       = run & (sub_t4 | add_t4);                          // OR2 inst54
    assign alu_subtract  = run & (sub_t4 | sub_t3);                          // OR2 inst34
    assign re_ram        = run & (add_t3 | lda_t3 | t1 | sub_t3);            // OR4 inst101
    assign we_ram        = run & sta_t3;
    assign we_mar        = run & (t0 | add_t2 | lda_t2 | sta_t2 | sub_t2);   // OR5 inst108
    assign en_pc_clk     = run & t1;
    assign we_pc         = run & (jmc_t2 | jmz_t2);                          // OR2 inst109
    assign re_pc         = run & t0;
    assign re_ir         = run & (lda_t2 | sub_t2 | add_t2 | sta_t2 |
                                  jmc_t2 | ldi_t2 | jmz_t2);                 // OR8 inst79
    assign we_ir         = run & t1;
    assign we_output_reg = run & out_t2;
    assign we_flag_reg   = run & (sub_t3 | add_t3);                          // OR2 inst110
    assign hlt           = run & hlt_t2;
    assign reset_counter = run & (jmc_t3 | out_t3 | hlt_t3 | ldi_t3 |
                                  sub_t5 | sta_t4 | add_t5 | lda_t4 |       // OR8 inst107
                                  jmz_t3);                                   // OR2 inst35
endmodule

`default_nettype wire
