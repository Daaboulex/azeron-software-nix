{
  lib,
  stdenv,
  fetchurl,
  runCommand,
  appimageTools,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
  copyDesktopItems,
  makeDesktopItem,
  alsa-lib,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  dfu-util,
  expat,
  gdk-pixbuf,
  glib,
  gtk3,
  gtk4,
  libdrm,
  libgbm,
  libGL,
  libnotify,
  libpulseaudio,
  libsecret,
  libusb1,
  libxkbcommon,
  libxkbfile,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxrandr,
  libxshmfence,
  nspr,
  nss,
  pango,
  pciutils,
  pipewire,
  speechd-minimal,
  systemd,
  vulkan-loader,
  which,
}:

let
  productName = "Azeron Software";
  electronRuntimeLibraries = [
    alsa-lib
    at-spi2-core
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gtk3
    gtk4
    nss
    nspr
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxkbfile
    pango
    pciutils
    stdenv.cc.cc
    systemd
    libnotify
    pipewire
    libsecret
    libpulseaudio
    speechd-minimal
    libdrm
    libgbm
    libxkbcommon
    libxshmfence
    libGL
    vulkan-loader
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "azeron-software";
  version = "2.0.3";

  src =
    let
      appimage = fetchurl {
        url = "https://azeron-software-public.s3.us-east-1.amazonaws.com/live/${finalAttrs.version}/Azeron-Software-v${finalAttrs.version}.AppImage";
        hash = "sha256-18IuL4x7YOqcQYze49oTamzQe6oFsiB0uWmJBd9oZf0=";
      };
    in
    # why: appimageTools.extract reports success when unsquashfs fails half way
    runCommand "${finalAttrs.pname}-${finalAttrs.version}-extracted"
      { nativeBuildInputs = [ appimageTools.appimage-exec ]; }
      ''
        bash -e "$(type -P appimage-exec.sh)" -x "$out" ${appimage}
      '';

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
    copyDesktopItems
  ];

  buildInputs = map lib.getLib electronRuntimeLibraries ++ [ libusb1 ];

  appendRunpaths = [ (lib.makeLibraryPath electronRuntimeLibraries) ];

  dontConfigure = true;
  dontBuild = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec $out/share
    cp -r . $out/libexec/azeron-software
    chmod -R u+w $out/libexec/azeron-software
    rm -r $out/libexec/azeron-software/{AppRun,.DirIcon,azeron-software.desktop,azeron-software.png,usr,firmware/dfu-util-static,firmware/dfu-util-static.exe,firmware/wdi-simple.exe}
    find $out/libexec/azeron-software/resources/app.asar.unpacked/node_modules \
      -depth \( -name '*musl*' -o -name 'openbsd_*' \) -exec rm -r {} +
    ln -sf ${lib.getLib vulkan-loader}/lib/libvulkan.so.1 $out/libexec/azeron-software/libvulkan.so.1
    cp -r usr/share/icons $out/share/icons
    install -Dm444 linux/udev/99-azeron-devices.rules $out/lib/udev/rules.d/99-azeron-devices.rules

    runHook postInstall
  '';

  preFixup = ''
    makeWrapper $out/libexec/azeron-software/azeron-software $out/bin/azeron-software \
      "''${gappsWrapperArgs[@]}" \
      --prefix PATH : ${
        lib.makeBinPath [
          dfu-util
          which
        ]
      }
    mv $out/share/applications/azeron-software.desktop "$out/share/applications/${productName}.desktop"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    named=$(ELECTRON_RUN_AS_NODE=1 $out/libexec/azeron-software/azeron-software \
      -p "require('$out/libexec/azeron-software/resources/app.asar/package.json').productName")
    if [ "$named" != "${productName}" ]; then
      echo "the app now names itself '$named': Electron announces '$named.desktop' as its desktop id, so productName and the desktop entry's file name must follow" >&2
      exit 1
    fi

    runHook postInstallCheck
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "azeron-software";
      desktopName = productName;
      exec = "azeron-software %U";
      icon = "azeron-software";
      startupWMClass = productName;
      categories = [ "Utility" ];
    })
  ];

  meta = {
    description = "Configuration app for Azeron keypads: key mapping, profiles, analog calibration and firmware updates";
    homepage = "https://azeron.com/pages/software";
    changelog = "https://azeron.com/pages/software-changelogs";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [
      binaryNativeCode
      binaryBytecode
    ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "azeron-software";
    maintainers = [
      {
        name = "Daaboulex";
        github = "Daaboulex";
        githubId = 39669593;
      }
    ];
  };
})
