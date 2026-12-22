{ vars, ... }:
let
  domain = vars.domain;
  maple = vars.tailscaleIps.maple;
in
{
  services.nginx = {
    enable = true;
    # Anubis owns :80; nginx serves plain HTTP on 8080 and TLS directly on 443.
    defaultHTTPListenPort = 8080;
    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
    # Listen on port 8080 for HTTP traffic from Anubis
    # Port 80 is handled by Anubis, port 443 is handled directly by nginx for HTTPS
    defaultListenAddresses = [ "0.0.0.0" ];
    upstreams = {
      "tunnel".servers."127.0.0.1:9000" = { };
      "nix-cache".servers."${maple}:443" = { };
    };
    virtualHosts = {
      # Leadership Matrix (vhost defined in services/leadership-matrix.nix):
      # Tailscale clients only. Loopback is deliberately not allowed, because
      # public :80 traffic reaches nginx from 127.0.0.1 via Anubis. Use https.
      "oak.${domain}".locations."/".extraConfig = ''
        allow 100.64.0.0/10;
        deny all;
      '';
      "${domain}" = {
        addSSL = true;
        useACMEHost = domain;
        # locations."/robots.txt" = {
        #   extraConfig = ''
        #     rewrite ^/(.*)  $1;
        #     return 200 "User-agent: *\nDisallow: /";
        #   '';
        # };
      };
      "tun.${domain}" = {
        addSSL = true;
        useACMEHost = "tun.${domain}";
        locations."/" = {
          proxyPass = "http://tunnel";
        };
      };
      # Public reverse-proxy for the private attic binary cache on maple.
      # Tailscale hosts hit maple directly (via /etc/hosts); public DNS routes
      # here.  Auth is gated by attic's JWT (netrc on each consuming host) —
      # unauthenticated requests get 401 from attic, not from nginx.
      "nix-cache.${domain}" = {
        addSSL = true;
        useACMEHost = "nix-cache.${domain}";
        locations."/" = {
          proxyPass = "https://nix-cache";
          proxyWebsockets = true;
          extraConfig = ''
            proxy_set_header Host $host;
            proxy_ssl_server_name on;
            proxy_ssl_name nix-cache.${domain};
            proxy_pass_header Authorization;
          '';
        };
      };
    };
  };
}
