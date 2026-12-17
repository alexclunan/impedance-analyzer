# Four-channel receiver revisions A, B and C

The root `rebuild.tcl` includes all three revisions in the main `full_design`. The 16-word address map and DMA layout remain unchanged. The new `iza_registers.v` implements the AXI4-Lite register file from the exported pin map. Run the receiver with correction disabled to evaluate A first. This keeps latency identical in both modes.

## Revision A

* `iza_reload.v` holds the tap, TLAST and pending valid bits until each of four reload ports accepts that tap. Each FIR configuration and each of eight CIC rate changes has independent acknowledgement. A 65,535-clock watchdog flags a stuck transaction. Stop acquisition, disarm and leave the processing pipeline out of reset throughout upload. Never change settings during a shot.
* REG3 still uses a toggling bit 31. Send RESET, 999 signed 16-bit PUSHes, then COMMIT. Hold each register value for at least four 200 MHz clocks, with no competing writer. The existing UDP transactions provide ample spacing. Rate 0 retains the current rate. Use 1000, 2000, 4000 or 8000. Use a full coefficient frame with a positive power-of-two sum. No folded half sets. The raw Python API and direct register writes require caller validation.
* A loader fault is sticky until the PL is reinitialized. A new upload cannot safely recover an interrupted FIR transaction. Pipeline reset alone restores the CIC default R=1000, retains FIR gain and taps, and clears stream diagnostics. Recommit the intended rate before acquiring. Wait for the epoch increment and settling flag to clear. The holdoff is 1,004 FIR output samples after reset or commit. Only use unchanged rates with matching filter designs.
* `iza_integrity.v` multiplies signed I and Q by 2^(22 − log2(sum)), rounds ties away from zero and saturates to 48 bits. The initial archived 300 Hz coefficient file defines the reference. This gives consistent relative gain across reloads. Absolute impedance and upstream clipping require bench calibration. XSim produced 8,000,000,000,000 for constant CIC input 0x08000000 at every rate. Applying a second R⁴ correction would introduce an error.
* The aligner holds one CORDIC result per channel, accepts up to 15 cycles of skew, discards partial or duplicate frames, and counts faults. A matched register stage adds one 200 MHz clock to the mixer inputs while the DAC remains unchanged. The existing combiner still samples raw ADC at the resulting frame strobe. Account for the new processing latency when comparing raw ADC, demodulation and downstream timestamps.

## Revision B

`iza_predict.v` works independently on I and Q after normalization and before CORDIC. It subtracts the block's first sample for estimation only, weights the block with a periodic Hann window, and projects onto sines and cosines at integer multiples of 60 Hz. Five completed 50 ms estimates feed a component-wise median. Only that previous history predicts the current block. It takes three contaminated blocks out of five to dominate a median. Persistent periodic signals at the same frequencies can be removed too.

The estimator drops 10 low bits, uses Q15 reference tables and a 70-bit accumulator. Both selectable models share the same datapath. The multiplier evaluates all 20 terms in either mode. Through data retain all 48 bits before final subtraction and saturation. At 200 MHz, 366 clocks per predictor sample (1.83 µs) fit the shortest 1,000-clock interval. The warm-up passes uncorrected data and inhibits trigger arming until all enabled lanes are ready. Wait for fresh status and issue a new trigger edge. A request during warm-up is lost.

## Revision C

Use the updated desktop and card together. One control PC owns the register file. Do not run another control client during acquisition.

1. Select one or two active TX tones starting at TX0. Set gain, amplitudes and filter first. In **Filter**, leave **Require verified pairs to record** checked. Choose eight or ten harmonics and click **Pair and track**. This disarms the trigger, disables the raw ADC monitor and reuses spare receivers. RX0 and RX1 receive correction. RX2 and RX3 are their uncorrected twins with TX2 and TX3 disabled. With a single tone only RX0 and RX2 stream. The reference is post-FIR and post-CORDIC. Compare phase relative to each lane's baseline.
2. The desktop verifies the revision, the applied mask, rate, freeze state, reload epoch, fault bits and learning status. A full-rate recording writes the twins alongside the corrected samples. Files use channel number plus one. Keep the validity sidecars, `meta.json` and `correction.jsonl` with the session. The log gives the active trim in mHz, hardware words, PL timestamps and per-tone suppression in dB. Line arrays contain RMS degrees ordered from harmonic one through eight or ten.
3. A 500 ms poll, preflight, final readback and continuous frame checks guard the recording. A fault stops the recording and marks it failed. A partial file can still contain suspect samples from the polling interval. Losing the controller leaves the last applied oscillator trim on the FPGA. The desktop interlock does not replace the trigger watchdog. Clearing the checkbox selects unverified diagnostic recording only.
4. Allow for 64 Mbit/s of payload at four lanes and 200 kS/s before packet overhead, plus 45.6 MB/s for the recording. Host recording decimation only reduces disk load. Check actual UDP throughput on the bench. The internal debug ILA depth is 32,768 instead of 131,072 to free block RAM. This does not change acquisition buffers.

