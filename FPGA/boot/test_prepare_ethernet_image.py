import gzip
import hashlib
from pathlib import Path
import unittest

import fdt

from prepare_ethernet_image import BENCH_INTERFACE, binary, network_config, prepare


STOCK = (b"auto lo eth0\niface lo inet loopback\niface eth0 inet dhcp\n"
         b"auto /en*=eth\niface eth inet dhcp\niface usb0 inet static\n"
         b"    address 192.168.7.2\n")


def archive(config, enabled=True):
    files = [
        ("etc/network/interfaces", 0o100644, config),
        ("etc/init.d/izareplay", 0o100755, b"#!/bin/sh\n"),
        ("usr/bin/iza_replay", 0o100755, b"test binary"),
    ]
    if enabled:
        files.append(("etc/rc5.d/S90izareplay", 0o120777, b"../init.d/izareplay"))
    files.append(("TRAILER!!!", 0, b""))
    data = bytearray()
    for inode, (name, mode, value) in enumerate(files, start=1):
        fields = [inode, mode, 0, 0, 1, 0, len(value), 0, 0, 0, 0, len(name) + 1, 0]
        data += b"070701" + b"".join(f"{field:08X}".encode() for field in fields)
        data += name.encode() + b"\0"
        data += bytes(-len(data) % 4) + value
        data += bytes(-len(data) % 4)
    return bytes(data)


def fixture_fit(enabled=True):
    tree = fdt.FDT()
    images = {"ramdisk": gzip.compress(archive(STOCK, enabled)), "kernel": b"\xffkernel\x00"}
    for name, data in images.items():
        path = f"/images/{name}"
        tree.set_property("data", data, path)
        tree.set_property("type", name, path)
        tree.set_property("algo", "sha256", path + "/hash-1")
        tree.set_property("value", hashlib.sha256(data).digest(), path + "/hash-1")
        tree.set_property(name, name, "/configurations/bench")
    tree.set_property("default", "bench", "/configurations")
    return tree


class BootTests(unittest.TestCase):
    def test_prepares_only_wired_address_and_retains_service_and_kernel(self):
        source = fixture_fit().to_dtb(version=17)
        result = prepare(source, BENCH_INTERFACE)
        tree = fdt.parse_dtb(result)
        expected = network_config(STOCK, BENCH_INTERFACE)
        self.assertIn(b"iface enx000a35001e53 inet static\n    address 192.168.0.80", expected)
        self.assertIn(b"iface usb0 inet static\n    address 192.168.7.2", expected)
        self.assertIn(b"auto lo\n", expected)
        self.assertNotIn(b"auto /en*", expected)
        self.assertNotIn(b"auto lo eth0", expected)
        data = binary(tree.get_node("images/ramdisk"), "data")
        self.assertEqual(gzip.decompress(data), archive(expected))
        self.assertEqual(binary(tree.get_node("images/kernel"), "data"), b"\xffkernel\x00")
        self.assertEqual(prepare(result, BENCH_INTERFACE), result)

    def test_replaces_existing_target_ipv4_settings_once(self):
        initial = (b"auto eth0 usb0\niface eth0 inet static\n"
                   b"address 10.0.0.1\n  gateway 10.0.0.2\niface eth0 inet6 manual\n")
        output = network_config(initial, "eth0")
        self.assertNotIn(b"10.0.0", output)
        self.assertEqual(output.count(b"iface eth0 inet static"), 1)
        self.assertIn(b"iface eth0 inet6 manual\n", output)
        self.assertIn(b"auto usb0\n", output)

    def test_refuses_damaged_signed_and_unprovisioned_inputs(self):
        damaged = fixture_fit()
        damaged.set_property("data", b"\x80damage", "images/kernel")
        signed = fixture_fit()
        signed.get_node("configurations/bench/signature-1", create=True)
        for tree, message in [(damaged, "hash"), (signed, "Signed"), (fixture_fit(False), "SysV")]:
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, message):
                prepare(tree.to_dtb(version=17), BENCH_INTERFACE)

    def test_uenv_uses_supported_hook_and_matches_the_bench(self):
        content = Path(__file__).with_name("uEnv.txt").read_bytes()
        self.assertNotIn(b"\r", content)  # the stock boot.scr imports LF text
        env = dict(line.split("=", 1) for line in content.decode("ascii").splitlines())
        self.assertEqual((env["serverip"], env["ipaddr"]), ("192.168.0.200", "192.168.0.80"))
        self.assertIn("if tftpboot 0x10000000 image.ub; then bootm 0x10000000; fi", env["uenvcmd"])
        self.assertEqual(env["netretry"], "no")
        self.assertNotIn("saveenv", env["uenvcmd"])


if __name__ == "__main__":
    unittest.main()
