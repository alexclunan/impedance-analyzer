"""Revision C control transactions and paired phase checks. No GUI dependencies."""
from dataclasses import dataclass
import time

import numpy as np
import iza_ctrl as hw
from .recording_values import PHASE_SCALE

IDENTITY = 0x495A4303
WINDOW = 0xA800
TRIM = 0xFFF00000
MIN_DB = 6.0
FLOOR_DEG = 0.001
MAX_MHZ = 300
FS = 5000  # block-average the full stream before estimating line phasors


def require(condition, message):
    if not condition:
        raise hw.CtrlError(message)


def write(ctrl, index, value):
    ctrl.reg_write(index, value)
    require(ctrl.reg_read(index) == value, f"Register {index} failed verification")


def snapshot(ctrl):
    """The AXI slave captures both words on the selector write. Single controller."""
    old = ctrl.reg_read(hw.R_ANALOG)
    base = old & ~0xF800
    require(not base & 0x30000, "Select GPIO status page 0 first")
    try:
        write(ctrl, hw.R_ANALOG, base | WINDOW)
        require(ctrl.reg_read(11) == IDENTITY, "Revision C not detected. Check the SD card.")
        health, active = ctrl.reg_read(12), ctrl.reg_read(13)
        require(health >> 24 == 0xA3, "Invalid receiver status")
        return base, health, active
    finally:
        write(ctrl, hw.R_ANALOG, base)


@dataclass(frozen=True)
class Layout:
    regs: tuple
    harmonics: int
    rate: int
    epoch: int

    @property
    def tx(self):
        return self.regs[2] & 15

    @property
    def lanes(self):
        return (0, 1) if self.tx == 3 else (0,)

    @property
    def mask(self):
        return self.tx * 5