The desktop estimates phase advance from four 250 ms Hann projections of the strongest reference fundamental each second. It requires at least 0.001° peak and a median absolute frequency deviation below 0.08 Hz. With lock, it applies half the remaining error toward the measured frequency within ±300 mHz, ignoring updates smaller than 2 mHz. A signed fractional accumulator adjusts the shared fundamental of the eight or ten terms by one table tick per 20,000 mHz-sample units at 200 kS/s, scaled by the CIC rate. Changes preserve oscillator phase, the 50 ms estimator clock and the five-block history. All sample-by-sample subtraction stays on the FPGA.

Verification uses block averages at 5 kS/s, unwraps before averaging, and takes median subwindow power. Require 6 dB phase suppression in aggregate and on every reference harmonic at least 0.003° RMS and 10% of the aggregate reference RMS. A pair below 0.001° RMS on both sides is exempt from the aggregate threshold. The strongest fundamental must still provide line lock. These are initial engineering thresholds. They do not establish event fidelity, identify the physical source or reject every possible interference waveform.

### Routed Revision C build

Vivado 2025.2 on XC7Z020-2, 17 December 2026. Explore placement, AggressiveExplore physical optimization and Explore routing met the specified constraints. Worst setup slack was +0.043 ns, hold +0.015 ns. Zero unconstrained internal endpoints and zero DRC errors. The design used 36,723 LUTs, 46,186 registers, 85.5 BRAM tiles and 149 DSPs. Default routing missed setup and was excluded. The release bitstream SHA-256 is `778bd4ae18c61e94d71be33e1a47c0a20d24ee1c65512a11975381f09b6bc263`.

Two critical CDC-12 warnings remain where multi-clock reset sources enter the ADC FIFO synchronizer. Nine inputs and 23 outputs lack delay constraints. These are also present in the A/B reports. Verify reset sequencing, external interfaces and the actual cold boot on hardware. The 185,000-pair predictor simulation includes signed trim changes before and after learning at a constant 366 clocks of latency. A six-second local UDP test with four channels at 50 and 200 kS/s accepted and wrote all 299,988 and 1,199,988 frames respectively. This measured host ingest, verification and disk writing with synthetic packets. It excludes the PS, physical Ethernet link and live plotting.

### Control and readback

In the desktop filter panel, use **60 Hz correction**. Read the current request, select the receiver channels and apply. Leave all channels clear for bypass. The controls never write automatically on connection.

From `pc` with the revised FPGA only, use `python iza_ctrl.py ripple 0x1 --harmonics 8` to correct RX0. Use `ripple 0` for bypass. The mask selects physical channels. Tone changes, PGA changes, mask changes, harmonic count changes, filter commits and `--relearn` start a new learning period on all channels. Use `--freeze` for a fixed estimate after warm-up. Changing freeze alone retains the estimate. Freezing makes the estimate vulnerable to line drift.

| Register | Contents |
| --- | --- |
| ANALOG1 | 3:0 PGA unchanged, 7:4 correction mask, 8 selects ten instead of eight, 9 freeze, 10 toggle to relearn, 17:16 status page, 15:11 read window, 31:20 signed trim in mHz |
| GPIO2 page 0 | 31:24 signature 0xA3, 23:16 epoch, 15:11 tap sum exponent, 10 settling, 9 clip, 8 alignment error, 7 combiner overflow, 6 data error, 5 loader fault, 4 busy, 3:0 ready or bypassed |
| GPIO2 page 1 | 31:16 saturating count of clocks with clipping, 15:0 saturating alignment error count |
| GPIO2 page 2 | 31:24 epoch, 23 reserved, 22:13 upload count, 12:0 active R |

