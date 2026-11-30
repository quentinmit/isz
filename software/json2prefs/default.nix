{
  jre,
  maven,
  makeWrapper,
}:
maven.buildMavenPackage {
  pname = "json2prefs";
  version = "1.0-SNAPSHOT";

  src = ./.;

  mvnHash = "sha256-/DDO7YtQligE3E3pH5K/Yil+QdxJEfBLZswFJYfuKbY=";

  nativeBuildInputs = [
    makeWrapper
  ];

  installPhase = ''
    mkdir -p $out/bin $out/share/json2prefs
    install -Dm644 target/json2prefs.jar $out/share/json2prefs
    makeWrapper ${jre}/bin/java $out/bin/json2prefs \
      --add-flags "-jar $out/share/json2prefs/json2prefs.jar"
  '';
}
