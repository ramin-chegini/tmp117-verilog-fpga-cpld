# TMP117 Verilog driver for FPGA and CPLD

[راهنمای کامل فارسی](README_FA.md) · [Validation](reports/VALIDATION.md) · [MIT license](LICENSE)

A portable, single-clock Verilog-2001 implementation that configures a TI
TMP117 temperature sensor and periodically reads its signed temperature register
over I2C. The RTL has no vendor IP dependencies. Testbenches use SystemVerilog.

## Features

- Open-drain SCL/SDA pads, with external pull-up resistors required.
- 16-bit register writes and reads, big-endian byte order and repeated START.
- ACK/NACK handling, clock-stretch timeout and automatic retry/reconfiguration.
- Signed raw temperature output with a one-clock valid pulse; the last good
  sample is retained when a transaction fails.
- Independent, self-checking I2C master and full-controller testbenches.
- Generic Yosys synthesis check and configurable Vivado/Quartus build templates.

## Quick start

Run all commands from this directory, which contains `Makefile` and `rtl/`.
Install Icarus Verilog and GNU Make, then run:

```sh
make sim
```

Successful simulation prints both messages and exits with code zero:

```text
ALL MASTER TESTS PASSED
ALL TOP TESTS PASSED
```

Waveforms are generated as `build/i2c.vcd` and `build/tmp117.vcd`:

```sh
gtkwave build/tmp117.vcd
```

On Windows, the equivalent commands without Make are:

```bat
if not exist build mkdir build
iverilog -g2005-sv -Wall -s tb_i2c_reg16_master -o build/master.vvp rtl/i2c_reg16_master.v rtl/tmp117_controller.v rtl/tmp117_top.v sim/tmp117_model.v sim/tb_i2c_reg16_master.v
vvp build/master.vvp
iverilog -g2005-sv -Wall -s tb_tmp117_top -o build/top.vvp rtl/i2c_reg16_master.v rtl/tmp117_controller.v rtl/tmp117_top.v sim/tmp117_model.v sim/tb_tmp117_top.v
vvp build/top.vvp
```

With ModelSim/Questa available on PATH:

```sh
vsim -c -do sim/modelsim.do
```

This runs both benches and checks explicit success flags, returning a nonzero
exit code if a bench fails or stops before completing. The script was checked
with QuestaSim 2021.1 on Windows; see the [validation report](reports/VALIDATION.md).

For a generic structural synthesis check, install Yosys and run:

```sh
make synth
```

This synthesizes the pad-free `tmp117_controller` core, checks hierarchy and
connectivity, and writes `build/yosys.log` and `build/tmp117_core.json`.
Generic cell counts do not establish FPGA/CPLD fit or timing closure.

## Project layout

| Path | Purpose |
|---|---|
| `rtl/i2c_reg16_master.v` | Register-level I2C master with timeout |
| `rtl/tmp117_controller.v` | Startup, sensor configuration, polling and retry |
| `rtl/tmp117_top.v` | Reset synchronizer and open-drain pad wrapper |
| `sim/` | Behavioral sensor, testbenches and ModelSim/Questa script |
| `constraints/` | Timing templates and board pin examples |
| `scripts/` | Yosys, Vivado and Quartus build scripts |
| `reports/` | Recorded validation results and logs |
| `.github/workflows/validate.yml` | Icarus and Yosys checks on push/pull request |

Generated build outputs and VCD waveforms are excluded from Git. Previously
supplied waveforms may exist locally; rerun simulation to regenerate them.

## Hardware connection

Use compatible sensor supply and FPGA/CPLD I/O bank voltages, with common ground.
For a typical 3.3 V setup:

| TMP117 signal | Connection |
|---|---|
| V+ | Compatible supply, e.g. 3.3 V |
| GND | Common ground |
| SCL | Top-level `scl`, external pull-up to the allowed I/O voltage |
| SDA | Top-level `sda`, external pull-up to the same voltage |
| ADD0 | GND for the default 7-bit address `0x48` |
| ALERT | Unused by this design |

Fit a 100 nF bypass capacitor near the sensor. A 4.7 kOhm pull-up is a starting
point for a short 100 kHz bus; choose the final value using bus capacitance,
rise time and sink-current limits. Check for pull-ups already fitted to modules.
Hold reset active during power-up. Pin numbers depend on the sensor package.

