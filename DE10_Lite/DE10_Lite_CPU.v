// DE10_Lite_CPU.v - Terasic DE10-Lite (MAX 10 10M50DAF484C7G) top level for
// the 8-bit CPU.
//
// The CPU itself is the block-diagram design (cpu/*.bdf, top entity
// 8Bit_computer_diagram), including the Dec 2026 repairs of the RAM_PROG_CLOCK
// wire and the HLT clock gate. This wrapper only stands in for the DE2's
// switches, keys and external clock: it drives the CPU's original input pins
// (PROG, RAM_RE, CLR_RAM, CLEAR_PROGRAM, RAM_PROG_CLOCK, MA1-4, RAM1-8,
// CLK_swtich, Manual_Clk, ext_CLK2) and shows the CPU's outputs on the
// DE10-Lite's 10 LEDs and 6 seven-segment displays.
//
// Added for the smaller board:
//   * a boot loader that "types" a program from boot_rom (cpu_programs.mif)
//     into the CPU's RAM through the program-mode inputs, at power-up and on a
//     long KEY0 press;
//   * an auto clock (1 Hz .. 1 kHz) for the CPU's ext_CLK2 input;
//   * program entry with an auto-incrementing address (the DE2 used 4 extra
//     address switches).
// Every signal sent to the CPU comes straight from a flip-flop, so the CPU's
// gate-level flip-flops never see a glitch.
//
// Controls:
//   SW9      0 = RUN, 1 = PROGRAM
//   RUN:     SW8 0 = auto clock, 1 = single step (KEY1 = clock, high while held)
//            SW7-6 = program slot for reload, SW5-4 = speed, SW3 = pause,
//            SW2-0 = what LEDR7-0 show
//            KEY0 = reset CPU (hold 1.5 s = reload program slot SW7-6)
//   PROGRAM: SW7-0 = data byte; KEY1 = write byte, then address + 1
//            (SW8 = 1: KEY1 sets the address from SW3-0 instead)
//            KEY0 = clear RAM and go to address 0 (hold 1.5 s = reload slot)

