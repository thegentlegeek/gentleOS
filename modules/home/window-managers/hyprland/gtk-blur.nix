# GTK4 windows as glass, like the terminal and the bar: a translucent, blurred
# background with solid text.
#
# Blur: Hyprland implements ext-background-effect, and once a window registers for
# it, Hyprland blurs only the region that window requests (CWindow::shouldBlur).
# GTK 4.24 registers every window but requests a region only when CSS has a
# backdrop-filter, so without the rule below GTK4 apps get no blur at all. GTK only
# forwards the request; the blur itself is Hyprland's (decoration.blur.*), so the
# radius only has to be large enough for GTK to ask (1px isn't).
#
# Translucency: Stylix's background colors at stylix.opacity.applications (0.8 by
# default, modules/shared/stylix.nix; 1.0 keeps them solid). Popovers stay solid:
# Hyprland doesn't blur popups (decoration.blur.popups), so text behind a
# translucent menu would show through sharp.
#
# GTK4 only: GTK3 doesn't know backdrop-filter, would warn about it in every GTK3
# app, and doesn't use the protocol anyway.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  alpha = config.stylix.opacity.applications;
  colors = config.lib.stylix.colors.withHashtag;
  # The backgrounds Stylix defines (stylix modules/gtk/gtk.css.mustache), minus
  # popovers.
  backgrounds = {
    window_bg_color = colors.base00;
    view_bg_color = colors.base00;
    headerbar_bg_color = colors.base01;
    sidebar_bg_color = colors.base01;
    card_bg_color = colors.base01;
    dialog_bg_color = colors.base01;
  };
  glass = lib.optionalString (alpha < 1) (
    lib.concatStrings (
      lib.mapAttrsToList (name: color: "@define-color ${name} alpha(${color}, ${toString alpha});\n") backgrounds
    )
  );
  css = ''

    /* gentleOS (gtk-blur.nix): ask Hyprland to blur behind GTK4 windows. */
    window {
      backdrop-filter: blur(12px);
    }
    ${glass}'';
in
{
  # Stylix writes the same CSS (its theme, plus stylix.targets.gtk.extraCss) to
  # gtk-3.0 and gtk-4.0. GTK4's gets the additions above; GTK3's and Stylix's
  # Flatpak theme copy stay as they are.
  xdg.configFile."gtk-4.0/gtk.css".source = lib.mkIf config.stylix.targets.gtk.enable (
    lib.mkForce (
      pkgs.concatText "gtk4.css" [
        config.xdg.configFile."gtk-3.0/gtk.css".source
        (pkgs.writeText "gentleos-gtk4-glass.css" css)
      ]
    )
  );
}
