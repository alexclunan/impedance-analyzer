"""Prepare a copy of the bench SD image with persistent wired IPv4 settings."""

import argparse
import gzip
import hashlib
from pathlib import Path
import re
import stat
import struct
from typing import NamedTuple

import fdt


BENCH_INTERFACE = "enx000a35001e53"
INTERFACES = "etc/network/interfaces"


class CpioEntry(NamedTuple):
    header: int
    start: int
    size: int
    end: int
    mode: int
    nlink: int

    def contents(self, archive):
        return archive[self.start:self.start + self.size]


def network_config(original, interface):
    """Keep unrelated ifupdown stanzas and replace the direct-link IPv4 stanza."""
    if not re.fullmatch(r"(eth[0-9]+|en[a-zA-Z0-9]+)", interface) or len(interface) > 15:
        raise ValueError("Specify the board's wired Linux interface name, such as eth0.")
    original_lines = original.decode("utf-8").splitlines()
    auto_names = {interface, "/en*=eth"}
    if any(line.split("#", 1)[0].split() == ["iface", "eth0", "inet", "dhcp"]
           for line in original_lines):
        auto_names.add("eth0")
    lines = []
    skipping = False
    for line in original_lines:
        words = line.split("#", 1)[0].split()
        # ifupdown permits unindented options inside an iface stanza.
        if not words or (words[0] not in ("auto", "iface", "mapping", "source", "source-directory")
                         and not words[0].startswith("allow-")):
            if not skipping:
                lines.append(line)
            continue
        skipping = words[:3] == ["iface", interface, "inet"]
        if skipping:
            continue
        if words[0] in ("auto", "allow-auto", "allow-hotplug"):
            # Stock PetaLinux tries DHCP on legacy eth0 and via /en*=eth.
            # The direct-link GEM will be brought up once under its actual name.
            names = [name for name in words[1:] if name not in auto_names]
            if names:
                lines.append(" ".join([words[0], *names]))
        else:
            lines.append(line)
    prefix = "\n".join(lines).rstrip()
    return (f"{prefix}\n\nauto {interface}\niface {interface} inet static\n"
            "    address 192.168.0.80\n    netmask 255.255.255.0\n").encode()


def configure_rootfs(compressed, interface):
    """Replace one regular file in the gzip/newc archive, preserving its metadata."""
    archive = gzip.decompress(compressed)
    pos = 0
    entries = {}
    while archive[pos:pos + 6] == b"070701":
        header = archive[pos:pos + 110]
        fields = [int(header[i:i + 8], 16) for i in range(6, 110, 8)]
        size, namesize = fields[6], fields[11]
        name_end = pos + 110 + namesize
        if not namesize or archive[name_end - 1:name_end] != b"\0":
            raise ValueError("Invalid newc filename.")
        name = archive[pos + 110:name_end - 1].decode().removeprefix("./")
        start = (name_end + 3) & ~3
        end = (start + size + 3) & ~3
        if end > len(archive):
            raise ValueError("Truncated newc entry.")
        if name == "TRAILER!!!":
            if any(archive[end:]):
                raise ValueError("This tool needs one newc archive in the ramdisk.")
            break
        if name in entries:
            raise ValueError(f"Duplicate newc entry: {name}")
        entries[name] = CpioEntry(pos, start, size, end, fields[1], fields[4])
        pos = end
    else:
        raise ValueError("Expected the PetaLinux gzip-compressed newc initramfs.")

    # Reuse the image's own DMA reset/streamer service and its boot ordering.
    service = "etc/init.d/izareplay"
    runlevels = "[2-5]"
    if "etc/inittab" in entries:
        inittab = entries["etc/inittab"].contents(archive)
        default = re.search(rb"^[^:#\n]*:([2-5]):initdefault:", inittab, re.M)
        if default:
            runlevels = default[1].decode()
    enabled = False
    for name, entry in entries.items():
        if re.fullmatch(rf"etc/rc{runlevels}\.d/S\d\dizareplay", name) and stat.S_ISLNK(entry.mode):
            enabled = entry.contents(archive) in (b"../init.d/izareplay", b"/etc/init.d/izareplay")
            if enabled:
                break
    if (not enabled or any(path not in entries or not entries[path].mode & 0o111
                           for path in (service, "usr/bin/iza_replay"))):
        raise ValueError("Expected the board's installed iza_replay and enabled SysV izareplay service.")
    if INTERFACES not in entries:
        raise ValueError("This image needs an ifupdown /etc/network/interfaces file.")
    entry = entries[INTERFACES]
    if not stat.S_ISREG(entry.mode) or entry.nlink != 1:
        raise ValueError("Expected /etc/network/interfaces to be a regular file with one hard link.")
    content = network_config(entry.contents(archive), interface)
    # In 'newc' the 8 ASCII hex digits of c_filesize start at offset 54.
    result = (archive[:entry.header + 54] + f"{len(content):08X}".encode()
              + archive[entry.header + 62:entry.start] + content + bytes(-len(content) % 4) + archive[entry.end:])
    return gzip.compress(result, compresslevel=6, mtime=0)


