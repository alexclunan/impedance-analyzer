"""Hardware-independent Revision C failure and signal tests."""
import unittest

import numpy as np

import iza_ctrl as hw
from iza_gui import correction as c


class Board:
    def __init__(self):
        self.regs = [hw.SYS_RUN, 9, 0x33, 0, 0, 0x40000028, 0x40000320] + [0]*9
        self.disarmed = False
        self.status = 0xA301B00F
        self.identity = c.IDENTITY
        self.stale = False
        self.drop = False

    def reg_write(self, i, v):
        self.regs[i] = v

    def reg_read(self, i):
        if self.regs[1] & 0xF800 == c.WINDOW:
            if i == 11:
                return self.identity
            if i == 12:
                if self.drop:
                    raise hw.CtrlError("lost packet")
                return self.status
            if i == 13:
                if self.stale:
                    return 0
                return self.regs[1] & (c.TRIM | 2047) | (250 << 11)
        return self.regs[i]

    def trig_off(self):
        self.disarmed = True


def batch(f=60.1, ratio=.02, count=50000, offset=0):
    i = np.arange(count) + offset
    p = .02*np.sin(2*np.pi*f*i/50000)
    # Give each pair a different phase offset, including a wrap at pi.
    phase = {ch: np.rint(((p*(ratio if ch < 2 else 1) + (np.pi if ch==2 else ch)
                          + np.pi) % (2*np.pi) - np.pi)*2**29).astype("i4") for ch in range(4)}
    return dict(ts=(i * 4000).astype("u8"), chan_mask=15, n=count, phase=phase,
                sig={ch: np.full(count, 10000, dtype="i4") for ch in range(4)},
                orf=np.zeros(count, dtype="u1"), adc=None)


class TestRevisionC(unittest.TestCase):
    def test_pair_and_tune(self):
        b = Board()
        layout = c.pair(b, 8)
        self.assertTrue(b.disarmed)
        self.assertEqual(b.regs[1:9], [0x439, 0xF3, 0, 0xF24, 0x40000028, 0x40000320, 40, 800])
        self.assertEqual(c.check(b, layout, -100)["trim_mhz"], 0)
        self.assertEqual(c.check(b, layout)["trim_mhz"], -50)
        self.assertEqual(b.regs[1] & ~c.TRIM, 0x439)
        self.assertEqual(c.check(b, layout, 250)["trim_mhz"], -50)
        self.assertEqual(c.check(b, layout)["trim_mhz"], 100)
        self.assertRaises(hw.CtrlError, c.check, b, layout, 301)

    def test_one_tone(self):
        b = Board()
        b.regs[2] = 0x11
        layout = c.pair(b, 10)
        self.assertEqual(layout.mask, 5)
        self.assertEqual(b.regs[2], 0x51)
        self.assertEqual(b.regs[1], 0x519)
        self.assertEqual(b.regs[4], 0x53C)
        c.check(b, layout)

    def test_reject_wrong_board_and_restore_after_timeout(self):
        for missing in (False, True):
            b = Board()
            old = b.regs.copy()
            if missing:
                b.identity = 0
            else:
                b.drop = True
            self.assertRaises(hw.CtrlError, c.pair, b, 8)
            self.assertEqual(b.regs, old)
            self.assertFalse(b.disarmed)

    def test_stop_on_fault_or_change(self):
        for bit in range(11):
            b = Board()
            layout = c.pair(b, 8)
            b.status ^= 1 << bit
            self.assertRaises(hw.CtrlError, c.check, b, layout)
        for reg in range(9):
            b = Board()
            layout = c.pair(b, 8)
            b.regs[reg] ^= 1
            self.assertRaises(hw.CtrlError, c.check, b, layout)
        b = Board()
        layout = c.pair(b, 8)
        b.stale = True
        self.assertRaises(hw.CtrlError, c.check, b, layout)

    def test_two_tones_with_wrap_and_drift(self):
        for f in (59.9, 60.1):
            monitor = c.Monitor(c.pair(Board(), 8))
            self.assertIsNone(monitor.feed(batch(f, count=3333)))
            report = monitor.feed(batch(f, count=47000, offset=3333))
            self.assertTrue(report["ok"])
            self.assertAlmostEqual(report["line_hz"], f, places=3)
            self.assertGreater(min(report["reduction_db"]), 33)
            self.assertEqual(monitor.count, 333)
        for f, ratio in ((60, 1), (60.5, .02)):
            monitor = c.Monitor(c.pair(Board(), 10))
            self.assertFalse(monitor.feed(batch(f, ratio))["ok"])

    def test_large_fundamental_cannot_hide_a_failed_eighth_harmonic(self):
        t = np.arange(c.FS)/c.FS
        raw = .1*np.sin(120*np.pi*t)
        eighth = .025*np.cos(960*np.pi*t)
        metrics = c.measure(np.c_[eighth, raw+eighth], 8)
        self.assertGreater(metrics["reduction_db"][0], 10)
        self.assertFalse(metrics["ok"])

    def test_gap_mask_and_adc(self):
        for fault in ("ts", "mask", "adc", "sig"):
            monitor = c.Monitor(c.pair(Board(), 8))
            data = batch(count=200)
            if fault == "ts":
                data["ts"][100:] += 4000
            elif fault == "adc":
                data["orf"][35] = 1
            elif fault == "sig":
                data["sig"][1][105] = 0
            else:
                data["chan_mask"] = 3
            self.assertRaises(hw.CtrlError, monitor.feed, data)
