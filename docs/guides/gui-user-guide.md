# GUI User Guide (`iza_gui`)

`iza_gui` is the PySide6 / pyqtgraph desktop application for operating the
instrument — a LabOne-style front end over the same `iza_ctrl` control client and
UDP data stream the CLIs use.

On a prepared Windows bench PC, open **Impedance Analyzer.exe**. See the
[operator quick-start](operator-quickstart.md) for Ethernet setup. From source,
run `python iza_desktop.py` in `pc` for automatic startup or
`python -m iza_gui` for manual connection.

Requires `PySide6`, `pyqtgraph`, and `numpy`.

## Architecture

| Module | Role |
|---|---|
| `app.py` | main window, tabs, connection bar, stats |
| `data_stream.py` | UDP 7100 ingest (background thread → bounded queue → GUI-thread drain) |
| `control_client.py` | wraps `iza_ctrl.IzaCtrl`; verified register writes; trigger-event receiver (7203) |
| `recorder.py` | streams to ziBin on disk, with optional decimation |
| `*_panel.py` | the individual tabs |

The receive thread does the absolute minimum (header unpack + enqueue); the
GUI-thread timer bulk-parses batches. This keeps the kernel socket drained so the
link doesn't drop packets under drawing load.

> **Screenshots needed.** Add an annotated screenshot of each tab under
> `docs/reference-manual/figures/` (or inline here); they can't be captured from
> a running GUI automatically.

## Connection bar

Top of the window: board IP/connect, live stats (records/s, Mbit/s, link alive),
an instrument-wide over-range LED, a dropped-samples warning (turns red with a
count), the **Record** button, and the **Rec rate** decimation selector. Rec
rate takes a preset or a typed rate with the same units as the tone frequencies
(`5 kHz`, `7500`, `5e3`). Always use `.` as the decimal mark here, even in a
comma-decimal locale: `2,5 kHz` is read as 2 Hz. Text with no number in it
records at full rate. The status bar shows the rate actually used when
recording starts.

## Tabs

### Control
Drives the instrument through `iza_ctrl`:
- **System.** The desktop launcher checks the board at connection and prepares
  the converters when needed. **Initialize DAC + ADC** starts the instrument,
  applies the converter setup and checks the readback. Click it after **Stop /
  Reset** or to retry a failed startup. **▶ Start** and **⏹ Stop / Reset**
  provide direct control of the FPGA run and reset bits.
- **DAC setup indicator** (under Initialize): the status poll reads `SYS_CTRL0`
  about once a second and, while the DAC is out of reset (`SYS_CTRL0` bit 4 = 1),
  also its Data-format register (`0x03`). It shows a green **DAC initialized**,
  or a warning naming the next step:
  - **held in reset**: press **Initialize DAC + ADC**;
  - **lost its setup**: press **Initialize**;
  - **not answering**: SPI reads `0xFF`; check the DAC board;
  - **FIFO alignment check failed**: the last Initialize ran, but its
    FIFO-alignment checks didn't pass; re-run **Initialize**;
  - **initialize failed**: the Initialize command itself failed (no reply, or an
    error status from the board; the error is shown in brackets). Re-run
    **Initialize**.

  A short form of the warning ("⚠ DAC in reset: press ① Initialize",
  "⚠ DAC needs ① Initialize" or "⚠ DAC not answering") stays in the status bar
  (bottom right); hover over it for the full text. The full warning is written
  once to the command log, and an **ok** line is logged when it clears. If the
  control link drops while the indicator shows **DAC initialized** (for example
  during a board reboot), it greys to "DAC setup: unknown (no control link)". A
  warning that is already showing stays up until the link comes back and the
  next poll re-checks the DAC.
