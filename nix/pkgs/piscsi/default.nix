{ stdenv
, pkg-config
, spdlog
, libpcap
, protobuf
, fetchFromGitHub
, callPackage
}: let
  pname = "piscsi";
  version = "26.08.01";
in stdenv.mkDerivation (finalAttrs: {
  inherit pname version;

  src = fetchFromGitHub {
    owner = "PiSCSI";
    repo = pname;
    rev = "v${version}";
    hash = "sha256-fHDX22bDjQ+RqRIEXpjFFcYulecEhK5ss+sqmvMNYok=";
  };
  sourceRoot = "source/cpp";

  postPatch = ''
    substituteInPlace Makefile \
      --replace-fail "-lprotobuf" '$(shell $(PKG_CONFIG) --libs protobuf)' \
      --replace-fail "-iquote ." "-iquote $PWD"
  '';

  nativeBuildInputs = [
    protobuf
    pkg-config
  ];

  buildInputs = [
    spdlog
    libpcap
    protobuf
  ];

  makeFlags = [
    "CROSS_COMPILE=${stdenv.cc.targetPrefix}"
    "EXTRA_FLAGS=-Wno-error"
  ];

  preInstall = ''
    installFlagsArray+=(
      "USR_LOCAL_BIN=$out/bin"
      "MAN_PAGE_DIR=$out/share/man/man1"
      "SYSTEMD_CONF=$out/lib/systemd/system/piscsi.service"
      "RSYSLOG_CONF="
      "RSYSLOG_LOG="
    )
    mkdir -p $out/bin $out/share/man/man1 $out/lib/systemd/system
  '';

  enableParallelBuilding = true;

  passthru = let
    piscsi = finalAttrs.finalPackage;
  in {
    ctrlboard = callPackage ./ctrlboard.nix {
      inherit piscsi;
    };
    oled = callPackage ./oled.nix {
      inherit piscsi;
    };
    web = callPackage ./web.nix {
      inherit piscsi;
      drivers = callPackage ./drivers.nix {};
    };
  };
})
