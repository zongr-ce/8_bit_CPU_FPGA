// micro_instruction_counter.v - 4-bit micro-step counter (T0..T15).
// Port of MicroInstructionCounter.bdf plus the Edge_Tri_D_FlipFlop "inst28"
// and OR2 "inst29" that feed its reset in 8Bit_computer_diagram.bdf.
//
// Schematic: a 4-bit ripple counter clocked on NOT CLK (it advances on the
// falling edge). Its asynchronous RST is
//     RST = ControlBus[0] (clear)  OR  Q of a D flip-flop that samples the
//           control unit's Reset_counter output on the rising edge.
// So when the last step of an instruction asserts Reset_counter, the rising
// edge in the middle of that step sets the flip-flop, which forces the counter
// to T0 straight away. The flip-flop stays set until the next rising edge,
// which holds the counter at T0 through the following falling edge. Result:
// the reset step gets one rising edge, then T0 gets the next one, then T1, ...
//
// Port: a synchronous counter on the rising edge. If Reset_counter is high at
// an edge the next step is T0, otherwise step + 1 (15 wraps to 0, as the ripple
// counter does). At every rising edge the control unit sees the same step as
// in the original, so every register transfer happens on the same edge.
// The clear stays asynchronous.
`timescale 1ns / 1ps
`default_nettype none

module micro_instruction_counter (
    input  wire       clk,
    input  wire       rst,            // ControlBus[0]: asynchronous clear
    input  wire       ce,             // clock enable (CPU running and not halted)
    input  wire       reset_counter,  // Reset_counter from the control unit
    output reg  [3:0] step            // C3..C0
);
    always @(posedge clk or posedge rst) begin
        if (rst)
            step <= 4'd0;
        else if (ce) begin
            if (reset_counter)
                step <= 4'd0;
            else
                step <= step + 4'd1;
        end
    end
endmodule

`default_nettype wire