- **Signal output:** per-tone frequency and amplitude; **Quick setup** (up to 3
  tones); **Apply balanced setup** (enables channels and applies even, non-clipping
  amplitudes, reflected in the amplitude fields); the DAC output-level bar.
  Frequencies can be typed in Hz, kHz or MHz: `750000`, `500k`, `500 kHz`,
  `1.5M`, `1.5 MHz` or `2e6` (a bare number is Hz, `m` means mega). They snap to
  the 12.5 kHz grid, and the readout beside each box shows the snapped value
  (in MHz from 1 MHz up). The range is 0–50 MHz, and higher values clamp to
  50 MHz. The analog chain is designed and flat to 20 MHz. The DAC is fed at
  100 MS/s (200 MS/s with 2× interpolation), and its interpolation filter passes
  cleanly only up to 40 MHz, so between 40 and 50 MHz the tone is attenuated
  (about −6 dB at 50 MHz). Gain and phase also change steeply near the receive
  anti-alias filter's peak around 52 MHz. Text that isn't a
  frequency reverts to the previous value. In a comma-decimal locale, type
  `1,5 MHz`.
- **Muxes:** demod input (ADC vs loopback, `SYS_CTRL0[6]`) and DAC output (tones
  vs test/replay, `SYS_CTRL0[8]`); PGA gain; DAC interpolation (default 2×).
- **FIR filter:** set a low-pass **Cutoff** and *Design + load* a 127-tap
  symmetric linear-phase filter live, or *Upload .coe* to load your own
  coefficients (optional CIC-droop compensation). Requires the reloadable-FIR
  bitstream; see the FPGA developer guide.

### Scope

Each streaming demodulator has a column with its magnitude above its phase in
degrees. Visible channel columns divide the available width equally, so two channels each fill half the scope and all four show eight tiles. **Plot value**
switches the top row to magnitude, in-phase X, or quadrature Y. The raw ADC
time trace and input spectrum appear below the channel tiles when the raw
monitor is enabled.

- **Show channels** hides or restores both tiles for a channel. All enabled
  channels continue streaming and recording while hidden. Use the demodulator
  controls to change which channels the board sends.
- **Time window**, **Follow**, pause, decimation, and the two draggable time
  cursors apply across the time plots. Each tile scales its vertical axis
  independently. **Counts**, **Normalize**, and **Log Y** apply to the entire
  value row.
- **Math trace** displays the selected operation on channel A's value tile.
  Trigger markers and threshold lines appear on the trigger amplitude channel.
- **Show plots** toggles whole rows. To enlarge an individual tile, choose it
  under **Expand** and click **Pop out**. It shares the live controls. Closing
  its window returns the tile to the grid.

### Numeric
Large LabOne-style metric cards per channel with a persistence "histogram" bar
(fading blocks at each polled value, with Min/Max labels) — good for reading a
steady value at a glance. Only channels in use are shown.

### Triggering
Configure, arm, and monitor the trigger engine (see `triggering-guide.md`):
mode/arm, safety watchdog, test-fire buttons, amplitude thresholds (raw counts
with %FS hints), per-channel phase classification, fire timing (fixed/velocity),
a scrolling **event log** with per-event timing, run statistics, and load/save of
a calibration JSON. Auto-disarms on link loss.

### Registers
Browse/read/write the FPGA, AD9122, and AD9467 register spaces with per-register
descriptions and bitfield decoders (from `register_map.py`; TRM ch. 4).

### Console
A Vivado-Tcl-style log of every command issued and its result, including
register-write read-back verification and trigger events.

## Recording

The default requires [Revision C](receiver-boot.md). Set up TX0 or TX0 and TX1, then choose **Filter → Pair and track**. This disarms the trigger and assigns RX2 and RX3 as uncorrected references for RX0 and RX1. The mode disables raw ADC capture. Wait for **Verified**. The PC follows line frequency and checks the FPGA every half second. A gap, over-range, missing status, configuration change or failed spectral check stops recording. Inspect `recording.state` in `meta.json` and keep `correction.jsonl` with the data. See [receiver notes](../../FPGA/revisions/README.md) for the thresholds and limitations.

For unverified diagnostics only, clear **Require verified pairs to record**. This stops tracking but does not clear an existing hardware request.

