{
  lib,
  stdenv,
  fetchurl,
  appimageTools,
  autoPatchelfHook,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  alsa-lib,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  dfu-util,
  expat,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libGL,
  libusb1,
  libxkbcommon,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxrandr,
  nspr,
  nss,
  pango,
  systemd,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "azeron-software";
  version = "2.0.3";

  src = appimageTools.extract {
    inherit (finalAttrs) pname version;
    src = fetchurl {
      url = "https://azeron-software-public.s3.us-east-1.amazonaws.com/live/${finalAttrs.version}/Azeron-Software-v${finalAttrs.version}.AppImage";
      hash = "sha256-18IuL4x7YOqcQYze49oTamzQe6oFsiB0uWmJBd9oZf0=";
    };
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    copyDesktopItems
  ];

  buildInputs = [
    alsa-lib
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libdrm
    libgbm
    libusb1
    libxkbcommon
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    nspr
    nss
    pango
    (lib.getLib systemd)
  ];

  appendRunpaths = [
    (lib.makeLibraryPath [
      libGL
      systemd
    ])
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec $out/share
    cp -r . $out/libexec/azeron-software
    chmod -R u+w $out/libexec/azeron-software
    rm -r $out/libexec/azeron-software/{AppRun,.DirIcon,azeron-software.desktop,azeron-software.png,usr,firmware/dfu-util-static,firmware/dfu-util-static.exe,firmware/wdi-simple.exe}
    find $out/libexec/azeron-software/resources/app.asar.unpacked/node_modules \
      -depth \( -name '*musl*' -o -name 'openbsd_*' \) -exec rm -r {} +
    cp -r usr/share/icons $out/share/icons
    install -Dm444 linux/udev/99-azeron-devices.rules $out/lib/udev/rules.d/99-azeron-devices.rules

    makeWrapper $out/libexec/azeron-software/azeron-software $out/bin/azeron-software \
      --prefix PATH : ${
        lib.makeBinPath [
          dfu-util
          glib
        ]
      }

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "azeron-software";
      desktopName = "Azeron Software";
      exec = "azeron-software %U";
      icon = "azeron-software";
      startupWMClass = "Azeron Software";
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
