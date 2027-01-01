{ pkgs, kernel }:
let
  release = kernel.modDirVersion;
  # Build a test program with the matching kernel's freestanding C headers.
  # No target libc, cross compiler bootstrap or external guest image is needed.
  init =
    pkgs.runCommandCC "pentium-mmx-test-init"
      {
        nativeBuildInputs = [ pkgs.xz ];
        allowedReferences = [ ];
      }
      ''
        tar -xf ${kernel.src} --strip-components=3 --wildcards 'linux-*/tools/include/nolibc'
        cp ${./init.c} init.c
        ${pkgs.stdenv.cc.cc}/bin/gcc -m32 -march=pentium-mmx -Os -s -ffreestanding \
          -nostdlib -static -fno-pie -no-pie -fno-stack-protector \
          -I nolibc -isystem ${pkgs.linuxHeaders}/include init.c -o "$out"
      '';

  driver = pkgs.runCommand "dummy.ko" { allowedReferences = [ ]; } ''
    cp ${kernel.modules}/lib/modules/${release}/kernel/drivers/net/dummy.ko "$out"
  '';

  ramdisk = pkgs.makeInitrd {
    compressor = "cat";
    contents = [
      {
        object = init;
        symlink = "/init";
      }
      {
        object = driver;
        symlink = "/dummy.ko";
      }
    ];
  };
in
pkgs.runCommand "libretto-boot"
  {
    nativeBuildInputs = [
      pkgs.qemu_kvm
      pkgs.binutils
    ];
    passthru = {
      inherit init ramdisk;
      exportRoots = {
        image = kernel.outPath;
        modules = kernel.modules.outPath;
        config = kernel.configfile.outPath;
        boot = ramdisk.outPath;
      };
    };
  }
  ''
    bash ${./boot.sh} ${kernel} ${kernel.dev} ${kernel.modules} ${release} ${ramdisk}/initrd "$out"
  ''
