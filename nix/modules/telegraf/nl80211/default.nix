{
  rustPlatform,
  pkg-config,

  mkShell,
  rust-analyzer,
}:

let
    cargoToml = builtins.fromTOML (builtins.readFile ./Cargo.toml);
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = cargoToml.package.name;
  inherit (cargoToml.package) version;

  src = ./.;

  nativeBuildInputs = [
    pkg-config
  ];

  cargoHash = "sha256-e+/NzJ1ZMR2MPi8mQKHa0PvCv7Z70TsRygt8CsQzdRc=";

  passthru.devShell = mkShell {
    packages = [
      rust-analyzer
    ];
    inputsFrom = [
      finalAttrs
    ];
  };
})
