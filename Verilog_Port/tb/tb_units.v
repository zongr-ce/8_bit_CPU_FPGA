// tb_units.v - block-level checks against the original schematics.
//
//  1. control_unit  vs tb/vectors/control_unit.hex   (all 2048 input combinations)
//  2. seg7_driver   vs tb/vectors/seg7_driver.hex    (all 32)
//  3. double_dabble vs tb/vectors/double_dabble.hex  (all 512)
//  4. bcd_display3  vs tb/vectors/bcd_display3.hex   (all 1024)
//     The vector files are computed gate by gate from the .bdf files, so
//     these compare the Verilog with the schematics.
//  5. alu: all 131072 inputs vs A + (B xor S) + S (the ALU.bdf
//     schematic computes the same arithmetic).
//  6. cpu_core with clk_en pulsing once every 3 clocks, RAM preloaded through
//     RAM_INIT_FILE with programs/countdown.hex: same OUT sequence as at full
//     speed, HLT freezes the CPU, and CLR restarts it from a halt.
//
// Parameter VEC_DIR / PROG_DIR: paths relative to the simulator's working
// directory.
`timescale 1ns / 1ps

module tb_units #(
    parameter VEC_DIR  = "../tb/vectors/",
    parameter PROG_DIR = "../programs/"
);
    integer errors = 0;
    integer i, n;

    // ---------------------------------------------------------- control unit
    reg  [10:0] cu_in;                              // {run, cf, zf, ir[3:0], step[3:0]}
    wire [19:0] cu_out;
    reg  [31:0] cu_vec [0:2047];
    control_unit u_cu (
        .step (cu_in[3:0]), .ir (cu_in[7:4]), .zero_flag (cu_in[8]), .carry_flag (cu_in[9]),
        .run (cu_in[10]),
        .clear (cu_out[0]), .we_reg_b (cu_out[1]), .re_reg_b (cu_out[2]), .we_reg_a (cu_out[3]),
        .re_reg_a (cu_out[4]), .sum_out (cu_out[5]), .alu_subtract (cu_out[6]), .re_ram (cu_out[7]),
        .we_ram (cu_out[8]), .re_mar (cu_out[9]), .we_mar (cu_out[10]), .en_pc_clk (cu_out[11]),
        .we_pc (cu_out[12]), .re_pc (cu_out[13]), .re_ir (cu_out[14]), .we_ir (cu_out[15]),
        .we_output_reg (cu_out[16]), .we_flag_reg (cu_out[17]), .hlt (cu_out[18]),
        .reset_counter (cu_out[19])
    );

    // ---------------------------------------------------------- 7-seg driver
    reg  [4:0]  sg_in;                              // {rb, d[3:0]}
    wire [6:0]  sg_seg;
    wire        sg_rbc;
    reg  [15:0] sg_vec [0:31];
    seg7_driver u_seg (.d (sg_in[3:0]), .ripple_blanking (sg_in[4]),
                       .seg (sg_seg), .ripple_blanking_carry (sg_rbc));

    // ---------------------------------------------------------- double dabble
    reg  [8:0]  dd_in;
    wire [3:0]  dd_h, dd_t, dd_o;
    reg  [23:0] dd_vec [0:511];
    double_dabble u_dd (.d (dd_in), .hundreds (dd_h), .tens (dd_t), .ones (dd_o));

    // ---------------------------------------------------------- BCD display
    reg  [9:0]  bd_in;                              // {ripple, d[8:0]}
    wire [6:0]  bd_h, bd_t, bd_o;
    reg  [31:0] bd_vec [0:1023];
    bcd_display3 u_bd (.d (bd_in[8:0]), .ripple (bd_in[9]),
                       .hun_seg (bd_h), .ten_seg (bd_t), .one_seg (bd_o));

    // ---------------------------------------------------------- ALU
    reg  [16:0] al_in;                              // {sub, b[7:0], a[7:0]}
    wire [7:0]  al_r;
    wire        al_c, al_z;
    reg  [8:0]  al_exp;
    alu u_alu (.a (al_in[7:0]), .b (al_in[15:8]), .subtract (al_in[16]),
               .result (al_r), .c_out (al_c), .is_zero (al_z));

    // ---------------------------------------------------------- cpu_core
    reg         clk = 1'b0, clk_en = 1'b0, clr = 1'b1;
    integer     phase = 0;
    wire [7:0]  c_bus, c_out, c_a, c_b, c_alu, c_ir, c_ramq;
    wire [3:0]  c_pc, c_mar, c_addr, c_step;
    wire        c_zf, c_cf, c_halted;
    wire [19:0] c_cbus;
    cpu_core #(.RAM_INIT_FILE ({PROG_DIR, "countdown.hex"})) u_core (
        .clk (clk), .clk_en (clk_en), .clr (clr),
        .prog (1'b0), .prog_addr (4'h0), .prog_data (8'h00), .prog_we (1'b0),
        .prog_clk (1'b0), .clr_ram (1'b0),
        .bus (c_bus), .out_reg (c_out), .reg_a (c_a), .reg_b (c_b), .alu_result (c_alu),
        .ir (c_ir), .pc (c_pc), .mar (c_mar), .ram_addr (c_addr), .ram_q (c_ramq),
        .step (c_step), .zero_flag (c_zf), .carry_flag (c_cf), .halted (c_halted),
        .control_bus (c_cbus)
    );
    always #10 clk = ~clk;
    always @(negedge clk) begin                     // clk_en: one clock in three
        phase  = (phase + 1) % 3;
        clk_en = (phase == 0);
    end
    integer  outs_seen = 0, en_cycles = 0, clk_cycles = 0;
    reg [7:0] outs [0:15];
    always @(posedge clk) begin
        clk_cycles = clk_cycles + 1;
        if (clk_en && !c_halted && !clr) begin
            en_cycles = en_cycles + 1;
            if (c_cbus[16]) begin
                if (outs_seen < 16) outs[outs_seen] = c_bus;
                outs_seen = outs_seen + 1;
            end
        end
    end

    task check_countdown;
        input integer pass;
        begin
            if (outs_seen != 5 || outs[0] !== 8'd4 || outs[1] !== 8'd3 || outs[2] !== 8'd2 ||
                outs[3] !== 8'd1 || outs[4] !== 8'd0) begin
                $display("  ERROR: core run %0d: OUT sequence wrong (%0d writes)", pass, outs_seen);
                errors = errors + 1;
            end
            if (!c_halted || c_a !== 8'd0 || c_pc !== 4'd9) begin
                $display("  ERROR: core run %0d: halted=%b A=%h PC=%h", pass, c_halted, c_a, c_pc);
                errors = errors + 1;
            end
        end
    endtask

    reg [7:0] snap_a, snap_out;
    reg [3:0] snap_pc, snap_step;

    initial begin
        $readmemh({VEC_DIR, "control_unit.hex"},  cu_vec);
        $readmemh({VEC_DIR, "seg7_driver.hex"},   sg_vec);
        $readmemh({VEC_DIR, "double_dabble.hex"}, dd_vec);
        $readmemh({VEC_DIR, "bcd_display3.hex"},  bd_vec);

        // 1. control unit
        n = 0;
        for (i = 0; i < 2048; i = i + 1) begin
            cu_in = cu_vec[i][30:20]; #1;
            if (cu_vec[i][30:20] !== i[10:0]) begin
                $display("  ERROR: control_unit.hex line %0d is out of order", i);
                errors = errors + 1;
            end
            if (cu_out !== cu_vec[i][19:0]) begin
                if (n < 10)
                    $display("  ERROR: control_unit run=%b cf=%b zf=%b ir=%h step=%0d: got %b, schematic %b",
                             cu_in[10], cu_in[9], cu_in[8], cu_in[7:4], cu_in[3:0], cu_out, cu_vec[i][19:0]);
                n = n + 1;
            end
        end
        errors = errors + n;
        $display("  control_unit  : 2048 vectors, %0d mismatches", n);

        // 2. seven-segment driver
        n = 0;
        for (i = 0; i < 32; i = i + 1) begin
            sg_in = sg_vec[i][12:8]; #1;
            if ({sg_rbc, sg_seg} !== sg_vec[i][7:0]) begin
                $display("  ERROR: seg7_driver rb=%b d=%0d: got %b, schematic %b",
                         sg_in[4], sg_in[3:0], {sg_rbc, sg_seg}, sg_vec[i][7:0]);
                n = n + 1;
            end
        end
        errors = errors + n;
        $display("  seg7_driver   : 32 vectors, %0d mismatches", n);

        // 3. double dabble
        n = 0;
        for (i = 0; i < 512; i = i + 1) begin
            dd_in = dd_vec[i][20:12]; #1;
            if ({dd_h, dd_t, dd_o} !== dd_vec[i][11:0]) begin
                if (n < 10)
                    $display("  ERROR: double_dabble d=%0d: got %h, schematic %h",
                             dd_in, {dd_h, dd_t, dd_o}, dd_vec[i][11:0]);
                n = n + 1;
            end
        end
        errors = errors + n;
        $display("  double_dabble : 512 vectors, %0d mismatches", n);

        // 4. three-digit display
        n = 0;
        for (i = 0; i < 1024; i = i + 1) begin
            bd_in = bd_vec[i][30:21]; #1;
            if ({bd_h, bd_t, bd_o} !== bd_vec[i][20:0]) begin
                if (n < 10)
                    $display("  ERROR: bcd_display3 ripple=%b d=%0d: got %h, schematic %h",
                             bd_in[9], bd_in[8:0], {bd_h, bd_t, bd_o}, bd_vec[i][20:0]);
                n = n + 1;
            end
        end
        errors = errors + n;
        $display("  bcd_display3  : 1024 vectors, %0d mismatches", n);

        // 5. ALU, exhaustive
        n = 0;
        for (i = 0; i < 131072; i = i + 1) begin
            al_in = i; #1;
            al_exp = al_in[7:0] + (al_in[15:8] ^ {8{al_in[16]}}) + al_in[16];
            if (al_r !== al_exp[7:0] || al_c !== al_exp[8] || al_z !== (al_exp[7:0] == 8'd0)) begin
                if (n < 10)
                    $display("  ERROR: alu a=%0d b=%0d sub=%b: got %0d c=%b z=%b",
                             al_in[7:0], al_in[15:8], al_in[16], al_r, al_c, al_z);
                n = n + 1;
            end
        end
        errors = errors + n;
        $display("  alu           : 131072 vectors, %0d mismatches", n);

        // 6. cpu_core: clk_en, RAM_INIT_FILE, HLT freeze, restart with CLR
        @(negedge clk); clr = 1'b1; repeat (2) @(negedge clk);
        clk_cycles = 0; en_cycles = 0; outs_seen = 0;   // the clock ran during tests 1-5
        clr = 1'b0;
        wait (c_halted === 1'b1 || clk_cycles > 3000);
        repeat (3) @(negedge clk);
        check_countdown(1);
        if (en_cycles != 195) begin
            $display("  ERROR: core run 1 took %0d enabled cycles, reference model says 195", en_cycles);
            errors = errors + 1;
        end
        snap_a = c_a; snap_out = c_out; snap_pc = c_pc; snap_step = c_step;
        repeat (30) @(negedge clk);                 // halted: nothing may change
        if (c_a !== snap_a || c_out !== snap_out || c_pc !== snap_pc || c_step !== snap_step) begin
            $display("  ERROR: CPU state changed while halted");
            errors = errors + 1;
        end
        outs_seen = 0;                              // CLR restarts the program
        clr = 1'b1; @(negedge clk); clr = 1'b0;
        if (c_halted || c_pc !== 4'd0 || c_step !== 4'd0) begin
            $display("  ERROR: CLR did not restart the CPU from a halt");
            errors = errors + 1;
        end
        wait (c_halted === 1'b1 || clk_cycles > 6000);
        repeat (3) @(negedge clk);
        check_countdown(2);
        $display("  cpu_core      : countdown with clk_en 1-in-3, %0d clocks; halt and restart checked",
                 clk_cycles);

        if (errors == 0) $display("PASS: unit tests");
        else             $display("FAIL: unit tests (%0d errors)", errors);
        $finish;
    end
endmodule
