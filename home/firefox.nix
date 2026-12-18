{ ... }:

{
  programs.firefox = {
    enable = true;
    configPath = ".mozilla/firefox"; # legacy location; existing profile lives here
    profiles.default = {
      # extensions.force = true;
      settings = {
      	"layout.css.devPixelsPerPx" = "1.2";
      };
    };
    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      HttpsOnlyMode = "enabled";
      # DoH also lets Firefox use Encrypted Client Hello; TLS to Cloudflare is PQ hybrid
      DNSOverHTTPS = {
        Enabled = true;
        ProviderURL = "https://mozilla.cloudflare-dns.com/dns-query";
        Fallback = false;
        # names that only exist in Tailscale MagicDNS or on the campus network
        ExcludedDomains = [ "ts.net" "local.cmu.edu" ];
        Locked = true;
      };
      ExtensionSettings = {
        # "*".installation_mode = "blocked"; # blocks all addons except the ones specified below
      	# uBlock Origin:
        "uBlock0@raymondhill.net" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
          installation_mode = "force_installed";
        };
      	# User-Agent Switcher and Manager:
        "{a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/user-agent-string-switcher/latest.xpi";
          installation_mode = "force_installed";
        };
      	# ClearURLs:
        "{74145f27-f039-47ce-a470-a662b129930a}" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/clearurls/latest.xpi";
          installation_mode = "force_installed";
        };
      	# SponsorBlock:
        "sponsorBlocker@ajay.app" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/sponsorblock/latest.xpi";
          installation_mode = "force_installed";
        };
      	# Don't Track Me Google:
        "dont-track-me-google@robwu.nl" = {
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/dont-track-me-google1/latest.xpi";
          installation_mode = "force_installed";
        };
      };
    };
  };
}
