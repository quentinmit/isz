{
  lib,
  fetchFromGitHub,
  buildHomeAssistantComponent,
}:
let
  owner = "kbaker827";
  version = "1.31.1";
in buildHomeAssistantComponent {
  inherit owner version;
  domain = "snapmaker_u1";

  src = fetchFromGitHub {
    inherit owner;
    repo = "ha-snapmaker-u1";
    tag = "v${version}";
    hash = "sha256-VmDyxWUZJfCQ1M9S9BwzL+sQVd2iJX0dl5h2PL4bvCI=";
  };

  meta = with lib; {
    changelog = "https://github.com/kbaker827/ha-snapmaker-u1/releases/tag/v${version}";
    description = "Home Assistant custom integration for Snapmaker U1 3D printer";
    homepage = "https://github.com/kbaker827/ha-snapmaker-u1";
    license = licenses.mit;
    maintainers = with maintainers; [ quentin ];
  };
}
