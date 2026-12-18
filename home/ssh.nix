{ ... }:

{
  services.ssh-agent.enable = true;
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;

    settings."*" = {
      ServerAliveInterval = 60;
      ServerAliveCountMax = 3;
      AddKeysToAgent = "yes";
      # Hybrid ML-DSA key first; servers without PQ support fall back to ed25519
      IdentityFile = [
        "~/.ssh/id_mldsa44_ed25519"
        "~/.ssh/id_ed25519"
      ];
      # Prefer hybrid PQ host keys ("^" puts them ahead of the defaults)
      HostKeyAlgorithms = "^ssh-mldsa44-ed25519-cert,ssh-mldsa44-ed25519";
    };
  };
}
