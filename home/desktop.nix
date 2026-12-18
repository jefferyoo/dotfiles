{ lib, pkgs, ... }:

let
  # A ly "shell" login starts nixos-fake-graphical-session.target, and nothing stops it
  # at logout while the user manager lives on. uwsm then refuses to start ("A compositor
  # or graphical-session* target is already active!"). Dropping the fake target lets
  # graphical-session.target (StopWhenUnneeded) stop unless a real session still holds it.
  hyprland-session = pkgs.writeShellScript "hyprland-uwsm-session" ''
    /run/current-system/systemd/bin/systemctl --user stop nixos-fake-graphical-session.target
    exec uwsm start -e -D Hyprland hyprland.desktop
  '';
in

{
  programs.foot = {
    enable = true;
    settings = {
      main = {
        font = "FiraCode Nerd Font:size=11";
      };
    };
  };

  programs.rofi.enable = true;
  services.dunst.enable = true;

  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    setSessionVariables = false;
  };

  home.file.".local/share/wayland-sessions/hyprland-uwsm.desktop".text = lib.mkForce ''
[Desktop Entry]
Name=Hyprland (uwsm-managed)
Comment=An intelligent dynamic tiling Wayland compositor
Exec=${hyprland-session}
TryExec=uwsm
DesktopNames=Hyprland:X-NIXOS-SYSTEMD-AWARE
Type=Application
  '';

  home.sessionVariables = {
    QT_QPA_PLATFORMTHEME = "xdgdesktopportal";
  };
}
