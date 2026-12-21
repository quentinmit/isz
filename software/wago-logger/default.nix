{
  buildGoModule
}:

buildGoModule rec {
  name = "wago-logger";

  src = builtins.path { path = ./.; name = "wago-logger"; };

  vendorHash = "sha256-mtJSxsj2PrUAYA92RaFBUOMxyqmrpGqgaZMJsiXBQoM=";

  meta.mainProgram = "wago-logger";
}
