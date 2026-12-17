"""control_client.py — GUI wrapper around iza_ctrl.IzaCtrl.

Every control call (a UDP request/response with a 1 s timeout on the board side)
runs on a single-thread QThreadPool worker, so a slow or missing board never
freezes the UI, and calls stay serialised (one shared control socket).  Results
and errors come back as Qt signals.  A periodic poller reads the run/channel
registers so the UI reflects the live board state and link health.
"""

import queue
import socket
import threading
from contextlib import contextmanager

from pyqtgraph.Qt import QtCore

import iza_ctrl
from .dac_state import FORMAT_REG as DAC_FORMAT_REG

# Registers whose write-verification mismatch is expected because the chip
# clears the bit itself (handshake/commit registers): warn softly, not loudly.
_SELF_CLEARING = {
    ("dac", 0x00),   # Comm: software reset bit
    ("dac", 0x18),   # FIFO soft-align request/ack handshake
    ("dac", 0x36),   # NCO FTW update request/ack handshake
    ("adc", 0x00),   # chip_port_config: soft reset
    ("adc", 0xFF),   # device_update: SW transfer self-clears
}


class VerifyingCtrl(iza_ctrl.IzaCtrl):
    """IzaCtrl that (a) reads every written register back and compares it to
    the value sent, and (b) reports each command + response through a log
    callback (the GUI console).  `quiet` suppresses logging (status polls)."""

    def __init__(self, board, port, timeout, log_cb):
        super().__init__(board, port, timeout)
        self._log_cb = log_cb
        self._depth = 0          # >0 = inside a compound op: skip inner logs
        self.quiet = False
        self.loaded_filter = None   # a design this connection successfully loaded
        self._filter_commit = None
        self.cic_rate = None
        self._pipeline_released = True

    # ---- logging helpers ----
    def _log(self, kind, text):
        if not self.quiet and self._depth == 0:
            self._log_cb(kind, text)

    @contextmanager
    def _nested(self):
        self._depth += 1
        try:
            yield
        finally:
            self._depth -= 1

    # ---- FPGA AXI registers ----
    def _observe_register(self, reg, value):
        if reg == iza_ctrl.R_SYS_CTRL:
            self._pipeline_released = bool(value & (1 << iza_ctrl.B_PIPE_RSTN))
            if not self._pipeline_released:
                self.loaded_filter = None
                self.cic_rate = None
        if reg == iza_ctrl.R_FIR_CMD:
            if value != self._filter_commit:
                self.loaded_filter = None
            opcode = (value >> 16) & 3
            rate = (value >> iza_ctrl.FIR_RATE_SHIFT) & 0x1FFF
            if (self._pipeline_released and opcode == iza_ctrl.FIR_OP_COMMIT
                    and iza_ctrl.FIR_RATE_MIN <= rate <= iza_ctrl.FIR_RATE_MAX):
                self.cic_rate = rate
            elif value == 0:
                self.cic_rate = None

    def reg_read(self, reg):
        try:
            val = super().reg_read(reg)
        except Exception as e:
            self._log("err", f"regread  {reg:<2}  FAILED: {e}")
            raise
        self._observe_register(reg, val)
        self._log("ok", f"regread  {reg:<2}  -> 0x{val:08X}")
        return val

    def reg_write(self, reg, value):
        value &= 0xFFFFFFFF
        if (reg == iza_ctrl.R_FIR_CMD
                or (reg == iza_ctrl.R_SYS_CTRL and not value & (1 << iza_ctrl.B_PIPE_RSTN))):
            # A raw register edit, reset, or .coe upload invalidates the design.
            self.loaded_filter = None
        try:
            super().reg_write(reg, value)
            with self._nested():
                rb = super().reg_read(reg)
        except Exception as e:
            self._log("err", f"regwrite {reg:<2} <- 0x{value:08X}  FAILED: {e}")
            raise
        if rb == value:
            self._log("ok", f"regwrite {reg:<2} <- 0x{value:08X}  verified")
            if reg == iza_ctrl.R_FIR_CMD:
                self._filter_commit = rb
            self._observe_register(reg, rb)
        else:
            self._log("warn", f"regwrite {reg:<2} <- 0x{value:08X}  "
                              f"READBACK 0x{rb:08X} MISMATCH")
            if reg == iza_ctrl.R_FIR_CMD:
                raise iza_ctrl.CtrlError("FIR command register failed readback")
        return rb

    def load_design(self, design, payload):
        self.loaded_filter = None
        count = self.fir_load(payload, rate=design.rate)
        self.loaded_filter = design
        return count

    def recording_settings(self):
        """Read on the control worker, after any queued tone/filter commands."""
        self.reg_read(iza_ctrl.R_SYS_CTRL)
        self.reg_read(iza_ctrl.R_FIR_CMD)
        enable = self.reg_read(iza_ctrl.R_CH_EN)
        freqs = {ch: (self.reg_read(reg) & iza_ctrl.FCW_MASK) * iza_ctrl.RASTER_HZ
                 for ch, reg in enumerate(iza_ctrl.R_CH_FA)}
        cutoff = float(self.loaded_filter.metrics["f3_hz"]) if self.loaded_filter else None
        analog = self.reg_read(iza_ctrl.R_ANALOG)
        info = getattr(self.loaded_filter, "info", {})
        return dict(freqs=freqs, channel_enable=enable, lpf_hz=cutoff, cic_rate=self.cic_rate,
                    receiver_request=dict(pga_code=analog & 15, ripple_mask=(analog >> 4) & 15,
                                          harmonics=10 if analog & 256 else 8,
                                          freeze=bool(analog & 512),
                                          fir_coefficient_sum=info.get("dc_sum"),
                                          hardware_verified=False))

    # ---- converter chips over SPI ----
    def spi(self, bus, data):
        name = "dac" if bus == iza_ctrl.SPI_DAC else "adc"
        try:
            rx = super().spi(bus, data)
        except Exception as e:
            self._log("err", f"spi {name}  tx "
                             + " ".join(f"{b:02X}" for b in data)
                             + f"  FAILED: {e}")
            raise
        self._log("ok", f"spi {name}  tx "
                        + " ".join(f"{b:02X}" for b in data)
                        + "  rx " + " ".join(f"{b:02X}" for b in bytes(rx)))
        return rx

    def _chip_write(self, chip, addr, val, write, read):
        try:
            with self._nested():
                write()
                rb = read()
        except Exception as e:
            self._log("err",
                      f"{chip}write 0x{addr:02X} <- 0x{val:02X}  FAILED: {e}")
            raise
        if rb == val & 0xFF:
            self._log("ok", f"{chip}write 0x{addr:02X} <- 0x{val:02X}  verified")
        elif (chip, addr) in _SELF_CLEARING:
            self._log("ok", f"{chip}write 0x{addr:02X} <- 0x{val:02X}  "
                            f"readback 0x{rb if rb is not None else 0:02X} "
                            f"(self-clearing register)")
        else:
            self._log("warn", f"{chip}write 0x{addr:02X} <- 0x{val:02X}  "
                              f"READBACK "
                              + (f"0x{rb:02X}" if rb is not None else "none")
                              + " MISMATCH")
        return rb

    def dac_write(self, addr, val):
        return self._chip_write("dac", addr, val & 0xFF,
                                lambda: super(VerifyingCtrl, self).dac_write(addr, val),
                                lambda: super(VerifyingCtrl, self).dac_read(addr))

    def dac_read(self, addr):
        with self._nested():
            v = super().dac_read(addr)
        self._log("ok", "dacread  0x%02X  -> " % addr
                  + (f"0x{v:02X}" if v is not None else "no reply"))
        return v

    def adc_write(self, addr, val, commit=True):
        return self._chip_write("adc", addr, val & 0xFF,
                                lambda: super(VerifyingCtrl, self).adc_write(addr, val, commit),
                                lambda: super(VerifyingCtrl, self).adc_read(addr))

    def adc_read(self, addr):
        with self._nested():
            v = super().adc_read(addr)
        self._log("ok", "adcread  0x%02X  -> " % addr
                  + (f"0x{v:02X}" if v is not None else "no reply"))
        return v


