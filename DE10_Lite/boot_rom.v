// boot_rom.v - MIF-initialised program ROM for the DE10-Lite build.
//
// This is the MAX 10 rebuild of the RAM_7489 altsyncram megafunction from the
// original DE2 project (RAM_7489.vhd: Cyclone II, 16 x 8 single-port RAM,
// init file RAM_TEST.mif). In the original project that megafunction only
// fed the stand-alone RAM_7489_TEST.bdf schematic; the CPU itself stores its
// program in its own gate-level RAM (cpu/RAM.bdf -> RAM_Cells -> 16 x
// Register). Here the same altsyncram, re-targeted to MAX 10 M9K memory and
// turned into a 64 x 8 ROM, holds four 16-byte sample programs
// (cpu_programs.mif). The loader in DE10_Lite_CPU.v copies one of them into
// the CPU's RAM through the CPU's own programming inputs, the way the RAM
// was programmed by hand on the DE2.
//
// MAX 10 note: an initialised M9K needs a configuration mode that supports
// memory initialisation. The .qsf sets
//   INTERNAL_FLASH_UPDATE_MODE "SINGLE IMAGE WITH ERAM"
// (Device > Device and Pin Options > Configuration > "Single Compressed Image
// with Memory Initialization").

`timescale 1ns/1ps
module boot_rom (
    input  wire       clock,
    input  wire [5:0] address,   // {slot[1:0], word[3:0]}
    output wire [7:0] q
);

    wire [7:0] sub_wire0;
    assign q = sub_wire0;

    altsyncram altsyncram_component (
        .address_a      (address),
        .clock0         (clock),
        .q_a            (sub_wire0),
        .aclr0          (1'b0),
        .aclr1          (1'b0),
        .address_b      (1'b1),
        .addressstall_a (1'b0),
        .addressstall_b (1'b0),
        .byteena_a      (1'b1),
        .byteena_b      (1'b1),
        .clock1         (1'b1),
        .clocken0       (1'b1),
        .clocken1       (1'b1),
        .clocken2       (1'b1),
        .clocken3       (1'b1),
        .data_a         ({8{1'b1}}),
        .data_b         (1'b1),
        .eccstatus      (),
        .q_b            (),
        .rden_a         (1'b1),
        .rden_b         (1'b1),
        .wren_a         (1'b0),
        .wren_b         (1'b0)
    );
    defparam
        altsyncram_component.address_aclr_a         = "NONE",
        altsyncram_component.clock_enable_input_a   = "BYPASS",
        altsyncram_component.clock_enable_output_a  = "BYPASS",
        altsyncram_component.init_file              = "cpu_programs.mif",
        altsyncram_component.intended_device_family = "MAX 10",
        altsyncram_component.lpm_hint               = "ENABLE_RUNTIME_MOD=NO",
        altsyncram_component.lpm_type               = "altsyncram",
        altsyncram_component.numwords_a             = 64,
        altsyncram_component.operation_mode         = "ROM",
        altsyncram_component.outdata_aclr_a         = "NONE",
        altsyncram_component.outdata_reg_a          = "CLOCK0",
        altsyncram_component.ram_block_type         = "M9K",
        altsyncram_component.widthad_a              = 6,
        altsyncram_component.width_a                = 8,
        altsyncram_component.width_byteena_a        = 1;

endmodule
