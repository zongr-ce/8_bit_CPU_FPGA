// alu.v - 8-bit add/subtract unit.
// Port of ALU.bdf: eight Adder cells in a ripple chain. Subtract inverts B with
// XORs and feeds the first carry-in, so the result is A + ~B + 1 = A - B
// (two's complement). IsZero is a NOR8 of the sum.
//
// In the schematic the sum also drives the bus through eight TRI buffers gated
// by Sum_out. That tri-state is modelled in cpu_core's bus multiplexer, so this
// module always outputs the sum (the schematic's LED_1..LED_8 outputs).
`timescale 1ns / 1ps
`default_nettype none

module alu (
    input  wire [7:0] a,          // A1..A8   (Register A)
    input  wire [7:0] b,          // B1..B8   (Register B)
    input  wire       subtract,   // Substract
    output wire [7:0] result,     // LED_1..LED_8 (and D1..D8 before the TRIs)
    output wire       c_out,      // C_out    (carry out of bit 7)
    output wire       is_zero     // IsZero   (NOR8 of the result)
);
    wire [7:0] b_eff = b ^ {8{subtract}};   // XOR inst12, inst16, ... inst40
    wire [8:0] carry;
    assign carry[0] = subtract;              // carry-in of the first Adder

    genvar i;
    generate
        for (i = 0; i < 8; i = i + 1) begin : bit_slice
            adder u_adder (
                .a     (a[i]),
                .b     (b_eff[i]),
                .c_in  (carry[i]),
                .sum   (result[i]),
                .c_out (carry[i+1])
            );
        end
    endgenerate

    assign c_out   = carry[8];
    assign is_zero = ~|result;               // NOR8 inst34
endmodule

`default_nettype wire
