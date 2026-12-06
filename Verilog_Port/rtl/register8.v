// register8.v - N-bit register with load enable and asynchronous clear.
// Port of Register.bdf (default WIDTH = 8). Each bit in the schematic is an
// Edge_Tri_D_FlipFlop (a 7474-style positive-edge D flip-flop built from six
// NAND3 gates, with active-high async Set and Clear) fed by an AND/OR mux:
//     D = (WriteEnable & Dn) | (~WriteEnable & Qn)
// so the register keeps its value unless WriteEnable is high at the rising
// clock edge. Set is tied to GND inside Register.bdf.
//
// The schematic's eight output TRI buffers (gated by ReadEnable) are modelled
// by the bus multiplexer in cpu_core, so q here is always the stored value.
// The MAR and the flags register only use some of the bits in the schematic;
// cpu_core instantiates them with WIDTH = 4 and WIDTH = 2.
`timescale 1ns / 1ps
`default_nettype none

module register8 #(
    parameter WIDTH = 8
) (
    input  wire             clk,
    input  wire             clr,   // CLR: asynchronous, active high
    input  wire             we,    // WriteEnable: load d on the rising edge
    input  wire [WIDTH-1:0] d,     // D1..D8
    output reg  [WIDTH-1:0] q      // Q1..Q8
);
    always @(posedge clk or posedge clr) begin
        if (clr)
            q <= {WIDTH{1'b0}};
        else if (we)
            q <= d;
    end
endmodule

`default_nettype wire
