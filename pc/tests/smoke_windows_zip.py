"""Run the extracted desktop application against a loopback UDP board.

    python tests/smoke_windows_zip.py path/to/Impedance-Analyzer-Windows.zip

Uses only the Python standard library on the test computer. The child process
loads its own dependencies from a new directory outside the repository.
"""

import argparse
import os
from pathlib import Path
import socket
import struct
import subprocess
import tempfile
import time
import zipfile


def check_archive(archive):
    # Model a board with its converters already prepared. The startup worker
    # checks the ADC ID, transfer format and power after its initial status poll.
    req = struct.Struct("<IIBBBBI64s")
    rsp = struct.Struct("<IIiIB3x64s")
    with tempfile.TemporaryDirectory() as tmp, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as board:
        root = Path(tmp)
        board.bind(("127.0.0.1", 7202))
        board.settimeout(0.2)
        with zipfile.ZipFile(archive) as bundle:
            bundle.extractall(root)
        app = root / "Impedance Analyzer"
        env = os.environ.copy()
        for key in ("PYTHONPATH", "PYTHONHOME", "VIRTUAL_ENV", "QT_PLUGIN_PATH", "PYQTGRAPH_QT_LIB"):
            env.pop(key, None)
        env["QT_QPA_PLATFORM"] = "offscreen"
        process = subprocess.Popen([app / "Impedance Analyzer.exe", "--board", "127.0.0.1"],
                                   cwd=root, env=env)
        try:
            deadline = time.monotonic() + 35
            reads = []
            while time.monotonic() < deadline:
                if process.poll() is not None:
                    raise RuntimeError(f"The executable exited with status {process.returncode}.")
                try:
                    packet, sender = board.recvfrom(512)
                except socket.timeout:
                    continue
                if len(packet) != req.size:
                    continue
                magic, seq, op, target, reg, size, _, data = req.unpack(packet)
                if magic != 0x31415A43:
                    continue
                value = 0x3F if op == 2 and reg == 0 else 0
                if op == 2:
                    reads.append(("register", reg))
                reply = bytearray(size)
                adc_read = op == 3 and target == 1 and data[0] == 0x80
                if op == 3 and target == 0 and data[0] & 0x80:
                    reply[-1] = 1   # DAC byte mode
                    reads.append(("dac", data[0] & 0x7F))
                if adc_read:
                    reply[-1] = {0x01: 0x50, 0x14: 0x09, 0x08: 0}.get(data[1], 0)
                    reads.append(("adc", data[1]))
                board.sendto(rsp.pack(magic, seq, 0, value, len(reply), reply), sender)
                if reads[-5:] == [("register", 0), ("dac", 3), ("adc", 1),
                                  ("adc", 0x14), ("adc", 8)]:
                    print("Extracted executable launched, polled registers and checked both converters.")
                    return
            raise RuntimeError(f"Timed out waiting for the startup converter check. "
                               f"Last register reads: {reads[-16:]}")
        finally:
            process.terminate()
            process.wait(timeout=10)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    check_archive(parser.parse_args().archive)
