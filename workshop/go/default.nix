{ buildGoModule
, stdenv
, lib
}:

buildGoModule rec {
  name = "workshop-go";

  src = builtins.path { path = ./.; name = "workshop-go"; };

  vendorHash = "sha256-epCjjVORAsQykEv7eFcuoUOyZjynu5n6t/9cTMC8MU8=";
}
