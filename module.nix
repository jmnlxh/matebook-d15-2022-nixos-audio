# Intel AVS audio for the Huawei MateBook D 15 2022 (Tiger Lake)
{ config, lib, pkgs, ... }:
let
  cfg = config.hardware.matebookD15Audio;
  sha256 = "c9d5e942c13e826ce0effeeb1e3c97963113c3c4823a4e23462d52862841111f";
in
{
  options.hardware.matebookD15Audio.firmware = lib.mkOption {
    type = lib.types.path;
    description = "Your own copy of dsp_fw_release.bin (not shipped here).";
  };

  config = {
    hardware.enableRedistributableFirmware = true; # AVS topologies

    hardware.firmware = [
      (pkgs.runCommandLocal "avs-tgl-fw" { } ''
        echo "${sha256}  ${cfg.firmware}" | sha256sum -c -
        install -Dm644 ${cfg.firmware} $out/lib/firmware/intel/avs/tgl/dsp_basefw.bin
      '')
    ];

    boot.extraModprobeConfig = ''
      options snd-intel-dspcfg dsp_driver=4
    '';

    # Keep the hardware mic gain at 100%
    systemd.services.dmic-gain = {
      wantedBy = [ "multi-user.target" ];
      after = [ "sound.target" ];
      serviceConfig.Type = "oneshot";
      script = ''
        for i in $(seq 10); do
          ${pkgs.alsa-utils}/bin/amixer -c DMIC sset DMIC 100% cap && exit 0
          sleep 1
        done
        exit 1
      '';
    };
  };
}