def read_status(ctrl, log_poll=False):
    """One status poll (runs on the worker): all 16 AXI registers, plus the
    DAC's Data-format register when the chip is out of reset.  Returns
    (regs, dac_fmt); dac_fmt is None when it wasn't read or the read failed."""
    # suppress console logging for the periodic poll unless enabled
    ctrl.quiet = not log_poll
    regs = {}
    dac_fmt = None
    try:
        for i in range(16):     # 0..10 core + 11..15 trigger/spare regs
            try:
                regs[i] = ctrl.reg_read(i)
            except Exception:
                # UDP has no retransmit: one lost/late datagram must
                # not declare the link dead — retry once, and only a
                # back-to-back failure aborts the poll
                regs[i] = ctrl.reg_read(i)
        # Has the DAC kept its dac_init setup? A reset returns 0x03 to
        # word mode. Its SPI is dead while held in reset, so skip then.
        if regs[0] & (1 << iza_ctrl.B_DAC_CHIP_NRST):
            try:
                dac_fmt = ctrl.dac_read(DAC_FORMAT_REG)
            except Exception:
                dac_fmt = None  # a lost probe must not fail the poll
    finally:
        ctrl.quiet = False
    return regs, dac_fmt


class _WorkerSignals(QtCore.QObject):
    done = QtCore.Signal(str, int, object)  # (label, connection gen, return value)
    failed = QtCore.Signal(str, int, str)   # (label, connection gen, message)


