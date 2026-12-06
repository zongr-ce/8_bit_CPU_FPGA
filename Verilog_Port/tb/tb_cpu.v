// tb_cpu.v - self-checking system testbench for one program.
//
// Drives the board top level (top_de2) the way the documentation says to use
// the DE2 (documention_part2.pdf, "HOW TO USE THE COMPUTER WITH THE DE2 BOARD"):
//   1. press CLR computer, flip CLR_RAM up and down
//   2. PROG up, Code RAM up; for each address set MA/RAM switches, click RAM CLK
//   3. Code RAM and PROG down, press CLR computer
//   4. click the manual clock until the CPU halts (or a cycle limit)
// then checks the results and reads the RAM back through program mode.
//
// Plusargs:
//   +PROG=<file.hex>     16-byte program image ($readmemh), e.g. programs/*.hex
//   +EXPECT=<file>       expected results, e.g. programs/*.expect
//   +NAME=<text>         name for the PASS/FAIL line
//   +VCD=<file.vcd>      optional VCD dump
//   +TRACE               print one line per clock cycle
//
// Checks: every value written to OUT (in order), final A/B/flags/PC/halted,
// RAM contents (read back via program mode), the 7-segment pattern for the
// last OUT value, that every program byte reads back right after it is
// written, and that no two blocks drive the bus at once.
`timescale 1ns / 1ps

module tb_cpu;
    // ---------------- switches and keys (KEYs are active low, idle 1) -------
    reg       CLEAR_PROGRAM  = 1'b1;
    reg       Manual_Clk     = 1'b1;   // idle -> CPU clock low
    reg       CLK_swtich     = 1'b1;   // 1 = manual clock
    reg       ext_CLK2       = 1'b0;
    reg       PROG           = 1'b0;
    reg       RAM_RE         = 1'b0;   // "Code RAM"
    reg       RAM_PROG_CLOCK = 1'b1;   // "RAM CLK" key, idle high
    reg       CLR_RAM        = 1'b0;
    reg [3:0] MA             = 4'h0;
    reg [7:0] RAMD           = 8'h00;

    // ---------------- LEDs and displays ---------------------------------------
    wire       CLK, RUN_LED, CTRL_DIS, PROG_LED, Substract;
    wire [7:0] rega, regb, alu, bus, outr, ramled;
    wire [3:0] pc, addr, instr, micro;
    wire [6:0] hun, ten, one;

    top_de2 dut (
        .CLEAR_PROGRAM (CLEAR_PROGRAM), .Manual_Clk (Manual_Clk),
        .CLK_swtich (CLK_swtich), .ext_CLK2 (ext_CLK2),
        .PROG (PROG), .RAM_RE (RAM_RE), .RAM_PROG_CLOCK (RAM_PROG_CLOCK), .CLR_RAM (CLR_RAM),
        .MA1 (MA[0]), .MA2 (MA[1]), .MA3 (MA[2]), .MA4 (MA[3]),
        .RAM1 (RAMD[0]), .RAM2 (RAMD[1]), .RAM3 (RAMD[2]), .RAM4 (RAMD[3]),
        .RAM5 (RAMD[4]), .RAM6 (RAMD[5]), .RAM7 (RAMD[6]), .RAM8 (RAMD[7]),
        .CLK (CLK), .RUN_LED (RUN_LED), .CTRL_DIS (CTRL_DIS), .PROG_LED (PROG_LED),
        .Substract (Substract),
        .RegA_1 (rega[0]), .RegA_2 (rega[1]), .RegA_3 (rega[2]), .RegA_4 (rega[3]),
        .RegA_5 (rega[4]), .RegA_6 (rega[5]), .RegA_7 (rega[6]), .RegA_8 (rega[7]),
        .RegB_1 (regb[0]), .RegB_2 (regb[1]), .RegB_3 (regb[2]), .RegB_4 (regb[3]),
        .RegB_5 (regb[4]), .RegB_6 (regb[5]), .RegB_7 (regb[6]), .RegB_8 (regb[7]),
        .ALU_1 (alu[0]), .ALU_2 (alu[1]), .ALU_3 (alu[2]), .ALU_4 (alu[3]),
        .ALU_5 (alu[4]), .ALU_6 (alu[5]), .ALU_7 (alu[6]), .ALU_8 (alu[7]),
        .BUS_1 (bus[0]), .BUS_2 (bus[1]), .BUS_3 (bus[2]), .BUS_4 (bus[3]),
        .BUS_5 (bus[4]), .BUS_6 (bus[5]), .BUS_7 (bus[6]), .BUS_8 (bus[7]),
        .OUT_1 (outr[0]), .OUT_2 (outr[1]), .OUT_3 (outr[2]), .OUT_4 (outr[3]),
        .OUT_5 (outr[4]), .OUT_6 (outr[5]), .OUT_7 (outr[6]), .OUT_8 (outr[7]),
        .RAM_LED_1 (ramled[0]), .RAM_LED_2 (ramled[1]), .RAM_LED_3 (ramled[2]), .RAM_LED_4 (ramled[3]),
        .RAM_LED_5 (ramled[4]), .RAM_LED_6 (ramled[5]), .RAM_LED_7 (ramled[6]), .RAM_LED_8 (ramled[7]),
        .PC_1 (pc[0]), .PC_2 (pc[1]), .PC_3 (pc[2]), .PC_4 (pc[3]),
        .ADDR_1 (addr[0]), .ADDR_2 (addr[1]), .ADDR_3 (addr[2]), .ADDR_4 (addr[3]),
        .Instrution_1 (instr[0]), .Instrution_2 (instr[1]), .Instrution_3 (instr[2]), .Instrution_4 (instr[3]),
        .Microcounter_1 (micro[0]), .Microcounter_2 (micro[1]), .Microcounter_3 (micro[2]), .Microcounter_4 (micro[3]),
        .Hun_Seg_0 (hun[0]), .Hun_Seg_1 (hun[1]), .Hun_Seg_2 (hun[2]), .Hun_Seg_3 (hun[3]),
        .Hun_Seg_4 (hun[4]), .Hun_Seg_5 (hun[5]), .Hun_Seg_6 (hun[6]),
        .Ten_Seg_0 (ten[0]), .Ten_Seg_1 (ten[1]), .Ten_Seg_2 (ten[2]), .Ten_Seg_3 (ten[3]),
        .Ten_Seg_4 (ten[4]), .Ten_Seg_5 (ten[5]), .Ten_Seg_6 (ten[6]),
        .One_Seg_0 (one[0]), .One_Seg_1 (one[1]), .One_Seg_2 (one[2]), .One_Seg_3 (one[3]),
        .One_Seg_4 (one[4]), .One_Seg_5 (one[5]), .One_Seg_6 (one[6])
    );

    // internal signals that have no LED (simulation-only peeks)
    wire        halted = dut.u_core.halted;
    wire        zf     = dut.u_core.zero_flag;
    wire        cf     = dut.u_core.carry_flag;
    wire [7:0]  ir     = dut.u_core.ir;
    wire [19:0] cbus   = dut.u_core.control_bus;

    // ---------------- test data ------------------------------------------------
    reg [7:0]   image [0:15];
    reg [8*256-1:0] prog_file, expect_file, vcd_file;
    reg [8*64-1:0]  name;
    reg [8*16-1:0]  key;
    integer     fd, r, v, v2, v3, i;
    integer     max_cycles, cycles, errors;
    integer     n_exp_out, n_out, n_exp_ram;
    reg [7:0]   exp_out [0:63];
    reg [7:0]   got_out [0:63];
    reg [3:0]   exp_ram_addr [0:15];
    reg [7:0]   exp_ram_val  [0:15];
    reg         has_a, has_b, has_zf, has_cf, has_pc, has_halted, has_seg;
    reg [7:0]   exp_a, exp_b;
    reg [3:0]   exp_pc;
    reg         exp_zf, exp_cf, exp_halted;
    reg [6:0]   exp_hun, exp_ten, exp_one;
    reg         trace;
    integer     drivers, run_cycles, snap_n_out;
    reg [3:0]   snap_pc, snap_step;
    reg [7:0]   snap_a, snap_out;

    task fail;
        input [8*96-1:0] msg;
        begin
            errors = errors + 1;
            $display("  ERROR: %0s", msg);
        end
    endtask

    task read_expect;
        begin
            max_cycles = 1000; n_exp_out = 0; n_exp_ram = 0;
            has_a = 0; has_b = 0; has_zf = 0; has_cf = 0; has_pc = 0; has_halted = 0; has_seg = 0;
            fd = $fopen(expect_file, "r");
            if (fd == 0) begin
                $display("FAIL: cannot open expect file %0s", expect_file);
                $finish;
            end
            key = "";
            while (key != "end") begin
                r = $fscanf(fd, "%s", key);
                if (r != 1) key = "end";
                else if (key == "cycles") r = $fscanf(fd, "%d", max_cycles);
                else if (key == "out")    begin r = $fscanf(fd, "%h", v); exp_out[n_exp_out] = v; n_exp_out = n_exp_out + 1; end
                else if (key == "a")      begin r = $fscanf(fd, "%h", v); exp_a = v;  has_a = 1; end
                else if (key == "b")      begin r = $fscanf(fd, "%h", v); exp_b = v;  has_b = 1; end
                else if (key == "zf")     begin r = $fscanf(fd, "%h", v); exp_zf = v; has_zf = 1; end
                else if (key == "cf")     begin r = $fscanf(fd, "%h", v); exp_cf = v; has_cf = 1; end
                else if (key == "pc")     begin r = $fscanf(fd, "%h", v); exp_pc = v; has_pc = 1; end
                else if (key == "halted") begin r = $fscanf(fd, "%h", v); exp_halted = v; has_halted = 1; end
                else if (key == "ram")    begin
                    r = $fscanf(fd, "%h %h", v, v2);
                    exp_ram_addr[n_exp_ram] = v; exp_ram_val[n_exp_ram] = v2; n_exp_ram = n_exp_ram + 1;
                end
                else if (key == "seg")    begin
                    r = $fscanf(fd, "%h %h %h", v, v2, v3);
                    exp_hun = v; exp_ten = v2; exp_one = v3; has_seg = 1;
                end
                else if (key != "end") begin
                    $display("FAIL: unknown key '%0s' in %0s", key, expect_file);
                    $finish;
                end
            end
            $fclose(fd);
        end
    endtask

    task press_clear;           // "CLR computer" key
        begin
            CLEAR_PROGRAM = 1'b0; #100;
            CLEAR_PROGRAM = 1'b1; #100;
        end
    endtask

    // One click of the manual clock. Everything is checked just before the
    // rising edge, when the signals have settled.
    task cpu_clock;
        begin
            drivers = (cbus[7] & RUN_LED) + cbus[5] + cbus[4] + cbus[2] + cbus[14] + cbus[13];
            if (drivers > 1) begin
                $display("  ERROR: bus contention at cycle %0d (control bus %b)", cycles, cbus);
                errors = errors + 1;
            end
            if (trace)
                $display("  cyc %4d  T%-2d PC=%h IR=%h MAR=%h bus=%h A=%h B=%h OUT=%h ZF=%b CF=%b ctrl=%b",
                         cycles, micro, pc, ir, dut.u_core.mar, bus, rega, regb, outr, zf, cf, cbus);
            if (cbus[16]) begin                     // WE_OUTPUT_REG: OUT loads the bus
                if (n_out < 64) got_out[n_out] = bus;
                n_out = n_out + 1;
            end
            Manual_Clk = 1'b0;                      // key pressed: CPU clock rises
            #50;
            Manual_Clk = 1'b1;                      // key released
            #50;
            cycles = cycles + 1;
        end
    endtask

    initial begin
        errors = 0; n_out = 0; cycles = 0;
        if (!$value$plusargs("PROG=%s", prog_file) || !$value$plusargs("EXPECT=%s", expect_file)) begin
            $display("FAIL: run with +PROG=<file.hex> +EXPECT=<file.expect>");
            $finish;
        end
        if (!$value$plusargs("NAME=%s", name)) name = "program";
        if ($value$plusargs("VCD=%s", vcd_file)) begin
            $dumpfile(vcd_file);
            $dumpvars(0, tb_cpu);
        end
        trace = $test$plusargs("TRACE");
        for (i = 0; i < 16; i = i + 1) image[i] = 8'h00;
        $readmemh(prog_file, image);
        read_expect;
        $display("---- %0s: %0s", name, prog_file);

        // 1. clear the computer and the RAM
        #100;
        press_clear;
        CLR_RAM = 1'b1; #100;
        CLR_RAM = 1'b0; #100;

        // 2. program mode: PROG first, then Code RAM (raising PROG
        //    while Code RAM is already up gives the RAM a clock edge)
        PROG = 1'b1;   #100;
        RAM_RE = 1'b1; #100;
        if (RUN_LED !== 1'b0 || PROG_LED !== 1'b1) fail("RUN/PROG LEDs wrong in program mode");
        for (i = 0; i < 16; i = i + 1) begin
            MA = i; RAMD = image[i]; #50;
            RAM_PROG_CLOCK = 1'b0; #50;             // click "RAM CLK"
            RAM_PROG_CLOCK = 1'b1; #50;             // written on the release
            if (ramled !== image[i] || addr !== i[3:0]) begin
                $display("  ERROR: RAM[%0d] reads %h after writing %h", i, ramled, image[i]);
                errors = errors + 1;
            end
        end
        RAM_RE = 1'b0; #100;
        PROG   = 1'b0; #100;
        press_clear;

        // 3. run
        if (pc !== 4'd0 || micro !== 4'd0 || rega !== 8'd0 || outr !== 8'd0)
            fail("CLR did not clear PC / step / A / OUT");
        while (!halted && cycles < max_cycles)
            cpu_clock;
        run_cycles = cycles;

        // a halted CPU must stay put however often the clock is clicked
        if (halted) begin
            snap_pc = pc; snap_step = micro; snap_a = rega; snap_out = outr; snap_n_out = n_out;
            repeat (10) cpu_clock;
            if (!halted || pc !== snap_pc || micro !== snap_step || rega !== snap_a ||
                outr !== snap_out || n_out != snap_n_out)
                fail("CPU kept running after HLT");
        end

        // 4. results
        if (n_out != n_exp_out) begin
            $display("  ERROR: %0d values written to OUT, expected %0d", n_out, n_exp_out);
            errors = errors + 1;
        end
        for (i = 0; i < n_exp_out && i < n_out; i = i + 1)
            if (got_out[i] !== exp_out[i]) begin
                $display("  ERROR: OUT write #%0d = %0d, expected %0d", i + 1, got_out[i], exp_out[i]);
                errors = errors + 1;
            end
        if (has_halted && halted !== exp_halted) begin
            $display("  ERROR: halted = %b after %0d cycles, expected %b", halted, run_cycles, exp_halted);
            errors = errors + 1;
        end
        if (halted) begin                           // CLK LED must not blink while halted
            Manual_Clk = 1'b0; #20;
            if (CLK !== 1'b0) fail("CLK LED still shows the clock while halted");
            Manual_Clk = 1'b1; #20;
        end
        if (has_a  && rega !== exp_a)  begin $display("  ERROR: A = %h, expected %h", rega, exp_a);  errors = errors + 1; end
        if (has_b  && regb !== exp_b)  begin $display("  ERROR: B = %h, expected %h", regb, exp_b);  errors = errors + 1; end
        if (has_zf && zf   !== exp_zf) begin $display("  ERROR: ZF = %b, expected %b", zf, exp_zf);  errors = errors + 1; end
        if (has_cf && cf   !== exp_cf) begin $display("  ERROR: CF = %b, expected %b", cf, exp_cf);  errors = errors + 1; end
        if (has_pc && pc   !== exp_pc) begin $display("  ERROR: PC = %h, expected %h", pc, exp_pc);  errors = errors + 1; end
        if (has_seg && (hun !== exp_hun || ten !== exp_ten || one !== exp_one)) begin
            $display("  ERROR: display segments %h %h %h, expected %h %h %h (OUT = %0d)",
                     hun, ten, one, exp_hun, exp_ten, exp_one, outr);
            errors = errors + 1;
        end
        if (n_out > 0 && outr !== got_out[n_out - 1]) fail("OUT register does not hold the last value written");

        // 5. read the RAM back through program mode (Code RAM stays down)
        PROG = 1'b1; #100;
        for (i = 0; i < n_exp_ram; i = i + 1) begin
            MA = exp_ram_addr[i]; #50;
            if (ramled !== exp_ram_val[i]) begin
                $display("  ERROR: RAM[%0d] = %0d, expected %0d", exp_ram_addr[i], ramled, exp_ram_val[i]);
                errors = errors + 1;
            end
        end
        PROG = 1'b0; #100;

        // 6. verdict
        $write("  OUT writes:");
        for (i = 0; i < n_out && i < 64; i = i + 1) $write(" %0d", got_out[i]);
        $write("\n  final: A=%0d B=%0d OUT=%0d PC=%0d ZF=%b CF=%b halted=%b after %0d cycles\n",
               rega, regb, outr, pc, zf, cf, halted, run_cycles);
        if (errors == 0)
            $display("PASS: %0s", name);
        else
            $display("FAIL: %0s (%0d errors)", name, errors);
        $finish;
    end

    // safety net in case something hangs
    initial begin
        #10_000_000;
        $display("FAIL: %0s (testbench timeout)", name);
        $finish;
    end
endmodule
