"""Exercise release assembly without a Windows installation or a board."""
from pathlib import Path
import tempfile
import unittest
from zipfile import ZipFile

import build_kit as kit


class KitTests(unittest.TestCase):
    def test_only_sd_hook_is_live_and_archives_agree(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out = root / "release"
            desktop = root / "desktop.zip"
            guide = kit.ROOT / "docs/guides/Impedance Analyzer Startup Guide.docx"
            with ZipFile(desktop, "w") as src:
                src.writestr(kit.BOOT + "uEnv.txt", b"old")
                src.writestr(kit.EXE, b"desktop")
                for name in ("ethernet-boot.md", "receiver-boot.md"):
                    src.writestr(kit.APP + "docs/guides/" + name, b"old")
            bit = b"full_design_wrapper 7z020 \xaa\x99\x55\x66" + bytes(4045600)
            (root / "iza.bit").write_bytes(bit)
            report = root / "routed_timing.rpt"
            report.write_text("Timing constraints are not met.")
            self.assertRaises(ValueError, kit.build, desktop, root, guide, out)
            self.assertEqual(list(out.iterdir()), [])
            report.write_text("All user specified timing constraints are met.")
            kit.build(desktop, root, guide, out)
            with ZipFile(out / "Impedance-Analyzer-Kit.zip") as z, \
                    ZipFile(out / "Impedance-Analyzer-SD.zip") as sd, \
                    ZipFile(out / "Impedance-Analyzer-Windows.zip") as win:
                self.assertEqual(set(sd.namelist()), {"uEnv.txt", "iza.bit"})
                for name in sd.namelist():
                    self.assertEqual(z.read("SD card/" + name), sd.read(name))
                self.assertEqual(z.read(guide.name), guide.read_bytes())
                self.assertFalse(any(n.endswith("uEnv.txt") for n in win.namelist()))
                self.assertEqual(win.read(kit.BOOT + "uEnv-TFTP.example"), kit.profile(len(bit), True))
                self.assertEqual(z.read(kit.EXE), win.read(kit.EXE))
            self.assertRaises(FileExistsError, kit.build, desktop, root, guide, out)