`timescale 1ns/1ps
module DE10_Lite_CPU #(
    parameter integer DEBOUNCE_CYCLES = 500_000,     // 10 ms
    parameter integer POR_CYCLES      = 1_000_000,   // 20 ms power-on wait
    parameter integer LONG_PRESS      = 75_000_000,  // 1.5 s KEY0 hold = reload
    parameter integer PHASE_CYCLES    = 256,         // 5.12 us per load/write step
    parameter integer CLEAR_CYCLES    = 50_000,      // 1 ms CPU clear after load / PROGRAM
    parameter integer HALF_1KHZ       = 25_000,      // auto-clock half periods
    parameter integer HALF_100HZ      = 250_000,
    parameter integer HALF_10HZ       = 2_500_000,
    parameter integer HALF_1HZ        = 25_000_000
) (
    input  wire       MAX10_CLK1_50,
    input  wire [1:0] KEY,          // active low, Schmitt-trigger inputs
    input  wire [9:0] SW,
    output wire [9:0] LEDR,
    output wire [7:0] HEX0,         // active low, bit 7 = decimal point
    output wire [7:0] HEX1,
    output wire [7:0] HEX2,
    output wire [7:0] HEX3,
    output wire [7:0] HEX4,
    output wire [7:0] HEX5
);

    wire clk = MAX10_CLK1_50;

    // ------------------------------------------------------------------
    // Inputs: synchronise switches, debounce keys
    // ------------------------------------------------------------------
    reg [9:0] sw_m = 10'd0, sw_s = 10'd0;
    always @(posedge clk) begin
        sw_m <= SW;
        sw_s <= sw_m;
    end

    wire k0_down, k1_down;          // 1 = pressed (debounced)
    de10_debounce #(.N(DEBOUNCE_CYCLES)) db0 (.clk(clk), .key_n(KEY[0]), .pressed(k0_down));
    de10_debounce #(.N(DEBOUNCE_CYCLES)) db1 (.clk(clk), .key_n(KEY[1]), .pressed(k1_down));

    reg k0_d = 1'b0, k1_d = 1'b0, prog_d = 1'b0;
    always @(posedge clk) begin
        k0_d   <= k0_down;
        k1_d   <= k1_down;
        prog_d <= sw_s[9];
    end
    wire k0_press   = k0_down & ~k0_d;
    wire k1_press   = k1_down & ~k1_d;

    wire       prog_sw  = sw_s[9];      // PROGRAM mode
    wire       step_sw  = sw_s[8];      // RUN: single step / PROGRAM: set-address
    wire [1:0] slot_sw  = sw_s[7:6];    // program slot to (re)load
    wire [1:0] speed_sw = sw_s[5:4];    // auto clock speed
    wire       pause_sw = sw_s[3];      // RUN: stop the auto clock
    wire [2:0] view_sw  = sw_s[2:0];    // RUN: LEDR7-0 view
    wire [7:0] data_sw  = sw_s[7:0];    // PROGRAM: data byte

    wire prog_exit  = ~prog_sw & prog_d;

    // ------------------------------------------------------------------
    // Power-on wait and KEY0 long press
    // ------------------------------------------------------------------
    reg [$clog2(POR_CYCLES+1)-1:0] por_cnt = 0;
    reg por_done = 1'b0;
    wire por_fire = ~por_done && (por_cnt == POR_CYCLES - 1);
    always @(posedge clk)
        if (!por_done) begin
            if (por_fire) por_done <= 1'b1;
            else          por_cnt  <= por_cnt + 1'b1;
        end

    reg [$clog2(LONG_PRESS+1)-1:0] lp_cnt = 0;
    reg lp_fired = 1'b0;
    wire lp_fire = k0_down && !lp_fired && (lp_cnt == LONG_PRESS - 1);
    always @(posedge clk)
        if (!k0_down) begin
            lp_cnt   <= 0;
            lp_fired <= 1'b0;
        end else if (!lp_fired) begin
            if (lp_fire) lp_fired <= 1'b1;
            else         lp_cnt   <= lp_cnt + 1'b1;
        end

    // ------------------------------------------------------------------
    // Boot loader: copies 16 bytes of boot_rom slot ld_slot into the CPU RAM
    // the same way the RAM was programmed by hand on the DE2:
    //   PROG=1, clear RAM, RAM_RE=1, then for each address: set MA/data,
    //   RAM_PROG_CLOCK high (rising edge writes), RAM_PROG_CLOCK low.
    // ------------------------------------------------------------------
    localparam [3:0] L_IDLE   = 4'd0,
                     L_CLR    = 4'd1,   // CLR_RAM = 1
                     L_CLRREL = 4'd2,   // CLR_RAM = 0
                     L_WE     = 4'd3,   // RAM_RE (write enable) = 1
                     L_SET    = 4'd4,   // address + data
                     L_CLKHI  = 4'd5,   // RAM_PROG_CLOCK = 1 -> write
                     L_CLKLO  = 4'd6,   // RAM_PROG_CLOCK = 0, next address
                     L_WEOFF  = 4'd7,   // RAM_RE = 0
                     L_DONE   = 4'd8;

    reg [3:0] lstate  = L_IDLE;
    reg [$clog2(PHASE_CYCLES)-1:0] ph = 0;
    wire ph_end = (ph == PHASE_CYCLES - 1);
    reg [3:0] ld_addr = 4'd0;
    reg [1:0] ld_slot = 2'd0;
    wire loading = (lstate != L_IDLE);

    always @(posedge clk) begin
        if (lstate == L_IDLE) begin
            ph <= 0;
            if (por_fire || lp_fire) begin
                lstate  <= L_CLR;
                ld_slot <= slot_sw;
                ld_addr <= 4'd0;
            end
        end else begin
            ph <= ph_end ? {$clog2(PHASE_CYCLES){1'b0}} : ph + 1'b1;
            if (ph_end)
                case (lstate)
                    L_CLR:    lstate <= L_CLRREL;
                    L_CLRREL: lstate <= L_WE;
                    L_WE:     lstate <= L_SET;
                    L_SET:    lstate <= L_CLKHI;
                    L_CLKHI:  lstate <= L_CLKLO;
                    L_CLKLO: begin
                        ld_addr <= ld_addr + 1'b1;
                        lstate  <= (ld_addr == 4'd15) ? L_WEOFF : L_SET;
                    end
                    L_WEOFF:  lstate <= L_DONE;
                    default:  lstate <= L_IDLE;    // L_DONE
                endcase
        end
    end

    wire [7:0] rom_q;
    boot_rom rom (.clock(clk), .address({ld_slot, ld_addr}), .q(rom_q));

    wire hold = ~por_done | loading;    // loader owns the CPU inputs

    // ------------------------------------------------------------------
    // PROGRAM mode: KEY1 writes SW7-0 to RAM[addr] and advances the address
    // ------------------------------------------------------------------
    reg [3:0] pm_addr    = 4'd0;
    reg [1:0] wstate     = 2'd0;
    reg [$clog2(PHASE_CYCLES)-1:0] wph = 0;
    reg       pm_ram_clk = 1'b0;
    reg [$clog2(PHASE_CYCLES)-1:0] cr_cnt = 0;   // clear-RAM pulse
    reg       pm_clr_ram = 1'b0;

    always @(posedge clk) begin
        if (hold || !prog_sw) begin
            wstate     <= 2'd0;
            wph        <= 0;
            pm_ram_clk <= 1'b0;
            pm_clr_ram <= 1'b0;
            cr_cnt     <= 0;
            pm_addr    <= 4'd0;             // PROGRAM mode always starts at address 0
        end else begin
            // KEY0 in PROGRAM mode: clear the whole RAM, back to address 0
            if (k0_press) begin
                pm_clr_ram <= 1'b1;
                cr_cnt     <= 0;
                pm_addr    <= 4'd0;
            end else if (pm_clr_ram) begin
                cr_cnt <= cr_cnt + 1'b1;
                if (cr_cnt == PHASE_CYCLES - 1) pm_clr_ram <= 1'b0;
            end

            case (wstate)
                2'd0:
                    if (k1_press && !pm_clr_ram) begin
                        if (step_sw) pm_addr <= data_sw[3:0];   // set address
                        else begin
                            wstate <= 2'd1;
                            wph    <= 0;
                        end
                    end
                2'd1: begin                                     // clock high: write
                    pm_ram_clk <= 1'b1;
                    wph <= wph + 1'b1;
                    if (wph == PHASE_CYCLES - 1) begin
                        wstate <= 2'd2;
                        wph    <= 0;
                    end
                end
                default: begin                                  // clock low, next address
                    pm_ram_clk <= 1'b0;
                    wph <= wph + 1'b1;
                    if (wph == PHASE_CYCLES - 1) begin
                        wstate  <= 2'd0;
                        pm_addr <= pm_addr + 1'b1;
                    end
                end
            endcase
        end
    end

    // CPU held in clear for 1 ms after a load and after leaving PROGRAM mode
    localparam integer CLR_W = $clog2(CLEAR_CYCLES+1);
    localparam [31:0] CLR_LOAD = CLEAR_CYCLES;
    reg [CLR_W-1:0] clr_cnt = 0;
    wire clr_hold = (clr_cnt != 0);
    always @(posedge clk)
        if (lstate == L_DONE || prog_exit) clr_cnt <= CLR_LOAD[CLR_W-1:0];
        else if (clr_hold)                 clr_cnt <= clr_cnt - 1'b1;

    // ------------------------------------------------------------------
    // Auto clock for the CPU's ext_CLK2 input (the DE2 took it from EXT_CLOCK)
    // ------------------------------------------------------------------
    reg [31:0] half;                    // constant upper bits are removed by synthesis
    always @(*)
        case (speed_sw)
            2'b00:   half = HALF_100HZ;
            2'b01:   half = HALF_1KHZ;
            2'b10:   half = HALF_10HZ;
            default: half = HALF_1HZ;
        endcase

    reg [24:0] div_cnt  = 25'd0;
    reg        auto_clk = 1'b0;
    always @(posedge clk)
        if (pause_sw) begin
            div_cnt  <= 25'd0;
            auto_clk <= 1'b0;
        end else if (div_cnt >= half - 1'b1) begin
            div_cnt  <= 25'd0;
            auto_clk <= ~auto_clk;
        end else
            div_cnt <= div_cnt + 1'b1;

    // ------------------------------------------------------------------
    // Registered drive of the CPU's original input pins
    // ------------------------------------------------------------------
    reg       c_prog     = 1'b1;   // PROG            (DE2 SW1)
    reg       c_ram_re   = 1'b0;   // RAM_RE          (DE2 SW2 "Code RAM" = write enable)
    reg       c_clr_ram  = 1'b1;   // CLR_RAM         (DE2 SW3)
    reg       c_clear_n  = 1'b0;   // CLEAR_PROGRAM   (DE2 KEY2, active low)
    reg       c_ram_clk  = 1'b0;   // RAM_PROG_CLOCK  (DE2 KEY3)
    reg [3:0] c_ma       = 4'd0;   // MA1-MA4         (DE2 SW14-17)
    reg [7:0] c_data     = 8'd0;   // RAM1-RAM8       (DE2 SW6-13)
    reg       c_clk_sw   = 1'b1;   // CLK_swtich      (DE2 SW0: 1 = manual clock)
    reg       c_manual_n = 1'b1;   // Manual_Clk      (DE2 KEY0, active low)
    reg       c_ext      = 1'b0;   // ext_CLK2        (DE2 EXT_CLOCK input)

    always @(posedge clk) begin
        if (hold) begin
            c_prog     <= 1'b1;
            c_ram_re   <= (lstate >= L_WE) && (lstate <= L_CLKLO);
            c_clr_ram  <= ~por_done || (lstate == L_CLR);
            c_clear_n  <= 1'b0;
            c_ram_clk  <= (lstate == L_CLKHI);
            c_ma       <= ld_addr;
            c_data     <= rom_q;
            c_clk_sw   <= 1'b1;         // manual clock selected, key "released":
            c_manual_n <= 1'b1;         // CPU clock held low
            c_ext      <= 1'b0;
        end else if (prog_sw) begin
            c_prog     <= 1'b1;
            c_ram_re   <= 1'b1;
            c_clr_ram  <= pm_clr_ram;
            c_clear_n  <= 1'b0;         // CPU held in clear while programming
            c_ram_clk  <= pm_ram_clk;
            c_ma       <= pm_addr;
            c_data     <= data_sw;
            c_clk_sw   <= 1'b1;
            c_manual_n <= 1'b1;
            c_ext      <= 1'b0;
        end else begin
            c_prog     <= 1'b0;
            c_ram_re   <= 1'b0;
            c_clr_ram  <= 1'b0;
            c_clear_n  <= ~(k0_down | clr_hold | prog_exit);
            c_ram_clk  <= 1'b0;
            c_ma       <= 4'd0;
            c_data     <= 8'd0;
            c_clk_sw   <= step_sw;
            c_manual_n <= ~(step_sw & k1_down);
            // The CPU's clock mux is two tri-state buffers on separate nets
            // (inst1, inst22). Quartus turns a tri-state with one driver into
            // a plain wire (warning 13049), so on the FPGA the CPU clock is
            // ext_CLK2 OR NOT Manual_Clk whatever CLK_swtich says. Silence
            // the input that isn't selected, as the DE2 did by having nothing
            // plugged into EXT_CLOCK.
            c_ext      <= auto_clk & ~step_sw;
        end
    end

    // ------------------------------------------------------------------
    // The CPU (cpu/8Bit_computer_diagram.bdf)
    // ------------------------------------------------------------------
    wire [7:0] out_r, reg_a, reg_b, bus_v, alu_v, ram_v;
    wire [3:0] pc_v, addr_v, ir_v, mc_v;
    wire       cpu_clk, prog_led, run_led, ctrl_dis, sub_v;
    wire [6:0] one_seg, ten_seg, hun_seg;

    \8Bit_computer_diagram  cpu (
        .RAM1(c_data[0]), .RAM2(c_data[1]), .RAM3(c_data[2]), .RAM4(c_data[3]),
        .RAM5(c_data[4]), .RAM6(c_data[5]), .RAM7(c_data[6]), .RAM8(c_data[7]),
        .MA1(c_ma[0]), .MA2(c_ma[1]), .MA3(c_ma[2]), .MA4(c_ma[3]),
        .CLEAR_PROGRAM(c_clear_n),
        .CLK_swtich(c_clk_sw),
        .CLR_RAM(c_clr_ram),
        .Manual_Clk(c_manual_n),
        .PROG(c_prog),
        .RAM_PROG_CLOCK(c_ram_clk),
        .RAM_RE(c_ram_re),
        .ext_CLK2(c_ext),

        .OUT_1(out_r[0]), .OUT_2(out_r[1]), .OUT_3(out_r[2]), .OUT_4(out_r[3]),
        .OUT_5(out_r[4]), .OUT_6(out_r[5]), .OUT_7(out_r[6]), .OUT_8(out_r[7]),
        .RegA_1(reg_a[0]), .RegA_2(reg_a[1]), .RegA_3(reg_a[2]), .RegA_4(reg_a[3]),
        .RegA_5(reg_a[4]), .RegA_6(reg_a[5]), .RegA_7(reg_a[6]), .RegA_8(reg_a[7]),
        .RegB_1(reg_b[0]), .RegB_2(reg_b[1]), .RegB_3(reg_b[2]), .RegB_4(reg_b[3]),
        .RegB_5(reg_b[4]), .RegB_6(reg_b[5]), .RegB_7(reg_b[6]), .RegB_8(reg_b[7]),
        .BUS_1(bus_v[0]), .BUS_2(bus_v[1]), .BUS_3(bus_v[2]), .BUS_4(bus_v[3]),
        .BUS_5(bus_v[4]), .BUS_6(bus_v[5]), .BUS_7(bus_v[6]), .BUS_8(bus_v[7]),
        .ALU_1(alu_v[0]), .ALU_2(alu_v[1]), .ALU_3(alu_v[2]), .ALU_4(alu_v[3]),
        .ALU_5(alu_v[4]), .ALU_6(alu_v[5]), .ALU_7(alu_v[6]), .ALU_8(alu_v[7]),
        .RAM_LED_1(ram_v[0]), .RAM_LED_2(ram_v[1]), .RAM_LED_3(ram_v[2]), .RAM_LED_4(ram_v[3]),
        .RAM_LED_5(ram_v[4]), .RAM_LED_6(ram_v[5]), .RAM_LED_7(ram_v[6]), .RAM_LED_8(ram_v[7]),
        .PC_1(pc_v[0]), .PC_2(pc_v[1]), .PC_3(pc_v[2]), .PC_4(pc_v[3]),
        .ADDR_1(addr_v[0]), .ADDR_2(addr_v[1]), .ADDR_3(addr_v[2]), .ADDR_4(addr_v[3]),
        .Instrution_1(ir_v[0]), .Instrution_2(ir_v[1]), .Instrution_3(ir_v[2]), .Instrution_4(ir_v[3]),
        .Microcounter_1(mc_v[0]), .Microcounter_2(mc_v[1]), .Microcounter_3(mc_v[2]), .Microcounter_4(mc_v[3]),
        .CLK(cpu_clk), .PROG_LED(prog_led), .RUN_LED(run_led), .CTRL_DIS(ctrl_dis), .Substract(sub_v),
        .One_Seg_0(one_seg[0]), .One_Seg_1(one_seg[1]), .One_Seg_2(one_seg[2]), .One_Seg_3(one_seg[3]),
        .One_Seg_4(one_seg[4]), .One_Seg_5(one_seg[5]), .One_Seg_6(one_seg[6]),
        .Ten_Seg_0(ten_seg[0]), .Ten_Seg_1(ten_seg[1]), .Ten_Seg_2(ten_seg[2]), .Ten_Seg_3(ten_seg[3]),
        .Ten_Seg_4(ten_seg[4]), .Ten_Seg_5(ten_seg[5]), .Ten_Seg_6(ten_seg[6]),
        .Hun_Seg_0(hun_seg[0]), .Hun_Seg_1(hun_seg[1]), .Hun_Seg_2(hun_seg[2]), .Hun_Seg_3(hun_seg[3]),
        .Hun_Seg_4(hun_seg[4]), .Hun_Seg_5(hun_seg[5]), .Hun_Seg_6(hun_seg[6])
    );

    // ------------------------------------------------------------------
    // Displays and LEDs
    // ------------------------------------------------------------------
    function [6:0] hex7;                // active low, bit 0 = segment a
        input [3:0] v;
        case (v)
            4'h0: hex7 = 7'b1000000;  4'h1: hex7 = 7'b1111001;
            4'h2: hex7 = 7'b0100100;  4'h3: hex7 = 7'b0110000;
            4'h4: hex7 = 7'b0011001;  4'h5: hex7 = 7'b0010010;
            4'h6: hex7 = 7'b0000010;  4'h7: hex7 = 7'b1111000;
            4'h8: hex7 = 7'b0000000;  4'h9: hex7 = 7'b0010000;
            4'hA: hex7 = 7'b0001000;  4'hB: hex7 = 7'b0000011;
            4'hC: hex7 = 7'b1000110;  4'hD: hex7 = 7'b0100001;
            4'hE: hex7 = 7'b0000110;  default: hex7 = 7'b0001110;
        endcase
    endfunction

    localparam [6:0] SEG_P     = 7'b0001100;
    localparam [6:0] SEG_L     = 7'b1000111;
    localparam [6:0] SEG_d     = 7'b0100001;
    localparam [6:0] SEG_BLANK = 7'b1111111;

    wire show_reload = k0_down & lp_fired;      // "Ld n" while KEY0 is still held

    reg [6:0] s5, s4, s3, s2, s1, s0;
    reg       dp4, dp0;                         // 1 = lit
    always @(*) begin
        dp4 = 1'b0;
        dp0 = 1'b0;
        if (hold) begin
            {s5, s4, s3, s2, s1, s0} = {6{SEG_BLANK}};
        end else if (show_reload) begin
            s5 = SEG_L;  s4 = SEG_d;  s3 = hex7({2'b00, ld_slot});
            s2 = SEG_BLANK;  s1 = SEG_BLANK;  s0 = SEG_BLANK;
        end else if (prog_sw) begin
            s5 = hex7(pm_addr);                 // address
            s4 = SEG_P;                         // PROGRAM mode
            s3 = hex7(ram_v[7:4]);              // RAM[address] now
            s2 = hex7(ram_v[3:0]);
            s1 = hex7(data_sw[7:4]);            // byte on the switches
            s0 = hex7(data_sw[3:0]);
        end else begin
            s5 = hex7(pc_v);                    // program counter
            s4 = hex7(mc_v);                    // microinstruction step
            s3 = hex7(ir_v);                    // opcode in the instruction register
            s2 = hun_seg;                       // the CPU's decimal output display
            s1 = ten_seg;
            s0 = one_seg;
            dp4 = sub_v;                        // ALU in subtract mode
            dp0 = cpu_clk;                      // CPU clock
        end
    end

    assign HEX5 = {1'b1, s5};
    assign HEX4 = {~dp4, s4};
    assign HEX3 = {1'b1, s3};
    assign HEX2 = {1'b1, s2};
    assign HEX1 = {1'b1, s1};
    assign HEX0 = {~dp0, s0};

    reg [7:0] view;
    always @(*)
        case (view_sw)
            3'd0:    view = out_r;              // OUT register
            3'd1:    view = reg_a;              // A register
            3'd2:    view = reg_b;              // B register
            3'd3:    view = bus_v;              // bus
            3'd4:    view = alu_v;              // ALU result
            3'd5:    view = ram_v;              // RAM output
            3'd6:    view = {pc_v, addr_v};     // PC | RAM address (MAR)
            default: view = {ir_v, mc_v};       // opcode | microstep
        endcase

    assign LEDR[7:0] = prog_sw ? ram_v : view;
    assign LEDR[8]   = cpu_clk;
    assign LEDR[9]   = prog_led;

endmodule


// Key debouncer: 2-flop synchroniser, then the level must be stable for
// N clocks before it is accepted. The DE10-Lite keys already have Schmitt
// triggers; this makes sure one press gives exactly one clean CPU clock.
module de10_debounce #(
    parameter integer N = 500_000
) (
    input  wire clk,
    input  wire key_n,
    output reg  pressed = 1'b0
);
    reg [1:0] sync = 2'b11;
    reg [$clog2(N+1)-1:0] cnt = 0;
    always @(posedge clk) begin
        sync <= {sync[0], key_n};
        if (~sync[1] == pressed)
            cnt <= 0;
        else if (cnt == N - 1) begin
            pressed <= ~sync[1];
            cnt     <= 0;
        end else
            cnt <= cnt + 1'b1;
    end
endmodule