Click **Record** and choose a destination. Each session gets a unique directory,
for example `iza_20261202_103015_ch0-500kHz_ch1-1MHz_LPF-250Hz_div4_k3n2p8a1/D1/`.
The GUI reads the board's tone enables and frequencies at the start of the
session. `ch` identifies a tone enabled for both excitation and measurement,
`tx` or `rx` identifies a tone enabled in one direction, and `ADC` indicates raw
ADC capture. `div4` means the recorder saves every fourth incoming record.
Scope visibility does not affect these settings.

The LPF label gives the calculated −3 dB cutoff of a filter successfully loaded
with **Design + Load** on this connection. The board has no coefficient readback.
After reconnecting, or when using a raw coefficient upload, the label is
`LPF-unknown`. In diagnostic mode without control readback the GUI can record incoming
data and labels the tones and cutoff as unknown. The folder describes the
initial setup. The exact snapshot is in `meta.json` under `settings_at_start`.
The frequency column in each ziBin file also uses the starting frequency.
Start a new session after retuning if that column should match every sample.

Inside `D1/`:

- `Freq<N>.ziBin`: **Relative differential admittance**, the `x + jy` values
  with unchanged scaling and the seven-column big-endian float64 layout
  (TRM ch. 3, §ziBin).
- `Freq<N>.validity.bin`: one unsigned byte per `Freq<N>.ziBin` row. Zero means
  valid; bit 1 means nonfinite input or negative magnitude, and bit 2 means ADC
  over-range. Flags can be combined. Flagged rows are **written unchanged** —
  the sidecar only marks them. Analysis should exclude flagged rows rather than
  treating them as measured peaks or interpolating across them without an
  explicit rule.
- `meta.json`: quantity labels, file paths, validity definitions/counts,
  recording state and accepted/written/rejected record counts. Existing
  `zi_meta`, `channels` and `scaling` fields remain available for older
  readers. All relative file paths are based at `D1/`. Recording status shows
  flagged-row counts.

No impedance file is recorded. The front end is differential, so
`x + jy ∝ I₁ − I₂`, and `1/(x + jy)` is not the impedance of any element (TRM
ch. 2, "Physical quantity"). Only in a **single-path** configuration — one
sense input open, e.g. bench calibration against a known component — is the
reciprocal a relative impedance. Compute it after the fact from the recording:

```python
rec = np.fromfile("Freq1.ziBin", dtype=">f8").reshape(-1, 7)
ok = np.fromfile("Freq1.validity.bin", dtype="u1") == 0
z_rel = 1 / (rec[ok, 1] + 1j * rec[ok, 2])   # relative (K = 1); single-path only
```

Conversion and file writes run on a separate worker. The input queue is bounded
by 32 MiB and 128 batches, including a batch in progress in the byte budget.
A slow/full disk or queue overflow stops recording and reports an error in the
status bar and console; it does not block live controls. On an ordinary stop,
already accepted batches are drained asynchronously. Wait for **Recording
saved** before using the completed files. Files are kept aligned by rolling
back an incomplete batch after a write failure; a rollback failure is reported
explicitly and only metadata's committed prefix should be trusted. Metadata is
checkpointed about once per second and finalized as `complete` or `failed`.
An interrupted session can remain marked `recording`; checkpoints are not a
power-loss durability guarantee. On writer failure, metadata counts the
accepted but unwritten records. These counters cover the recorder queue, not
UDP loss before the data reaches the recorder.

Demod recording at four channels and 200 krecords/s needs about **45.6 MB/s**
(44.8 MB/s ziBin + 0.8 MB/s validity), plus raw ADC if enabled. Set an
appropriate recording rate for the disk. The **Rec
rate** field decimates before writing, cutting file size proportionally. It is an
editable combo: pick a preset (Full ~200 kHz down to ~200 Hz) **or type any rate**
— e.g. `5 kHz`, `7500`, `200 Hz`. The requested rate is rounded to the nearest
whole division of the ~200 kHz native rate; the status bar reports the actual
achieved rate on start (and `meta.json` records the decimation factor). A rate
above native clamps to full rate. Decimation is uniform and phase-continuous but
unfiltered — fine for the narrowband demod x/y, but the raw-ADC stream will alias
if decimated, so record ADC at full rate if you need it faithful.
