{
  isz.hydra.builder.enable = true;
  isz.hydra.builder.sopsFile = ./shared-secrets.yaml;
  systemd.services.hydra-builder.environment.RUST_LOG = "debug";
}
