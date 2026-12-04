{ ... }:

{
  # RAM and Swap
  # Compressed swap in RAM (zstd, up to 50% of RAM); suspend-to-RAM is unaffected
  zramSwap.enable = true;
  boot.kernel.sysctl = {
    "kernel.sysrq" = 1;
    "vm.swappiness" = 180; # zram is far cheaper than dropping page cache; favor it
    "vm.page-cluster" = 0; # no swap readahead; pointless for zram
    "vm.vfs_cache_pressure" = 50;
  };
  systemd.oomd = {
    enable = true;
    enableRootSlice = true;
    enableUserSlices = true;
  };

  # Storage: / and /home are subvolumes of one btrfs filesystem (options merge with
  # hardware-configuration.nix). compress applies to newly written data only.
  fileSystems."/".options = [ "compress=zstd" "noatime" ];
  fileSystems."/home".options = [ "compress=zstd" "noatime" ];
  services.btrfs.autoScrub.enable = true; # monthly; one scrub per device

  # CPU
  powerManagement = {
    enable = true;
    # acpi-cpufreq fallback: BIOS A.20 reports zero CPPC frequencies, so amd_pstate
    # fails to load. After a BIOS update with CPPC enabled, amd_pstate=active takes
    # over and only offers performance/powersave; switch this to "powersave" then.
    cpuFreqGovernor = "schedutil";
  };

  # Graphics
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  hardware.amdgpu = {
    opencl.enable = true;
    initrd.enable = true;
  };
  services.lact = {
    enable = true;
  };

  # RGB: udev rules, i2c-dev/i2c-piix4, and the OpenRGB SDK server
  services.hardware.openrgb.enable = true;

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Enable = "Source,Sink,Media,Socket";
        Experimental = true;
      };
    };
  };
}
