{
  config,
  lib,
  pkgs,
  ...
}:

let
  # --- TEMPORARY: regreet glycin runtime deps (self-expiring) -----------------
  # regreet 0.5 decodes static backgrounds with glycin, but the nixpkgs package
  # doesn't give glycin its loaders, the MIME database or bwrap. glycin fails
  # silently and regreet falls back to playing the PNG as a looping GStreamer
  # video, which leaks an fd every loop (~13/s); at the 1024 limit the greeter
  # freezes ~2 min after boot (seen on zbook, 2026-12-12, NixOS 26.11).
  #   Issue: https://github.com/NixOS/nixpkgs/issues/557002
  #   Fix:   https://github.com/NixOS/nixpkgs/pull/557063  (mirrored below)
  #
  # Removal is not left to memory: once nixpkgs' own regreet ships the fix
  # (detected by glycin-loaders in its buildInputs), this override stops
  # applying and every rebuild warns to delete this block. A regreet version
  # bump also warns, so the workaround gets re-checked.
  upstreamRegreet = pkgs.regreet;
  upstreamHasGlycinFix = lib.elem pkgs.glycin-loaders (upstreamRegreet.buildInputs or [ ]);
  regreetWithGlycin = upstreamRegreet.overrideAttrs (old: {
    buildInputs = (old.buildInputs or [ ]) ++ [
      pkgs.libglycin.setupHook
      pkgs.glycin-loaders
    ];
    preFixup = (old.preFixup or "") + ''
      gappsWrapperArgs+=(
        --prefix XDG_DATA_DIRS : "${pkgs.shared-mime-info}/share"
        --prefix PATH : "${lib.makeBinPath [ pkgs.bubblewrap ]}"
      )
    '';
  });
in
{
  # ReGreet greeter, hosted by cage inside greetd.
  # services.displayManager.regreet automatically enables greetd and sets the
  # default session to `cage -s -- regreet` run as the `greeter` user.
  # Theming (GTK + wallpaper) is handled automatically by Stylix.
  services.displayManager.regreet.enable = true;

  services.displayManager.regreet.package =
    if upstreamHasGlycinFix then upstreamRegreet else regreetWithGlycin;

  warnings =
    lib.optional upstreamHasGlycinFix ''
      gentleOS: nixpkgs' regreet now ships the glycin fix (nixpkgs#557063), so
      the temporary override in modules/nixos/workstation/regreet.nix is no
      longer applied. Delete the "TEMPORARY: regreet glycin runtime deps" block.
    ''
    ++ lib.optional (!upstreamHasGlycinFix && upstreamRegreet.version != "0.5.0") ''
      gentleOS: regreet is now ${upstreamRegreet.version} (the glycin override in
      modules/nixos/workstation/regreet.nix was written for 0.5.0). Check
      nixpkgs#557002 / #557063 and either keep the override and bump the
      version check, or delete the block.
    '';

  # Boot-time console silencing and the Plymouth splash itself live in
  # ../boot/silent-boot.nix.

  # plymouth-quit runs at multi-user.target, roughly a second before cage
  # has its first frame on screen. Without --retain-splash Plymouth blanks
  # the framebuffer on exit, which is a visible black flash between the
  # splash and the greeter; with it the last splash frame stays up until
  # cage modesets. ExecStart is reset with "" first because this is a
  # drop-in over the unit shipped by the plymouth package.
  systemd.services.plymouth-quit = lib.mkIf config.boot.plymouth.enable {
    serviceConfig.ExecStart = [
      ""
      "-${lib.getExe' config.boot.plymouth.package "plymouth"} quit --retain-splash"
    ];
  };

  # Keep cage/regreet log output off the greeter VT by sending it to the
  # journal instead (`journalctl -t greeter`); discarding it hid a greeter
  # crash-loop once. nixpkgs sets this with mkDefault, so a plain override
  # wins; cageArgs/package are reused so the command stays in sync with the
  # upstream module.
  services.greetd.settings.default_session.command =
    lib.getExe (pkgs.writeShellScriptBin "greeter-cage" ''
      exec ${config.systemd.package}/bin/systemd-cat -t greeter \
        ${pkgs.dbus}/bin/dbus-run-session \
        ${lib.getExe pkgs.cage} \
        ${lib.escapeShellArgs config.services.displayManager.regreet.cageArgs} -- \
        ${lib.getExe config.services.displayManager.regreet.package}
    '');
}
