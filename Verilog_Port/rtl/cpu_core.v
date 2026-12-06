// cpu_core.v - the 8-bit CPU, without board I/O.
// Port of 8Bit_computer_diagram.bdf (everything except the clock-source
// selection, the active-low push-button inversions and the 7-segment
// display, which live in the board top level, e.g. top_de2.v).
//
// Architecture (SAP-1 style, after Ben Eater's breadboard computer):
//   8-bit bus; registers A, B, OUT, IR (8 bit); MAR and PC (4 bit);
//   2-bit flags (zero, carry); ALU (add/subtract); 16 x 8 RAM;
//   4-bit micro-step counter + hard-wired control unit.
//
// Clocking: every register in the port updates on the rising edge of clk
// when ce is high. ce = clk_en AND NOT hlt. In the schematic HLT gated the
// clock itself; a clock enable has the same
// effect without gating the clock. clk_en is not in the schematic: tie it to
// 1 to get one CPU cycle per clk edge, or pulse it to single-step from a fast
// free-running clock (handy on the DE10-Lite).
//
// The RAM has its own clock, as in the schematic:
//   RAM clock = (PROG AND RAM_PROG_CLOCK) OR (run AND CLK)
// so in program mode the RAM is written by the "RAM CLK" key and nothing else
// runs.
//
// Bus: the schematic drives the bus with TRI buffers (RAM cells, ALU, A, B, IR
// low nibble, PC). FPGAs have no internal tri-states; Quartus converts them to
// AND/OR logic, which is what this does. An undriven bus reads 0x00.
`timescale 1ns / 1ps
`default_nettype none

