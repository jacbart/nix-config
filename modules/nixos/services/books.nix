{ ... }:
{
  users.groups.media = { };

  imports = [
    ./audiobookshelf.nix
    ./calibre.nix
  ];
}
