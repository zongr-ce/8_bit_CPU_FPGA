// top_de2.v - thin board top level for the Terasic DE2 (Cyclone II EP2C35F672C6).
// Same port names as the pins of 8Bit_computer_diagram.bdf, so the pin
// assignments in 8Bit_computer_diagram.qsf apply unchanged. All CPU logic is
// in cpu_core; this file only does what the schematic did around it:
//   * clock source: CLK = CLK_swtich ? NOT Manual_Clk : ext_CLK2
//     (TRI inst1/inst22 + OR2 inst73; Manual_Clk is an active-low KEY)
//   * CLEAR_PROGRAM is an active-low KEY (NOT inst53)
//   * OUT register -> 3-digit decimal display (3_7segments_BCD_Display, inst4)
// A DE10-Lite top level can instantiate cpu_core and bcd_display3 the same way.
`timescale 1ns / 1ps
`default_nettype none

module top_de2 #(
    parameter RAM_INIT_FILE = ""
) (
    // clock and reset
    input  wire CLEAR_PROGRAM,   // KEY, active low: "CLR computer"
    input  wire Manual_Clk,      // KEY, active low: manual clock
    input  wire CLK_swtich,      // switch: 1 = manual clock, 0 = ext_CLK2
    input  wire ext_CLK2,        // external clock input
    // program mode
    input  wire PROG,            // switch: 1 = program mode
    input  wire RAM_RE,          // switch: "Code RAM" (RAM write enable in program mode)
    input  wire RAM_PROG_CLOCK,  // KEY: "RAM CLK" (raw level, written on its rising edge)
    input  wire CLR_RAM,         // switch: clear the RAM
    input  wire MA1, MA2, MA3, MA4,                          // RAM address switches
    input  wire RAM1, RAM2, RAM3, RAM4, RAM5, RAM6, RAM7, RAM8, // RAM data switches
    // LEDs
    output wire CLK,
    output wire RUN_LED, CTRL_DIS, PROG_LED, Substract,
    output wire RegA_1, RegA_2, RegA_3, RegA_4, RegA_5, RegA_6, RegA_7, RegA_8,
    output wire RegB_1, RegB_2, RegB_3, RegB_4, RegB_5, RegB_6, RegB_7, RegB_8,
    output wire ALU_1, ALU_2, ALU_3, ALU_4, ALU_5, ALU_6, ALU_7, ALU_8,
    output wire BUS_1, BUS_2, BUS_3, BUS_4, BUS_5, BUS_6, BUS_7, BUS_8,
    output wire OUT_1, OUT_2, OUT_3, OUT_4, OUT_5, OUT_6, OUT_7, OUT_8,
    output wire RAM_LED_1, RAM_LED_2, RAM_LED_3, RAM_LED_4,
    output wire RAM_LED_5, RAM_LED_6, RAM_LED_7, RAM_LED_8,
    output wire PC_1, PC_2, PC_3, PC_4,
    output wire ADDR_1, ADDR_2, ADDR_3, ADDR_4,
    output wire Instrution_1, Instrution_2, Instrution_3, Instrution_4,
    output wire Microcounter_1, Microcounter_2, Microcounter_3, Microcounter_4,
    // 7-segment displays, active low
    output wire Hun_Seg_0, Hun_Seg_1, Hun_Seg_2, Hun_Seg_3, Hun_Seg_4, Hun_Seg_5, Hun_Seg_6,
    output wire Ten_Seg_0, Ten_Seg_1, Ten_Seg_2, Ten_Seg_3, Ten_Seg_4, Ten_Seg_5, Ten_Seg_6,
    output wire One_Seg_0, One_Seg_1, One_Seg_2, One_Seg_3, One_Seg_4, One_Seg_5, One_Seg_6
);
    wire clk = CLK_swtich ? ~Manual_Clk : ext_CLK2;

    wire [7:0]  bus, out_reg, reg_a, reg_b, alu_result, ir, ram_q;
    wire [3:0]  pc, mar, ram_addr, step;
    wire        zero_flag, carry_flag, halted;
    wire [19:0] control_bus;

    cpu_core #(.RAM_INIT_FILE(RAM_INIT_FILE)) u_core (
        .clk         (clk),
        .clk_en      (1'b1),
        .clr         (~CLEAR_PROGRAM),
        .prog        (PROG),
        .prog_addr   ({MA4, MA3, MA2, MA1}),
        .prog_data   ({RAM8, RAM7, RAM6, RAM5, RAM4, RAM3, RAM2, RAM1}),
        .prog_we     (RAM_RE),
        .prog_clk    (RAM_PROG_CLOCK),
        .clr_ram     (CLR_RAM),
        .bus         (bus),
        .out_reg     (out_reg),
        .reg_a       (reg_a),
        .reg_b       (reg_b),
        .alu_result  (alu_result),
        .ir          (ir),
        .pc          (pc),
        .mar         (mar),
        .ram_addr    (ram_addr),
        .ram_q       (ram_q),
        .step        (step),
        .zero_flag   (zero_flag),
        .carry_flag  (carry_flag),
        .halted      (halted),
        .control_bus (control_bus)
    );

    // LEDs (the clock LED shows the clock as the CPU sees it, stopped by HLT)
    assign CLK       = clk & ~halted;
    assign RUN_LED   = control_bus[19];
    assign CTRL_DIS  = control_bus[19];
    assign PROG_LED  = PROG;
    assign Substract = control_bus[6];
    assign {RegA_8, RegA_7, RegA_6, RegA_5, RegA_4, RegA_3, RegA_2, RegA_1} = reg_a;
    assign {RegB_8, RegB_7, RegB_6, RegB_5, RegB_4, RegB_3, RegB_2, RegB_1} = reg_b;
    assign {ALU_8, ALU_7, ALU_6, ALU_5, ALU_4, ALU_3, ALU_2, ALU_1}         = alu_result;
    assign {BUS_8, BUS_7, BUS_6, BUS_5, BUS_4, BUS_3, BUS_2, BUS_1}         = bus;
    assign {OUT_8, OUT_7, OUT_6, OUT_5, OUT_4, OUT_3, OUT_2, OUT_1}         = out_reg;
    assign {RAM_LED_8, RAM_LED_7, RAM_LED_6, RAM_LED_5,
            RAM_LED_4, RAM_LED_3, RAM_LED_2, RAM_LED_1}                     = ram_q;
    assign {PC_4, PC_3, PC_2, PC_1}                                         = pc;
    assign {ADDR_4, ADDR_3, ADDR_2, ADDR_1}                                 = ram_addr;
    assign {Instrution_4, Instrution_3, Instrution_2, Instrution_1}         = ir[7:4];
    assign {Microcounter_4, Microcounter_3, Microcounter_2, Microcounter_1} = step;

    // decimal display of the OUT register (D8 unconnected in the schematic -> 0)
    wire [6:0] hun_seg, ten_seg, one_seg;
    bcd_display3 u_display (
        .d       ({1'b0, out_reg}),
        .ripple  (1'b1),                 // VCC inst23
        .hun_seg (hun_seg),
        .ten_seg (ten_seg),
        .one_seg (one_seg)
    );
    assign {Hun_Seg_6, Hun_Seg_5, Hun_Seg_4, Hun_Seg_3, Hun_Seg_2, Hun_Seg_1, Hun_Seg_0} = hun_seg;
    assign {Ten_Seg_6, Ten_Seg_5, Ten_Seg_4, Ten_Seg_3, Ten_Seg_2, Ten_Seg_1, Ten_Seg_0} = ten_seg;
    assign {One_Seg_6, One_Seg_5, One_Seg_4, One_Seg_3, One_Seg_2, One_Seg_1, One_Seg_0} = one_seg;
endmodule

`default_nettype wire
