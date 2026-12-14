# The terminal goes through xdg-terminal-exec (the proposed freedesktop Default
# Terminal Execution Specification): SUPER+C, SUPER+F, the launcher's terminal
# apps and run mode, and anything that opens a Terminal=true app via GIO. kitty is
# the default; to use another, enable it and list its desktop file:
#   xdg.terminal-exec.settings.default = [ "foot.desktop" ];
# xdg-terminal-exec adds each terminal's own flag for running a command
# (X-TerminalArgExec in its desktop file, else -e), so nothing here is per-terminal.
{
  config,
  lib,
  ...
}:

let
  settings = config.xdg.terminal-exec.settings;
  # xdg-terminal-exec tries $XDG_CURRENT_DESKTOP's list first (matched
  # case-insensitively), then the default one.
  key = lib.findFirst (k: lib.toLower k == "hyprland") "default" (lib.attrNames settings);
  # "foot.desktop" or "foot.desktop:action" -> "foot"
  id = entry: lib.removeSuffix ".desktop" (lib.head (lib.splitString ":" entry));
in
{
  options.gentleOS.terminalIds = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    internal = true;
    readOnly = true;
    default = lib.optionals config.xdg.terminal-exec.enable (map id (settings.${key} or [ ]));
    description = ''
      Desktop IDs of the terminals xdg-terminal-exec is configured to use, without
      ".desktop". On Wayland a window's class is its app's desktop ID, so these
      are also the terminals' window classes (the glass rule in hyprland.lua, the
      launcher's keybind hints).
    '';
  };

  config.xdg.terminal-exec = {
    enable = lib.mkDefault true;
    # Empty when kitty is off and nothing is listed: xdg-terminal-exec then picks
    # any installed terminal instead of a kitty that isn't there.
    settings.default = lib.mkDefault (lib.optional config.programs.kitty.enable "kitty.desktop");
  };
}
