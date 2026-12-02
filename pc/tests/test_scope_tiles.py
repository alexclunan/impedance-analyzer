"""Exercise the live Qt scope with four distinguishable synthetic signals."""

import os
import unittest

import numpy as np

import iza_packet as izp

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
try:
    from pyqtgraph.Qt import QtWidgets
except ImportError as exc:
    _QT_ERROR = str(exc)
else:
    from iza_gui.scope_panel import ScopePanel
    from iza_gui.recording_values import MAG_SCALE, PHASE_SCALE
    _APP = QtWidgets.QApplication.instance() or QtWidgets.QApplication([])
    _QT_ERROR = None


def batch(mask=0x0f, start=0, count=320):
    samples = np.arange(count, dtype=np.int32)
    channels = izp.demod_list(mask)
    return dict(chan_mask=mask,
                ts=(start + samples.astype(np.uint64)) * 1000,
                orf=(samples == 10).astype(np.uint8),
                sig={ch: (ch + 1) * (100 + samples) for ch in channels},
                phase={ch: np.full(count, ch * PHASE_SCALE / 4, dtype=np.int32)
                       for ch in channels},
                adc=samples if izp.adc_enabled(mask) else None)


@unittest.skipIf(_QT_ERROR is not None, f"Qt unavailable: {_QT_ERROR}")
class ScopeTileTests(unittest.TestCase):
    def setUp(self):
        self.scope = ScopePanel()
        self.scope.resize(1200, 640)
        self.scope.show()
        _APP.processEvents()
        self.scope.chk_dec_auto.setChecked(False)
        self.scope.spin_dec.setValue(1)

    def tearDown(self):
        for window in list(self.scope._popouts.values()):
            window.close()
        self.scope.close()
        self.scope.deleteLater()
        _APP.processEvents()

    def feed(self, **kwargs):
        b = batch(**kwargs)
        self.scope.on_batch(b)
        self.scope.redraw()
        return b

    def test_channels_and_shared_value_controls(self):
        s = self.scope
        b = self.feed()
        for ch in range(4):
            self.assertIs(s.glw.getItem(0, ch), s.p_val[ch])
            self.assertIs(s.glw.getItem(1, ch), s.p_ph[ch])
            np.testing.assert_allclose(s.c_val[ch].yData, b["sig"][ch] / MAG_SCALE)
            np.testing.assert_allclose(s.c_ph[ch].yData, np.degrees(ch / 4))
            np.testing.assert_allclose(s.c_or[ch].yData, b["sig"][ch][10] / MAG_SCALE)
        s.cmb_content.setCurrentIndex(1)   # X
        s.chk_counts.setChecked(True)
        s.redraw()
        for ch in range(4):
            np.testing.assert_allclose(s.c_val[ch].yData, b["sig"][ch] * np.cos(ch / 4))
            self.assertIn("X", s.p_val[ch].titleLabel.text)
        s.chk_norm.setChecked(True)
        s.chk_log.setChecked(True)
        s.redraw()
        for ch in range(4):
            np.testing.assert_allclose(s.c_val[ch].yData[[0, -1]], [0, 1])
            self.assertTrue(s.p_val[ch].getAxis("left").logMode)
            self.assertFalse(s.p_ph[ch].getAxis("left").logMode)

    def test_local_visibility_mask_changes_and_adc(self):
        s = self.scope
        self.feed(mask=0x1f)
        for col in range(4):
            self.assertIs(s.glw.getItem(2, col), s.p_adc)
            self.assertIs(s.glw.getItem(3, col), s.p_fft)
        self.assertEqual(len(s.c_adc.yData), 320)
        self.assertGreater(len(s.c_fft.yData), 1)
        s.ch_show[1].setChecked(False)
        self.feed(mask=0x1f, start=320)
        self.assertEqual(len(s.mag[1]), 640)
        self.assertIs(s.glw.getItem(0, 1), s.p_val[2])
        self.assertIs(s.glw.getItem(1, 1), s.p_ph[2])
        s.ch_show[1].setChecked(True)
        s.redraw()
        self.assertEqual(len(s.c_val[1].yData), 640)
        self.feed(mask=0x08)
        self.assertIs(s.glw.getItem(0, 0), s.p_val[3])
        self.assertIs(s.glw.getItem(1, 0), s.p_ph[3])
        self.assertFalse(s.plot_chk["adc"].isEnabled())
        self.assertIsNone(s.c_val[0].yData)
        self.assertIsNone(s.c_fft.yData)
        s.ch_show[3].setChecked(False)
        self.assertFalse(s.glw.ci.items)

    def test_shared_time_cursor_zoom_and_live_popout(self):
        s = self.scope
        self.feed()
        key = ("phase", 2)
        s.cmb_expand.setCurrentIndex(list(s._tiles).index(key))
        s._popout_selected()
        win = s._popouts[key]
        self.assertIs(win.glw.getItem(0, 0), s.p_ph[2])
        s.p_ph[2].setXRange(0, 0.25, padding=0)
        self.assertAlmostEqual(s.spin_win.value(), 0.25)
        for plot in s.time_plots:
            np.testing.assert_allclose(plot.viewRange()[0], (0, 0.25))
        s.chk_cursors.setChecked(True)
        s.cursors[0][6].setPos(0.10)
        for cursor in s.cursors[0]:
            self.assertAlmostEqual(cursor.value(), 0.10)
        self.assertIn("100.00 ms", s.cursor_lbl.text())
        s.hide()   # A detached tile keeps rendering even with the scope tab hidden.
        self.feed(start=320)
        self.assertEqual(len(s.c_ph[2].yData), 640)
        s.show()
        s.ch_show[2].setChecked(False)
        self.assertFalse(win.isVisible())
        s.ch_show[2].setChecked(True)
        self.assertTrue(win.isVisible())
        win.close()
        self.assertIs(s.glw.getItem(1, 2), s.p_ph[2])

    def test_trigger_and_math_follow_selected_channel(self):
        s = self.scope
        b = self.feed()
        s.set_trigger_overlay(2, 17, 0, True)
        s.redraw()
        self.assertIs(s.thr_hi.getViewBox(), s.p_val[2].getViewBox())
        self.assertAlmostEqual(s.thr_hi.value() * MAG_SCALE, b["sig"][2].mean() + 17)
        s.on_trigger({"flags": 1, "peak_ts": int(b["ts"][8])})
        s.set_trigger_overlay(1, 17, 0, True)
        s.redraw()
        self.assertEqual(len(s.c_trig[2].points()), 1)
        self.assertEqual(len(s.c_trig[1].points()), 0)
        s.math_a.setCurrentIndex(2)
        s.math_b.setCurrentIndex(1)
        s._set_math()
        s.redraw()
        self.assertIs(s.c_math.getViewBox(), s.p_val[2].getViewBox())
        np.testing.assert_allclose(s.c_math.yData, 1.5)
        s.btn_pause.setChecked(True)
        self.feed(start=320)
        self.assertEqual(len(s.t), 320)
        s._clear_data()
        self.assertIsNone(s.c_math.yData)
        self.assertFalse(s.thr_base.isVisible())


if __name__ == "__main__":
    unittest.main()
