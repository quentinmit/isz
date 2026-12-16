{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  coreutils,
  icoutils,
  copyDesktopItems,
  makeDesktopItem,
  alsa-lib,
  bzip2,
  dbus,
  libGL,
  libgit2,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  udev,
  vulkan-loader,
  wayland,
  zenity,
  zlib,
  zstd,
}:

let
  runtimeLibs = lib.optionals stdenv.hostPlatform.isLinux [
    dbus
    libGL
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    vulkan-loader
    wayland
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "martypc";
  version = "0.4.1-unstable-2026-09-07";

  src = fetchFromGitHub {
    owner = "dbalsom";
    repo = "martypc";
    rev = "05c0d088e84ad6bbfac9b3f0d051e7eadefd9f44";
    hash = "sha256-DSZabx6yMyX497kNpx74sXxTcKOeRwEKV1n/L7223Ug=";
  };

  cargoHash = "sha256-OgIO15AgOk5pEZSBs4/+PfVkTb34amvyMS6Nk55qxFw=";

  nativeBuildInputs = [
    pkg-config
    copyDesktopItems
    icoutils
  ];

  buildInputs = [
    bzip2
    libgit2
    zlib
    zstd
  ] ++ lib.optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    udev
  ];

  cargoBuildFlags = [
    "-p"
    "martypc_eframe"
  ];

  cargoTestFlags = [
    "-p"
    "martypc_eframe"
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "martypc";
      desktopName = "MartyPC";
      comment = "An IBM PC/XT/Jr/Tandy emulator written in Rust";
      exec = "martypc";
      icon = "martypc";
      categories = [
        "Emulator"
        "Game"
      ];
    })
  ];

  postInstall = ''
    # Install default configuration, machine definitions, open-source ROMs, and assets
    mkdir -p $out/share/martypc
    cp -r install/. $out/share/martypc/
    rm -f $out/share/martypc/martypc_launcher.exe $out/share/martypc/portable.txt

    # Install icons
    mkdir -p icons
    icotool -x --icon -o icons assets/martypc.ico
    install -Dm444 assets/martypc_icon_small.png $out/share/icons/hicolor/32x32/apps/martypc.png
    for icon in icons/*.png; do
      dims=$(basename "$icon" | sed -n 's/.*_\([0-9]*x[0-9]*\)x[0-9]*\.png/\1/p')
      if [ -n "$dims" ]; then
        install -Dm444 "$icon" "$out/share/icons/hicolor/$dims/apps/martypc.png"
      fi
    done

    # Move unwrapped binary and create launcher wrapper that seeds XDG data dir
    # when no local martypc.toml or --configfile is provided.
    mkdir -p $out/libexec
    mv $out/bin/martypc $out/libexec/martypc

    cat > $out/bin/martypc <<EOF
    #!${stdenv.shell}
    set -euo pipefail
    ${lib.optionalString stdenv.hostPlatform.isLinux ''export PATH="\$PATH:${lib.makeBinPath [ zenity ]}"''}

    has_config_arg=0
    has_basedir_arg=0
    for arg in "\$@"; do
      case "\$arg" in
        --configfile|--configfile=*|--config_file|--config_file=*|-h|--help|-V|--version)
          has_config_arg=1
          ;;
        --basedir|--basedir=*|--base_dir|--base_dir=*)
          has_basedir_arg=1
          ;;
      esac
    done

    if [ "\$has_config_arg" -eq 1 ] || [ -f "./martypc.toml" ]; then
      exec "$out/libexec/martypc" "\$@"
    fi

    data_dir="\''${XDG_DATA_HOME:-\$HOME/.local/share}/martypc"
    if [ ! -f "\$data_dir/martypc.toml" ]; then
      ${coreutils}/bin/mkdir -p "\$data_dir"
      ${coreutils}/bin/cp -r --update=none --no-preserve=mode "$out/share/martypc/." "\$data_dir/"
    fi

    if [ "\$has_basedir_arg" -eq 1 ]; then
      exec "$out/libexec/martypc" --configfile "\$data_dir/martypc.toml" "\$@"
    else
      exec "$out/libexec/martypc" --configfile "\$data_dir/martypc.toml" --basedir "\$data_dir" "\$@"
    fi
    EOF
    chmod +x $out/bin/martypc
  '';

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf --add-rpath "${lib.makeLibraryPath runtimeLibs}" $out/libexec/martypc
  '';

  meta = {
    description = "An IBM PC/XT/Jr/Tandy emulator written in Rust";
    homepage = "https://github.com/dbalsom/martypc";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.quentin ];
    mainProgram = "martypc";
    platforms = lib.platforms.unix;
  };
})
