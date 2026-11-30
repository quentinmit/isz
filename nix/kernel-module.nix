{
  modulePath,

  stdenv,
  kernel,
  kernelModuleMakeFlags,
  lib,
}:

stdenv.mkDerivation {
  pname = lib.strings.sanitizeDerivationName "kernel-module-${modulePath}";
  inherit (kernel) src version postPatch;

  nativeBuildInputs = kernel.moduleBuildDependencies;

  kernel_dev = kernel.dev;
  BUILT_KERNEL = "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build";

  preBuild = ''
    cp $BUILT_KERNEL/Module.symvers .
    cp $BUILT_KERNEL/.config        .
    cp $kernel_dev/vmlinux          .
  '';

  makeFlags = [
    "M=${modulePath}"
    "INSTALL_MOD_PATH=${placeholder "out"}"
    "INSTALL_MOD_DIR=updates"
  ] ++ kernelModuleMakeFlags;

  installTargets = [ "modules_install" ];

  meta = {
    description = "${modulePath} kernel module";
    inherit (kernel.meta) license;
  };
}
