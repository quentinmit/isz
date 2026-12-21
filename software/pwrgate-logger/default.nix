{
  buildGoModule
}:

buildGoModule {
  name = "pwrgate-logger";

  src = builtins.path { path = ./.; name = "pwrgate-logger"; };

  vendorHash = "sha256-alT+4St+wf+cuZH/OH6751ho5Ti2GdcKcTftkLrc+Ks=";

  meta.mainProgram = "pwrgate-logger";
}
