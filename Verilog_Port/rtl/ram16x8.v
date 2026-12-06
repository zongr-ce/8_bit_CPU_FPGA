// ram16x8.v - 16 x 8-bit RAM built from registers.
// Port of RAM.bdf (4-to-16 address decoder: four NOTs and sixteen AND4s, then
// an AND2 with RE and an AND2 with WE per word) and RAM_Cells.bdf (sixteen
// Register blocks sharing CLK, CLR and the D0..D7 inputs, with their tri-state
// Q outputs tied together onto Q0..Q7).
//
// Writes happen on the rising edge of clk when we is high. Reads are
// combinational. When re is low no cell drives Q0..Q7; Quartus turns internal
// tri-states into AND/OR logic, so an undriven bus reads as 0, and q does the
// same here. clr clears all sixteen words asynchronously (the CLR_RAM switch).
//
// INIT_FILE (optional): $readmemh file used as the power-up contents. Quartus
// supports this for synthesis (power-up values); leave it empty to start from
// all zeros, as the schematic does.
`timescale 1ns / 1ps
`default_nettype none

module ram16x8 #(
    parameter INIT_FILE = ""
) (
    input  wire       clk,
    input  wire       clr,      // CLR: asynchronous clear of every word
    input  wire       we,       // WE: write d to mem[addr] on the rising edge
    input  wire       re,       // RE: drive mem[addr] onto q
    input  wire [3:0] addr,     // A3..A0
    input  wire [7:0] d,        // D7..D0
    output wire [7:0] q         // Q7..Q0 (also the RAM LEDs)
);
    reg [7:0] mem [0:15];
    integer i;

    initial begin
        if (INIT_FILE != "")
            $readmemh(INIT_FILE, mem);
    end

    always @(posedge clk or posedge clr) begin
        if (clr) begin
            for (i = 0; i < 16; i = i + 1)
                mem[i] <= 8'h00;
        end else if (we) begin
            mem[addr] <= d;
        end
    end

    assign q = re ? mem[addr] : 8'h00;
endmodule

`default_nettype wire
