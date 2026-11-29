{
  lib,
  buildPythonApplication,
  fetchFromGitHub,
  setuptools,
  flask,
  paho-mqtt,
  pytestCheckHook,
  pytest-asyncio,
}:
buildPythonApplication (finalAttrs: {
  pname = "rdc-proxy";
  version = "0.4.4-unstable-2026-05-26";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "andrewroydshayes";
    repo = "rdc-proxy";
    rev = "2609238e689f0fc60787c7554ebb60cc14ccb890";
    hash = "sha256-3lDdGacGFCAqfCQSPZrF65AqhumeUi/QmzhMLPFCG8I=";
  };

  build-system = [
    setuptools
  ];

  dependencies = [
    flask
    paho-mqtt
  ];

  pythonImportsCheck = [
    "rdc_proxy"
  ];

  nativeCheckInputs = [
    pytestCheckHook
    pytest-asyncio
  ];

  meta = {
    description = "Transparent TCP proxy for the Kohler RDC2 generator controller";
    homepage = "https://github.com/andrewroydshayes/rdc-proxy";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.quentin ];
    mainProgram = "rdc-proxy";
  };
})
