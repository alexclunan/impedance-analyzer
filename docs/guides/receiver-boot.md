# Receiver update from the SD card

The main Vivado project includes the revised receiver. The update uses the instrument's existing U-Boot to configure the programmable logic from a complete Xilinx bitstream before Linux starts. The earlier PL image in BOOT.BIN still loads first on power-up. This path leaves BOOT.BIN, boot.scr and image.ub intact and makes no persistent U-Boot changes.

See the [Revision C startup guide](Impedance%20Analyzer%20Startup%20Guide.docx) for the Windows settings, recording procedure and channel map.

## At the bench

1. Power off. Use a spare copy of the current card for the first test. Save the existing boot partition and any custom `uEnv.txt` off the card. The archived PetaLinux boot script imports `uEnv.txt` and runs `uenvcmd` before starting Linux. Its U-Boot lists `fpga loadb`. Check the actual card against those assumptions with the optional read-only command below. A different boot script can silently skip the update.
2. Extract **iza.bit** and **uEnv.txt** to the root of the FAT boot partition. Keep the LF line endings. Use the SD-only package unless the instrument already uses the optional Ethernet image service. The SD-only package continues to the existing local Linux boot. The Ethernet option retains the project's TFTP attempt and local fallback. Preserve any unrelated site-specific environment settings.
3. Eject the card and cold boot the bench board. Keep trigger outputs disconnected from actuators during first validation. If the boot log is available, look for **IZA receiver loaded**. A missing bitstream, size mismatch or configuration error in the hook stops startup. Power off and restore the original files if that happens.
4. Revision C reports 0xA3 in the high byte of GPIO channel 2 at 0x41200008, page 0. The updated desktop checks the ID and active configuration over the existing UDP service when you pair. A green control LED alone confirms network access.
5. Initialize the converters as usual. Begin with correction bypassed. Check gain on a known load before reusing trigger thresholds. Enable TX0 or TX0 and TX1. In **Filter** select eight harmonics and **Pair and track**. Wait for **Verified** after filter settling, 250 ms learning and at least a second of paired data. Compare the corrected channels with their simultaneous references. Check trigger timing with a test pulse before arming.

**Rollback** requires powering off, removing the two added files and restoring the saved `uEnv.txt` if there was one. Boot the card normally. The settings in the desktop filter panel affect the running board and do not edit the SD card.

## Optional read-only compatibility check

Run from the repository root using the actual card letter or the path to a backup. Only basic boot script and command signatures are checked.

```powershell
python FPGA/boot/package_receiver.py --check-card E:\
```

## Rebuild the SD package

Use Vivado 2025.2 and Python 3.12 in a Vivado-enabled PowerShell session. Start at the repository root. Choose a fresh short path for the working directory.

```powershell
$repo = $PWD.Path
$env:IZA_PYTHON = (Get-Command python.exe).Source
$build = New-Item -ItemType Directory -Path C:\iza_build
Push-Location $build
try {
    vivado.bat -mode batch -source "$repo/rebuild.tcl" -tclargs --origin_dir "$repo" --project_name iz
    if ($LASTEXITCODE) { throw "Project rebuild failed" }
    vivado.bat -mode batch -source "$repo/FPGA/revisions/build.tcl" -tclargs iz/iz.xpr Explore
    if ($LASTEXITCODE) { throw "Implementation failed" }
    python "$repo/FPGA/boot/package_receiver.py" --build . --out receiver-sd.zip
    if ($LASTEXITCODE) { throw "Packaging failed" }
} finally {
    Pop-Location
}
```

Review the routed timing, unconstrained paths, clock crossings, DRC and utilization reports. The boot packager expects a passing timing summary and a full uncompressed XC7Z020 bitstream. It writes a new archive, never a card. For the optional network profile add `--ethernet` when packaging. See the [receiver notes](../../FPGA/revisions/README.md) for replay, XSim, status pages and limitations.

## Reproduce the complete kit

Use the Windows build environment in [build and deploy](build-and-deploy.md). Run these commands from the repository root, with `$build` pointing to the directory containing `iza.bit` and its passing routed reports.

```powershell
python pc/build_windows.py desktop.zip
python pc/build_kit.py desktop.zip $build "docs/guides/Impedance Analyzer Startup Guide.docx" release
python pc/tests/smoke_windows_zip.py release/Impedance-Analyzer-Kit.zip
```

The release folder contains the complete kit, standalone Windows and SD archives, the startup guide and checksums. The sole active `uEnv.txt` in the kit belongs to the SD card. The optional network profile is a separate example.

For another placement attempt use a fresh working directory. Supply the existing `iz/iz.runs/impl_1/full_design_wrapper_opt.dcp` in its original run folder instead of the XPR, with second argument `Explore` for the tested strategy. Omitting this argument selects default placement, which missed setup timing on the Revision C build. The build checks the optimization completion markers and repeats placement through timing verification. Retain reports from the same route as the packaged bitstream.
