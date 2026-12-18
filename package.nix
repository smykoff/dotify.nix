{ lib
, stdenv
, fetchurl
, appimageTools
, makeWrapper
, autoPatchelfHook
, wrapGAppsHook3
, patchelfUnstable
, _7zz
  # Runtime libraries (Linux).
, webkitgtk_4_1, gtk3, glib, gdk-pixbuf, libsoup_3, cairo, pango
, libx11, libxext, libxi, libxrender, libxtst, libxrandr
, libxcursor, libxxf86vm, libxcb
, libxkbcommon, alsa-lib, libpulseaudio, libGL, libdrm, libgbm
, nss, nspr, at-spi2-core, cups, libsecret, libnotify, libdbusmenu
, libayatana-appindicator, librsvg
, gsettings-desktop-schemas, hicolor-icon-theme
, gst_all_1
  # Small tools the launcher expects to find on PATH.
, coreutils, gnugrep, gnused, which, xdg-utils
}:

let
  inherit (stdenv.hostPlatform) system isLinux isDarwin;

  sources = builtins.fromJSON (builtins.readFile ./sources.json);
  platformSrc = sources.${system}
    or (throw "dotify: unsupported system ${system}");

  src = fetchurl { inherit (platformSrc) url hash; };

  # Extract the AppImage at build time; the Tauri binary embeds its web assets.
  appimage = appimageTools.extract {
    pname = "dotify";
    version = sources.version;
    inherit src;
  };

  runtimeLibs = [
    webkitgtk_4_1 gtk3 glib gdk-pixbuf libsoup_3 cairo pango
    libxkbcommon alsa-lib libpulseaudio libGL libdrm libgbm
    libx11 libxext libxi libxrender libxtst libxrandr
    libxcursor libxxf86vm libxcb
    nss nspr at-spi2-core cups libsecret libnotify libdbusmenu
    libayatana-appindicator librsvg
    gsettings-desktop-schemas hicolor-icon-theme
  ];

  gstPlugins = [
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-plugins-ugly
    gst_all_1.gst-libav
  ];
in
stdenv.mkDerivation {
  pname = "dotify";
  version = sources.version;

  inherit src;

  nativeBuildInputs =
    lib.optionals isLinux [
      makeWrapper
      autoPatchelfHook
      patchelfUnstable # 0.15.2 corrupts binaries with program headers at EOF
      wrapGAppsHook3
    ]
    ++ lib.optionals isDarwin [ _7zz ];

  buildInputs = lib.optionals isLinux (runtimeLibs ++ gstPlugins ++ [
    stdenv.cc.cc.lib
  ]);

  autoPatchelfIgnoreMissingDeps = [ "*" ];

  # Linux: extracted via appimageTools. Darwin: APFS DMG is unpacked with 7zz.
  unpackPhase = if isLinux then ":" else ''
    7zz x "$src"
  '';
  sourceRoot = ".";

  dontBuild = true;
  dontFixup = isDarwin;   # macOS .app is signed; leave it untouched
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall
  '' + lib.optionalString isLinux ''
    install -Dm755 ${appimage}/usr/bin/dotify $out/libexec/dotify/dotify
    install -Dm444 ${appimage}/usr/share/icons/hicolor/512x512/apps/dotify.png \
      $out/share/icons/hicolor/512x512/apps/dotify.png

    mkdir -p $out/share/applications
    cat > $out/share/applications/dotify.desktop <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=Dotify
    Comment=Music from seven services, playlists and lyrics in Dotify
    Exec=dotify %u
    Icon=dotify
    Terminal=false
    Categories=AudioVideo;Audio;Player;
    StartupWMClass=com.dotify.app
    MimeType=x-scheme-handler/dotify;
    EOF
  '' + lib.optionalString isDarwin ''
    mkdir -p $out/Applications $out/bin
    cp -a Dotify.app $out/Applications/
    ln -s $out/Applications/Dotify.app/Contents/MacOS/dotify $out/bin/dotify
  '' + ''
    runHook postInstall
  '';

  preFixup = lib.optionalString isLinux ''
    makeWrapper $out/libexec/dotify/dotify $out/bin/dotify \
      "''${gappsWrapperArgs[@]}" \
      --prefix PATH : ${lib.makeBinPath [ coreutils gnugrep gnused which xdg-utils ]} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs} \
      --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : ${lib.makeSearchPath "lib/gstreamer-1.0" gstPlugins} \
      --set-default GDK_BACKEND x11 \
      --set-default WEBKIT_DISABLE_DMABUF_RENDERER 1
  '';

  meta = {
    description = "Music from seven services, playlists and lyrics in one player";
    homepage = "https://dotify.fun";
    platforms = [ "x86_64-linux" "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "dotify";
  };
}
