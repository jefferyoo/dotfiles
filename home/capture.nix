{ pkgs, ... }:

{
  # Hyprland binds call `capture copy|save|ocr|qr|menu`
  home.packages = [
    (pkgs.writeShellApplication {
      name = "capture";
      runtimeInputs = with pkgs; [
        hyprshot
        imagemagick
        (tesseract.override { enableLanguages = [ "eng" ]; })
        zbar
        wl-clipboard
        libnotify
      ];
      text = builtins.readFile ./capture.sh;
    })
  ];
}
