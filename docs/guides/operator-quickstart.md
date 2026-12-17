# Operator Quick-Start

## Daily startup on Windows

1. Connect the analyzer's Ethernet cable to the prepared bench PC and power on the board.
2. Open **Impedance Analyzer.exe** in the extracted Windows package. The application
   waits for the board at `192.168.0.80`. The **control** light turns green when
   the board answers over UDP.
3. Wait for **Instrument ready** or **Connected to configured instrument** under
   **Initialize DAC + ADC**. On a cold start the application releases reset,
   initializes the converters and checks the DAC FIFO and ADC readback. Opening the
   application during an existing measurement preserves its configuration.
4. Set the frequencies and enable the measurement channels in **Control**. Open
   **Scope** and confirm a green **data** light and a nonzero sample rate.

After **Stop / Reset**, click **Initialize DAC + ADC** to resume in the same
window. If someone power-cycles the board while the application is open, click
**Disconnect** then **Connect** to run the startup check again.

## One-time bench setup

- Extract the whole Windows ZIP into a local folder. Keep the executable and
  its runtime folder together. A desktop shortcut can point to the executable.
- Set the dedicated Windows Ethernet adapter to IPv4 address `192.168.0.200`
  with subnet mask `255.255.255.0`. Leave its gateway and DNS blank. In
  Windows, run `ncpa.cpl`, open the wired adapter's **Properties**, then
  **Internet Protocol Version 4 (TCP/IPv4)**. Check the result with `ipconfig`.
- A maintainer prepares a copy of the board's current working SD image once.
  The prepared card restores the board address and starts the analyzer service
  on every boot. Keep the original card as a backup. Follow the
  [Ethernet boot and SD preparation guide](ethernet-boot.md).
- For ordinary operation the board starts from its prepared card. For optional
  network loading, the maintainer also places the matching prepared
  `boot-image/image.ub` beside the executable and enables the SD card's TFTP
  profile. Open the application **before** powering the board when the image
  must come from the PC. A late PC can use the card's local fallback.

## Set up the excitation and channels
Pick carrier(s) above 400 kHz on the 12.5 kHz grid by typing them into the tone
**Frequency** boxes, which take Hz, kHz or MHz (`500k`, `1.5 MHz`, `2e6`). Then
enable channels. The GUI's **Quick setup** / **Apply balanced setup** enables
the first N channels and sets even amplitudes that keep the DAC from clipping.
It does not change the frequencies. CLI equivalent (single tone, 4 demod
channels):

```bash
python iza_ctrl.py --board 192.168.0.80 carrier 1e6     # ch0 = 1 MHz
python iza_ctrl.py --board 192.168.0.80 channels 0xF     # enable 4 demod channels, auto-balance, size packets
python iza_ctrl.py --board 192.168.0.80 pga 12           # input gain (dB)
```

## Developer launch from source

From the repository's `pc` directory, `python iza_desktop.py` opens the same
automatic startup flow as the packaged executable. For the manual interface:

```bash
python -m iza_gui
```

Or use the CLI live plotter: `python iza_plotter.py --port 7100 --window 3`.

## Record
For [Revision C](receiver-boot.md) select TX0 or TX0 and TX1. Choose **Filter → Pair and track** and wait for **Verified**. Keep the corrected data (RX0/1) and simultaneous uncorrected references (RX2/3) together. A fault marks the recording failed. Use Full rate for the initial test. Clearing **Require verified pairs to record** selects unverified diagnostics only.

Choose a **Rec rate** in the connection bar — pick a preset (Full ~200 kHz down
to ~200 Hz) or type any rate (e.g. `5 kHz`, `7500`) — and click **Record**. The
session folder includes the timestamp, active tones, LPF cutoff when known,
and recording division. Find the files in `D1/Freq<N>.ziBin` alongside
`meta.json`. Hiding a channel in Scope leaves its data in the recording.
Record raw ADC at full rate to avoid aliasing. See the [GUI guide](gui-user-guide.md).

## Triggering
Arm soft (no-pin) first to tune thresholds while watching the event log, then
switch to hardware. From the GUI **Triggering** tab, or CLI:

```bash
python iza_ctrl.py --board 192.168.0.80 trig-soft --ampch 0 --thr 0.02 --mindiff 0.03
python iza_ctrl.py --board 192.168.0.80 trig-off      # when done
```

Full detail: `triggering-guide.md`.

## Shutdown
Disarm triggering (`trig-off`), stop recording, then `reset` for a clean stop
(it drops `run` gracefully before asserting resets):

```bash
python iza_ctrl.py --board 192.168.0.80 reset
```

The next desktop launch prepares the converters again.

## Troubleshooting
- **Control light stays red.** Check board power, Ethernet link lights and
  the PC's wired address. From PowerShell, `ping 192.168.0.80` tests basic
  reachability. A ping reply with persistent control failure points to the
  board service or its UDP port 7202. Check the prepared SD image and any
  overlapping Wi-Fi or VPN route.
- **Startup failed.** The System panel gives the failing check. Once the
  converter board, power and link are connected, click **Initialize DAC + ADC**
  to retry. Check for **Instrument ready** before measuring.
- **Control green, data red.** Enable a measurement channel, confirm the board
  sends to `192.168.0.200`, and close any other application using UDP 7100.
  If Windows Firewall prompts, allow the analyzer on the bench adapter's network
  profile. A lab administrator can scope an inbound UDP program rule for the
  executable to local address `192.168.0.200` and remote address
  `192.168.0.80`. Data uses local port 7100 and trigger events use 7203.
  Optional TFTP also needs port 69 plus the server's negotiated UDP port.
- **No signal after a reset.** Click **Initialize DAC + ADC** and wait for the
  ready message. Confirm the measurement channel and tone frequency in Control.
- **TX stuck at a DC level** (seen on the bench as about +3.35 V on SMA1 with
  the tones off, near-continuous ADC over-range and random demod phase): the DAC
  can still be at its power-on defaults after a reset. Click **Initialize DAC +
  ADC** and check the status under the button.
- **Dropped samples warning:** lower the Rec rate or reduce plotted channels; the
  GUI drops UDP under heavy draw load on slow PCs.
- **No response from board:** confirm `iza_replay` is running and the IP is right.
- **Nothing changed after an FPGA edit:** you may be on a stale bitstream — see
  `fpga-developer-guide.md`.
