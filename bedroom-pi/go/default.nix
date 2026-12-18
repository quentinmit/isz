{ buildGoModule
, stdenv
, lib
}:

buildGoModule rec {
  name = "bedroom-go";

  src = builtins.path { path = ./.; name = "bedroom-go"; };

  vendorHash = "sha256-mtJSxsj2PrUAYA92RaFBUOMxyqmrpGqgaZMJsiXBQoM=";
}
