{
  buildGoModule
}:

buildGoModule {
  name = "cellmapper-export";

  src = builtins.path { path = ./.; name = "cellmapper-export"; };

  vendorHash = "sha256-6AnC+TnyUufmwN/tKQ9C8JfBXKtHVTkj2sIZQskXzOE=";
}
