{ config, pkgs, ... }:

{
  programs.nh = {
    enable = true;
    clean.enable = true;
    clean.extraArgs = "--keep 20";
    flake = "/home/yoops/dotfiles";
  };

  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    libxcrypt-legacy   # libcrypt.so.1 — tes3cmd needs this
    stdenv.cc.cc.lib   # libstdc++ / libgcc_s — common C++ runtime deps
    zlib               # libz.so.1
    glibc              # libm.so.6, libc.so.6, etc
  ];


  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    vulkan-validation-layers
    libva-utils
    desktop-file-utils
    steam-run

    btdu
    # `disk-usage`: btdu over the whole btrfs filesystem (both subvolumes, real
    # compressed sizes). --physical samples the entire device, so never-allocated
    # space shows up as <UNALLOCATED>. The top-level mount lives in a private mount
    # namespace, so it disappears when btdu exits; nothing to unmount.
    (writeShellApplication {
      name = "disk-usage";
      runtimeInputs = [ btdu util-linux coreutils ];
      text = ''
        if [ "$(id -u)" -ne 0 ]; then
          exec run0 "$(realpath "$0")" "$@"
        fi
        if [ -z "''${DISK_USAGE_NS:-}" ]; then
          DISK_USAGE_NS=1 exec unshare --mount --propagation private "$0" "$@"
        fi
        mount -o ro,subvolid=5 ${config.fileSystems."/".device} /mnt
        exec btdu --physical "$@" /mnt
      '';
    })
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };
}
