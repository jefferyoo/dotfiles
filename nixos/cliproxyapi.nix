{ config, pkgs, ... }:

# CLIProxyAPI exposes the Claude subscription (Claude Code OAuth) as a local
# OpenAI-compatible API for autolith (home/autolith.nix).
# One-time login, token lands in /var/lib/cliproxyapi:
#   run0 -u cliproxyapi cliproxyapi -config /var/lib/cliproxyapi/config.yaml -claude-login -no-browser

let
  # Client key shared with autolith; generated on first start, never in the store
  keyFile = "/var/lib/cliproxyapi-key/api-key";
in
{
  services.cliproxyapi = {
    enable = true;
    settings = {
      server.host = "127.0.0.1"; # default port 8317
      access.api-keys = [ { _secret = keyFile; } ];
      # No management secret-key, so the management API stays off; log in via the CLI instead
      management.disable-control-panel = true;
    };
  };

  # root:users 0640, so autolith (running as yoops) can read it
  systemd.services.cliproxyapi-key = {
    description = "Generate the CLIProxyAPI client key";
    before = [ "cliproxyapi.service" ];
    requiredBy = [ "cliproxyapi.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      Group = "users";
      StateDirectory = "cliproxyapi-key";
      StateDirectoryMode = "0750";
      UMask = "0027";
    };
    script = ''
      [ -s ${keyFile} ] || ${pkgs.openssl}/bin/openssl rand -hex 32 > ${keyFile}
    '';
  };

  # For the login command above
  environment.systemPackages = [ config.services.cliproxyapi.package ];
}
