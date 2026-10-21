# Validation performed

Date: 2026-10-21

## Current Windows review

- QuestaSim 2021.1 on Windows: all three RTL modules and both testbenches
  compiled with zero compiler errors or warnings.
- `vsim -c -do sim/modelsim.do`: both benches printed their `ALL ... TESTS PASSED`
  messages and the complete command returned exit code 0. See [questa.log](questa.log).
- Fixed the batch script's handling of `$finish`: the former `onbreak` handler
  returned exit code 1 after a successful first bench and skipped the second.
  The script now checks each bench's explicit `test_passed` flag before continuing.
- Negative check: a temporary copy of the master bench expected the wrong
  configuration value. Its `$fatal` stopped the test and the script returned
  exit code 1. The temporary source and log remain in ignored `build/` only.
- Reviewed the English/Persian Markdown, relative links, ignore rules and the
  supplied simulation/synthesis logs. Sensor settings were checked against the
  [TI datasheet](https://www.ti.com/lit/ds/symlink/tmp117.pdf).
- Added a GitHub Actions workflow for Verilog-2001 compilation, Icarus simulation
  and Yosys synthesis. It has not yet run on GitHub.

Icarus and Yosys were not available in the current Windows environment, so their
supplied results below were inspected rather than rerun. No functional RTL was
changed during this review; testbench changes only add completion flags.

## Supplied package validation

These results and their logs came with the original package:

- Icarus Verilog 12.0: RTL compiled separately using `-g2001 -Wall`, top `tmp117_top`, with no diagnostics.
- Icarus Verilog 12.0/vvp: both self-checking testbenches completed with exit code 0. See `simulation.log`.
- Yosys 0.33: `scripts/synth.ys` completed, including `hierarchy -check`, generic synthesis and `check -assert`. The structural checks reported 0 problems. No latch was inferred. See `yosys.log`.
- Generic synthesized core at default 50MHz parameters: 1,103 bit-level logic cells in total, including 202 flip-flop cells, no memories. This excludes the top-level reset synchronizer and pad tri-states. Counts are generic logic primitives, not FPGA LUTs or CPLD macrocells.

The simulation operates at 10MHz input clock and nominal 100kHz I2C. Integration startup/conversion/poll intervals are accelerated. The behavioral sensor model does not implement conversion timing, EEPROM, analog electrical behavior or ALERT. Supplied waveforms may exist locally in `waveforms/`, but VCD files are excluded from Git; rerun the benches to regenerate `build/i2c.vcd` and `build/tmp117.vcd`.

## Cases checked

- Configuration write 0x0220 to register 0x01.
- Big-endian temperature register read with repeated START.
- Master ACK of first read byte and NACK of second read byte.
- Positive, negative, zero and fractional signed raw values.
- NACK at every transmitted byte in both read and write paths.
- Wrong address and absent device.
- Finite clock stretch; timeout while SCL or SDA is stuck before START.
- A valid read after externally stuck lines are released.
- Reset while a transaction is active releases master pad enables.
- Configuration failure/retry and read failure/reconfiguration in the full top.
- Temperature is retained on errors and valid pulses last one clock.

## Not executed

Vivado/Quartus implementation flows, target-specific place/route, CPLD fit,
programming and physical sensor/board validation were not executed and are
not claimed. Build files for vendor tools are templates requiring real board
information. Generic synthesis does not establish timing closure or device fit.

## Original package runtime note

Validation tools were unpacked into a writable local tools directory instead
of system installation. Yosys ran with an environment-only shim resolving its
own executable path because this runtime does not expose `/proc/self/exe`.
The RTL and synthesis script were unchanged by that workaround. Auxiliary
runtime tools and shim are not included in the deliverable.
