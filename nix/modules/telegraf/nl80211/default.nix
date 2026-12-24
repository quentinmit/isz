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

  cargoHash = "sha256-r8Aghc72ykVnsHesg2wi/xB6o1zhzLL79o9qrKG0X+k=";

  passthru.devShell = mkShell {
    packages = [
      rust-analyzer
    ];
    inputsFrom = [
      finalAttrs
    ];
  };

  meta.mainProgram = "nl80211";
})
