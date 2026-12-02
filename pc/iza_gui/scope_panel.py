"""scope_panel.py — live pyqtgraph scope with LabOne-style customization.

Four channel columns share a time axis, with value above phase. The optional
raw-ADC time series and dBFS spectrum span the width below them. Controls:
  * value select — Magnitude / X (in-phase) / Y (quadrature)
  * per-channel show/hide, normalize, lin/log Y, adjustable time window + decimation
  * two draggable cursors with a delta readout
  * a math trace: chA {ratio, diff, dB} chB
"""

import time

import numpy as np
import pyqtgraph as pg
from pyqtgraph.Qt import QtCore, QtWidgets

import iza_packet as izp
from . import data_stream as ds
from . import theme

TARGET_PTS = 4000           # points per trace the auto-decimator aims for
                            # (a screen shows ~1-2k px wide; more just burns CPU)
SAFETY_PTS = 200000         # absolute per-trace cap (manual decimation only)
NFFT = 8192
ADC_FULLSCALE = 32768.0
FFT_PERIOD_S = 0.25         # recompute the spectrum at most this often


class _PlotPopout(QtWidgets.QWidget):
    """A standalone window that hosts one relocated PlotItem. The plot keeps
    updating live because redraw() writes to its curves regardless of which
    scene shows them. Closing the window returns the plot to the main stack."""
    closed = QtCore.Signal(object)

    def __init__(self, key, title, parent):
        super().__init__(parent, QtCore.Qt.Window)
        self._key = key
        self.setWindowTitle(title)
        self.resize(860, 480)
        lay = QtWidgets.QVBoxLayout(self)
        lay.setContentsMargins(2, 2, 2, 2)
        self.glw = pg.GraphicsLayoutWidget()
        lay.addWidget(self.glw)

    def closeEvent(self, e):
        self.closed.emit(self._key)
        super().closeEvent(e)


