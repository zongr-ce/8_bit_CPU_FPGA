// bcd_display3.v - 3-digit decimal display driver.
// Port of 3_7segments_BCD_Display.bdf: a Double_Dabble converter feeding three
// 7_seg_driver blocks. Ripple blanking chains hundreds -> tens, so leading
// zeros are blanked. The ones digit's Ripple_Blanking input is unconnected in
// the schematic (pin default GND), so the ones digit always shows, including
// a single "0".
`timescale 1ns / 1ps
`default_nettype none

module bcd_display3 (
    input  wire [8:0] d,          // D8..D0 (the CPU top level ties D8 to 0)
    input  wire       ripple,     // Ripple: 1 = blank leading zeros
    output wire [6:0] hun_seg,    // Hun_Seg_6..0, active low
    output wire [6:0] ten_seg,    // Ten_Seg_6..0, active low
    output wire [6:0] one_seg     // One_Seg_6..0, active low
);
    wire [3:0] hundreds, tens, ones;
    wire       hun_rbc, ten_rbc_unused, one_rbc_unused;

    double_dabble u_dd (.d(d), .hundreds(hundreds), .tens(tens), .ones(ones));

    seg7_driver u_hun (.d(hundreds), .ripple_blanking(ripple),
                       .seg(hun_seg), .ripple_blanking_carry(hun_rbc));
    seg7_driver u_ten (.d(tens), .ripple_blanking(hun_rbc),
                       .seg(ten_seg), .ripple_blanking_carry(ten_rbc_unused));
    seg7_driver u_one (.d(ones), .ripple_blanking(1'b0),
                       .seg(one_seg), .ripple_blanking_carry(one_rbc_unused));
endmodule

`default_nettype wire
