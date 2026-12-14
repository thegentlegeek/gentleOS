{ 
  lib,
  ... 
}:

# The default terminal. To use another, turn this off and list yours in
# xdg.terminal-exec.settings (modules/home/window-managers/hyprland/terminal.nix).
# These settings apply only to kitty; they don't carry over.
{
  programs.kitty = {
    enable = lib.mkDefault true;
    shellIntegration.enableBashIntegration = lib.mkDefault true;
    shellIntegration.enableFishIntegration = lib.mkDefault true;
    settings = lib.mapAttrs (_: lib.mkDefault) {
      enable_audio_bell = false;
      window_padding_width = 8;
      tab_bar_edge = "top";
      confirm_os_window_close = 0;
    };
  };
}