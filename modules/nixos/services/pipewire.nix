{
  pkgs,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    alsa-utils
  ];
  # hardware = {
  #   pulseaudio.enable = lib.mkForce false;
  # };
  security.rtkit.enable = true;
  services = {
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      # jack.enable was deprecated in 26.11 (LD_LIBRARY_PATH impurity);
      # run JACK clients through the `pw-jack` wrapper instead.
      pulse.enable = true;
    };
  };
}
