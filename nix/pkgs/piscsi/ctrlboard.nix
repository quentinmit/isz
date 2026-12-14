{ buildGoModule
, piscsi
, protobuf
, protoc-gen-go
}:
buildGoModule {
  pname = "piscsi-ctrlboard";
  inherit (piscsi) src version;
  sourceRoot = "source/go";

  vendorHash = "sha256-EUnP8kkAsG67LcvK6zl/gVOMTXY4m7QWcGXW5fFq4sA=";

  nativeBuildInputs = [
    protobuf
    protoc-gen-go
  ];

  subPackages = [
    "cmd/piscsi-ctrlboard"
  ];

  ldflags = [
    "-s"
    "-w"
  ];

  preBuild = ''
    protoc \
      --proto_path=.. \
      --go_out=. \
      --go_opt=paths=source_relative \
      --go_opt=Mproto/piscsi_interface.proto=github.com/piscsi/piscsi/go/proto \
      ../proto/piscsi_interface.proto
  '';

  postInstall = ''
    install -Dm644 ../doc/piscsi-ctrlboard.1 "$out/share/man/man1/piscsi-ctrlboard.1"
  '';

  meta.mainProgram = "piscsi-ctrlboard";
}
