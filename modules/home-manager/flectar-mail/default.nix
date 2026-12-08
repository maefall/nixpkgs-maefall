{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.flectar-mail;

  flectarMailPackage = pkgs.callPackage ../../../packages/flectar-mail/default.nix { };

  autostartItem = pkgs.makeDesktopItem {
    name = "com.flectar.mail";
    desktopName = "Flectar Mail";
    comment = "Start Flectar Mail when you sign in";
    exec = "${lib.getExe cfg.package} --background";
    icon = "com.flectar.mail";
    terminal = false;
    extraConfig = {
      "X-GNOME-Autostart-enabled" = "true";
      # Flectar reads this back to know which executable the entry launches.
      "X-Flectar-Executable" = "${lib.getExe cfg.package}";
    };
  };
in
{
  options.programs.flectar-mail = {
    enable = lib.mkEnableOption "Flectar Mail";

    package = lib.mkOption {
      type = lib.types.package;
      default = flectarMailPackage;
      description = "The Flectar Mail package to use.";
    };

    defaultEmailClient = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Register Flectar Mail as the default handler for `mailto:` links.
      '';
    };

    autostart = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Start Flectar Mail in the background when you sign in.

        This writes a read-only XDG autostart entry, so the app's own
        "start at login" toggle cannot modify it.
      '';
    };

    spellCheck = {
      enable = lib.mkEnableOption "Hunspell dictionaries for Flectar Mail spell checking";

      dictionaries = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ pkgs.hunspellDicts.en_US ];
        example = lib.literalExpression ''
          with pkgs.hunspellDicts; [ en_US de_DE fr_FR ]
        '';
        description = ''
          Hunspell dictionaries to install. Flectar reads them from
          `XDG_DATA_DIRS/hunspell`.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ] ++ lib.optionals cfg.spellCheck.enable cfg.spellCheck.dictionaries;

    xdg.mimeApps = lib.mkIf cfg.defaultEmailClient {
      enable = true;
      defaultApplications."x-scheme-handler/mailto" = "com.flectar.mail.desktop";
    };

    xdg.autostart = lib.mkIf cfg.autostart {
      enable = true;
      entries = [ "${autostartItem}/share/applications/com.flectar.mail.desktop" ];
    };
  };
}