GPIO2 is at 0x41200008. Allow the mailbox to refresh after page changes. The existing UDP service can read the same status through a latched window. On page zero write ANALOG1 with bits 15:11 set to 10101 binary while retaining the other fields. R11 returns 0x495A4303, R12 returns GPIO2, and R13 returns the applied trim in 31:20, R shifted right by four in 19:11 and applied controls in 10:0. Restore ANALOG1 immediately. Trigger outputs and stored words remain unchanged. Manual ripple requests and ordinary register echoes alone give no hardware verification. A clip, alignment fault or overflow inhibits arming. Loader and stream data faults also suppress frames. Check diagnostics and reset before reuse.

## Reproduce offline

Use Python 3.12 with NumPy and a Vivado 2025.2 shell. Start in the repository root. Use a new, short writable directory without spaces for each synthesis run.

```powershell
$build = Join-Path $env:TEMP "iza_rx_test"
python FPGA/revisions/sim.py registers cic integrity records predict receiver --work $build
python FPGA/revisions/replay.py "$build/replay.json"
python FPGA/revisions/stress.py "$build/stress.json"
python FPGA/revisions/qualification.py "$build/qualification.json"
python FPGA/revisions/prepare.py "$build/synth"
$batch = (Resolve-Path FPGA/revisions/synth.tcl).Path
Push-Location "$build/synth"
vivado.bat -mode batch -source $batch
Pop-Location
```

The archive `modulator_chain.xpr.zip` supplies AMD IP definitions and simulation wrappers. The data tests also expect `../Data/20261209 (2).zip`. For event comparisons, run `analyze.py` and `events.py` as described in `../Analysis/20261209/README.md` to populate `candidates.csv`. The full receiver smoke test shortens the initial settling counter to test reload and frame wiring. It does not simulate a full learning interval through AMD IP.

`regression.json` uses keys t{run}_{recorded channel}. Values 0, 8 and 10 give the median one-second phase standard deviation and peak 60 Hz amplitude in degrees. The file covers 3,629 channel-seconds. Exclude gaps and the first second of each replay segment for learning. Candidate ratios compare the same peak and trough times to the prior offline fit. The saved stream is post-CORDIC and decimated. Reconstruct I/Q at 50 kS/s with assumed exponents 18 for t1–t4 and 23 for t5–t15. R=4000 models this saved cadence only. Neither the exact historical taps nor pre-decimation samples were saved.

## Additional validation and deployment

`stress.py` injects a bipolar 0.01° phase pulse into t12 at three widths and estimates recovery by differencing the two corrected streams. The median projected gains were 0.99976, 0.99999 and 0.99994 for 5, 10 and 20 ms Gaussian widths respectively (154 injections each). `stress.json` also documents synthetic line drift. At 60.1 Hz, rejection was 20.4 dB at the fundamental and just 2.7 dB at the eighth harmonic. These figures describe the original zero-trim setting.

`qualification.json` covers all 26 recorded traces. The model aligns only identical time bases, splits at gaps and omits each segment’s first second. It models the uncorrected twin from the same recording, with ideal one-second control updates. Six paired runs passed 678 of 679 windows, including all 268 for t13–t15. Weak isolated references were unreliable, especially t6 (1/80) and t8 (7/92). Use a strong reference or investigate the signal instead of overriding verification. On synthetic equal-amplitude fundamental and upper harmonic inputs at 59.9 and 60.1 Hz, aggregate reduction after ten seconds was 43–46 dB. In a separate fixed-trim synthetic test with irregular 0.01° bipolar pulses at 1–40 events/s and 5–20 ms widths, median projected gain was at least 0.998. This is a whole-waveform fit. Individual pulses and signals coherent with the line can still be distorted.

See [the SD installation and build guide](../../docs/guides/receiver-boot.md). Verify the 200/100 MHz related clocks, register bit assignments, reset sequencing, DAC output and timestamp offset on the bench. Compare bypass, eight and ten harmonics on the same quiet load and injected pulses. Check event recovery, gain across filter switches and rates, clip counts, trigger timing, and simultaneous rail spectra before choosing production defaults.
