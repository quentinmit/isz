{
  buildGoModule
}:

buildGoModule {
  name = "pwrgate-logger";

  src = builtins.path { path = ./.; name = "pwrgate-logger"; };

  vendorHash = "sha256-z8rlN1wKLyf2yZ0cbMvxnSDaHq4nvDQ0d6gBWmYRQY0=";

  meta.mainProgram = "pwrgate-logger";
}
