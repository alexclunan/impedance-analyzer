"""Replay the desktop + phase-continuous RTL model. No board access required."""
import argparse
import json
import sys
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

from vectors import SOURCE, SCALE, channel, model
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "pc"))
from iza_gui.correction import FS, measure, next_trim

RATE = 50000


def run(data, h=8):
    # Columns correspond to tones. Use a 250 ms prefix with the true oscillator
    # phase so the median history continues across one-second trim updates.
    ticks = tail = None
    trim = remainder = base = 0
    j = np.arange(RATE)
    results = []
    for k in range(len(data) // RATE):
        raw = data[k*RATE:(k+1)*RATE]
        offset = np.trunc((remainder + j * (4 * trim)) / 20000).astype(np.int64)
        grid = (base + 12 * j + offset) % 10000
        total = remainder + RATE * 4 * trim
        carry = int(total / 20000)
        remainder = total - carry * 20000
        base = (base + carry) % 10000
        x = raw if tail is None else np.vstack([tail, raw])
        wave = grid if ticks is None else np.r_[ticks, grid]
        ticks, tail = grid[-12500:], raw[-12500:]
        corrected = []
        for z in x.T:
            iq = np.rint(np.c_[z.real, z.imag]).astype(np.int64)
            assert abs(iq).max() < 2**47
            y = model(iq, h=h, phase_ticks=wave)[-RATE:]
            corrected.append(y[:, 0] + 1j*y[:, 1])
        p = np.unwrap(np.angle(np.column_stack([*corrected, raw])), axis=0)
        phase = np.rad2deg(p.reshape(FS, -1, p.shape[1]).mean(axis=1))
        report = measure(phase, h)
        report["trim_mhz"] = trim
        results.append(report)
        if report["line_hz"] is not None:
            trim = next_trim(trim, round((report["line_hz"] - 60)*1000))
    return results


def archive(paths):
    series = []
    axes = []
    with zipfile.ZipFile(SOURCE) as z:
        for path in sorted(paths):
            r, _ = channel(path)
            a = np.frombuffer(z.read(path), ">f8").reshape(-1, 7)
            t = a[:, 0].astype(float)
            axes.append(t)
            series.append((a[:, 1] + 1j*a[:, 2]) * SCALE * (16 if r <= 4 else .5))
            del a
    # Some archived files start at different times or have different gaps.
    # Only combine identical time bases. Score other channels independently.
    if len(series)==2 and np.array_equal(*axes):
        return {f"t{r}_paired": score(r, axes[0], series)}
    return {f"t{r}_{channel(path)[1]}": score(r, t, [s])
            for path, t, s in zip(sorted(paths), axes, series)}


def score(r, times, series):
    reports = []
    breaks = np.flatnonzero(abs(np.diff(times) - 1/RATE) > 5e-6) + 1
    for begin, end in zip(np.r_[0, breaks], np.r_[breaks, len(times)]):
        if end - begin >= 2 * RATE:
            reports.extend(run(np.column_stack([s[begin:end] for s in series]))[1:])
    assert reports
    result = dict(seconds=len(reports), accepted=sum(row["ok"] for row in reports),
                  median_db=np.median([row["reduction_db"] for row in reports], axis=0).tolist(),
                  unlocked=sum(row["line_hz"] is None for row in reports))
    print(r, result, flush=True)
    return result


def drift():
    t = np.arange(10 * RATE)/RATE
    out = []
    for hz in (59.9, 60.1):
        for h in (8, 10):
            line = 2*np.pi*hz*t
            p = .08*np.sin(line) + .08*np.cos(h*line)
            z = (2e11*np.exp(1j*np.deg2rad(p)))[:, None]
            rows = run(z, h)
            assert abs(rows[-1]["trim_mhz"] - (hz-60)*1000) <= 4
            assert rows[-1]["reduction_db"][0] > 20
            out.append(dict(hz=hz, h=h, trim_mhz=[v["trim_mhz"] for v in rows],
                            db=[v["reduction_db"][0] for v in rows]))
    return out


def density():
    # Repeated, irregularly timed bipolar events. Score differential phase
    # against the clean recording of the same carrier, with identical trim.
    rng = np.random.default_rng(20261217)
    t = np.arange(4 * RATE)/RATE
    z = 2e11*np.exp(1j*np.deg2rad(.1*np.sin(2*np.pi*60.1*t)))
    def estimate(w):
        y = model(np.rint(np.c_[w.real, w.imag]).astype(np.int64), trim=100)
        return np.angle(y[:, 0] + 1j*y[:, 1], deg=True)
    baseline = estimate(z)
    out = []
    for n in (1, 5, 10, 20, 40):
        for width in (.005, .01, .02):
            gains = []
            for _ in range(8):
                pulse = np.zeros_like(t)
                for center in rng.uniform(.4, 3.8, size=round(3.4*n)):
                    sel = slice(int((center-.13)*RATE), int((center+.17)*RATE))
                    u = t[sel] - center
                    pulse[sel] += .01*(np.exp(-.5*((u-.04)/width)**2)-np.exp(-.5*(u/width)**2))
                delta = estimate(z*np.exp(1j*np.deg2rad(pulse))) - baseline
                gains.append((delta @ pulse)/(pulse @ pulse))
            out.append(dict(events_per_s=n, width_ms=round(width*1000),
                            min_gain=min(gains), median_gain=np.median(gains)))
    return out


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out")
    args = parser.parse_args()
    groups = {}
    with zipfile.ZipFile(SOURCE) as z:
        for path in z.namelist():
            if path.endswith(".ziBin"):
                groups.setdefault(channel(path)[0], []).append(path)
    with ThreadPoolExecutor(3) as pool:
        replay = {k: v for case in pool.map(archive, groups.values()) for k, v in case.items()}
    assert len(groups) == 15 and replay["t12_1"]["accepted"] > 100
    Path(args.out).write_text(json.dumps(dict(archive=replay, drift=drift(), density=density()),
                                         indent=2, allow_nan=False) + "\n")