def pair(ctrl, harmonics):
    """Keep existing TX and PGA. Only write spare FCWs with their transmitters off."""
    require(harmonics in (8, 10), "Select 8 or 10 harmonics")
    analog, status, active = snapshot(ctrl)
    regs = [ctrl.reg_read(i) for i in range(9)]
    tx = regs[2] & 15
    require(tx in (1, 3), "Enable TX0 or TX0 + TX1 only")
    require(regs[0] & 0x17F == hw.SYS_RUN, "Run the analog input with DDS output first")
    tones = regs[5:5 + tx.bit_count()]
    require(all(32 <= (v & 65535) < hw.FCW_MAX and v >> 16 for v in tones)
            and sum(v >> 16 for v in tones) <= hw.AMP_DEFAULT,
            "Check tone frequencies and DAC amplitude headroom")
    require(len({v & 65535 for v in tones}) == len(tones), "Choose distinct TX frequencies")
    rate = next((r for r in hw.FIR_RATES if r >> 4 == (active >> 11) & 511), None)
    require(rate is not None and not status & 0x7F0,
            f"Receiver busy or faulted (0x{status:08X}). Check Filter and reset if needed.")
    ctrl.trig_off()
    rx = tx * 5
    for ch, tone in enumerate(tones):
        regs[7 + ch] = tone & 65535
        write(ctrl, 7 + ch, regs[7 + ch])
    regs[2] = tx | (rx << 4)
    regs[4] = (rx << 8) | (hw.MTU_PAYLOAD // (4 * hw.IzaCtrl.stride_words(rx, False)))
    write(ctrl, 2, regs[2])
    write(ctrl, 4, regs[4])
    regs[1] = (analog & 15) | (tx << 4) | ((harmonics == 10) << 8) | ((analog ^ 1024) & 1024)
    write(ctrl, 1, regs[1])
    return Layout(tuple(regs), harmonics, rate, (status >> 16) & 255)


def next_trim(trim, desired):
    move = round((desired - trim) * 0.5)
    return trim + move if abs(move) >= 2 else trim


def check(ctrl, layout, desired=None):
    """Verify hardware state, then optionally tune. Only report the observed trim."""
    analog, status, active = snapshot(ctrl)
    regs = tuple((analog & ~TRIM) if i == 1 else ctrl.reg_read(i) for i in range(9))
    require(regs == layout.regs, "Configuration changed. Pair again.")
    require((status >> 16) & 255 == layout.epoch, "Filter reloaded. Pair again.")
    require(active == (analog & (TRIM | 2047)) | ((layout.rate >> 4) << 11),
            "Active correction, trim or CIC rate mismatch")
    for bit, message in enumerate(("reload busy", "reload fault", "data fault", "overflow",
                                   "alignment fault", "clipping", "settling"), 4):
        require(not status & (1 << bit), "Receiver reports " + message)
    require(status & 15 == 15, "Predictor learning")
    trim = (analog >> 20) - (4096 if analog >> 31 else 0)
    require(abs(trim) <= MAX_MHZ, "Trim outside tracking range")
    if desired is not None:
        require(abs(desired) <= MAX_MHZ, "Line outside tracking range")
        # Low-pass the estimate. The FPGA preserves phase and predictor history.
        target = next_trim(trim, desired)
        if target != trim:
            write(ctrl, 1, regs[1] | ((target & 4095) << 20))
    return dict(status=status, active=active, trim_mhz=trim, checked=time.monotonic())


def measure(degrees, h):
    """One second at FS. Columns are corrected lanes followed by their twins."""
    n = degrees.shape[1] // 2
    # Independent phase origins cancel in the projection. Use four 15-cycle
    # Hann windows to reject DC, and the strongest twin for line tracking.
    q = FS // 4
    t = np.arange(q) / FS
    win = (1 - np.cos(8 * np.pi * t)) * (2 / q)
    blocks = degrees.reshape(4, q, -1)
    blocks = blocks - blocks.mean(axis=1, keepdims=True)
    first = (win * np.exp(-2j * np.pi * 60 * t)) @ blocks[:, :, n:]
    amp = np.median(abs(first), axis=0)
    strong = first[:, np.argmax(amp)]
    shifts = np.angle(strong[1:] * strong[:-1].conj()) * (2 / np.pi)
    delta = float(np.median(shifts))
    locked = (max(amp) >= FLOOR_DEG and abs(delta) <= MAX_MHZ / 1000
              and np.median(abs(shifts - delta)) < .08)
    freq = 60 + delta if locked else 60.
    basis = win * np.exp(-2j * np.pi * freq * np.arange(1, h+1)[:, None] * t)
    # Median subwindow energy limits the contribution of isolated transients.
    power = abs(basis @ blocks)**2 / 2
    rms = np.sqrt(np.median(np.sum(power, axis=1), axis=0))
    lines = np.sqrt(np.median(power, axis=0))
    clean, raw = rms[:n], rms[n:]
    db = 20 * np.log10(np.maximum(raw, 1e-12) / np.maximum(clean, 1e-12))
    # A large fundamental must not hide a surviving strong upper harmonic.
    prominent = lines[:, n:] >= np.maximum(3*FLOOR_DEG, .1*raw)
    suppressed = lines[:, :n] <= lines[:, n:] * 10**(-MIN_DB/20)
    passed = (locked and np.all((db >= MIN_DB) | ((raw < FLOOR_DEG) & (clean < FLOOR_DEG)))
              and np.all(~prominent | suppressed))
    return dict(ok=bool(passed), line_hz=freq if locked else None,
                residual_deg=clean.tolist(), reference_deg=raw.tolist(), reduction_db=db.tolist(),
                residual_lines_deg=lines[:, :n].T.tolist(), reference_lines_deg=lines[:, n:].T.tolist())


class Monitor:
    """Reject corrupt frames before decimation. One report per second."""
    def __init__(self, layout):
        self.layout = layout
        self.last = None
        self.count = 0
        self.parts = []
        self.report = None
        self.received = self.measured = 0.

    def feed(self, batch):
        ts = batch["ts"].astype(np.int64)
        rate = self.layout.rate
        require(batch["chan_mask"] == self.layout.mask, "Paired channel mask lost")
        require(not np.any(batch["orf"]), "ADC over-range")
        require(len(ts) and (self.last is None or abs(int(ts[0]) - self.last - rate) <= rate // 4)
                and np.all(abs(np.diff(ts) - rate) <= rate // 4), "Sample gap or wrong cadence")
        channels = self.layout.lanes + tuple(i + 2 for i in self.layout.lanes)
        require(all(np.all(batch["sig"][i] > 0) for i in channels), "Invalid demod magnitude")
        self.last = int(ts[-1])
        self.received = time.monotonic()
        self.parts.append(np.column_stack([batch["phase"][i] for i in channels]))
        self.count += len(ts)
        size = 200_000_000 // rate
        if self.count < size:
            return None
        data = np.concatenate(self.parts)
        require(len(data) < size * 2, "Stream backlog")
        self.parts = [data[size:].copy()]
        self.count -= size
        phase = np.unwrap(data[:size] / PHASE_SCALE, axis=0)
        down = phase.reshape(FS, -1, len(channels)).mean(axis=1)
        self.report = dict(measure(np.rad2deg(down), self.layout.harmonics),
                           end_tick=self.last - self.count * rate)
        self.measured = time.monotonic()
        return self.report
