# Mailroom: poses as the default browser and routes clicked links to native
# apps by rule, falling back to the real browser.
#
# On darwin this rebuilds what upstream's `make app` produces (Mailroom.app with
# Info.plist + AppIcon.icns) without Apple-only tools: imagemagick + libicns
# replace sips/iconutil. $out/bin/mailroom links into the bundle so the CLI
# (`mailroom test|config|pac`) works from the shell.
#
# Bump: change rev, set hash and vendorHash to lib.fakeHash, rebuild, paste.
{
  lib,
  stdenv,
  buildGoModule,
  fetchFromGitHub,
  imagemagick,
  libicns,
}:
let
  name = "mailroom";
  inherit (lib) maintainers;
  isDarwin = stdenv.hostPlatform.isDarwin;
in
buildGoModule {
  pname = name;
  version = "0.1.0-unstable-2026-12-09";

  src = fetchFromGitHub {
    owner = "taybart";
    repo = name;
    rev = "76ffeed5bbb7fd9858f3bee35ad4f79e98ec5cc9";
    hash = "sha256-dWXJMhMpWEM8fOs/RmjvgA3L3GCompP/OhnVHfE0IHw=";
  };

  vendorHash = "sha256-cEBUR2yzJ4g5IX7ynviF13T3y9qgn1hE6qXq/d4uFHk=";

  subPackages = [ "." ] ++ lib.optional isDarwin "macos/mkicon";

  nativeBuildInputs = lib.optionals isDarwin [
    imagemagick
    libicns
  ];

  postInstall = lib.optionalString isDarwin ''
    app=$out/Applications/Mailroom.app
    mkdir -p $app/Contents/MacOS $app/Contents/Resources iconset

    $out/bin/mkicon macos/appicon.png masked.png
    rm $out/bin/mkicon
    for s in 16 32 128 256 512; do
      magick masked.png -resize ''${s}x''${s} iconset/icon_$s.png
    done
    png2icns $app/Contents/Resources/AppIcon.icns iconset/*.png

    cp macos/Info.plist $app/Contents/
    mv $out/bin/mailroom $app/Contents/MacOS/mailroom
    ln -s $app/Contents/MacOS/mailroom $out/bin/mailroom
  '';

  meta = {
    description = "Pretends to be your default browser and routes links to native apps";
    homepage = "https://github.com/taybart/${name}";
    maintainers = with maintainers; [ jacbart ];
    platforms = lib.platforms.darwin ++ lib.platforms.linux;
    mainProgram = name;
  };
}
