// adder.v - 1-bit full adder.
// Port of Adder.bdf: two XORs for the sum, two AND2s and an OR2 for the carry.
`timescale 1ns / 1ps
`default_nettype none

module adder (
    input  wire a,
    input  wire b,
    input  wire c_in,
    output wire sum,
    output wire c_out
);
    wire a_xor_b = a ^ b;                       // XOR inst7
    assign sum   = a_xor_b ^ c_in;              // XOR inst
    assign c_out = (a & b) | (c_in & a_xor_b);  // AND2 inst6, AND2 inst1, OR2 inst5
endmodule

`default_nettype wire
