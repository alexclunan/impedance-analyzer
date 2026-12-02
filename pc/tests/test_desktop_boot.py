"""Synthetic cold/warm boot, converter failure, and read-only image transfer."""

import io
import os
import socket
import tempfile
import threading
import time
import unittest
from pathlib import Path
from unittest import mock

import iza_ctrl as ctl
from iza_gui.startup import prepare_session

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
try:
    import iza_desktop
    from pyqtgraph.Qt import QtWidgets
except ImportError:
    iza_desktop = None


class SimulatedBoard:
    """Answer the real wire format on loopback, including converter register reads."""

    def __init__(self):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.bind(("127.0.0.1", 0))
        self.sock.settimeout(0.1)
        self.port = self.sock.getsockname()[1]
        self.regs = {ctl.R_CH_EN: 0x55, ctl.R_PKT_CFG: 0x51A}
        self.dac = {0x19: 0x0F}
        self.adc = {0x01: 0x50}
        self.writes = []
        self.done = threading.Event()
        self.thread = threading.Thread(target=self.serve)
        self.thread.start()

    def serve(self):
        while not self.done.is_set():
            try:
                buf, peer = self.sock.recvfrom(256)
            except socket.timeout:
                continue
            magic, seq, op, chip, addr, size, val, payload = ctl.REQ.unpack(buf)
            data = bytearray(payload[:size])
            if op == ctl.OP_REG_READ:
                val = self.regs.get(addr, 0)
            elif op == ctl.OP_REG_WRITE:
                self.regs[addr] = val
                self.writes.append(("axi", addr))
            elif op == ctl.OP_SPI_XFER:
                regs = self.dac if chip == ctl.SPI_DAC else self.adc
                addr = (data[0] & 0x7F) if chip == ctl.SPI_DAC else data[1]
                if data[0] & 0x80:
                    data[-1] = regs.get(addr, 0)
                else:
                    regs[addr] = data[-1]
                    self.writes.append((chip, addr))
                    if chip == ctl.SPI_DAC and addr == 0x18 and data[-1] == 2:
                        regs[addr] |= 4  # FIFO align acknowledge
            self.sock.sendto(ctl.RSP.pack(magic, seq, 0, val, len(data),
                                          data.ljust(ctl.MAXDATA, b"\0")), peer)

    def close(self):
        self.done.set()
        self.thread.join()
        self.sock.close()


class ConverterStartupTests(unittest.TestCase):
    def setUp(self):
        self.board = SimulatedBoard()
        self.addCleanup(self.board.close)
        self.ctrl = ctl.IzaCtrl("127.0.0.1", self.board.port)
        self.addCleanup(self.ctrl.sock.close)

    def test_cold_start_then_reopen_with_custom_settings(self):
        _, result = prepare_session(self.ctrl)
        self.assertTrue(result["align_ack"])
        self.assertEqual(self.board.regs[0], ctl.SYS_RUN)
        self.assertEqual(self.board.adc[0x14], 0x09)
        self.board.adc[0x18] = 0x0A  # operator's selected range
        self.board.writes.clear()
        self.assertIsNone(prepare_session(self.ctrl)[1])
        self.assertEqual(self.board.writes, [])
        self.assertEqual(self.board.adc[0x18], 0x0A)

    def test_failed_fifo_check_stops_board_and_permits_retry(self):
        self.board.dac[0x19] = 0
        with self.assertRaisesRegex(ctl.CtrlError, "FIFO alignment"):
            prepare_session(self.ctrl)
        self.assertEqual(self.board.regs[0], 0)
        self.assertNotIn((ctl.SPI_ADC, 0x14), self.board.writes)
        self.board.dac[0x19] = 0x0F
        self.assertIsNotNone(prepare_session(self.ctrl)[1])

    def test_partial_setup_recovers_without_resetting_the_dac(self):
        self.board.regs[0] = 1 << ctl.B_DAC_CHIP_NRST
        self.board.dac[0x03] = 1
        self.board.adc[0x14] = 0x08
        message, checks = prepare_session(self.ctrl)
        self.assertIn("ready", message)
        self.assertIsNone(checks)
        self.assertEqual(self.board.regs[0], ctl.SYS_RUN)
        self.assertEqual(self.board.adc[0x14], 0x09)
        self.assertNotIn((ctl.SPI_DAC, 0x00), self.board.writes)

    def test_missing_adc_cannot_report_ready(self):
        self.board.adc[0x01] = 0xFF
        with self.assertRaisesRegex(ctl.CtrlError, "chip ID"):
            prepare_session(self.ctrl)
        self.assertEqual(self.board.regs[0], 0)

    @unittest.skipIf(iza_desktop is None, "Qt unavailable")
    def test_desktop_first_successful_poll_prepares_only_once(self):
        app = QtWidgets.QApplication.instance() or QtWidgets.QApplication([])
        win = iza_desktop.MainWindow()
        win.data.start = mock.Mock()
        win.client._start_events = mock.Mock()
        connect = win.client.connect_board
        win.client.connect_board = lambda address: connect(address, self.board.port)
        with tempfile.TemporaryDirectory() as directory:
            startup = iza_desktop.BenchStartup(win, Path(directory) / "image.ub", "127.0.0.1")
            startup.start()
            try:
                win.client.status.emit({})
                self.assertTrue(startup.waiting)
                end = time.monotonic() + 10
                while time.monotonic() < end:
                    app.processEvents()
                    if "verified" in win.control.startup_status.text():
                        break
                    time.sleep(.005)
                self.assertIn("verified", win.control.startup_status.text())
                self.assertNotIn(("axi", ctl.R_PKT_CFG), self.board.writes)
                self.assertNotIn(("axi", ctl.R_CH_EN), self.board.writes)
                with mock.patch.object(win.control, "prepare_instrument") as prepare:
                    win.client.status.emit(dict(self.board.regs))
                    prepare.assert_not_called()
            finally:
                win.client._poll.stop()
                win.client._pool.waitForDone(5000)
                ctrl = win.client.ctrl
                win._disconnect()
                ctrl.sock.close()
                win.deleteLater()


@unittest.skipIf(iza_desktop is None, "Qt unavailable")
class ImageTransferTests(unittest.TestCase):
    def test_transfer_allowed_image_and_reject_upload(self):
        try:
            import tftpy
        except ImportError:
            self.skipTest("optional tftpy package unavailable")
        with tempfile.TemporaryDirectory() as directory:
            image = Path(directory) / "image.ub"
            contents = bytes(range(256)) * 40
            image.write_bytes(contents)
            server = iza_desktop.BootImageServer(image, lambda *args: None,
                                                  "127.0.0.1", "127.0.0.1", 0)
            server.thread.start()
            try:
                self.assertTrue(server.server.is_running.wait(5))
                client = tftpy.TftpClient("127.0.0.1", server.server.listenport, flock=False)
                target = Path(directory) / "copy.ub"
                client.download("image.ub", str(target), timeout=1, retries=1)
                self.assertEqual(target.read_bytes(), contents)
                with self.assertRaises(tftpy.TftpException):
                    client.download("other.bin", io.BytesIO(), timeout=1, retries=1)
                with self.assertRaises(tftpy.TftpException):
                    client.upload("image.ub", io.BytesIO(b"replacement"), timeout=1, retries=1)
                self.assertIsNone(server.open_image("image.ub", "127.0.0.2", 1))
                self.assertEqual(image.read_bytes(), contents)
            finally:
                server.stop()
                server.thread.join(5)
                self.assertFalse(server.thread.is_alive())
