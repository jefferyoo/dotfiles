{ config, pkgs, ... }:

{
  services.udev.extraRules = ''
    KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="054c", MODE="0660", GROUP="input"
  '';

  # Controller permissions: DualShock/DualSense, Switch Pro, Joy-Cons, 8BitDo, etc.
  services.udev.packages = [ pkgs.game-devices-udev-rules ];
  # Virtual input devices (Steam Input, Sunshine); the uinput group grants access
  hardware.uinput.enable = true;

  services.sunshine = {
    enable = true;
    autoStart = false;
    capSysAdmin = true;
    openFirewall = false; # would expose the 47990 web admin to every network
    # BIOS A.20 (AGESA from 2019) has the Zen 2 bug where RDRAND/RDSEED always
    # return 0xFFFFFFFF. Boost.Log >= 1.89 seeds from std::random_device, which
    # libstdc++ serves from RDSEED, and its uniform_int_distribution<uint64_t>
    # rejects that value forever: sunshine spins at 100% CPU before logging a line.
    # Seed from the kernel instead. Drop once a BIOS update (AGESA 1.0.0.3ABA+)
    # fixes RDRAND; the kernel then stops logging "RDRAND is not reliable".
    package = pkgs.sunshine.override {
      boost = pkgs.boost.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace libs/log/src/core.cpp \
            --replace-fail 'std::random_device rng;' 'std::random_device rng("getentropy");'
        '';
      });
    };
  };

  # Moonlight over Tailscale only. Same ports the module's openFirewall opens
  # (offsets from the 47989 base port), including the 47990 web admin.
  networking.firewall.interfaces.${config.services.tailscale.interfaceName} =
    let
      base = 47989;
      ports = map (offset: base + offset);
    in
    {
      allowedTCPPorts = ports [ (-5) 0 1 21 ];
      allowedUDPPorts = ports [ 9 10 11 13 21 ];
    };
  
  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
    remotePlay.openFirewall = true;
  };
}
