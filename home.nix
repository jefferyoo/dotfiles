{ pkgs, inputs, ... }:

let
  # Discord dropped its legacy module updater, so nixpkgs' build fails at launch with
  # "Cannot find module 'discord_desktop_core'". Same fix as NixOS/nixpkgs#596428
  # (merged 2026-12-02): point build_info.json at the bundled modules. Drop this and
  # use plain discord-canary once the locked nixpkgs includes that PR.
  discord-canary = pkgs.discord-canary.override {
    unwrappedDiscord = pkgs.discord-canary.unwrappedDiscord.overrideAttrs (old: {
      nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.jq ];
      postInstall = (old.postInstall or "") + ''
        for app in $out/opt/*/; do
          jq --arg root "''${app}modules" '. + { disableUpdater: true, localModulesRoot: $root }' \
            "$app/resources/build_info.json" > build_info.json
          install -m444 build_info.json "$app/resources/build_info.json"
        done
      '';
    });
  };
in
{
  imports = [
    inputs.nix-index-database.homeModules.nix-index
    ./home/firefox.nix
    ./home/shell.nix
    ./home/git.nix
    ./home/neovim.nix
    ./home/theme.nix
    ./home/desktop.nix
    ./home/capture.nix
    ./home/clipboard.nix
    ./home/ssh.nix
  ];

  home.packages = with pkgs; [
    # System utilities
    appimage-run
    android-tools

    # System components
    libnotify
    nerd-fonts.fira-code
    vulkan-tools
    mesa-demos

    # Hyprland components
    hyprshot
    wl-clipboard
    cliphist
    _7zz-rar
    mpv
    imv

    # Languages
    python312
    rustup
    nushell
    gcc
    gnumake

    # EDA
    verilator
    kicad
    ltspice
    gtkwave
    # octave # inactive for now

    # Apps
    discord-canary
    signal-desktop
    xournalpp
    tmux
    keepassxc
    typst
    deluge
    amberol
    omp
    abiword
    inputs.autolith.packages.${pkgs.stdenv.hostPlatform.system}.default
    
    # Gaming
    protonup-rs
    prismlauncher
    limo
    dolphin-emu
    ryubing
    azahar
    openmw
  ];

  programs.nix-index-database.comma.enable = true;

  fonts.fontconfig.enable = true;

  home.stateVersion = "25.05";
}
