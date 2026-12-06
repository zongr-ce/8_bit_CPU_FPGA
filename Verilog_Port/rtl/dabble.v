// dabble.v - one double-dabble "add 3 if >= 5" cell.
// Port of Dabble.bdf, gate for gate (three XORs, four NOR2s, an OR2, an AND2).
// Computes q = (d >= 5) ? d + 3 : d for d in 0..9.
//
// Bit order: here d[3] and q[3] are the MSBs. In the schematic the input pins
// are D3 (MSB) .. D0, but the outputs are numbered the other way round:
// Q0 is the MSB and Q3 the LSB. So q[3] = Q0, q[2] = Q1, q[1] = Q2, q[0] = Q3.
`timescale 1ns / 1ps
`default_nettype none

module dabble (
    input  wire [3:0] d,
    output wire [3:0] q
);
    wire x03  = d[0] ^ d[3];                 // XOR inst
    wire x31  = d[3] ^ d[1];                 // XOR inst1
    wire n23  = ~(d[2] | d[3]);              // NOR2 inst4
    wire nx   = ~(x31 | x03);                // NOR2 inst5
    wire msb  = ~(n23 | nx);                 // NOR2 inst6  -> Q0
    wire o8   = x03 | n23;                   // OR2  inst8

    assign q[3] = msb;                       // Q0
    assign q[2] = ~(d[1] | o8);              // NOR2 inst7  -> Q1
    assign q[1] = o8 & x31;                  // AND2 inst9  -> Q2
    assign q[0] = msb ^ d[0];                // XOR  inst3  -> Q3
endmodule

`default_nettype wire
