"""Differential pulse recovery on t12 and synthetic mains drift tests."""
import argparse
import json
import zipfile
import numpy as np
from vectors import SOURCE, SCALE, model


def phase(x):
    return np.angle(x[:, 0] + 1j * x[:, 1], deg=True)


def pulses():
    with zipfile.ZipFile(SOURCE) as archive:
        name = next(n for n in archive.namelist()
                    if '/t12_' in n and n.endswith('Freq1.ziBin'))
        a = np.frombuffer(archive.read(name), '>f8').reshape(-1, 7)
    rng = np.random.default_rng(20261209)
    gains = {w: [] for w in (5, 10, 20)}
    tt = np.arange(50000) / 50  # milliseconds
    for sec in range(int(np.ceil(a[0, 0])), int(a[-1, 0])):
        j = a[:, 0].searchsorted(sec)
        b = a[j:j+50000]
        if len(b) != 50000 or b[0, 0]-sec > 21e-6 or max(np.diff(b[:, 0])) > 21e-6:
            continue
        z = (b[:, 1] + 1j*b[:, 2]) * (SCALE / 2)

        def corrected(v):
            x = np.rint(np.c_[v.real, v.imag]).astype('int64')
            return phase(model(x, step=4, h=8))

        baseline = corrected(z)
        for width, samples in gains.items():
            # Same bipolar shape as the offline check. Inject after learning.
            t = rng.integers(375, 760)
            pulse = .01 * (np.exp(-.5*((tt-t-40)/width)**2) - np.exp(-.5*((tt-t)/width)**2))
            delta = corrected(z * np.exp(1j*np.deg2rad(pulse))) - baseline
            delta = (delta + 180) % 360 - 180
            samples.append(float((pulse @ delta)/(pulse @ pulse)))
    result = {}
    for w, samples in gains.items():
        assert len(samples) > 100
        q = np.quantile(samples, [.05, .50, .95])
        result[w] = dict(n=len(samples), p05=q[0], median=q[1], p95=q[2])
    return result


def drift():
    # Inject one line at a time. Compare AC RMS over the last second.
    t = np.arange(100000) / 50000
    rows = []
    for f in (59.9, 59.98, 60., 60.02, 60.1):
        for k in (1, 8, 10):
            z = 2e11*np.exp(1j*np.deg2rad(.01*np.sin(2*np.pi*k*f*t)))
            x = np.rint(np.c_[z.real, z.imag]).astype('int64')
            y = model(x, step=4, h=8 if k <= 8 else 10)
            db = 20*np.log10(phase(x[-50000:]).std()/phase(y[-50000:]).std())
            rows.append(dict(line_hz=f, harmonic=k, reduction_db=db))
    return rows


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('out')
    args = parser.parse_args()
    results = dict(pulse_gain=pulses(), synthetic_drift=drift())
    with open(args.out, 'w') as out:
        json.dump(results, out, indent=2, allow_nan=False)
    print(results)
