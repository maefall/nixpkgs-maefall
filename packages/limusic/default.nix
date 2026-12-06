{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  rustPlatform,
  cargo-tauri,
  pnpm_10 ? null,
  pnpm_11 ? null,
  fetchPnpmDeps ? null,
  pnpmConfigHook ? null,
  nodejs,
  pkg-config,
  jq,
  moreutils,
  glib-networking,
  openssl,
  webkitgtk_4_1,
  libayatana-appindicator,
  wrapGAppsHook4,
  mpv-unwrapped,
  gtk3,
  dbus,
  gst_all_1,
  libGL,
  libgbm,
  libdrm,
  libx11,
  libxext,
  libxrender,
  libxrandr,
  libxfixes,
  libxcursor,
  libxi,
  libxtst,
  libxscrnsaver,
  libxinerama,
  libxmu,
  libxt,
  libxxf86vm,
  libxft,
  libxpresent,
  libxcb,
  libxkbcommon,
}:

let
  # lindera-ipadic's build script downloads this at build time, which is not
  # allowed in the Nix sandbox. Fetch it ahead of time and patch the script.
  mecab-ipadic = fetchurl {
    url = "https://github.com/lindera-morphology/mecab-ipadic/archive/refs/tags/2.7.0-20070801.tar.gz";
    hash = "sha256-CZ5G6A1V58DWkGeDr/cTdI4a6Q9Gxe+W7BU7vwm/VVA=";
  };

  # The v8 crate normally downloads this prebuilt archive during the build.
  librusty_v8 = fetchurl {
    name = "librusty_v8-130.0.7";
    url = "https://github.com/denoland/rusty_v8/releases/download/v130.0.7/librusty_v8_release_${stdenv.hostPlatform.rust.rustcTarget}.a.gz";
    hash =
      {
        x86_64-linux = "sha256-pkdsuU6bAkcIHEZUJOt5PXdzK424CEgTLXjLtQ80t10=";
        aarch64-linux = "sha256-vu/ns1q+53FZ98tVCWZmsHYwwRBH1fOnTdBlhjcpkVo=";
      }
      .${stdenv.hostPlatform.system};
  };

  xorgLibs = [
    libx11
    libxext
    libxrender
    libxrandr
    libxfixes
    libxcursor
    libxi
    libxtst
    libxscrnsaver
    libxinerama
    libxmu
    libxt
    libxxf86vm
    libxft
    libxpresent
    libxcb
    libxkbcommon
  ];

  # The repo's pinned nixpkgs predates fetchPnpmDeps/pnpmConfigHook, so fall
  # back to the pnpm 10 API there. Use the current API when available.
  useNewPnpm = fetchPnpmDeps != null && pnpmConfigHook != null && pnpm_11 != null;
  pnpmBin = if useNewPnpm then pnpm_11 else pnpm_10;
  pnpmHook = if useNewPnpm then pnpmConfigHook else pnpm_10.configHook;

  runtimeLibs = [
    glib-networking
    openssl
    webkitgtk_4_1
    libayatana-appindicator
    mpv-unwrapped
    gtk3
    dbus
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-libav
    libGL
    libgbm
    libdrm
  ]
  ++ xorgLibs;
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "limusic";
  version = "1.5.0";

  src = fetchFromGitHub {
    owner = "SimoHypers";
    repo = "limusic";
    tag = "v${finalAttrs.version}";
    hash = "sha256-JXLVDMdPg0joisjhmv9CRclWCvV7K0AMq1Soc/PQxZQ=";
  };

  cargoHash = "sha256-cERfMh18Cfvd1XomtkdPXlpcyDGik2PB8z7LI97LlEc=";

  pnpmDeps =
    if useNewPnpm then
      fetchPnpmDeps {
        inherit (finalAttrs) pname version src;
        pnpm = pnpmBin;
        sourceRoot = "${finalAttrs.src.name}/ui";
        fetcherVersion = 4;
        hash = "sha256-XKDzAnImcg8c2mVpMiZBkw55xPIYbBv+9wTB7TEWWHU=";
      }
    else
      pnpm_10.fetchDeps {
        inherit (finalAttrs) pname version src;
        sourceRoot = "${finalAttrs.src.name}/ui";
        fetcherVersion = 2;
        hash = "sha256-xbDiwjPJUF5qQTHEltvaVTGYSKUT9+yvepEM01zLNLk=";
      };

  pnpmRoot = "ui";

  nativeBuildInputs = [
    cargo-tauri.hook
    pnpmHook
    pnpmBin
    nodejs
    pkg-config
    jq
    moreutils
    wrapGAppsHook4
  ];

  buildInputs = runtimeLibs;

  env = {
    RUSTY_V8_ARCHIVE = "${librusty_v8}";
  };

  postPatch = ''
    # The updater is not useful for a Nix-managed installation.
    jq '
      .bundle.createUpdaterArtifacts = false |
      .bundle |= del(.android) |
      .plugins.updater = {"active": false, "pubkey": "", "endpoints": []}
    ' src-tauri/tauri.conf.json | sponge src-tauri/tauri.conf.json

    # libappindicator-sys dlopen()s the library by name; point it at the Nix store.
    libappindicator_rs=$(find "$cargoDepsCopy" -path '*/libappindicator-sys-*/src/lib.rs' -print -quit)
    substituteInPlace "$libappindicator_rs" \
      --replace-fail "libayatana-appindicator3.so.1" "${libayatana-appindicator}/lib/libayatana-appindicator3.so.1"

    # lindera-ipadic downloads its dictionary during the build.
    lindera_rs=$(find "$cargoDepsCopy" -path '*/lindera-ipadic-*/build.rs' -print -quit)
    substituteInPlace "$lindera_rs" \
      --replace-fail 'let download_url = "https://github.com/lindera-morphology/mecab-ipadic/archive/refs/tags/2.7.0-20070801.tar.gz";' \
                     'let download_url = "${mecab-ipadic}";' \
      --replace-fail 'let resp = ureq::get(download_url).call()?;' \
                     'let mut resp = std::fs::File::open(download_url)?;' \
      --replace-fail 'io::copy(&mut resp.into_reader(), &mut dest)?;' \
                     'io::copy(&mut resp, &mut dest)?;'
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
    );
  '';

  # The upstream test suite includes network-dependent integration tests.
  doCheck = false;

  meta = {
    description = "Ad-free YouTube Music client for desktop";
    homepage = "https://limusic.app";
    downloadPage = "https://github.com/SimoHypers/limusic";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      # prebuilt librusty_v8 archive
      binaryNativeCode
    ];
    mainProgram = "limusic-app";
    platforms = lib.platforms.linux;
  };
})
