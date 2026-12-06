// program_counter.v - 4-bit program counter.
// Port of ProgramCounter.bdf.
//
// Schematic: four Edge_Tri_D_FlipFlops wired as a ripple up-counter. Bit 0 is
// clocked by (CLK_enable AND CLK) and each higher bit by the NQ of the bit
// below. Loading is asynchronous: while WE is high, each flip-flop is forced
// through its Set (Dn AND WE) or Clear ((NOT Dn AND WE) OR RST) input, so the
// counter follows D0..D3 for as long as WE is asserted.
//
// Port: a synchronous counter on the CPU clock. WE (load) and CLK_enable (inc)
// are only asserted for one micro-step each, and that step always contains
// exactly one rising edge, so loading on that edge gives the same register
// value at every rising edge as the original. RST stays asynchronous.
//
// The schematic's Q0..Q3 TRI outputs (gated by RE) are modelled by the bus
// multiplexer in cpu_core; q is the LED_1..LED_4 output.
`timescale 1ns / 1ps
`default_nettype none

module program_counter (
    input  wire       clk,
    input  wire       rst,     // RST: asynchronous clear, active high
    input  wire       inc,     // CLK_enable (EN_PC_CLK): count on this edge
    input  wire       load,    // WE (WE_PC): load d on this edge
    input  wire [3:0] d,       // D0..D3 (bus[3:0])
    output reg  [3:0] q        // LED_1..LED_4
);
    always @(posedge clk or posedge rst) begin
        if (rst)
            q <= 4'd0;
        else if (load)
            q <= d;
        else if (inc)
            q <= q + 4'd1;
    end
endmodule

`default_nettype wire