class _Task(QtCore.QRunnable):
    def __init__(self, label, gen, fn, signals):
        super().__init__()
        self.label = label
        self.gen = gen
        self.fn = fn
        self.signals = signals

    def run(self):
        try:
            result = self.fn()
        except Exception as e:                      # incl. iza_ctrl.CtrlError
            self.signals.failed.emit(self.label, self.gen, str(e))
        else:
            self.signals.done.emit(self.label, self.gen, result)


class ControlClient(QtCore.QObject):
    """Async control front-end.  Connect signals, then call submit()/connect_board()."""

    connected = QtCore.Signal(bool)
    result = QtCore.Signal(str, object)     # (label, value) for user-visible ops
    error = QtCore.Signal(str, str)         # (label, message)
    # NOTE: object, not dict — PySide6 converts Signal(dict) to QVariantMap,
    # which silently rejects int-keyed dicts like our register maps.
    status = QtCore.Signal(object)          # polled register readback
    # DAC Data-format reg (0x03) read by the same poll, emitted right after
    # `status`; None when the chip is held in reset or the probe was lost
    dac_format = QtCore.Signal(object)
    log = QtCore.Signal(str, str)           # (kind: cmd/ok/warn/err, text)
    trigger_event = QtCore.Signal(object)   # decoded trigger-event dict (async)

    def __init__(self, parent=None):
        super().__init__(parent)
        self.ctrl = None
        self.log_polling = False            # console checkbox: log 1 Hz polls?
        self._pending = 0                   # tasks queued/running on the worker
        # bumped on every connect/disconnect; a task that finishes under an
        # older generation belongs to a closed connection and is dropped
        self._gen = 0
        self._pool = QtCore.QThreadPool(self)
        self._pool.setMaxThreadCount(1)     # serialise: single shared socket
        self._sig = _WorkerSignals()
        self._sig.done.connect(self._on_done)
        self._sig.failed.connect(self._on_failed)
        self._poll = QtCore.QTimer(self)
        self._poll.timeout.connect(self._poll_status)
        # async trigger-event receiver (board -> PC, UDP EVT_PORT)
        self._evt_sock = None
        self._evt_thread = None
        self._evt_run = False
        self._evt_q = queue.Queue(512)
        self._evt_timer = QtCore.QTimer(self)
        self._evt_timer.timeout.connect(self._drain_events)

    # ---- connection ----
    def connect_board(self, ip, port=iza_ctrl.CTRL_PORT):
        # emitting a signal from the worker thread is thread-safe (queued)
        self.ctrl = VerifyingCtrl(ip, port, timeout=1.0, log_cb=self.log.emit)
        self._gen += 1
        self.log.emit("cmd", f"connect {ip}:{port}")
        self.connected.emit(True)
        self._start_events()
        self._poll_status()
        self._poll.start(1000)

    def disconnect_board(self, *, disarm=False):
        self._poll.stop()
        self._stop_events()
        ctrl = self.ctrl
        if ctrl is not None:
            self.log.emit("cmd", "disconnect")
        self.ctrl = None
        self._gen += 1
        if ctrl is not None:
            # The worker owns this socket. Finish any operation already on the
            # wire before sending the final disarm or closing the descriptor.
            def finish_connection():
                try:
                    if disarm:
                        ctrl.trig_off()
                except (OSError, iza_ctrl.CtrlError):
                    pass  # offline at shutdown; the board also has a watchdog
                finally:
                    ctrl.sock.close()
            self._pool.start(finish_connection)
        self.connected.emit(False)

    def is_connected(self):
        return self.ctrl is not None

    # ---- async trigger-event receiver ----
    def _start_events(self):
        if self._evt_sock is not None:
            return
        try:
            s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            s.bind(("", iza_ctrl.EVT_PORT))
            s.settimeout(0.3)
        except OSError as e:
            self.log.emit("warn", f"trigger events: cannot bind UDP "
                                  f"{iza_ctrl.EVT_PORT}: {e}")
            return
        self._evt_sock = s
        self._evt_run = True
        self._evt_thread = threading.Thread(target=self._evt_loop, daemon=True)
        self._evt_thread.start()
        self._evt_timer.start(50)

    def _stop_events(self):
        self._evt_run = False
        self._evt_timer.stop()
        s, self._evt_sock = self._evt_sock, None
        if s is not None:
            try:
                s.close()
            except OSError:
                pass
        self._evt_thread = None

    def _evt_loop(self):
        sock = self._evt_sock
        while self._evt_run and sock is not None:
            try:
                buf, _ = sock.recvfrom(256)
            except socket.timeout:
                continue
            except OSError:
                break
            evt = iza_ctrl.parse_trig_evt(buf)
            if evt is None:
                continue
            try:
                self._evt_q.put_nowait(evt)
            except queue.Full:
                pass                       # drop-on-full: UI can't keep up

    def _drain_events(self):
        while True:
            try:
                evt = self._evt_q.get_nowait()
            except queue.Empty:
                break
            self.trigger_event.emit(evt)

    # ---- dispatch ----
    def submit(self, label, fn):
        """Run fn(ctrl) on the worker thread. `label` is echoed in result/error.
        Silently ignored if not connected (except surfaced as an error)."""
        if self.ctrl is None:
            self.error.emit(label, "not connected")
            return
        ctrl = self.ctrl
        gen = self._gen
        if not label.startswith("__"):
            self.log.emit("cmd", label)
        self._pending += 1
        # Old callbacks are dropped by generation. Skip their actual hardware
        # writes too if the operator disconnected before the task could start.
        self._pool.start(_Task(label, gen, lambda: fn(ctrl) if gen == self._gen else None,
                               self._sig))

    # ---- status poll ----
    def _poll_status(self):
        if self.ctrl is None:
            return
        # Skip this tick if work is already queued: commands in flight both
        # prove the link is alive and would delay the poll past its own
        # timeout window (a UDP poll racing a busy queue looks like a dead
        # link when it is merely a slow one).
        if self._pending > 0:
            return
        ctrl = self.ctrl
        log_poll = self.log_polling
        self._pending += 1
        self._pool.start(_Task("__status__", self._gen,
                               lambda: read_status(ctrl, log_poll), self._sig))

    # ---- worker callbacks (GUI thread) ----
    def _on_done(self, label, gen, value):
        self._pending = max(0, self._pending - 1)
        if gen != self._gen:
            return      # finished after a disconnect/reconnect: stale, drop it
        if label == "__status__":
            regs, dac_fmt = value
            self.status.emit(regs)
            self.dac_format.emit(dac_fmt)
        else:
            self.result.emit(label, value)

    def _on_failed(self, label, gen, msg):
        self._pending = max(0, self._pending - 1)
        if gen != self._gen:
            return
        if label == "__status__":
            # a failed poll means the link is down; report as a status with no regs
            self.status.emit({})
        else:
            self.error.emit(label, msg)
