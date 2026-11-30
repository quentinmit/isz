{
  aws-lc,
  cacert,
  libgit2,
  oniguruma,
  protobuf,
  pkg-config,
  rust-jemalloc-sys-unprefixed,
  zstd,
  lib,
  fetchFromGitHub,
  rustPlatform,
  testers,
  stdenv,
  nodejs,
  pnpmBuildHook,
  pnpmConfigHook,
  pnpm_10,
  fetchPnpmDeps,
  withEnterprise ? false,
}:
let
  pnpm = pnpm_10.override {
    # Vulnerabilities in package fetching do not matter when the result is hashed by Nix.
    knownVulnerabilities = [];
  };
in rustPlatform.buildRustPackage (finalAttrs: {
  pname = "greptimedb";
  version = "1.3.1";

  src = fetchFromGitHub {
    owner = "GreptimeTeam";
    repo = "greptimedb";
    tag = "v${finalAttrs.version}";
    hash = "sha256-cMQOqtNiCxbr44lf4zELR6qEBOPm1mCrgaQqarSCCP8=";
  };

  cargoHash = "sha256-fCgjiORmt/NmBR4lcf+qua9ui1Ma4jU96oDJOO8Anew=";

  dashboard = stdenv.mkDerivation (finalAttrs: {
    pname = "greptimedb-dashboard";
    version = "0.14.6";

    src = fetchFromGitHub {
      owner = "GreptimeTeam";
      repo = "dashboard";
      rev = "v${finalAttrs.version}";
      hash = "sha256-0gCBI9h4GX4mIx+tTNrbh502mUfRLSP3ceWkOTScerI=";
    };

    nativeBuildInputs = [
      nodejs
      pnpmConfigHook
      pnpmBuildHook
      pnpm
    ];

    pnpmDeps = fetchPnpmDeps {
      inherit (finalAttrs) pname version src;
      inherit pnpm;
      fetcherVersion = 4;
      hash = "sha256-BSJOEixz6UJyDDnWTLWPZU4fo0vOItCx0OpF3uHtDEg=";
    };

    installPhase = ''
      runHook preInstall
      cp -R dist $out
      runHook postInstall
    '';
  });

  nativeBuildInputs = [
    pkg-config
    protobuf
  ];

  buildInputs = [
    aws-lc
    libgit2
    rust-jemalloc-sys-unprefixed
    oniguruma
    zstd
  ];

  depsExtraArgs.postBuild = ''
    mv $out/git/5da284414e9b14f678344b51e5292229e4b5f8d2/proto $out/git/5da284414e9b14f678344b51e5292229e4b5f8d2/rust/otel-arrow-rust/proto
    substituteInPlace $out/git/5da284414e9b14f678344b51e5292229e4b5f8d2/rust/otel-arrow-rust/build.rs \
      --replace-fail "{base}/../../proto" "{base}/proto"

    # substrait-rs checks substrait/.git (stripped by nix-prefetch-git) to generate gen/version{,.in}
    # for submodule commit 2aaae7c0d369a23b5b469badce0644097f1769a1 (v0.85.0).
    mkdir $out/git/91ec978b0649417ad3da8390e7a515baec723b1b/gen
    printf '0.85.0' > $out/git/91ec978b0649417ad3da8390e7a515baec723b1b/gen/version
    cat > $out/git/91ec978b0649417ad3da8390e7a515baec723b1b/gen/version.in <<'EOF'
    pub const SUBSTRAIT_MAJOR_VERSION: u32 = 0;
    pub const SUBSTRAIT_MINOR_VERSION: u32 = 85;
    pub const SUBSTRAIT_PATCH_VERSION: u32 = 0;
    pub const SUBSTRAIT_GIT_SHA: &str = "";
    pub const SUBSTRAIT_GIT_DESCRIBE: &str = "";
    pub const SUBSTRAIT_GIT_DEPTH: u32 = 0;
    pub const SUBSTRAIT_GIT_DIRTY: bool = false;
    pub const SUBSTRAIT_0_85_0: () = ();
    EOF
  '';

  postPatch = ''
    ln -s $dashboard src/servers/dashboard/dist
  '';

  cargoBuildFlags = [ "--bin" "greptime" ];

  # Tests are currently still flaky - don't run them by default.
  doCheck = false;

  preCheck = ''
    # Without this tests fails with
    # Client::new(): reqwest::Error { kind: Builder, source: General("No CA certificates were loaded from the system") }
    export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"

    cargoTestFlags="--build-jobs ''${NIX_BUILD_CORES:-1} $cargoTestFlags"
  '';
  # Plain "cargo test" fails in common-query prelude::tests
  useNextest = true;
  # Match the default cargo-nextest arguments from Makefile
  cargoCheckFeatures = [
    "pg_kvbackend"
    "mysql_kvbackend"
  ];
  cargoTestFlags = [
    "--retries" "3"
  ];
  # Parallel tests will use conflicting binds.
  dontUseCargoParallelTests = true;

  buildFeatures = [
    "dashboard"
  ] ++ lib.optional withEnterprise "enterprise";

  meta = {
    description = "The open-source Observability 2.0 database";
    mainProgram = "greptime";
    homepage = "https://greptime.com/";
    license = if withEnterprise then lib.licenses.unfree else lib.licenses.asl20;
    maintainers = [ lib.maintainers.quentin ];
  };

  passthru.tests.default = testers.runNixOSTest {
    imports = [
      ./test.nix
    ];
    defaults = {
      imports = [ ../../modules/greptimedb.nix ];
      services.greptimedb.package = finalAttrs.finalPackage;
    };
  };
})
