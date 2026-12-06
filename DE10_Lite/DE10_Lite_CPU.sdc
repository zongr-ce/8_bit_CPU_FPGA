# DE10_Lite_CPU.sdc - timing constraints for the DE10-Lite build.
#
# Two kinds of clock exist in this design:
#
#  1. MAX10_CLK1_50, the 50 MHz board oscillator. Everything in
#     DE10_Lite_CPU.v (synchronisers, debouncers, boot loader, program-mode
#     sequencer, clock divider and the registers that drive the CPU's inputs)
#     and the boot ROM run on it. These are ordinary flip-flops and RAM, and
#     the Timing Analyzer times every path between them.
#
#  2. The CPU's own clocks. The CPU has no FPGA flip-flops: every bit of
#     storage is a 7474-style edge-triggered flip-flop built from six NAND3
#     gates (cpu/Edge_Tri_D_FlipFlop.bdf), i.e. a combinational loop. Its clock
#     comes from three wrapper registers, which the clocks below name so that
#     no clock is left unconstrained:
#        c_ext      auto clock (ext_CLK2), 1 Hz to 1 kHz      -> CPU_AUTO_CLK
#        c_manual_n single-step key (Manual_Clk), debounced    -> CPU_STEP_CLK
#        c_ram_clk  RAM write strobe (RAM_PROG_CLOCK) used by
#                   the boot loader and PROGRAM mode           -> RAM_PROG_CLK
#     The periods are the fastest each one can run.

# 50 MHz board oscillator (MAX10_CLK1_50, PIN_P11)
create_clock -name MAX10_CLK1_50 -period 20.000 [get_ports {MAX10_CLK1_50}]

# CPU clock sources. Fastest rates: auto clock 1 kHz (2 x HALF_1KHZ = 50,000
# cycles of 50 MHz); RAM write strobe 2 x PHASE_CYCLES = 512 cycles. The
# single-step key can't go faster than 50 Hz (a debounced press needs 2 x
# DEBOUNCE_CYCLES = 20 ms), but the Timing Analyzer rejects periods over
# 2.1 ms, so it gets the same 1 kHz bound as the auto clock.
create_generated_clock -name CPU_AUTO_CLK -source [get_ports {MAX10_CLK1_50}] \
    -divide_by 50000 [get_registers {c_ext}]
create_generated_clock -name CPU_STEP_CLK -source [get_ports {MAX10_CLK1_50}] \
    -divide_by 50000 [get_registers {c_manual_n}]
create_generated_clock -name RAM_PROG_CLK -source [get_ports {MAX10_CLK1_50}] \
    -divide_by 512 [get_registers {c_ram_clk}]

derive_pll_clocks
derive_clock_uncertainty

# The wrapper never changes a CPU input close to a CPU clock edge it makes:
# the boot loader and PROGRAM mode hold the address/data/write-enable steady
# for PHASE_CYCLES (5.12 us) on each side of the RAM write strobe, and the
# CPU is held in clear for 1 ms after a load or after leaving PROGRAM mode.
# In RUN mode the only inputs that change are the clock itself and the
# debounced KEY0 reset, which is asynchronous by design (on the DE2 it was a
# raw push-button). So the 50 MHz domain and the CPU clocks are asynchronous.
set_clock_groups -asynchronous \
    -group {MAX10_CLK1_50} \
    -group {CPU_AUTO_CLK CPU_STEP_CLK RAM_PROG_CLK}

# Inside the CPU there is nothing the Timing Analyzer can time correctly. It
# cuts each NAND-loop flip-flop at an arbitrary gate, calls that gate a latch
# (warning 335093), and then checks the CPU clock arriving at that gate
# through the loop against the same clock arriving as "data": a flip-flop's
# own internal clock path, not a transfer between two storage elements. The
# resulting recovery/removal numbers are meaningless, so they are not
# analysed. The CPU's gate-level behaviour with real routing delays was checked
# by post-fit timing simulation instead.
set_false_path -from [get_clocks {CPU_AUTO_CLK CPU_STEP_CLK RAM_PROG_CLK}] \
               -to   [get_clocks {CPU_AUTO_CLK CPU_STEP_CLK RAM_PROG_CLK}]

# Switches and push-buttons are asynchronous to the 50 MHz clock; the design
# runs them through two-flop synchronisers (and a debouncer for the keys).
set_false_path -from [get_ports {SW[*] KEY[*]}]

# LEDs and seven-segment displays are human-visible outputs with no timing
# requirement; most of them show the CPU's state through its own logic.
set_false_path -to [get_ports {LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]