def binary(node, key):
    prop = node.get_property(key)
    if isinstance(prop, fdt.PropBytes):
        return bytes(prop.data)
    if isinstance(prop, fdt.PropWords):
        return struct.pack(f">{len(prop)}I", *prop.data)
    raise ValueError(f"Expected binary {node.name}/{key} in the FIT.")


def verified_ramdisk(tree):
    for path, nodes, _ in tree.walk():
        if any(node.name.startswith("signature") for node in nodes):
            raise ValueError(f"Signed FIT at {path}. Rebuild and sign in the board's PetaLinux project.")
    configs = tree.get_node("configurations")
    if len(configs.nodes) != 1:
        raise ValueError("Expected a single boot configuration.")
    config = configs.nodes[0]
    images = tree.get_node("images")
    for node in images.nodes:
        data = binary(node, "data")
        if len(node.nodes) != 1:
            raise ValueError(f"Expected one SHA-256 hash on {node.name}.")
        check = node.nodes[0]
        if (not check.name.startswith("hash") or check.get_property("algo").value != "sha256"
                or hashlib.sha256(data).digest() != binary(check, "value")):
            raise ValueError(f"Unsupported or invalid FIT hash on {node.name}.")
    ramdisk = images.get_subnode(config.get_property("ramdisk").value)
    if ramdisk is None or ramdisk.get_property("type").value != "ramdisk":
        raise ValueError("Expected an embedded initramfs in the boot configuration.")
    return ramdisk


def prepare(source, interface):
    tree = fdt.parse_dtb(source)
    if len(source) != tree.header.total_size:
        raise ValueError("Expected a self-contained FIT without trailing data.")
    ramdisk = verified_ramdisk(tree)
    data = configure_rootfs(binary(ramdisk, "data"), interface)
    ramdisk.set_property("data", data)
    ramdisk.nodes[0].set_property("value", hashlib.sha256(data).digest())
    result = tree.to_dtb()
    verified_ramdisk(fdt.parse_dtb(result))
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="image.ub from the working instrument SD card")
    parser.add_argument("output", type=Path, help="a new file on the PC")
    parser.add_argument("--interface", default=BENCH_INTERFACE, help="board Ethernet interface")
    args = parser.parse_args()
    try:
        result = prepare(args.source.read_bytes(), args.interface)
        out = args.output.open("xb")
        try:
            with out:
                out.write(result)
        except OSError:
            args.output.unlink()
            raise
    except (OSError, ValueError, IndexError, AttributeError, AssertionError, struct.error) as exc:
        parser.exit(1, f"Cannot prepare image: {exc}\n")
    print(f"Prepared {args.output} for {args.interface} at 192.168.0.80/24.")


if __name__ == "__main__":
    main()