class ScopePanel(QtWidgets.QWidget):
    # plot stack, in display order: (key, checkbox label)
    _PLOT_KEYS = [("mag", "Magnitude"), ("phase", "Phase"),
                  ("adc", "Raw ADC"), ("fft", "Spectrum")]

    def __init__(self, parent=None):
        super().__init__(parent)
        self.chan_mask = None
        self.demod = []
        self.have_adc = False
        self.decim = 10
        self.window_s = 3.0
        self.t0_ts = None
        self._last_fs = 1.0 / 5e-6
        self.paused = False
        self._prog_range = False    # guard: programmatic X-range changes

        # rolling buffers (decimated by "plot every")
        self.t = np.empty(0)
        self.orf = np.empty(0, dtype=np.uint8)
        self.mag = {}       # ch -> scaled magnitude
        self.phr = {}       # ch -> phase (rad)
        self.adc = np.empty(0)

        # spectrum path: UNdecimated ADC samples at the full record rate,
        # so the FFT always spans the true bandwidth regardless of the
        # plot-every setting.  Recomputed at most every FFT_PERIOD_S.
        self.adc_full = np.empty(0)
        self._fs_full = 200e3
        self._last_fft_t = 0.0

        self.c_math = None

        self._build_ui()

    # ------------------------------------------------------------------ UI
    def _build_ui(self):
        root = QtWidgets.QVBoxLayout(self)
        root.setContentsMargins(4, 4, 4, 4)
        root.setSpacing(4)
        # Keep the wide shared control bar reachable on lab laptops while the
        # plot grid uses the available screen width.
        controls = self._build_controls()
        scroll = QtWidgets.QScrollArea()
        scroll.setWidget(controls)
        scroll.setWidgetResizable(True)
        scroll.setFrameShape(QtWidgets.QFrame.NoFrame)
        scroll.setVerticalScrollBarPolicy(QtCore.Qt.ScrollBarAlwaysOff)
        scroll.setFixedHeight(controls.sizeHint().height() +
                              scroll.horizontalScrollBar().sizeHint().height())
        root.addWidget(scroll)

        self.glw = pg.GraphicsLayoutWidget()
        root.addWidget(self.glw, 1)

        self.p_val, self.p_ph = [], []
        self.c_val, self.c_ph, self.c_or = [], [], []
        for ch in range(izp.NDEMOD):
            value = pg.PlotItem()
            phase = pg.PlotItem(title=f"Ch {ch} · Phase (°)")
            pen = pg.mkPen(theme.channel_color(ch), width=1)
            self.p_val.append(value)
            self.p_ph.append(phase)
            self.c_val.append(value.plot(pen=pen))
            self.c_ph.append(phase.plot(pen=pen))
            over = pg.PlotDataItem(pen=None, symbol="o", symbolSize=7,
                                   symbolPen=None, symbolBrush=pg.mkBrush(*theme.BAD_RGB(), 220))
            value.addItem(over, ignoreBounds=True)
            self.c_or.append(over)
        self._retitle()

        # Mark trigger events and thresholds on the selected amplitude channel.
        self._trig_ev = []
        self.c_trig = []
        for plot in self.p_val:
            markers = pg.ScatterPlotItem(size=13, symbol="t1", pen=None)
            plot.getViewBox().addItem(markers, ignoreBounds=True)
            self.c_trig.append(markers)
        self._trig_overlay = {"ch": 0, "thr": 0, "mindiff": 0, "show": False}
        self.thr_base = pg.InfiniteLine(
            angle=0, movable=False,
            pen=pg.mkPen(theme.TEXT_DIM, style=QtCore.Qt.DotLine))
        self.thr_hi = pg.InfiniteLine(
            angle=0, movable=False,
            pen=pg.mkPen(theme.WARN, style=QtCore.Qt.DashLine))
        self.thr_lo = pg.InfiniteLine(
            angle=0, movable=False,
            pen=pg.mkPen(theme.WARN, style=QtCore.Qt.DashLine))
        self.trigger_items = (self.thr_base, self.thr_hi, self.thr_lo)
        for item in self.trigger_items:
            self.p_val[0].getViewBox().addItem(item, ignoreBounds=True)
        self._draw_overlay()

        self.p_adc = pg.PlotItem(title="Raw input samples (ADC)")
        self.c_adc = self.p_adc.plot(pen=pg.mkPen(theme.ADC_COLOR, width=1))
        self.p_fft = pg.PlotItem(title="Input spectrum (dBFS)")
        self.p_fft.setLabel("bottom", "frequency", units="Hz")
        self.p_fft.setLabel("left", "dBFS")
        self.p_fft.setYRange(-140, 5)
        self.c_fft = self.p_fft.plot(pen=pg.mkPen(theme.FFT_COLOR, width=1))

        self.time_plots = [*self.p_val, *self.p_ph, self.p_adc]
        self.cursors = [[], []]
        for plot in self.time_plots:
            plot.setDownsampling(auto=True)
            plot.setClipToView(True)
            plot.setXRange(-self.window_s, 0, padding=0)
            plot.getViewBox().sigXRangeChanged.connect(self._on_xrange)
            for index, color in enumerate((theme.ACCENT, theme.WARN)):
                cursor = pg.InfiniteLine(angle=90, movable=True,
                                         pen=pg.mkPen(color, style=QtCore.Qt.DashLine))
                cursor.hide()
                plot.addItem(cursor, ignoreBounds=True)
                self.cursors[index].append(cursor)
                cursor.sigPositionChanged.connect(
                    lambda line, index=index: self._move_cursor(index, line.value()))
        for plot in [*self.time_plots, self.p_fft]:
            # Axis and FFT title hints can exceed the viewport on a small screen.
            plot.setMinimumWidth(0)
            plot.showGrid(x=True, y=True, alpha=0.3)

        self._tiles = {**{("mag", ch): p for ch, p in enumerate(self.p_val)},
                       **{("phase", ch): p for ch, p in enumerate(self.p_ph)},
                       ("adc", None): self.p_adc, ("fft", None): self.p_fft}
        self._popouts = {}
        self.glw.ci.setMinimumWidth(0)
        self.glw.ci.geometryChanged.connect(self._size_channel_columns)
        self._update_expand_choices()
        self._relayout()
        self._apply_mouse_mode()

    def _build_controls(self):
        bar = QtWidgets.QWidget()
        rows = QtWidgets.QVBoxLayout(bar)
        rows.setContentsMargins(0, 0, 0, 0)
        rows.setSpacing(2)
        lay = QtWidgets.QHBoxLayout()       # value and channel choices
        time_row = QtWidgets.QHBoxLayout()  # time base and zoom
        lay2 = QtWidgets.QHBoxLayout()      # cursors and math
        for row in (lay, time_row, lay2):
            row.setSpacing(10)
            rows.addLayout(row)

        # ---- row 1: run/pause, what to plot, time base, channels ----
        self.btn_pause = QtWidgets.QPushButton("⏸ Pause")
        self.btn_pause.setCheckable(True)
        self.btn_pause.setToolTip(
            "Freeze the plots (incoming data is discarded while paused; "
            "the board keeps running)")
        self.btn_pause.toggled.connect(self._on_pause)
        lay.addWidget(self.btn_pause)

        self.cmb_content = QtWidgets.QComboBox()
        self.cmb_content.addItems(["Magnitude", "X (in-phase)", "Y (quadrature)"])
        self.cmb_content.setToolTip(
            "What the value tile shows for each measurement channel:\n"
            "• Magnitude — signal strength |R|\n"
            "• X — the in-phase (real) component, |R|·cos(phase)\n"
            "• Y — the quadrature (imaginary) component, |R|·sin(phase)")
        self.cmb_content.currentIndexChanged.connect(self._retitle)
        lay.addWidget(QtWidgets.QLabel("Plot value:"))
        lay.addWidget(self.cmb_content)

        self.chk_norm = QtWidgets.QCheckBox("Normalize")
        self.chk_norm.setToolTip("Rescale each trace to fill 0…1 so traces "
                                 "with very different levels are comparable")
        self.chk_norm.toggled.connect(self._retitle)
        lay.addWidget(self.chk_norm)
        self.chk_log = QtWidgets.QCheckBox("Log Y")
        self.chk_log.setToolTip("Logarithmic vertical axis on every value tile")
        self.chk_log.toggled.connect(self._set_log_mode)
        lay.addWidget(self.chk_log)

        self.chk_counts = QtWidgets.QCheckBox("Counts")
        self.chk_counts.setToolTip(
            "Show the magnitude in raw 32-bit demodulator counts (the same "
            "number the trigger threshold uses) instead of a fraction of full "
            "scale. Full scale = 2³⁰ = 1,073,741,824 counts.")
        self.chk_counts.toggled.connect(self._on_counts_toggle)
        lay.addWidget(self.chk_counts)

        self.spin_win = QtWidgets.QDoubleSpinBox()
        self.spin_win.setRange(0.1, 60.0)
        self.spin_win.setValue(3.0)
        self.spin_win.setSuffix(" s")
        self.spin_win.setToolTip(
            "How many seconds of history the plots hold and show. The "
            "buffers always cover this span; decimation adapts to keep the "
            "point count manageable.")
        self.spin_win.valueChanged.connect(self._on_window_changed)
        time_row.addWidget(QtWidgets.QLabel("Time window:"))
        time_row.addWidget(self.spin_win)

        self.chk_dec_auto = QtWidgets.QCheckBox("Auto")
        self.chk_dec_auto.setChecked(True)
        self.chk_dec_auto.setToolTip(
            "Automatically pick the decimation from the time window so each "
            "trace holds ~%d points. Uncheck to set it manually." % TARGET_PTS)
        self.chk_dec_auto.toggled.connect(self._on_dec_auto)
        self.spin_dec = QtWidgets.QSpinBox()
        self.spin_dec.setRange(1, 1000)
        self.spin_dec.setValue(10)
        self.spin_dec.setEnabled(False)     # auto by default
        self.spin_dec.setToolTip(
            "Plot every Nth record (1 = plot everything). With manual "
            "decimation, very low values on long windows are capped at "
            "%d points per trace — the held span shrinks." % SAFETY_PTS)
        self.spin_dec.valueChanged.connect(self._on_dec_changed)
        time_row.addWidget(QtWidgets.QLabel("Plot every:"))
        time_row.addWidget(self.spin_dec)
        time_row.addWidget(self.chk_dec_auto)

        lay.addWidget(QtWidgets.QLabel("Show channels:"))
        self.ch_show = []
        for ch in range(4):
            chk = QtWidgets.QCheckBox(str(ch))
            chk.setChecked(True)
            chk.setToolTip(
                f"Show channel {ch} on the scope. Recording continues for "
                "every channel enabled under Measure tones.")
            chk.toggled.connect(self._apply_visibility)
            self.ch_show.append(chk)
            lay.addWidget(chk)
        lay.addStretch(1)

        # ---- row 2: zoom behaviour, cursors, math ----
        time_row.addWidget(QtWidgets.QLabel("Mouse zoom:"))
        self.chk_zoom_x = QtWidgets.QCheckBox("X (time)")
        self.chk_zoom_x.setChecked(True)
        self.chk_zoom_x.setToolTip(
            "Let the mouse wheel / drag zoom the time axis. Zooming the "
            "time axis also updates the time-window setting.")
        self.chk_zoom_y = QtWidgets.QCheckBox("Y (value)")
        self.chk_zoom_y.setChecked(False)
        self.chk_zoom_y.setToolTip(
            "Let the mouse wheel / drag zoom the value axis. Leave off to "
            "keep the value axis on automatic scaling. Tip: the wheel over "
            "an axis' numbers always zooms just that axis.")
        self.chk_zoom_x.toggled.connect(self._apply_mouse_mode)
        self.chk_zoom_y.toggled.connect(self._apply_mouse_mode)
        time_row.addWidget(self.chk_zoom_x)
        time_row.addWidget(self.chk_zoom_y)

        btn_fit = QtWidgets.QPushButton("Fit Y")
        btn_fit.setToolTip("Re-enable automatic vertical scaling on all "
                           "plots (after a manual Y zoom)")
        btn_fit.clicked.connect(self._fit_y)
        time_row.addWidget(btn_fit)

        btn_flush = QtWidgets.QPushButton("Clear data")
        btn_flush.setToolTip(
            "Discard all buffered trace history (useful after a channel or "
            "carrier change leaves stale/garbage points in the window)")
        btn_flush.clicked.connect(self._clear_data)
        time_row.addWidget(btn_flush)

        self.chk_follow = QtWidgets.QCheckBox("Follow")
        self.chk_follow.setChecked(True)
        self.chk_follow.setToolTip(
            "Keep the view scrolled to the newest data. Dragging back in "
            "time releases it; re-check to snap back to live.")
        time_row.addWidget(self.chk_follow)
        time_row.addStretch(1)

        self.chk_cursors = QtWidgets.QCheckBox("Cursors")
        self.chk_cursors.setToolTip(
            "Show two shared draggable time cursors on all time plots with a "
            "time-difference readout")
        self.chk_cursors.toggled.connect(self._toggle_cursors)
        lay2.addWidget(self.chk_cursors)

        # math
        math_lbl = QtWidgets.QLabel("Math trace:")
        math_lbl.setToolTip(
            "Add an extra trace computed from two channels' magnitudes:\n"
            "• ratio — A ÷ B\n• diff — A − B\n• dB — 20·log10(A ÷ B)")
        lay2.addWidget(math_lbl)
        self.math_a = QtWidgets.QComboBox()
        self.math_a.setToolTip("Channel A of the math trace")
        self.math_op = QtWidgets.QComboBox()
        self.math_op.addItems(["ratio", "diff", "dB"])
        self.math_op.setToolTip(math_lbl.toolTip())
        self.math_b = QtWidgets.QComboBox()
        self.math_b.setToolTip("Channel B of the math trace")
        for cb in (self.math_a, self.math_b):
            cb.addItems(["0", "1", "2", "3"])
        btn_add = QtWidgets.QPushButton("Add")
        btn_add.setToolTip("Add/update the math trace on channel A's value tile")
        btn_add.clicked.connect(self._set_math)
        btn_clr = QtWidgets.QPushButton("Clear")
        btn_clr.setToolTip("Remove the math trace")
        btn_clr.clicked.connect(self._clear_math)
        for w in (self.math_a, self.math_op, self.math_b, btn_add, btn_clr):
            lay2.addWidget(w)

        self.cursor_lbl = QtWidgets.QLabel("")
        self.cursor_lbl.setProperty("dim", True)
        lay2.addStretch(1)
        lay2.addWidget(self.cursor_lbl)

        # ---- row 3: which plots to show + pop-out ----
        lay3 = QtWidgets.QHBoxLayout()
        lay3.setSpacing(10)
        rows.addLayout(lay3)
        lbl = QtWidgets.QLabel("Show plots:")
        lbl.setToolTip("Only show the plots you're using — the ADC and "
                       "spectrum plots appear automatically when the raw-input "
                       "monitor is on.")
        lay3.addWidget(lbl)
        self.plot_chk = {}
        for key, label in self._PLOT_KEYS:
            chk = QtWidgets.QCheckBox(label)
            chk.setChecked(key in ("mag", "phase"))
            if key in ("adc", "fft"):
                chk.setEnabled(False)       # enabled once raw ADC is streaming
            chk.toggled.connect(self._relayout)
            self.plot_chk[key] = chk
            lay3.addWidget(chk)

        lay3.addSpacing(16)
        lay3.addWidget(QtWidgets.QLabel("Expand:"))
        self.cmb_expand = QtWidgets.QComboBox()
        self.cmb_expand.setToolTip("Choose a tile to open in its own window")
        lay3.addWidget(self.cmb_expand)
        btn_pop = QtWidgets.QPushButton("Pop out ⧉")
        btn_pop.setToolTip(
            "Open the selected plot in its own resizable window (it keeps "
            "updating live). Close that window to dock it back here.")
        btn_pop.clicked.connect(self._popout_selected)
        lay3.addWidget(btn_pop)
        lay3.addStretch(1)

        self.math_cfg = None
        self._auto_decim()      # initial decimation from the default window
        return bar

    # --------------------------------------------------- time base / decim
    def _on_window_changed(self, v):
        self.window_s = v
        self._auto_decim()

    def _on_dec_changed(self, v):
        if not self.chk_dec_auto.isChecked():
            self.decim = v

    def _on_dec_auto(self, on):
        self.spin_dec.setEnabled(not on)
        if on:
            self._auto_decim()
        else:
            self.decim = self.spin_dec.value()

    def _auto_decim(self):
        """Pick 'plot every Nth' so one time window holds ~TARGET_PTS points
        at the measured record rate."""
        if not self.chk_dec_auto.isChecked():
            return
        d = max(1, int(np.ceil(self.window_s * self._fs_full / TARGET_PTS)))
        d = min(d, 1000)
        if d != self.decim:
            self.decim = d
            self.spin_dec.blockSignals(True)
            self.spin_dec.setValue(d)
            self.spin_dec.blockSignals(False)

    # ------------------------------------------------------- run/pause/zoom
    def _on_pause(self, on):
        self.paused = on
        self.btn_pause.setText("▶ Resume" if on else "⏸ Pause")

    def _apply_mouse_mode(self):
        zx = self.chk_zoom_x.isChecked()
        zy = self.chk_zoom_y.isChecked()
        for p in [*self.time_plots, self.p_fft]:
            p.getViewBox().setMouseEnabled(x=zx, y=zy)

    def _fit_y(self):
        for p in [*self.time_plots, self.p_fft]:
            p.enableAutoRange(axis="y")

    def _clear_data(self, *, fit=True):
        """Flush all rolling buffers (keeps the layout/channel setup)."""
        self.t = np.empty(0)
        self.orf = np.empty(0, dtype=np.uint8)
        self.adc = np.empty(0)
        self.adc_full = np.empty(0)
        for ch in self.demod:
            self.mag[ch] = np.empty(0)
            self.phr[ch] = np.empty(0)
        self.t0_ts = None
        for c in [*self.c_val, *self.c_ph, *self.c_or, self.c_adc, self.c_fft]:
            c.setData([], [])
        self._trig_ev = []
        for markers in self.c_trig:
            markers.setData([], [])
        self._draw_overlay()
        if self.c_math is not None:
            self.c_math.setData([], [])
        if fit:
            self._fit_y()

    def _set_time_range(self, lo, hi):
        # pyqtgraph's setXLink aligns screen coordinates, which need not
        # coincide across columns, the full-width ADC plot, or pop-outs.
        self._prog_range = True
        try:
            for plot in self.time_plots:
                plot.setXRange(lo, hi, padding=0)
        finally:
            self._prog_range = False

    def _on_xrange(self, _vb, rng):
        """User changed the time axis: a zoom updates the time window (and we
        keep following); a pan back in history releases Follow."""
        if self._prog_range:
            return
        span = float(rng[1] - rng[0])
        if span <= 0:
            return
        self._set_time_range(*rng)
        if abs(span - self.window_s) / self.window_s > 0.01:
            # zoom: adopt the new span as the time window
            self.window_s = max(0.1, min(60.0, span))
            self.spin_win.blockSignals(True)
            self.spin_win.setValue(self.window_s)
            self.spin_win.blockSignals(False)
            self._auto_decim()
        elif self.t.size and rng[1] < self.t[-1] - 0.05 * span:
            # pan away from the live edge: stop following
            self.chk_follow.setChecked(False)

    # --------------------------------------------------------------- layout
    def _content_name(self):
        return ["Magnitude", "X", "Y"][self.cmb_content.currentIndex()]

    def _retitle(self):
        value = self._content_name()
        suffix = " (norm.)" if self.chk_norm.isChecked() else ""
        for ch, plot in enumerate(self.p_val):
            plot.setTitle(f"Ch {ch} · {value}{suffix}")
        if hasattr(self, "_tiles"):
            self._update_expand_choices()

    def _set_log_mode(self, on):
        for plot in self.p_val:
            plot.setLogMode(False, on)

    # ------------------------------------------------------ plot show/pop-out
    def _update_expand_choices(self):
        for index, ((group, ch), plot) in enumerate(self._tiles.items()):
            title = (plot.titleLabel.text if ch is not None
                     else dict(self._PLOT_KEYS)[group])
            if index == self.cmb_expand.count():
                self.cmb_expand.addItem(title)
            else:
                self.cmb_expand.setItemText(index, title)
            if (group, ch) in self._popouts:
                self._popouts[group, ch].setWindowTitle(f"iza — {title}")

    def _relayout(self, *_):
        """Lay out visible channels in matching value and phase columns."""
        self.glw.clear()
        visible = {(group, ch) for group, ch in self._tiles
                   if self.plot_chk[group].isChecked()
                   and (ch is None or (self.ch_show[ch].isChecked()
                                       and (self.chan_mask is None or ch in self.demod)))}
        docked = visible.difference(self._popouts)
        channels = sorted({ch for _, ch in docked if ch is not None})
        groups = [group for group, _ in self._PLOT_KEYS if any(g == group for g, _ in docked)]
        choices = []
        for index, (key, plot) in enumerate(self._tiles.items()):
            group, ch = key
            self.cmb_expand.model().item(index).setEnabled(key in visible)
            if key in visible:
                choices.append(index)
            if key in self._popouts:
                self._popouts[key].setVisible(key in visible)
            elif key in docked:
                col = channels.index(ch) if ch is not None else 0
                span = max(1, len(channels)) if ch is None else 1
                self.glw.addItem(plot, row=groups.index(group), col=col, colspan=span)
        self._size_channel_columns()
        if self.cmb_expand.currentIndex() not in choices:
            self.cmb_expand.setCurrentIndex(choices[0] if choices else -1)

    def _size_channel_columns(self):
        # Equal stretch alone lets Qt give wider columns to longer axis labels.
        # Set each docked tile's preferred width to its share of the live grid.
        layout = self.glw.ci.layout
        columns = layout.columnCount()
        if not columns:
            return
        left, _, right, _ = layout.getContentsMargins()
        space = self.glw.ci.rect().width() - left - right - (columns - 1) * layout.horizontalSpacing()
        for plot in (*self.p_val, *self.p_ph):
            if plot in self.glw.ci.items:
                plot.setPreferredWidth(max(0, space / columns))

    def _popout_selected(self, *_):
        index = self.cmb_expand.currentIndex()
        if index < 0 or not self.cmb_expand.model().item(index).isEnabled():
            return
        key = list(self._tiles)[index]
        if key in self._popouts:
            self._popouts[key].raise_()
            self._popouts[key].activateWindow()
            return
        plot = self._tiles[key]
        win = _PlotPopout(key, f"iza — {self.cmb_expand.currentText()}", self)
        win.closed.connect(self._reclaim_popout)
        self._popouts[key] = win
        self._relayout()                 # remove it from the docked stack
        win.glw.addItem(plot, row=0, col=0)
        win.show()

    def _reclaim_popout(self, key):
        win = self._popouts.pop(key, None)
        if win is None:
            return
        win.glw.removeItem(self._tiles[key])
        win.deleteLater()
        self._relayout()                 # dock it back into the stack

    def close_popouts(self):
        for window in list(self._popouts.values()):
            window.close()

    def _reset_layout(self, chan_mask):
        self._clear_data(fit=False)
        self.chan_mask = chan_mask
        self.demod = izp.demod_list(chan_mask)
        self.have_adc = izp.adc_enabled(chan_mask)
        self.mag = {ch: np.empty(0) for ch in self.demod}
        self.phr = {ch: np.empty(0) for ch in self.demod}
        self.p_fft.setTitle("Input spectrum (dBFS)")

        # the ADC + spectrum plots only make sense when raw input is streaming:
        # enable/auto-show them with the ADC monitor, hide them otherwise.
        for key in ("adc", "fft"):
            chk = self.plot_chk[key]
            chk.blockSignals(True)
            if chk.isEnabled() != self.have_adc:
                chk.setEnabled(self.have_adc)
                chk.setChecked(self.have_adc)
            chk.blockSignals(False)
        self._apply_visibility()

    def _apply_visibility(self):
        self._relayout()

    # ---------------------------------------------------------------- ingest
    def on_batch(self, b):
        if self.paused:
            return
        if b["chan_mask"] != self.chan_mask:
            self._reset_layout(b["chan_mask"])

        # measure the true record rate from timestamps (drives the FFT axis
        # and the auto-decimator)
        ts_all = b["ts"]
        if ts_all.size >= 2:
            d_ts = float(np.median(np.diff(ts_all[:min(64, ts_all.size)])))
            if d_ts > 0:
                fs = izp.PL_CLK_HZ / d_ts
                if abs(fs - self._fs_full) / self._fs_full > 0.01:
                    self._fs_full = fs
                    self._auto_decim()

        # spectrum path: undecimated samples at the true record rate
        if self.have_adc and b["adc"] is not None and b["adc"].size:
            self.adc_full = np.concatenate(
                [self.adc_full, b["adc"].astype(np.float64)])[-NFFT:]

        d = max(1, self.decim)
        sl = slice(None, None, d)
        ts = b["ts"][sl]
        if ts.size == 0:
            return
        if self.t0_ts is None:
            self.t0_ts = int(ts[0])
        t = (ts.astype(np.float64) - float(self.t0_ts)) / ds.izp.PL_CLK_HZ
        self.t = np.concatenate([self.t, t])
        self.orf = np.concatenate([self.orf, b["orf"][sl]])
        for ch in self.demod:
            self.mag[ch] = np.concatenate(
                [self.mag[ch], ds.scale_mag(b["sig"][ch][sl])])
            self.phr[ch] = np.concatenate(
                [self.phr[ch], ds.scale_phase_rad(b["phase"][ch][sl])])
        if self.have_adc and b["adc"] is not None:
            self.adc = np.concatenate([self.adc, b["adc"][sl].astype(np.float64)])

    def on_trigger(self, evt):
        """Record a trigger event so redraw() can mark it on the timeline."""
        import iza_ctrl
        passed = bool(evt.get("flags", 0) & iza_ctrl.EVF_PASS)
        self._trig_ev.append((int(evt.get("peak_ts", 0)), self._trig_overlay["ch"], passed))
        if len(self._trig_ev) > 1000:
            self._trig_ev = self._trig_ev[-1000:]

    def _draw_triggers(self, t_now):
        if not self._trig_ev or self.t0_ts is None:
            return
        fs = izp.PL_CLK_HZ
        t0 = float(self.t0_ts)
        t_min = t_now - self.window_s
        # prune events older than the retained window
        self._trig_ev = [event for event in self._trig_ev if (event[0] - t0) / fs >= t_min - 1.0]
        spots = [[] for plot in self.p_val]
        for ts, ch, passed in self._trig_ev:
            te = (ts - t0) / fs
            if te < t_min or te > t_now + 1e-6:
                continue
            lo, hi = self.p_val[ch].getViewBox().viewRange()[1]
            color = theme.ACCENT if passed else theme.TEXT_DIM
            spots[ch].append({"pos": (te, hi - 0.03 * (hi - lo)), "brush": pg.mkBrush(color),
                              "pen": None})
        for markers, points in zip(self.c_trig, spots):
            markers.setData(points)

    def _on_counts_toggle(self, _on):
        unit = ("counts (int32)" if self.chk_counts.isChecked()
                else "fraction of full scale")
        for plot in self.p_val:
            plot.setLabel("left", unit)
        self._fit_y()

    def set_trigger_overlay(self, ch, thr_counts, mindiff_counts, show):
        """Called by the TriggerPanel: draw baseline±threshold guide lines on
        the amplitude channel so the user can see what would trigger."""
        ch = int(ch)
        previous = self._trig_overlay["ch"]
        if ch != previous:
            for item in self.trigger_items:
                self.p_val[previous].getViewBox().removeItem(item)
                self.p_val[ch].getViewBox().addItem(item, ignoreBounds=True)
        self._trig_overlay = {"ch": ch, "thr": int(thr_counts),
                              "mindiff": int(mindiff_counts), "show": bool(show)}
        self._draw_overlay()

    def _draw_overlay(self):
        ov = self._trig_overlay
        ch = ov["ch"]
        # a raw-value guide only makes sense on the linear magnitude view
        show = (ov["show"] and self._content_name() == "Magnitude"
                and not self.chk_norm.isChecked() and not self.chk_log.isChecked()
                and ch in self.mag and self.mag[ch].size
                and ch < len(self.ch_show) and self.ch_show[ch].isChecked())
        for l in (self.thr_base, self.thr_hi, self.thr_lo):
            l.setVisible(show)
        if not show:
            return
        f = self._mag_factor()
        base = float(np.mean(self.mag[ch])) * f            # window-mean baseline
        thr = ov["thr"] / ds.MAG_SCALE * f
        self.thr_base.setPos(base)
        self.thr_hi.setPos(base + thr)
        self.thr_lo.setPos(base - thr)

    def redraw(self):
        if self.t.size == 0:
            return
        # retention follows the time window: keep exactly one window's worth
        # of history (auto-decimation keeps the point count near TARGET_PTS);
        # SAFETY_PTS only bites with manual decimation set aggressively low
        t_now = self.t[-1]
        keep = self.t >= (t_now - self.window_s)
        self._apply_keep(keep)
        if self.t.size > SAFETY_PTS:
            self._apply_keep(slice(-SAFETY_PTS, None))

        # Buffers are now trimmed; if this tab isn't showing, skip all the
        # pyqtgraph setData/render work (the expensive part) until it is.
        if not self.isVisible() and not any(w.isVisible() for w in self._popouts.values()):
            return

        content = self._content_name()
        over = self.orf != 0
        for ch in self.demod:
            if not self.ch_show[ch].isChecked():
                continue
            y = self._value(ch, content)
            if self.chk_norm.isChecked():
                y = _normalize(y)
            self.c_val[ch].setData(self.t, y)
            self.c_ph[ch].setData(self.t, np.degrees(self.phr[ch]))
            self.c_or[ch].setData(self.t[over], y[over])

        self._draw_math()
        self._draw_adc()
        self._draw_triggers(t_now)
        self._draw_overlay()
        self._update_cursor_readout()

        # follow mode: keep the linked time axes glued to the newest data
        if self.chk_follow.isChecked() and not self.paused:
            self._set_time_range(t_now - self.window_s, t_now)

    def _apply_keep(self, keep):
        self.t = self.t[keep]
        self.orf = self.orf[keep]
        for ch in self.demod:
            self.mag[ch] = self.mag[ch][keep]
            self.phr[ch] = self.phr[ch][keep]
        if self.have_adc:
            self.adc = self.adc[keep]

    def _mag_factor(self):
        """Display scale for magnitude/X/Y: 1 for fraction-of-FS, 2^30 for raw
        32-bit counts (matches the trigger threshold's units)."""
        return ds.MAG_SCALE if self.chk_counts.isChecked() else 1.0

    def _value(self, ch, content):
        f = self._mag_factor()
        if content == "Magnitude":
            return self.mag[ch] * f
        if content == "X":
            return self.mag[ch] * np.cos(self.phr[ch]) * f
        return self.mag[ch] * np.sin(self.phr[ch]) * f

    # ----------------------------------------------------------------- math
    def _set_math(self):
        a = int(self.math_a.currentText())
        b = int(self.math_b.currentText())
        op = self.math_op.currentText()
        self._clear_math()
        self.math_cfg = (a, op, b)
        self.c_math = self.p_val[a].plot(pen=pg.mkPen(theme.MATH_COLOR, width=1,
                                                      style=QtCore.Qt.DotLine),
                                         name="math")

    def _clear_math(self):
        if self.c_math is not None:
            self.p_val[self.math_cfg[0]].removeItem(self.c_math)
            self.c_math = None
        self.math_cfg = None

    def _draw_math(self):
        if self.math_cfg is None or self.c_math is None:
            return
        a, op, b = self.math_cfg
        if a not in self.mag or b not in self.mag:
            self.c_math.setData([], [])
            return
        ma, mb = self.mag[a], self.mag[b]
        with np.errstate(divide="ignore", invalid="ignore"):
            if op == "ratio":
                y = np.where(mb != 0, ma / mb, 0.0)
            elif op == "diff":
                y = ma - mb
            else:  # dB
                y = 20.0 * np.log10(np.abs(np.where(mb != 0, ma / mb, 1e-12)))
        # a near-zero denominator makes ratio/dB explode and drags the plot's
        # autorange to +-thousands, crushing the real traces to a flat line
        y = np.clip(np.nan_to_num(y, nan=0.0, posinf=0.0, neginf=0.0),
                    -1e3, 1e3)
        self.c_math.setData(self.t, y)

    # -------------------------------------------------------------- ADC/FFT
    def _draw_adc(self):
        if not self.have_adc:
            return
        if self.adc.size:
            self.c_adc.setData(self.t, self.adc)   # time plot: decimated
        # spectrum: undecimated buffer at the true record rate (~200 kHz),
        # throttled — a full-resolution FFT a few times a second is plenty
        now = time.monotonic()
        if self.adc_full.size < 256 or now - self._last_fft_t < FFT_PERIOD_S:
            return
        self._last_fft_t = now
        n = int(self.adc_full.size)
        seg = self.adc_full - self.adc_full.mean()
        fs = self._fs_full
        w = np.hanning(n)
        amp = 2.0 * np.abs(np.fft.rfft(seg * w)) / np.sum(w)
        freqs = np.fft.rfftfreq(n, d=1.0 / fs)
        dbfs = 20.0 * np.log10(np.maximum(amp, 1e-6) / ADC_FULLSCALE)
        self.c_fft.setData(freqs, dbfs)
        pk = int(np.argmax(amp))
        self.p_fft.setTitle("Input spectrum — peak %.1f kHz @ %.1f dBFS "
                            "(fs %.1f kHz, %d-pt FFT)"
                            % (freqs[pk]/1e3, dbfs[pk], fs/1e3, n))

    # -------------------------------------------------------------- cursors
    def _toggle_cursors(self, on):
        if on and self.t.size:
            span = self.t[-1] - self.t[0]
            self._move_cursor(0, self.t[0] + span * 0.33)
            self._move_cursor(1, self.t[0] + span * 0.66)
        for lines in self.cursors:
            for line in lines:
                line.setVisible(on)
        self._update_cursor_readout()

    def _move_cursor(self, index, position):
        for line in self.cursors[index]:
            if line.value() != position:
                with QtCore.QSignalBlocker(line):
                    line.setPos(position)
        self._update_cursor_readout()

    def _update_cursor_readout(self):
        if not self.chk_cursors.isChecked():
            self.cursor_lbl.setText("")
            return
        x1, x2 = (lines[0].value() for lines in self.cursors)
        self.cursor_lbl.setText(
            f"c1={x1*1e3:.2f} ms  c2={x2*1e3:.2f} ms  Δ={abs(x2-x1)*1e3:.2f} ms"
            + (f"  (1/Δ={1.0/abs(x2-x1):.1f} Hz)" if x2 != x1 else ""))


def _normalize(a):
    if a.size == 0:
        return a
    span = np.ptp(a)
    return (a - a.min()) / (span if span else 1.0)