## Interface and defaults

The top-level module is `tmp117_top`:

| Port | Meaning |
|---|---|
| `clk`, `reset_n` | System clock and active-low reset; reset release is synchronized |
| `scl`, `sda` | Bidirectional open-drain bus pads |
| `temperature_raw[15:0]` | Signed two's-complement temperature; initially zero |
| `temperature_valid` | One-clock pulse on a successful temperature read |
| `configured` | Configuration write acknowledged; no readback verification |
| `busy` | I2C transaction active; excludes conversion/polling waits |
| `last_error[1:0]` | `0`: success, `1`: NACK, `2`: bus/clock timeout |
| `error_pulse` | One-clock pulse on a failed transaction |

Do not use the initial raw value as a measurement before the first valid pulse.
The valid pulse confirms a protocol read; it does not guarantee a fresh sensor
conversion. Data-ready and ALERT are not used.

| Parameter | Default |
|---|---:|
| `CLK_HZ` | 50000000 |
| `I2C_HZ` | 100000 |
| `DEVICE_ADDR` | `7'h48` |
| `POWERUP_CYCLES` | `CLK_HZ/100` (10 ms) |
| `CONVERSION_CYCLES` | `CLK_HZ` (1 s) |
| `POLL_CYCLES` | `CLK_HZ` (1 s) |
| `TIMEOUT_CYCLES` | `CLK_HZ/100` (10 ms without progress) |

The controller writes `16'h0220` to configuration register `8'h01`, waits for
conversion, then reads temperature register `8'h00`. This selects continuous
conversion, eight-sample averaging and a one-second conversion cycle. After a
failed transaction it clears `configured`, waits, and configures the sensor
again before resuming reads. Sample intervals include transaction time.

Use positive 32-bit integer cycle counts, `CLK_HZ >= 1000000`, and
`CLK_HZ >= 20 * I2C_HZ`. The intended I2C range is 1 to 100 kHz. Hardware should
retain the one-second conversion wait for the default configuration. Simulation
shortens waits; its sensor model does not model conversion timing.

## Temperature conversion

```text
temperature_C = signed(temperature_raw) / 128.0
```

Examples: `16'h0C80` is 25 C, `16'hF380` is -25 C, and `16'h0010` is 0.125 C.
Keeping the raw format avoids extra arithmetic resources on small CPLDs.

## Building for a board

Select your exact device/package, assign every exposed port using the board
schematic, and match both `CLK_HZ` and timing constraints to the oscillator.
The `.example` pin files contain commented examples, not active board mappings.
The supplied vendor scripts use the default 50 MHz RTL parameters.

Example invocations in a POSIX-compatible shell:

```sh
TMP117_PART=xc7a35tcpg236-1 TMP117_PINS=/absolute/path/board_pins.xdc vivado -mode batch -source scripts/vivado_build.tcl
TMP117_FAMILY="MAX 10" TMP117_DEVICE=YOUR_EXACT_PART TMP117_PINS=/absolute/path/board_pins.tcl quartus_sh -t scripts/quartus_build.tcl
```

Replace the example device and pin file with your board details. Add output
timing constraints for the actual consumer. Check DRC, timing, utilization and
pin reports before programming. Small CPLD fit is not guaranteed. No board-specific
BIT/POF/SVF image is included, and vendor implementation flows remain unvalidated.

## Limits and validation

This is a single-master design with no arbitration or automatic nine-clock bus
clear. A timeout releases the master outputs; persistent physical bus faults may
still require external recovery. There is no independent digital glitch filter.
The sensor model covers the used protocol, not EEPROM, ALERT or analog behavior.
Simulation does not replace measurement and testing on the target board.

See [reports/VALIDATION.md](reports/VALIDATION.md) for executed tests, tool
versions and the distinction between supplied results and the current review.

## Reference and license

Sensor register settings, addressing and temperature format follow the
[official TI TMP117 datasheet, Rev. D](https://www.ti.com/lit/ds/symlink/tmp117.pdf).
Project code is distributed under the [MIT license](LICENSE).
