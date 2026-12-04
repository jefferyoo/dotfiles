{ pkgs, ... }:

{
  networking.hostName = "yoops"; # Define your hostname.
  # Pick only one of the below networking options.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.
  networking.networkmanager.enable = true;  # Easiest to use and most distros use this by default.

  # Enable the OpenSSH daemon.
  services.openssh = {
    enable = true;
    settings.X11Forwarding = true;
  };
  # Open ports in the firewall.
  # SSH, Sunshine, and Steam Remote Play ports come from their modules' openFirewall
  networking.firewall.allowedTCPPorts = [
    8100     # BlueMap (Minecraft)
    25565    # Minecraft
  ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable Tailscale and IP forwarding
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "both";
    openFirewall = true;
  };

  services.zerotierone = {
    enable = true;
    joinNetworks = [ "3efa5cb78a624343" ];
  };

  # WARP daemon idles until connected; `warp-toggle` flips the tunnel.
  # First use: `warp-cli registration new`.
  services.cloudflare-warp.enable = true;
  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "warp-toggle";
      runtimeInputs = with pkgs; [ cloudflare-warp gnugrep libnotify ];
      text = ''
        if warp-cli status | grep -q 'Status update: Connected'; then
          warp-cli disconnect >/dev/null
          notify-send -a WARP "WARP disconnected"
        else
          warp-cli connect >/dev/null
          notify-send -a WARP "WARP connecting"
        fi
      '';
    })
  ];

  systemd.services = {
    # Enable UDP GRO forwarding on boot
    tailscale-udp-gro = {
      description = "Enable UDP GRO forwarding for Tailscale";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };

      script = ''
        # Get the default route interface
        NETDEV=$(${pkgs.iproute2}/bin/ip -o route get 8.8.8.8 | cut -f 5 -d " ")
        if [ -n "$NETDEV" ]; then
          ${pkgs.ethtool}/bin/ethtool -K $NETDEV rx-udp-gro-forwarding on rx-gro-list off || true
        fi
      '';
    };

    tailscaled = {
      after = [ "network-online.target" "NetworkManager-wait-online.service" ];
      wants = [ "network-online.target" "NetworkManager-wait-online.service" ];
    };

    NetworkManager-wait-online.enable = true;
  };
}
