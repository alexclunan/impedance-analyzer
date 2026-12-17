import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from package_receiver import check_card, package, profile


class ReceiverBootTests(unittest.TestCase):
    def test_profile_uses_card_and_preserves_linux_boot(self):
        for network in (False, True):
            content = profile(4045695, network)
            self.assertNotIn(b'\r', content)
            env = dict(line.split('=', 1) for line in content.decode('ascii').splitlines())
            self.assertTrue(env['uenvcmd'].startswith('run iza_start'))
            self.assertEqual('tftpboot' in env['uenvcmd'], network)
            self.assertIn('fatload ${devtype} ${devnum}:${distro_bootpart}', env['iza_start'])
            self.assertIn(f'0x{4045695:x}', env['iza_start'])
            self.assertIn('fpga loadb 0 0x10000000 ${filesize}', env['iza_program'])
            self.assertNotIn(b'saveenv', content)

    def test_check_card_and_invalid_hook(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / 'BOOT.BIN').write_bytes(b'loadb\t[dev]')
            (root / 'image.ub').touch()
            script = root / 'boot.scr'
            script.write_bytes(b'bootm 0x10000000')
            with self.assertRaises(ValueError):
                check_card(root)
            script.write_bytes(b'uEnv.txt env import -t run uenvcmd bootm 0x10000000')
            check_card(root)

    def test_refuse_bad_build_and_verify_contents(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out = root / 'sd.zip'
            bit = root / 'iza.bit'
            report = root / 'routed_timing.rpt'
            bit.write_bytes(b'incomplete')
            with self.assertRaises(ValueError):
                package(root, out)
            bit.write_bytes(b'full_design_wrapper 7z020 \xaa\x99\x55\x66' + bytes(4045600))
            report.write_text('Timing constraints are not met.')
            with self.assertRaises(ValueError):
                package(root, out)
            self.assertFalse(out.exists())
            report.write_text('All user specified timing constraints are met.')
            package(root, out)
            with ZipFile(out) as z:
                self.assertEqual(z.namelist(), ['iza.bit', 'uEnv.txt'])
                self.assertEqual(z.read('iza.bit'), bit.read_bytes())
                self.assertEqual(z.read('uEnv.txt'), profile(bit.stat().st_size))
            with self.assertRaises(FileExistsError):
                package(root, out)
