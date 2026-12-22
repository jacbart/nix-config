# Sunshine: game-streaming host (Moonlight clients, e.g. ash the uConsole).
{
  pkgs,
  vars,
  hostname,
  ...
}:
let
  domain = "sunshine.${vars.domain}";
  hostCert = "${hostname}.${vars.domain}";
in
{
  services.sunshine = {
    enable = true;
    autoStart = true;
    # KMS capture (works compositor-independently, needed under niri/nvidia).
    capSysAdmin = true;
    openFirewall = true;
    # Wrap sunshine with CUDA libraries so NVENC encoder works.
    package = pkgs.sunshine.override { cudaSupport = true; };
  };

  # Enable VA-API video acceleration for NVIDIA (nvidia-vaapi-driver).
  hardware.nvidia.videoAcceleration = true;

  # sunshine.meep.sh -> Sunshine web UI (HTTPS, self-signed, :47990) so the
  # config/pairing UI is reachable over Tailscale. nginx terminates TLS with
  # a real LE cert; the upstream is Sunshine's own self-signed HTTPS, so
  # upstream verification is disabled.
  #
  # The name rides as a SAN on the host's own cert (security/acme-hostname.nix)
  # rather than getting one of its own: one cert and one renewal timer per host,
  # and no wildcard private key on a workstation. That assumes the host imports
  # acme-hostname.nix — true for cork, the only host importing this module; a
  # host on the *.meep.sh wildcard (maple) would use `useACMEHost = vars.domain`
  # instead and drop the extraDomainNames line.
  security.acme.certs.${hostCert}.extraDomainNames = [ domain ];

  services.nginx = {
    enable = true;
    virtualHosts.${domain} = {
      forceSSL = true;
      useACMEHost = hostCert;
      locations."/" = {
        proxyPass = "https://127.0.0.1:47990";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_ssl_verify off;
          proxy_set_header Host $host;
          proxy_pass_header Authorization;
        '';
      };
    };
  };
}
