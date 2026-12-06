// seg7_driver.v - BCD digit to 7-segment decoder with ripple blanking.
// Port of 7_seg_driver.bdf (the 7_seg_driver.vhd next to it is a Quartus
// export of the same schematic, with the same equations).
//
// Outputs are active low (a 0 lights the segment), for the common-anode
// displays on the DE2 and DE10-Lite. seg[0] = segment a ... seg[6] = segment g.
// Each segment is OFF (1) for the digits listed, as AND4 minterms in the
// schematic. Codes 10-15 light all segments ("8").
//
// Ripple blanking: if ripple_blanking is high and the digit is 0, every segment
// is turned off and ripple_blanking_carry goes high, so the next lower digit
// can blank its own leading zero.
`timescale 1ns / 1ps
`default_nettype none

module seg7_driver (
    input  wire [3:0] d,                      // D3..D0
    input  wire       ripple_blanking,        // Ripple_Blanking
    output wire [6:0] seg,                    // Seg_6..Seg_0, active low
    output wire       ripple_blanking_carry   // Ripple_Blanking_Carry
);
    // one-hot digit terms (the AND4 gates)
    wire is0 = (d == 4'd0), is1 = (d == 4'd1), is2 = (d == 4'd2), is3 = (d == 4'd3);
    wire is4 = (d == 4'd4), is5 = (d == 4'd5), is6 = (d == 4'd6), is7 = (d == 4'd7);
    wire is9 = (d == 4'd9);

    assign ripple_blanking_carry = ~(d[3] | d[2] | d[1] | d[0]) & ripple_blanking;  // OR4, NOT, AND2
    wire blank = ripple_blanking_carry;

    assign seg[0] = blank | is4 | is1;                          // a off: 1 4
    assign seg[1] = blank | is6 | is5;                          // b off: 5 6
    assign seg[2] = blank | is2;                                // c off: 2
    assign seg[3] = blank | is4 | is7 | is1;                    // d off: 1 4 7
    assign seg[4] = blank | is9 | is3 | is1 | is5 | is7 | is4;  // e off: 1 3 4 5 7 9
    assign seg[5] = blank | is1 | is3 | is7 | is2;              // f off: 1 2 3 7
    assign seg[6] = blank | is1 | is7 | is0;                    // g off: 0 1 7
endmodule

`default_nettype wire
