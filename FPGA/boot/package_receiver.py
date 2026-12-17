"""Package the main Vivado build for the SD boot script's uenvcmd hook."""
import argparse
import hashlib
from pathlib import Path
import re
from zipfile import ZipFile, ZIP_DEFLATED


def check_card(folder):
    """Read-only compatibility check on a backup or mounted card."""
    script = (folder / 'boot.scr').read_bytes()
    if not (b'uEnv.txt' in script and b'env import -t' in script
            and b'run uenvcmd' in script and b'bootm ' in script.split(b'run uenvcmd', 1)[1]):
        raise ValueError('The boot script needs to run uenvcmd before booting Linux.')
    if b'loadb\t[dev]' not in (folder / 'BOOT.BIN').read_bytes():
        raise ValueError('Cannot confirm U-Boot fpga loadb support on this card.')
    if not (folder / 'image.ub').is_file():
        raise ValueError('Missing image.ub')
    print('Found U-Boot loadb and the startup hook. This checks file contents only.')


def profile(size, ethernet=False):
    # Use the same RAM region that the reference boot script later uses for
    # image.ub. Do not write U-Boot environment storage or change the PS image.
    commands = [
        'iza_error=echo FPGA update failed - restore original uEnv.txt and reboot; '
        'while true; do sleep 10; done',
        'iza_program=if fpga loadb 0 0x10000000 ${filesize}; then echo IZA receiver loaded; '
        'else run iza_error; fi',
        'iza_start=if fatload ${devtype} ${devnum}:${distro_bootpart} 0x10000000 iza.bit; '
        f'then if itest.l 0x${{filesize}} == 0x{size:x}; then run iza_program; '
        'else run iza_error; fi; else run iza_error; fi',
    ]
    tail = ''
    if ethernet:
        template = Path(__file__).with_name('network-boot.template')
        if not template.exists():
            template = Path(__file__).with_name('uEnv.txt')
        for line in template.read_text('ascii').splitlines():
            if line.startswith('uenvcmd='):
                tail = '; ' + line.split('=', 1)[1]
            else:
                commands.append(line)
    commands.append('uenvcmd=run iza_start' + tail)
    return ('\n'.join(commands) + '\n').encode('ascii')


def package(build, output, ethernet=False):
    bit = (build / 'iza.bit').read_bytes()
    if not (b'7z020' in bit[:256] and b'full_design_wrapper' in bit[:256]
            and b'\xaa\x99\x55\x66' in bit[:1024] and 4_000_000 < len(bit) < 5_000_000):
        raise ValueError('Expected an uncompressed full_design_wrapper XC7Z020 .bit')
    report = (build / 'routed_timing.rpt').read_text(errors='replace')
    if not re.search(r'All user specified timing constraints are met\.', report):
        raise ValueError('Expected a passing routed timing summary.')
    env = profile(len(bit), ethernet)
    with ZipFile(output, 'x', compression=ZIP_DEFLATED) as archive:
        archive.writestr('iza.bit', bit)
        archive.writestr('uEnv.txt', env)
    with ZipFile(output) as archive:
        if archive.testzip() or archive.read('iza.bit') != bit or archive.read('uEnv.txt') != env:
            raise ValueError('SD archive verification failed')
    print('iza.bit SHA256', hashlib.sha256(bit).hexdigest())


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check-card', type=Path, help='inspect a card or backup without writing to it')
    parser.add_argument('--build', type=Path)
    parser.add_argument('--out', type=Path)
    parser.add_argument('--ethernet', action='store_true', help='keep the project TFTP image.ub attempt')
    args = parser.parse_args()
    if args.check_card:
        check_card(args.check_card)
    if args.build and args.out:
        package(args.build, args.out, args.ethernet)
    elif args.build or args.out or not args.check_card:
        parser.error('provide --check-card or both --build and --out')
