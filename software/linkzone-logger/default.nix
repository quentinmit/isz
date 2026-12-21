{
  buildGoModule
}:

buildGoModule {
  name = "linkzone-logger";

  src = builtins.path { path = ./.; name = "linkzone-logger"; };

  vendorHash = "sha256-YRIBlUcaG+MGUQJuOKNmhQex5tsS7X5fpcKV/+ZrYSg=";

  meta.mainProgram = "linkzone-logger";
}
