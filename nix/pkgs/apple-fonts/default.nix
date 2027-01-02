{ callPackage
, fetchurl
}:
{
  SF-Pro = callPackage ./mk-font-package.nix {
    name = "SF-Pro";
    src = fetchurl {
      url = "https://devimages-cdn.apple.com/design/resources/download/SF-Pro.dmg";
      hash = "sha256-W5FliCV8KIw7PISpE96NUmipbppqCYofjZFgQodGBcY=";
    };
  };
  SF-Mono = callPackage ./mk-font-package.nix {
    name = "SF-Mono";
    src = fetchurl {
      url = "https://devimages-cdn.apple.com/design/resources/download/SF-Mono.dmg";
      hash = "sha256-bUoLeOOqzQb5E/ZCzq0cfbSvNO1IhW1xcaLgtV2aeUU=";
    };
  };
  SF-Compact = callPackage ./mk-font-package.nix {
    name = "SF-Compact";
    src = fetchurl {
      url = "https://devimages-cdn.apple.com/design/resources/download/SF-Compact.dmg";
      hash = "sha256-R2AE8EJpRIDKRlar5JNrJ1mOPVhCYViiCWGSeiIRutI=";
    };
  };
  NY = callPackage ./mk-font-package.nix {
    name = "NY";
    src = fetchurl {
      url = "https://devimages-cdn.apple.com/design/resources/download/NY.dmg";
      hash = "sha256-HC7ttFJswPMm+Lfql49aQzdWR2osjFYHJTdgjtuI+PQ=";
    };
  };
}
