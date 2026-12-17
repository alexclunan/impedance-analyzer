"""Coordinate GUI-thread data checks with the serialized control worker."""
import socket
import time
from pyqtgraph.Qt import QtCore

import iza_ctrl as hw
from . import correction as c


def configure(ctrl, harmonics):
    ip = socket.gethostbyname(ctrl.addr[0])
    return c.pair(ctrl, harmonics), ip


def confirm(ctrl, layout):
    settings = ctrl.recording_settings()
    health = c.check(ctrl, layout)
    settings["cic_rate"] = ctrl.cic_rate = layout.rate
    settings["receiver_request"].update(
        hardware_verified=True, revision="C", diagnostics="correction.jsonl",
        epoch=layout.epoch, min_reduction_db=c.MIN_DB, floor_deg=c.FLOOR_DEG,
        reference_rx={i: i + 2 for i in layout.lanes}, initial_status=health)
    return settings


class Guard(QtCore.QObject):
    def __init__(self, window):
        super().__init__(window)
        self.w = window
        self.panel = window.filters
        self.monitor = self.health = self.target = None
        self.waiting = self.recording = self.starting = self.finishing = False
        self.poll = QtCore.QTimer(self)
        self.poll.setInterval(500)
        self.poll.timeout.connect(self.request)
        self.panel.pair.clicked.connect(self.pair)
        self.panel.require_c.toggled.connect(self.mode)
        window.client.result.connect(self.result)
        window.client.error.connect(self.error)
        window.client.connected.connect(self.connection)
        window.data.batch.connect(self.batch)

    @property
    def required(self):
        return self.panel.require_c.isChecked()

    def mode(self, required):
        self.reset("Pair before recording." if required else "Diagnostics only. Verification off.")
        self.w.btn_rec.setText("● Record" if required else "● Diagnostic rec")

    def connection(self, connected):
        if not connected:
            self.reset("Control link closed")

    def reset(self, reason):
        self.poll.stop()
        self.monitor = self.health = self.target = None
        self.waiting = False
        self.w.data.guard_ip = None
        self.panel.health.setText(reason)
        if self.recording:
            self.finishing = False
            self.w.recorder.invalidate(reason)
            if self.w.client.is_connected():
                self.w.trigger.disarm()
            else:
                self.w.trigger.reflect_disarmed()
        if self.starting:
            self.w._cancel_record_start(reason)
        self.panel.pair.setEnabled(not self.w._record_pending)
        self.panel.require_c.setEnabled(not self.w._record_pending)

    def pair(self):
        if self.w._record_pending or self.starting:
            return
        if self.waiting:
            self.panel.health.setText("Status check in progress. Retry pairing after the check.")
            return
        self.panel.require_c.setChecked(True)
        self.reset("Checking Revision C and configuring pairs…")
        self.panel.pair.setEnabled(False)
        self.panel.require_c.setEnabled(False)
        self.w.trigger.disarm()
        h = int(self.panel.harmonics.currentText())
        self.w.client.submit("Pair receivers", lambda ctrl: configure(ctrl, h))

    def request(self):
        if not self.monitor or self.waiting or self.starting or self.finishing:
            return
        self.waiting = True
        layout, desired = self.monitor.layout, self.target
        self.target = None

        def read(ctrl):
            ctrl.quiet = True
            try:
                return c.check(ctrl, layout, desired)
            finally:
                ctrl.quiet = False

        self.w.client.submit("__guard__", read)

    def finish(self):
        # Keep the writer alive through a final hardware check. Stop accepting
        # batches immediately at the button edge, before the UDP round trip.
        reason = self.problem()
        if reason:
            self.reset(reason)
            return
        self.finishing = True
        layout = self.monitor.layout
        self.w.client.submit("__final_check__", lambda ctrl: c.check(ctrl, layout))

    def result(self, label, value):
        if label == "__final_check__" and self.finishing:
            self.w.recorder.diagnostic(final_hardware=value)
            self.finishing = self.recording = False
            self.w.recorder.stop(wait=False)
            # The stop handshake can skip batches. Requalify the next window
            # without treating a deliberate stop as an acquisition failure.
            self.monitor = c.Monitor(self.monitor.layout)
            self.health = value
            self.target = None
            self.show()
            return
        if label == "Pair receivers":
            layout, self.w.data.guard_ip = value
            self.w.control.reset_sync()
            self.panel._ripple_result("Read ripple request", layout.regs[1])
            self.panel.rx_note.setText("RX0 → RX2 reference" +
                                       (" · RX1 → RX3 reference" if layout.tx == 3 else ""))
            self.panel.health.setText("Learning. Waiting for paired data…")
            self.monitor = c.Monitor(layout)
            self.panel.pair.setEnabled(True)
            self.panel.require_c.setEnabled(True)
            self.poll.start()
        elif label == "__guard__" and self.monitor:
            self.waiting = False
            self.health = value
            if self.recording:
                self.w.recorder.diagnostic(hardware=value)
            self.show()

    def error(self, label, message):
        if label == "Pair receivers" or (label in ("__guard__", "__final_check__") and self.monitor):
            self.reset(message)

    def problem(self):
        if not self.monitor:
            return "Filter → Pair and track before recording"
        now = time.monotonic()
        if not self.health or now - self.health["checked"] > 1.6:
            return "Waiting for fresh Revision C status"
        if now - self.monitor.received > .6:
            return "Paired stream missing or stale"
        if self.monitor.report is None or now - self.monitor.measured > 1.6:
            return "Waiting for one second of continuous paired data"
        if not self.monitor.report["ok"]:
            return "Line lock or harmonic suppression insufficient"
        return ""

    def show(self):
        message = self.problem()
        if self.monitor and self.monitor.report and self.health:
            report = self.monitor.report
            db = " / ".join(f"{v:.1f}" for v in report["reduction_db"])
            hz = 60 + self.health["trim_mhz"] / 1000
            message = f"{message or 'Verified'} · {hz:.3f} Hz · {db} dB"
        self.panel.health.setText(message)

    def batch(self, batch):
        if not self.monitor or not self.health or self.finishing:
            return
        try:
            report = self.monitor.feed(batch)
        except (hw.CtrlError, ValueError, KeyError) as exc:
            if self.recording or self.starting:
                self.reset(str(exc))
            else:
                self.monitor = c.Monitor(self.monitor.layout)
                self.panel.health.setText(str(exc))
            return
        if report:
            if report["line_hz"] is not None:
                self.target = round((report["line_hz"] - 60) * 1000)
            if self.recording:
                self.w.recorder.diagnostic(spectrum=report)
            self.show()
            if self.recording and not report["ok"]:
                self.reset(self.problem())

    def tick(self):
        if self.recording and self.w.recorder.active and not self.finishing:
            reason = self.problem()
            if reason:
                self.reset(reason)
        elif self.monitor and self.health:
            self.show()

    def lock(self, on):
        self.panel.require_c.setEnabled(not on)
        self.panel.pair.setEnabled(not on)
        if self.required:
            for widget in (self.panel, self.w.control, self.w.registers):
                widget.setEnabled(not on)
        if not on:
            self.starting = self.recording = self.finishing = False
            self.w.btn_rec.setText("● Record" if self.required else "● Diagnostic rec")
