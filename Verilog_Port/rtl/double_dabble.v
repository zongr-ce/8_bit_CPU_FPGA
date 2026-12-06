// double_dabble.v - 9-bit binary to 3-digit BCD converter.
// Port of Double_Dabble.bdf: nine Dabble cells wired as the classic
// shift-and-add-3 array, with the same cell-to-cell wiring as the schematic.
//
// Two cell inputs (inst1.D3 and inst4.D3) are unconnected in the schematic;
// Quartus ties unconnected inputs to the pin default (GND), so they are 0 here.
// Hundreds_3 has no source in the schematic (Quartus warning 275043) and is 0.
// ones[0] is wired straight from d[0].
`timescale 1ns / 1ps
`default_nettype none

module double_dabble (
    input  wire [8:0] d,          // D8..D0 (the CPU top level ties D8 to 0)
    output wire [3:0] hundreds,   // Hundreds_3..Hundreds_0
    output wire [3:0] tens,       // Tens_3..Tens_0
    output wire [3:0] ones        // Ones_3..Ones_0
);
    // q of each cell, MSB first (see dabble.v for the bit order)
    wire [3:0] q1, q2, q3, q4, q5, q6, q7, q8, q9;

    dabble inst1 (.d({1'b0,  d[8],  d[7],  d[6]}), .q(q1));
    dabble inst2 (.d({q1[2], q1[1], q1[0], d[5]}), .q(q2));
    dabble inst3 (.d({q2[2], q2[1], q2[0], d[4]}), .q(q3));
    dabble inst5 (.d({q3[2], q3[1], q3[0], d[3]}), .q(q5));
    dabble inst7 (.d({q5[2], q5[1], q5[0], d[2]}), .q(q7));
    dabble inst9 (.d({q7[2], q7[1], q7[0], d[1]}), .q(q9));
    dabble inst4 (.d({1'b0,  q1[3], q2[3], q3[3]}), .q(q4));
    dabble inst6 (.d({q4[2], q4[1], q4[0], q5[3]}), .q(q6));
    dabble inst8 (.d({q6[2], q6[1], q6[0], q7[3]}), .q(q8));

    assign hundreds = {1'b0, q4[3], q6[3], q8[3]};
    assign tens     = {q8[2], q8[1], q8[0], q9[3]};
    assign ones     = {q9[2], q9[1], q9[0], d[0]};
endmodule

`default_nettype wire
