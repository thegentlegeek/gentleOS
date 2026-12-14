{
  config,
  pkgs,
  lib,
  gentleInputs,
  ...
}:
let
  hyprlandPkgs = gentleInputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system};

  # ReGreet shows this name and stores it as a user's last session.
  sessionName = "Hyprland (quiet)";
  normalUsers = lib.attrNames (lib.filterAttrs (_: user: user.isNormalUser) config.users.users);
  greeterUser = config.services.greetd.settings.default_session.user;
in

{
  imports =
    [
      ../../workstation/regreet.nix
    ];

  # Enable Hyprland
  programs.hyprland = {
    enable = true;
    withUWSM = true;
    # Upstream release flake (pinned in flake.nix). The portal must match the compositor.
    package = hyprlandPkgs.hyprland;
    portalPackage = hyprlandPkgs.xdg-desktop-portal-hyprland;
  };

  # Hyprland binary cache (upstream flake builds; avoids compiling the compositor locally)
  nix.settings.extra-substituters = [ "https://hyprland.cachix.org" ];
  nix.settings.extra-trusted-public-keys = [
    "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
  ];

  # Mesa intentionally stays on our nixpkgs. Overriding it with the Mesa from
  # Hyprland's nixpkgs (unstable) breaks every GL app built from our stable
  # nixpkgs: cage/ReGreet failed EGL init ("EGL_EXT_platform_base not
  # supported") and the greeter crash-looped. Hyprland itself runs fine on the
  # stable driver (verified nested: EGL/GBM init OK on Mesa 26.1.8).
  
  # With no last session on record, ReGreet's session list starts blank and
  # Login gives a bare shell. C only copies when the file doesn't exist, so
  # ReGreet's own record wins from then on. Users added later still start blank.
  systemd.tmpfiles.settings."11-regreet-state" = lib.mkIf (normalUsers != [ ]) {
    "/var/lib/regreet/state.toml".C = {
      user = greeterUser;
      group = greeterUser;
      mode = "0644";
      argument = "${(pkgs.formats.toml { }).generate "regreet-state.toml" {
        last_user = lib.head normalUsers;
        user_to_last_sess = lib.genAttrs normalUsers (_: sessionName);
      }}";
    };
  };

  programs.thunar = {
    enable = lib.mkDefault true;
    plugins = with pkgs; [
      thunar-archive-plugin
      thunar-volman
    ];
  };

  programs.ssh.askPassword = lib.mkDefault "${pkgs.lxqt.lxqt-openssh-askpass}/bin/lxqt-openssh-askpass";
  # Icon theme caches for the system profile. Off by default without X11, and
  # without them every first lookup of an icon by name searches hicolor and
  # breeze directory by directory: 30-300 ms each in Qt (the launcher, tray,
  # notifications). modules/home/window-managers/hyprland does the same for
  # the home-manager profile.
  gtk.iconCache.enable = true;
  services.gvfs.enable = true;      # virtual filesystem support for Thunar to manage mounts etc.
  security.pam.services.hyprlock = {};    # required for hyprlock to use PAM for authentication
  # The theme picker's keep runs its system switch through /run/wrappers/bin/pkexec
  # (the Quickshell shell answers the polkit prompt). NixOS 26.11 made that
  # setuid wrapper opt-in; without it keep fails with "No such file or directory".
  security.polkit.enablePkexecWrapper = true;

  # The terminal comes from Home Manager (kitty by default, or your own), so root
  # and sudo wouldn't otherwise know its $TERM (xterm-kitty, foot, xterm-ghostty...).
  environment.enableAllTerminfo = lib.mkDefault true;

  
  # A quiet variant of the uwsm Hyprland session that keeps startup
  # messages off the text VT (greetd runs .desktop Exec without a shell,
  # hence the wrapper script).
  # Individual System Packages
  environment.systemPackages = with pkgs; [
    (writeTextDir "share/wayland-sessions/hyprland-quiet.desktop" (lib.generators.toINI { } {
      "Desktop Entry" = {
        Name = sessionName;
        Comment = "Hyprland (uwsm-managed), startup output silenced";
        Exec = lib.getExe (writeShellScriptBin "hyprland-quiet" ''
          exec ${lib.getExe pkgs.uwsm} start -e -D Hyprland hyprland.desktop >/dev/null 2>&1
        '');
        Type = "Application";
        DesktopNames = "Hyprland";
      };
    }))

    # Apps (the terminal is Home Manager's: modules/home/cli/kitty.nix)
    kdePackages.ark
    gnome-boxes
    gnome-calculator

    # System
    blueman       # bluetooth manager GUI gtk
    brightnessctl # screen brightness control
    hyprls        # LSP server for Hyprland config language
    kdePackages.qtwayland
    kdePackages.qtbase
    #lxqt.lxqt-openssh-askpass

    # Dependencies
    parallel                        # parallel processing
    jq                              # json processing
    imagemagick                     # image processing

    # Hypr
    hyprshot          # screenshot tool
    hyprpicker        # color picker
    slurp             # region select for screenshot/screenshare
    swappy            # screenshot editor
    cliphist          # clipboard manager
    hyprcursor        # cursor format, library, utilities
    wl-clipboard      # clipboard utilities, used by cliphist watch and hyprshot

    # Theming
    kdePackages.kiconthemes
    kdePackages.breeze-icons
    spicetify-cli      # cli tool to theme spotify. Used by stylix to theme it
  ];
}