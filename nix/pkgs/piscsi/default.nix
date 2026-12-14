{ stdenv
, pkg-config
, spdlog
, libpcap
, protobuf
, fetchFromGitHub
, python3Packages
, callPackage
}: let
  pname = "piscsi";
  version = "25.12.01";
in stdenv.mkDerivation (finalAttrs: {
  inherit pname version;

  src = fetchFromGitHub {
    owner = "PiSCSI";
    repo = pname;
    rev = "v${version}";
    hash = "sha256-Qa7Jw9ov6UepFF21y5GbGqsoucTy5o8S1N8Bx3ogYYQ=";
  };
  sourceRoot = "source/cpp";

  patches = [
    ./0001-trusted-default-folder.patch
  ];
  patchFlags = "-p2";

  postPatch = ''
    substituteInPlace Makefile \
      --replace-fail "-lprotobuf" '$(shell $(PKG_CONFIG) --libs protobuf)'
    substituteInPlace ../os_integration/piscsi.service \
      --replace-fail /usr/local $out
    substituteInPlace Makefile \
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
    "CONNECT_TYPE=FULLSPEC"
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
    oled = callPackage ./oled.nix {
      inherit piscsi;
    };
    web = callPackage ./web.nix {
      inherit piscsi;
      drivers = callPackage ./drivers.nix {};
    };
  };
})
