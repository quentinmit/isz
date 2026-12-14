{ lib
, buildGoModule
, piscsi
, drivers
, protobuf
, protoc-gen-go
, makeWrapper
, cdrkit
, dosfstools
, hfdisk
, hfsutils
, libarchive
, libraspberrypi
, mandoc
, systemd
, unar
, util-linux
}:
buildGoModule {
  pname = "piscsi-web";
  inherit (piscsi) src version;
  sourceRoot = "source/go";

  vendorHash = "sha256-EUnP8kkAsG67LcvK6zl/gVOMTXY4m7QWcGXW5fFq4sA=";

  nativeBuildInputs = [
    protobuf
    protoc-gen-go
    makeWrapper
  ];

  subPackages = [
    "piscsi-web/cmd/piscsi-web"
  ];

  tags = [
    "nomsgpack"
  ];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/piscsi/piscsi/go/piscsi-web/internal/config.defaultBaseDir=/var/lib/piscsi/images"
    "-X github.com/piscsi/piscsi/go/piscsi-web/internal/config.defaultSharedDir=/var/lib/piscsi/shared_files"
    "-X github.com/piscsi/piscsi/go/piscsi-web/internal/config.defaultConfigDir=/var/lib/piscsi/config"
    "-X github.com/piscsi/piscsi/go/piscsi-web/internal/config.defaultDataDir=${placeholder "out"}/share/piscsi-web"
    "-X github.com/piscsi/piscsi/go/piscsi-web/internal/config.defaultDrivePropertiesFile=${placeholder "out"}/share/piscsi-web/drive_properties.json"
    "-X github.com/piscsi/piscsi/go/piscsi-web/internal/config.defaultSessionKeyFile=/var/lib/piscsi-web/session.key"
  ];

  preBuild = ''
    substituteInPlace piscsi-web/internal/server/manpage.go \
      --replace-fail '"/usr/local/man/man1",' '"${piscsi}/share/man/man1", "${placeholder "out"}/share/man/man1", "/usr/local/man/man1",' \
      --replace-fail '"/usr/local/man/man8",' '"${piscsi}/share/man/man8", "/usr/local/man/man8",'
    substituteInPlace piscsi-web/internal/server/handlers.go \
      --replace-fail 's.runSystemCommand("disktype", fullPath)' 's.runSystemCommand("partx", "--show", "-v", "--output-all", fullPath)'
    protoc \
      --proto_path=.. \
      --go_out=. \
      --go_opt=paths=source_relative \
      --go_opt=Mproto/piscsi_interface.proto=github.com/piscsi/piscsi/go/proto \
      ../proto/piscsi_interface.proto
  '';

  postInstall = ''
    install -Dm644 piscsi-web/drive_properties.json "$out/share/piscsi-web/drive_properties.json"
    ln -s ${drivers} "$out/share/piscsi-web/mac-hard-disk-drivers"
    install -Dm644 ../doc/piscsi-web.1 "$out/share/man/man1/piscsi-web.1"
    wrapProgram "$out/bin/piscsi-web" \
      --prefix PATH : ${lib.makeBinPath [
        cdrkit
        dosfstools
        hfdisk
        hfsutils
        libarchive
        libraspberrypi
        mandoc
        systemd
        unar
        util-linux
      ]}
  '';

  meta.mainProgram = "piscsi-web";
}
