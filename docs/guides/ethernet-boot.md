# Prepare a board for Ethernet startup

Prepare the instrument's SD card once. On subsequent power cycles the board brings up its wired port at `192.168.0.80/24` and starts the existing measurement service. Lab members can then open **Impedance Analyzer.exe** on the directly connected Windows PC. The operator steps are in the [quick-start](operator-quickstart.md).

## Prepare the instrument image

1. Power off the board and copy the contents of its **working** boot partition to a backup on the PC. Use a spare copy of that card for the first test if available. Use the `image.ub` from this instrument, paired with its own `BOOT.BIN` and `boot.scr`.
2. In PowerShell, open the extracted release folder and run the command below with the SD card's actual drive letter. This writes a new file on the PC. The default board interface is the bench interface `enx000a35001e53`. For a unit with a different Linux interface name, append e.g. `--interface eth0`.

   ```powershell
   & ".\FPGA\boot\Prepare Analyzer Image.exe" E:\image.ub .\analyzer-ethernet.ub
   ```

   For a source checkout, the equivalent commands from the repository root use the desktop application's Python environment:

   ```powershell
   .\pc\.venv\Scripts\python.exe -m pip install -r .\FPGA\boot\requirements.txt
   .\pc\.venv\Scripts\python.exe .\FPGA\boot\prepare_ethernet_image.py E:\image.ub .\analyzer-ethernet.ub
   ```

   To identify another unit's interface without a serial console, use its existing Ethernet login. For a DHCP-enabled image, connect the board and PC to a trusted DHCP network and look up the board's lease on the router. SSH to that address with the board's normal account, then run `ip route get <PC-IP>` using the PC's address on that network. The name after `dev` is the value for `--interface`. This check requires the existing image to have working Ethernet and SSH. On a unit known to use the same MAC-based naming as the bench board, its name is also `enx` followed by the wired MAC's twelve lowercase hex digits without separators.

3. Place the prepared file on the test card's boot partition as `image.ub`, alongside its original `BOOT.BIN` and `boot.scr`. Eject the card and install it in the powered-off board. The PC's dedicated Ethernet adapter must be set to `192.168.0.200`, subnet mask `255.255.255.0`, with the gateway blank.
4. With the serial cable disconnected, connect Ethernet, power on the board, and open **Impedance Analyzer.exe**. The application connects and initializes the converters automatically. Wait for **Instrument ready. DAC and ADC setup verified.** A warm connection may report **Connected to configured instrument. Existing settings retained.** With the bench fixture attached, select a channel and confirm a nonzero sample rate. Repeat after removing and restoring power to verify the address persists.

The preparer supports the instrument's unsigned PetaLinux FIT with embedded SHA-256-checked images, a gzip/newc ramdisk, ifupdown and an enabled SysV `izareplay` service. It updates the wired IPv4 stanza and verifies the output hashes. The existing service handles the DMA startup sequence and must already target the recording PC at `192.168.0.200`. Board settings made only in RAM need to be included in the source image for cold boot.

If the tool reports an incompatible layout or a signed image, make the equivalent change in the board's own PetaLinux project. In the `init-ifupdown` configuration, replace automatic DHCP for the dedicated port with the following stanza, using the unit's interface name. Include the existing `iza_replay` executable and enable the unit's `izareplay` service for its normal boot runlevel. Build and, for signed images, sign the matching FIT using the project's established build procedure. Run the cold-boot check above with that image. See the [build guide](build-and-deploy.md).

```text
auto enx000a35001e53
iface enx000a35001e53 inet static
    address 192.168.0.80
    netmask 255.255.255.0
```

## Load Linux from the PC over Ethernet

This option keeps the Zynq first-stage loader, FPGA bitstream and U-Boot on the SD card. U-Boot requests the matching Linux kernel, device tree and root filesystem in `image.ub` from the PC. First verify standalone startup with the prepared SD image.

1. Check that this card's `boot.scr` imports `uEnv.txt` and executes `run uenvcmd` before it loads the local `image.ub`. The lab's archived PetaLinux script has this hook. To inspect a card from Windows, use the following command.

   ```powershell
   ([Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes('E:\boot.scr'))) -split "`n" | Select-String 'uEnv.txt|uenvcmd|fitimage_name'
   ```
2. Copy `FPGA\boot\uEnv.txt` to the root of the card's FAT boot partition alongside the prepared local `image.ub`. Preserve its LF line endings. If the card already contains a custom `uEnv.txt`, back it up and merge the settings with its existing boot procedure before using it.
3. On the PC, create a folder named `boot-image` beside **Impedance Analyzer.exe** and place the **prepared, matching FIT** there as `image.ub`. For a source checkout, use `pc\boot-image\image.ub`. Open the application before powering the board and keep it open. Its read-only TFTP server serves this file to the board over the dedicated Ethernet link. The app logs **Board requested image.ub over Ethernet** when it receives the request. Wait for the ready message and confirm live samples. For a definitive network-only boot check, use a spare test card and temporarily rename its local `image.ub` to `image.ub.saved` after confirming this is its only Linux image. Verify a cold boot and then restore the filename to enable fallback.
4. To test fallback, close the application, temporarily move the PC's `boot-image\image.ub` out of that directory, and power-cycle the board. Open the application and verify control and samples from the local card image. Restore the PC copy for the next network boot.

If TFTP fails or U-Boot's `bootm` returns, the supplied profile returns control to the normal SD boot script. If Linux itself hangs after handoff, power off, remove the added `uEnv.txt` or restore the original, and start with the local image. For a full rollback, restore the backed-up `image.ub` and original boot settings. U-Boot's Ethernet, TFTP and FIT support must be enabled for that board. Its network retry settings are described in the [U-Boot environment reference](https://docs.u-boot.org/en/v2025.10/usage/environment.html).

## Run the image preparation tests

From the repository root after installing the preparation dependency:

```powershell
.\pc\.venv\Scripts\python.exe -m unittest discover -s FPGA\boot -v
```
