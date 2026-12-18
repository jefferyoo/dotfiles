{ config, pkgs, ... }:

{
  networking.hostName = "yoops"; # Define your hostname.
  # Pick only one of the below networking options.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.
  networking.networkmanager.enable = true;  # Easiest to use and most distros use this by default.

  # SSH: only reachable over Tailscale (the public port saw constant password
  # brute-forcing). Passwords stay enabled for the tablet.
  services.openssh = {
    enable = true;
    openFirewall = false;
    # No RSA host key; hybrid ML-DSA key for clients that ask for it
    hostKeys = [
      { type = "mldsa44-ed25519"; path = "/etc/ssh/ssh_host_mldsa44_ed25519_key"; }
      { type = "ed25519"; path = "/etc/ssh/ssh_host_ed25519_key"; }
    ];
    settings = {
      PermitRootLogin = "no";
      X11Forwarding = true;
      # Post-quantum hybrid key exchange only: no classical fallback whose recorded
      # sessions could be decrypted later
      KexAlgorithms = [
        "mlkem768x25519-sha256"
        "sntrup761x25519-sha512"
        "sntrup761x25519-sha512@openssh.com"
      ];
    };
  };

  # Services for my own devices: Tailscale only, not every network the PC joins.
  # Sunshine's ports are added in gaming.nix.
  networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [
    22       # SSH
    8100     # BlueMap (Minecraft)
    25565    # Minecraft
  ];

  # Encrypted DNS: every lookup goes to Cloudflare over TLS (OpenSSL 3.5 negotiates
  # hybrid X25519MLKEM768). NetworkManager hands per-network DNS to resolved;
  # MagicDNS names still route to Tailscale. Captive portals need DNSOverTLS = "opportunistic".
  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNS = [
        "1.1.1.1#cloudflare-dns.com"
        "1.0.0.1#cloudflare-dns.com"
        "2606:4700:4700::1111#cloudflare-dns.com"
        "2606:4700:4700::1001#cloudflare-dns.com"
      ];
      DNSOverTLS = true;
      Domains = [ "~." ]; # all lookups here, not DHCP-provided servers
    };
  };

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
