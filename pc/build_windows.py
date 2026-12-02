r"""Build a portable application from a clean 64-bit Windows Python 3.12 environment.

    py -3.12 -m venv .venv
    .venv\Scripts\python -m pip install -r windows-build-requirements.txt
    .venv\Scripts\python build_windows.py Impedance-Analyzer-Windows.zip

Lab computers need only the extracted ZIP.
"""

import argparse
from importlib import metadata
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile


PC = Path(__file__).resolve().parent
REPO = PC.parent
APP_NAME = "Impedance Analyzer"


def add_notices(app):
    shutil.copyfile(REPO / "LICENSE", app / "LICENSE.txt")
    notices = app / "licenses"
    notices.mkdir()
    shutil.copyfile(Path(sys.base_prefix) / "LICENSE.txt", notices / "Python.txt")
    for package in ("numpy", "scipy", "pyqtgraph", "PySide6-Essentials",
                    "shiboken6", "tftpy", "colorama", "packaging", "pyinstaller", "fdt"):
        dist = metadata.distribution(package)
        for file in dist.files or ():
            if ".dist-info" not in file.parts[0]:
                continue
            if "licenses" not in file.parts and not file.name.lower().startswith("license"):
                continue
            target = notices / package / Path(*file.parts[1:])
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(dist.locate_file(file), target)


def package(app, prep_exe, archive):
    guides = app / "docs" / "guides"
    guides.mkdir(parents=True)
    for guide in (REPO / "docs" / "guides").glob("*.md"):
        shutil.copyfile(guide, guides / guide.name)
    boot = app / "FPGA" / "boot"
    boot.mkdir(parents=True)
    shutil.copyfile(prep_exe, boot / prep_exe.name)
    for name in ("prepare_ethernet_image.py", "requirements.txt", "uEnv.txt"):
        shutil.copyfile(REPO / "FPGA" / "boot" / name, boot / name)
    add_notices(app)
    archive.parent.mkdir(parents=True, exist_ok=True)
    # Place a complete archive at the destination only after compression succeeds.
    with tempfile.TemporaryDirectory(dir=archive.parent) as tmp:
        built = Path(tmp) / archive.name
        with zipfile.ZipFile(built, "w", zipfile.ZIP_DEFLATED) as out:
            for file in sorted(app.rglob("*")):
                if file.is_file():
                    out.write(file, file.relative_to(app.parent))
        built.rename(archive)


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("archive", type=Path, help="new ZIP file to create")
    parser.add_argument("--temp-dir", type=Path,
                        help="existing short staging path if Windows TEMP is deeply nested")
    args = parser.parse_args()
    if sys.platform != "win32" or struct.calcsize("P") != 8 or sys.version_info[:2] != (3, 12):
        parser.error("Use the 64-bit Windows Python 3.12 build environment.")
    if args.archive.exists():
        parser.error(f"Choose a new output filename. {args.archive} already exists.")
    with tempfile.TemporaryDirectory(prefix="iza-", dir=args.temp_dir) as tmp:
        stage = Path(tmp)
        build = [sys.executable, "-m", "PyInstaller", "--noupx",
                 "--workpath", str(stage / "work"), "--specpath", str(stage / "spec"),
                 "--distpath", str(stage / "dist")]
        subprocess.run(
            [*build, "--onedir", "--windowed", "--name", APP_NAME, "--exclude-module", "matplotlib",
             "--exclude-module", "PySide6.QtQml", "--exclude-module", "PySide6.QtQuick",
             # pyqtgraph imports these from the selected Qt binding at runtime.
             "--hidden-import", "PySide6.QtOpenGL", "--hidden-import", "PySide6.QtOpenGLWidgets",
             str(PC / "iza_desktop.py")],
            cwd=PC, check=True)
        prep_name = "Prepare Analyzer Image"
        subprocess.run([*build, "--onefile", "--console", "--name", prep_name,
                        str(REPO / "FPGA" / "boot" / "prepare_ethernet_image.py")],
                       cwd=PC, check=True)
        package(stage / "dist" / APP_NAME, stage / "dist" / f"{prep_name}.exe",
                args.archive.resolve())
    print(f"Created {args.archive.resolve()}")


if __name__ == "__main__":
    main()
