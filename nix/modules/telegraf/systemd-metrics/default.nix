{ lib
, rustPlatform
, openssl
, pkg-config
, mkShell
, rust-analyzer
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

  buildInputs = [
    openssl
  ];

  cargoHash = "sha256-I8pLCvGvWJuWc0dSjWNcYC/6RSH2HJLvvVbc2LyvnR4=";

  passthru.devShell = mkShell {
    packages = [
      rust-analyzer
    ];
    inputsFrom = [ finalAttrs ];
  };

  meta.mainProgram = "systemd-metrics";
})
