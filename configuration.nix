# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ ... }:

{
  imports = [
    ./nixos/boot.nix
    ./nixos/hardware.nix
    ./nixos/networking.nix
    ./nixos/virtualisation.nix
    ./nixos/desktop.nix
    ./nixos/gaming.nix
    ./nixos/users.nix
    ./nixos/packages.nix
    ./nixos/printing.nix
    ./nixos/cliproxyapi.nix
    # ./nixos/macos-vm.nix # inactive for now; state kept in /var/lib/private/macos-vm
  ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # Binary cache for autolith (otherwise SBCL + Lisp deps build from source)
  nix.settings.extra-substituters = [ "https://symbolics.cachix.org" ];
  nix.settings.extra-trusted-public-keys = [ "symbolics.cachix.org-1:Wdgpxequ4fzP4FAckIf4MqMG9OpNxWz6CttNwiGf4AI=" ];
  # Hardlink identical files in the store; runs daily at 03:45 (catches up after downtime)
  nix.optimise.automatic = true;
  nixpkgs.config.allowUnfree = true;

  # Set your time zone.
  time.timeZone = "America/New_York";

  # Select internationalisation properties.
  # i18n.defaultLocale = "en_US.UTF-8";
  # console = {
  #   font = "Lat2-Terminus16";
  #   keyMap = "us";
  #   useXkbConfig = true; # use xkb.options in tty.
  # };

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "25.05"; # Did you read the comment?
}
