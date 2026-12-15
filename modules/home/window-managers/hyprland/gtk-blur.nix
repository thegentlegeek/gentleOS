# GTK4 windows ask Hyprland for blur. Hyprland implements ext-background-effect,
# and once a window registers for it, Hyprland blurs only the region that window
# requests (CWindow::shouldBlur). GTK 4.24 registers every window but requests a
# region only when CSS has a backdrop-filter, so without this rule GTK4 apps are
# see-through (decoration.active_opacity) with the windows behind them sharp.
#
# GTK only forwards the request; the blur itself is Hyprland's (decoration.blur.*),
# so the radius here only has to be large enough for GTK to ask (1px isn't).
# GTK4 only: GTK3 doesn't know backdrop-filter, would warn about it in every GTK3
# app, and isn't affected anyway since it doesn't use the protocol.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  rule = ''

    /* gentleOS: ask Hyprland to blur behind GTK4 windows (gtk-blur.nix). */
    window {
      backdrop-filter: blur(12px);
    }
  '';
in
{
  # Stylix writes the same CSS (its theme, plus stylix.targets.gtk.extraCss) to
  # gtk-3.0 and gtk-4.0. GTK4's gets the rule added; GTK3's and Stylix's Flatpak
  # theme copy stay as they are.
  xdg.configFile."gtk-4.0/gtk.css".source = lib.mkIf config.stylix.targets.gtk.enable (
    lib.mkForce (
      pkgs.concatText "gtk4.css" [
        config.xdg.configFile."gtk-3.0/gtk.css".source
        (pkgs.writeText "gentleos-gtk4-blur.css" rule)
      ]
    )
  );
}
