"""Combine a Windows build, the timing-checked FPGA build and a startup guide."""
import argparse
import hashlib
from pathlib import Path
import shutil
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "FPGA" / "boot"))
from package_receiver import package, profile

APP = "Impedance Analyzer/"
BOOT = APP + "FPGA/boot/"
EXE = APP + "Impedance Analyzer.exe"


def build(desktop, hardware, guide, release):
    """Use a new output folder. Never mix the TFTP template with the SD profile."""
    release.mkdir(parents=True, exist_ok=True)
    kit = "Impedance-Analyzer-Kit.zip"
    card = "Impedance-Analyzer-SD.zip"
    windows = "Impedance-Analyzer-Windows.zip"
    files = (kit, card, windows, "SHA256SUMS.txt")
    for name in files:
        if (release / name).exists():
            raise FileExistsError(name)
    if (release / guide.name).exists() and not guide.samefile(release / guide.name):
        raise FileExistsError(guide.name)
    with TemporaryDirectory(dir=release) as stage:
        work = Path(stage)
        package(hardware, work / card)
        bit = (hardware / "iza.bit").read_bytes()
        with ZipFile(desktop) as src, ZipFile(work / windows, "x", ZIP_DEFLATED) as dest:
            for name in src.namelist():
                data = src.read(name)
                if name == BOOT + "uEnv.txt":
                    name = BOOT + "uEnv-TFTP.example"
                    data = profile(len(bit), ethernet=True)
                elif name.startswith(APP + "docs/guides/") and name.endswith(".md"):
                    data = (ROOT / "docs/guides" / Path(name).name).read_bytes()
                if name.endswith("/receiver-boot.md"):
                    data = data.replace(b"Impedance%20Analyzer%20Startup%20Guide.docx",
                                        b"../../../Impedance%20Analyzer%20Startup%20Guide.docx")
                if name.endswith("/ethernet-boot.md"):
                    original = b"Copy `FPGA\\boot\\uEnv.txt`"
                    if original not in data:
                        raise ValueError("Review the Ethernet guide for the packaged profile")
                    data = data.replace(original, b"For optional TFTP with iza.bit, copy "
                                        b"`FPGA\\boot\\uEnv-TFTP.example` as `uEnv.txt`")
                dest.writestr(name, data)
            dest.write(guide, guide.name)
            dest.write(ROOT / "FPGA/boot/uEnv.txt", BOOT + "network-boot.template")
            dest.write(ROOT / "FPGA/boot/package_receiver.py", BOOT + "package_receiver.py")
            dest.write(ROOT / "FPGA/revisions/README.md", APP + "FPGA/revisions/README.md")
        with ZipFile(work / windows) as win, ZipFile(work / card) as sd, \
                ZipFile(work / kit, "x", ZIP_DEFLATED) as dest:
            for name in sd.namelist():
                dest.writestr("SD card/" + name, sd.read(name))
            for name in win.namelist():
                dest.writestr(name, win.read(name))
        with ZipFile(work / kit) as dest, ZipFile(desktop) as src:
            names = dest.namelist()
            if (dest.testzip() or len(set(names)) != len(names)
                    or [n for n in names if n.endswith("/uEnv.txt")] != ["SD card/uEnv.txt"]
                    or dest.read("SD card/iza.bit") != bit
                    or dest.read("SD card/uEnv.txt") != profile(len(bit))
                    or dest.read(guide.name) != guide.read_bytes()
                    or dest.read(EXE) != src.read(EXE)):
                raise ValueError("Kit verification failed")
            entries = [(n, dest.read(n)) for n in (EXE, "SD card/iza.bit", "SD card/uEnv.txt")]
        entries.extend((n, (work / n).read_bytes()) for n in (kit, card, windows))
        entries.append((guide.name, guide.read_bytes()))
        hashes = "".join(f"{hashlib.sha256(data).hexdigest()}  {name}\n" for name, data in entries)
        (work / files[-1]).write_text(hashes, encoding="utf8")
        if not (release / guide.name).exists():
            shutil.copyfile(guide, release / guide.name)
        for name in files:
            (work / name).rename(release / name)
        print(hashes)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("desktop", "hardware", "guide", "release"):
        parser.add_argument(key, type=Path)
    build(**vars(parser.parse_args()))
