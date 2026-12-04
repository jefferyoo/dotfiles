{ pkgs, inputs, ... }:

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
    cloudflare-warp
    amberol
    omp
    abiword
    
    # Gaming
    protonup-rs
    prismlauncher
    limo
    dolphin-emu
    ryubing
    azahar
    openmw

    # Gaming components
    gamemode
  ];

  programs.nix-index-database.comma.enable = true;

  fonts.fontconfig.enable = true;

  home.stateVersion = "25.05";
}
