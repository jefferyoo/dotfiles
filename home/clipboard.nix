{ pkgs, ... }:

let
  # Firefox's "Copy Image" sets the primary selection and the clipboard together;
  # mirroring that primary would replace the image with its text/html fallback
  primary-sync = pkgs.writeShellApplication {
    name = "primary-sync";
    runtimeInputs = with pkgs; [ wl-clipboard coreutils ];
    text = ''
      types=$(wl-paste --primary --list-types)
      if [[ $CLIPBOARD_STATE != data || $types == *image/* ]]; then
        cat >/dev/null # don't leave the source writing into a closed pipe
        exit 0
      fi
      wl-copy
    '';
  };
in
{
  # Copy text selections into the clipboard
  systemd.user.services.primary-sync = {
    Unit = {
      Description = "Mirror primary selection text into the clipboard";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --primary --type text --watch ${primary-sync}/bin/primary-sync";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
