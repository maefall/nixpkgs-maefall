{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  python3,
  makeWrapper,
  fontconfig,
  freetype,
  expat,
  zlib,
  openssl,
  dbus,
  libGL,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
  libxkbcommon,
  wayland,
  udev,
}:

let
  dlopenLibs = [
    libxkbcommon
    libGL
    wayland
    fontconfig
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "flectar-mail";
  version = "0.1.0-beta.1";

  src = fetchFromGitHub {
    owner = "flectar";
    repo = "mail";
    tag = "v${finalAttrs.version}";
    hash = "sha256-MFLPo4pgiLPs6rQ9RgD4sv4P9Px3Qzj4il2KmTD44L0=";
  };

  cargoHash = "sha256-PmuCdB2f721HQaC95X486pB5d1vUCfASYyWEbO+CwPw=";

  nativeBuildInputs = [
    pkg-config
    python3
    makeWrapper
  ];

  buildInputs = [
    fontconfig
    freetype
    expat
    zlib
    openssl
    dbus
    libGL
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    libxkbcommon
    wayland
    udev
    stdenv.cc.cc.lib
  ];

  # Cargo.toml already has strip = "symbols" in [profile.release].
  dontStrip = true;

  # The upstream release profile uses codegen-units = 1 and thin LTO, which
  # makes rustc compiling the main crate peak well above 15 GB and get killed
  # on smaller machines. Relax both for the Nix build.
  env = {
    CARGO_BUILD_JOBS = "1";
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
    CARGO_PROFILE_RELEASE_LTO = "false";
  };

  # The cargo setup hook exports AWS_LC_SYS_USE_SYSTEM=1, which makes the
  # vendored aws-lc-sys build script fail. Let it build its vendored sources.
  dontCargoUseSystemLibs = true;

  # cargo-auditable 0.6.5 panics in rustc_wrapper.rs when it encounters the
  # `--check-cfg 'cfg(feature, values(...))'` arguments this crate emits, so
  # skip the auditable wrapper. It only embeds a dependency list for
  # `cargo audit`; it does not affect the built binary.
  auditable = false;

  doCheck = false;

  postInstall = ''
    install -Dm644 resources/com.flectar.mail.desktop \
      $out/share/applications/com.flectar.mail.desktop
    install -Dm644 resources/com.flectar.mail.metainfo.xml \
      $out/share/metainfo/com.flectar.mail.metainfo.xml
    install -Dm644 resources/app-icon/flectar-mail-masked.svg \
      $out/share/icons/hicolor/scalable/apps/com.flectar.mail.svg
    install -Dm644 resources/app-icon/flectar-mail-masked-512.png \
      $out/share/icons/hicolor/512x512/apps/com.flectar.mail.png
  '';

  # xkbcommon-dl dlopen()s libxkbcommon-x11.so at runtime.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    wrapProgram $out/bin/flectar-mail \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath dlopenLibs}"
  '';

  meta = {
    description = "Native email client built with Rust, Slint, and Blitz";
    homepage = "https://flectar.com";
    downloadPage = "https://github.com/flectar/mail";
    license = lib.licenses.agpl3Only;
    mainProgram = "flectar-mail";
    platforms = lib.platforms.linux;
  };
})
