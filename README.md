# MateBook D15 2022 audio on NixOS (Intel AVS)

Speakers and the internal mic using the kernel's AVS driver instead of SOF.

## Audio hardware

| Part | Detail |
| --- | --- |
| Laptop | Huawei MateBook D15 2022, PCB-B4 (`BoDE-WXX9-PCB-B4`) |
| Audio controller | Intel Tiger Lake-LP, PCI `8086:a0c8`, subsystem `152d:1371` |
| Codec | Senary/Conexant SN6140, HDA ID `14f1:1f87` (speakers, jack) |
| Internal mic | Digital mic (DMIC) on the Intel DSP, not on the SN6140 |
| ALSA cards | `HDAudio` (codec), `DMIC` (mic), `HDMI` |
| Driver | `snd_soc_avs` (`dsp_driver=4`) |
| DSP firmware | `intel/avs/tgl/dsp_basefw.bin`, from driver 10.29.0.6367 |

Firmware may list an `ESSX8336` device; the codec here is the SN6140.

## Status

| Item | State |
| --- | --- |
| Speakers | Works |
| Internal mic | Works, quiet without a boost |
| Warm reboot, no buzz | Works |
| Headphones | Left channel only, undiagnosed |
| Suspend/resume with AVS | Works |

The `dmic-gain` service sets the mic gain to 100% at boot (tested). An early
`Invalid card number` line in its log is harmless if it then finishes.

## Requirements

- Huawei MateBook D15 2022 (`BoDE-WXX9`); only PCB-B4 was tested here
- NixOS with a kernel that provides `snd_soc_avs`
- PipeWire/WirePlumber for the volume commands below
- Your own copy of `dsp_fw_release.bin` from Huawei's Intel SST driver

Check your hardware:

```sh
cat /sys/class/dmi/id/product_name
nix-shell -p pciutils --run "lspci -nnv -s 00:1f.3"
grep -H . /proc/asound/HDAudio/codec#* | grep -E 'Codec:|Vendor Id|Subsystem Id'
```

## 1. Get the firmware (on a PC)

The firmware is proprietary, so it is **not included**. Download the Intel SST
driver 10.29.0.6367 for the MateBook D15 2022 from Huawei support.

The download is a set of archives inside each other. You only need to unpack
them with 7-Zip, **not run** any installer:

`ZIP` → `Drivers` →`BohrENobelE_IntelSST_**.exe` → `IntelSST/Fw/dsp_fw_release.bin`

### Linux

```sh
nix-shell -p p7zip
7z x YOUR_DOWNLOAD -ostep1
find step1 -iname '*.zip' -o -iname '*.exe' -o -name dsp_fw_release.bin
```

If `dsp_fw_release.bin` is not listed yet, unpack the next archive it shows
(use the `ISST_*.exe` one when you see it), then search again:

```sh
7z x "step1/NEXT_ARCHIVE" -ostep2
find step2 -iname '*.zip' -o -iname '*.exe' -o -name dsp_fw_release.bin
```

Repeat with `step3`, `step4` as needed. Then verify the file:

```sh
sha256sum path/to/dsp_fw_release.bin
```

### Windows

1. Install [7-Zip](https://www.7-zip.org).
2. Right-click the download, choose **7-Zip**, then **Extract to folder**.
3. Repeat on each inner archive until you find
   `IntelSST\Fw\dsp_fw_release.bin`.
4. Verify it in PowerShell:

```powershell
Get-FileHash .\dsp_fw_release.bin -Algorithm SHA256
```

### Expected SHA-256

```
c9d5e942c13e826ce0effeeb1e3c97963113c3c4823a4e23462d52862841111f
```

If it differs, don't use the file.

## 2. Install

Copy `module.nix` and `dsp_fw_release.bin` into your config folder.
Remove any other `dsp_driver` setting, then add to `configuration.nix`:

```nix
imports = [ ./module.nix ];
hardware.matebookD15Audio.firmware = ./dsp_fw_release.bin;
```

Merge `./module.nix` into your existing `imports` list if you have one.
In a git-based flake, the files must be tracked for Nix to see them, so keep
that config repo private.

```sh
sudo nixos-rebuild boot   # flakes: add --flake .#yourhost
sudo poweroff
```

## 3. Test

```sh
cat /proc/asound/cards          # expect DMIC and HDAudio
nix-shell -p alsa-utils
speaker-test -c2 -t wav -l1
arecord -f S32_LE -r 48000 -c 2 -d 5 test.wav
aplay test.wav
```

Quiet mic? Make DMIC the default source (`wpctl status`), then:

```sh
wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 400%
```

Lower it if your voice distorts.

## Troubleshooting and rollback

```sh
ls -R /run/current-system/firmware/intel/avs/tgl
sudo dmesg | grep -iE 'avs|tplg|firmware'
```

To roll back, pick the previous generation in the boot menu.

## Credits

Based on [Freddy651/matebook-d15-avs-fix](https://github.com/Freddy651/matebook-d15-avs-fix)
(Arch Linux), which documents the same approach.
