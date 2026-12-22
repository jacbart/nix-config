# CBM Lens: the codebase-memory-mcp graph UI, proxied at cbm.meep.sh.
#
# The daemon itself is a home-manager *user* service (cbm-lens, see
# home/apps/ai/codebase-memory.nix) listening on 127.0.0.1:9749, so the host
# also needs `users.users.<name>.linger = true` — without it the daemon, and
# therefore this vhost's upstream, only exists while that user has a session
# open.
#
# Lens has a DNS-rebinding guard that `codebase-memory-mcp config` exposes no
# knob for, and the guard checks two headers independently:
#
#   Host   anything but 127.0.0.1 / localhost -> 403 {"error":"forbidden host"}
#   Origin anything but http://127.0.0.1:9749 -> 403 {"error":"forbidden origin"}
#
# So this is the one vhost in the fleet that must NOT set `Host $host`: nginx's
# default upstream Host is $proxy_host (127.0.0.1:9749), which already satisfies
# the first check. Origin has to be pinned by hand — browsers attach it to every
# same-origin non-GET request and the UI issues three POSTs (/api/layout,
# /api/trace, /api/flow), so without it the graph 403s as soon as it loads.
# Pinned rather than cleared so the app keeps working if its guard is ever
# tightened to require one.
#
# That guard is also the only protection Lens has — it serves the code graph and
# source snippets with no authentication — and spoofing it here removes it, so
# the allowlist below is load-bearing: without it cork's LAN could read every
# indexed repo. Binding `listen` to cork's tailscale address would be stronger
# still, but would couple nginx startup to tailscaled having brought the
# interface up.
{
  lib,
  vars,
  hostname,
  ...
}:
let
  domain = "cbm.${vars.domain}";
  hostCert = "${hostname}.${vars.domain}";

  # ngx_http_access_module is first-match-wins, so the deny comes last.
  allowlist = lib.concatMapStringsSep "\n" (c: "allow ${c};") (
    vars.tailnetCidrs ++ [ "127.0.0.0/8" ]
  );
in
{
  # SAN on the host's own cert (security/acme-hostname.nix), as with sunshine.
  security.acme.certs.${hostCert}.extraDomainNames = [ domain ];

  services.nginx = {
    enable = true;
    virtualHosts.${domain} = {
      forceSSL = true;
      useACMEHost = hostCert;
      locations."/" = {
        proxyPass = "http://127.0.0.1:9749";
        proxyWebsockets = true;
        extraConfig = ''
          ${allowlist}
          deny all;

          proxy_set_header Origin http://127.0.0.1:9749;
        '';
      };
    };
  };
}
