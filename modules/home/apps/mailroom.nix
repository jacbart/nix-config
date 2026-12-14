# Mailroom: menubar app that poses as the default browser and routes links
# (package: modules/pkgs/mailroom). Config stays hand-edited at
# ~/.config/mailroom/config.toml.
#
# On darwin, HM's copyApps copies Mailroom.app into ~/Applications/Home Manager
# Apps. This step then does what upstream's `make install` does to that copy:
#   - ad-hoc sign the whole bundle. The store copy only has a per-binary
#     signature, which fails `codesign -v` inside a bundle.
#   - register it with LaunchServices so it's offered as a default browser.
#   - restart it so the new build is the one running.
# One-time: menubar envelope → Default Browser.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  app = "${config.home.homeDirectory}/${config.targets.darwin.copyApps.directory}/Mailroom.app";
  lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister";
in
{
  home.packages = [ pkgs.mailroom ];

  home.activation.registerMailroom = lib.mkIf isDarwin (
    lib.hm.dag.entryAfter [ "copyApps" ] ''
      if [[ -d "${app}" ]]; then
        run /usr/bin/codesign --force --sign - "${app}"
        run ${lsregister} -f "${app}"
        run /usr/bin/pkill -x mailroom || true
        run /usr/bin/open -g "${app}" || true
      fi
    ''
  );
}