module cpu_core #(
    parameter RAM_INIT_FILE = ""     // optional $readmemh image for the RAM
) (
    input  wire        clk,          // CPU clock (CLK in the schematic)
    input  wire        clk_en,       // clock enable, 1 = run at clk speed
    input  wire        clr,          // "CLR computer": async clear, active high
                                     //  (schematic: NOT CLEAR_PROGRAM)
    // ---- program mode (PROG switch and the RAM programming switches) ----
    input  wire        prog,         // PROG: 1 = program mode, 0 = run mode
    input  wire [3:0]  prog_addr,    // MA4..MA1
    input  wire [7:0]  prog_data,    // RAM8..RAM1
    input  wire        prog_we,      // RAM_RE ("Code RAM" switch)
    input  wire        prog_clk,     // RAM_PROG_CLOCK ("RAM CLK" key, raw level)
    input  wire        clr_ram,      // CLR_RAM: async clear of the whole RAM
    // ---- observation (LEDs, display, debug) ----
    output wire [7:0]  bus,          // BUS_8..BUS_1
    output wire [7:0]  out_reg,      // OUT_8..OUT_1 (to the decimal display)
    output wire [7:0]  reg_a,        // RegA_8..RegA_1
    output wire [7:0]  reg_b,        // RegB_8..RegB_1
    output wire [7:0]  alu_result,   // ALU_8..ALU_1
    output wire [7:0]  ir,           // instruction register (Instrution_4..1 = ir[7:4])
    output wire [3:0]  pc,           // PC_4..PC_1
    output wire [3:0]  mar,          // memory address register
    output wire [3:0]  ram_addr,     // ADDR_4..ADDR_1 (address at the RAM)
    output wire [7:0]  ram_q,        // RAM_LED_8..RAM_LED_1
    output wire [3:0]  step,         // Microcounter_4..Microcounter_1
    output wire        zero_flag,
    output wire        carry_flag,
    output wire        halted,       // HLT decoded: the CPU has stopped
    output wire [19:0] control_bus   // ControlBus[19..0], same numbering as the schematic
);
    // ------------------------------------------------------------------
    // Control unit
    // ------------------------------------------------------------------
    wire run = ~prog;                                   // NOT inst51 -> ControlBus[19]

    wire cu_clear, we_reg_b, re_reg_b, we_reg_a, re_reg_a, sum_out, alu_subtract;
    wire re_ram, we_ram, re_mar, we_mar, en_pc_clk, we_pc, re_pc, re_ir, we_ir;
    wire we_output_reg, we_flag_reg, hlt, reset_counter;

    control_unit u_control_unit (
        .step          (step),
        .ir            (ir[7:4]),
        .carry_flag    (carry_flag),
        .zero_flag     (zero_flag),
        .run           (run),
        .clear         (cu_clear),
        .we_reg_b      (we_reg_b),
        .re_reg_b      (re_reg_b),
        .we_reg_a      (we_reg_a),
        .re_reg_a      (re_reg_a),
        .sum_out       (sum_out),
        .alu_subtract  (alu_subtract),
        .re_ram        (re_ram),
        .we_ram        (we_ram),
        .re_mar        (re_mar),
        .we_mar        (we_mar),
        .en_pc_clk     (en_pc_clk),
        .we_pc         (we_pc),
        .re_pc         (re_pc),
        .re_ir         (re_ir),
        .we_ir         (we_ir),
        .we_output_reg (we_output_reg),
        .we_flag_reg   (we_flag_reg),
        .hlt           (hlt),
        .reset_counter (reset_counter)
    );

    // ControlBus[0]: OR2 inst3 = NOT CLEAR_PROGRAM (the key) OR control-unit CLEAR
    wire clear_all = clr | cu_clear;

    // Clock enable for everything clocked by CLK. HLT stops the CPU.
    wire ce = clk_en & ~hlt;
    assign halted = hlt;

    assign control_bus = {
        run,            // [19] RUN_LED / CTRL_DIS / CTR_unit_disable
        hlt,            // [18] HLT
        we_flag_reg,    // [17]
        we_output_reg,  // [16]
        we_ir,          // [15]
        re_ir,          // [14]
        re_pc,          // [13]
        we_pc,          // [12]
        en_pc_clk,      // [11]
        we_mar,         // [10]
        re_mar,         // [9]
        we_ram,         // [8]
        re_ram,         // [7]
        alu_subtract,   // [6]  (also the Substract LED)
        sum_out,        // [5]
        re_reg_a,       // [4]
        we_reg_a,       // [3]
        re_reg_b,       // [2]
        we_reg_b,       // [1]
        clear_all       // [0]  CLR
    };

    // ------------------------------------------------------------------
    // Micro-step counter and program counter
    // ------------------------------------------------------------------
    micro_instruction_counter u_micro_counter (
        .clk           (clk),
        .rst           (clear_all),
        .ce            (ce),
        .reset_counter (reset_counter),
        .step          (step)
    );

    program_counter u_pc (
        .clk  (clk),
        .rst  (clear_all),
        .inc  (en_pc_clk & ce),
        .load (we_pc & ce),
        .d    (bus[3:0]),
        .q    (pc)
    );

    // ------------------------------------------------------------------
    // Registers (Register.bdf instances in the top-level schematic)
    // ------------------------------------------------------------------
    register8 #(.WIDTH(8)) u_reg_a (                 // RegisterA
        .clk (clk), .clr (clear_all), .we (we_reg_a & ce), .d (bus), .q (reg_a));

    register8 #(.WIDTH(8)) u_reg_b (                 // RegisterB
        .clk (clk), .clr (clear_all), .we (we_reg_b & ce), .d (bus), .q (reg_b));

    register8 #(.WIDTH(8)) u_out_reg (               // Output_Register
        .clk (clk), .clr (clear_all), .we (we_output_reg & ce), .d (bus), .q (out_reg));

    register8 #(.WIDTH(8)) u_ir (                    // InstructionRegister
        .clk (clk), .clr (clear_all), .we (we_ir & ce), .d (bus), .q (ir));

    // MAR: an 8-bit Register with only D1..D4/Q1..Q4 connected
    register8 #(.WIDTH(4)) u_mar (                   // MAR
        .clk (clk), .clr (clear_all), .we (we_mar & ce), .d (bus[3:0]), .q (mar));

    // Flags: an 8-bit Register with D1 = IsZero and D2 = C_out connected
    wire       alu_c_out, alu_is_zero;               // from the ALU below
    wire [1:0] flags;
    register8 #(.WIDTH(2)) u_flags (                 // FlagRegister
        .clk (clk), .clr (clear_all), .we (we_flag_reg & ce),
        .d ({alu_c_out, alu_is_zero}), .q (flags));
    assign zero_flag  = flags[0];                    // Q1 -> ZeroFlag
    assign carry_flag = flags[1];                    // Q2 -> CarryFlag

    // ------------------------------------------------------------------
    // ALU
    // ------------------------------------------------------------------
    alu u_alu (
        .a        (reg_a),
        .b        (reg_b),
        .subtract (alu_subtract),
        .result   (alu_result),
        .c_out    (alu_c_out),
        .is_zero  (alu_is_zero)
    );

    // ------------------------------------------------------------------
    // RAM with the program-mode multiplexers (AND2/OR2 gates inst75-inst120)
    // ------------------------------------------------------------------
    // MAR outputs go through the Register's TRIs, enabled by RE_MAR (= run).
    wire [3:0] mar_out = {4{re_mar}} & mar;

    assign ram_addr  = ({4{prog}} & prog_addr) | ({4{run}} & mar_out);
    wire [7:0] ram_d = ({8{prog}} & prog_data) | ({8{run}} & bus);
    wire ram_we      = (prog & prog_we) | (run & we_ram & ce);
    wire ram_re      = prog | (run & re_ram);           // AND2 inst115 with VCC
    wire ram_clk     = prog ? prog_clk : clk;           // (PROG & RAM_PROG_CLOCK) | (run & CLK)

    ram16x8 #(.INIT_FILE(RAM_INIT_FILE)) u_ram (
        .clk  (ram_clk),
        .clr  (clr_ram),
        .we   (ram_we),
        .re   (ram_re),
        .addr (ram_addr),
        .d    (ram_d),
        .q    (ram_q)
    );

    // ------------------------------------------------------------------
    // Bus: OR of every enabled driver (Quartus' tri-state conversion)
    // ------------------------------------------------------------------
    assign bus = ram_q                                    // RAM drives only when ram_re
               | ({8{sum_out}}  & alu_result)             // ALU TRIs (Sum_out)
               | ({8{re_reg_a}} & reg_a)                  // TRI inst14-inst21
               | ({8{re_reg_b}} & reg_b)                  // TRI inst6-inst13
               | {4'b0000, {4{re_ir}} & ir[3:0]}          // TRI inst24-inst27
               | {4'b0000, {4{re_pc}} & pc};              // PC's TRIs (RE)
endmodule

`default_nettype wire
