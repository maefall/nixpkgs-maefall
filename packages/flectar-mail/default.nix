{
  lib,
  fetchurl,
  appimageTools,
}:

let
  pname = "flectar-mail";
  version = "0.1.0-beta.1";

  src = fetchurl {
    url = "https://github.com/flectar/mail/releases/download/v${version}/flectar-mail-${version}-linux-x64.AppImage";
    hash = "sha256-SCx+sa8u2YYX3Nbhkm/qkdrypp/6XhaeZLCkWQegH48=";
  };

  extracted = appimageTools.extractType2 {
    inherit pname version src;
  };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm644 ${extracted}/com.flectar.mail.desktop \
      $out/share/applications/com.flectar.mail.desktop
    install -Dm644 ${extracted}/usr/share/icons/hicolor/512x512/apps/com.flectar.mail.png \
      $out/share/icons/hicolor/512x512/apps/com.flectar.mail.png
    install -Dm644 ${extracted}/usr/share/icons/hicolor/scalable/apps/com.flectar.mail.svg \
      $out/share/icons/hicolor/scalable/apps/com.flectar.mail.svg
  '';

  meta = {
    description = "Native email client built with Rust, Slint, and Blitz";
    homepage = "https://flectar.com";
    downloadPage = "https://github.com/flectar/mail";
    license = lib.licenses.agpl3Only;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "flectar-mail";
    platforms = [ "x86_64-linux" ];
  };
}
