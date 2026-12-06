# Flashing the CPU onto a DE10-Lite

The compiled files are already in `output_files/`:

- `DE10_Lite_CPU.sof` loads over JTAG and is lost when the board is powered off.
- `DE10_Lite_CPU.pof` goes into the board's internal flash and stays after power-off.

You need Quartus Prime Lite 25.1 with MAX 10 support, or the standalone Quartus Programmer.
Run the commands below from this `DE10_Lite` folder.

## 1. Install the USB-Blaster driver (once)

1. Plug the board into the PC with the USB cable. The cable also powers the board.
2. Open **Device Manager**. The board shows up as **USB-Blaster** under *Other devices*.
3. Right-click it, choose **Update driver**, then **Browse my computer for drivers**, and pick
   `C:\intelFPGA_lite\25.1std\quartus\drivers\usb-blaster` (tick *Include subfolders*).
4. It now shows as **Altera USB-Blaster** under *Universal Serial Bus controllers*. To check:

```powershell
C:\intelFPGA_lite\25.1std\quartus\bin64\jtagconfig.exe
```

It should list `USB-Blaster [USB-0]` with a `10M50DA` device.

## 2. Flash the board

### Permanent (`.pof`, survives power-off)

In Quartus, open **Tools → Programmer**. Click **Hardware Setup** and pick *USB-Blaster*, with
Mode set to **JTAG**. Add `output_files/DE10_Lite_CPU.pof`, tick **Program/Configure** and
**Verify**, then click **Start**. It takes about 30 seconds.

Or from the command line:

```powershell
C:\intelFPGA_lite\25.1std\quartus\bin64\quartus_pgm.exe -c USB-Blaster -m JTAG -o "pv;output_files/DE10_Lite_CPU.pof"
```

Unplug the USB cable and plug it back in. The CPU starts by itself.

### Temporary (`.sof`, for a quick test)

Same as above, but add `output_files/DE10_Lite_CPU.sof` instead and tick **Program/Configure**.

```powershell
C:\intelFPGA_lite\25.1std\quartus\bin64\quartus_pgm.exe -c USB-Blaster -m JTAG -o "p;output_files/DE10_Lite_CPU.sof"
```

The CPU starts right away. After a power cycle the board goes back to whatever is in its flash.
