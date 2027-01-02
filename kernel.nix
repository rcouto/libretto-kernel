{
  lib,
  buildLinux,
  fetchurl,
  pin,
}:
let
  inherit (pin) version sha256;
  major = lib.versions.major version;
in
buildLinux {
  inherit version;
  src = fetchurl {
    url = "https://cdn.kernel.org/pub/linux/kernel/v${major}.x/linux-${version}.tar.xz";
    inherit sha256;
  };

  # Kbuild can generate 32-bit x86 with the normal x86_64 compiler. Pass
  # ARCH to both the configuration generator and the final build.
  kernelArch = "i386";
  extraMakeFlags = [ "ARCH=i386" ];
  defconfig = "tinyconfig";
  enableCommonConfig = false;
  autoModules = false;
  ignoreConfigErrors = false;
  structuredExtraConfig = with lib.kernel; {
    M586MMX = yes;
    # A non-relocatable kernel defaults to 16 MiB. Keep more headroom
    # for decompression and the initial RAM disk on 32 MiB guests.
    PHYSICAL_START = freeform "0x200000";
    HZ_100 = yes;
    BASE_SMALL = yes;
    KERNEL_GZIP = yes;
    PRINTK = yes;
    TTY = yes;
    SERIAL_8250 = yes;
    SERIAL_8250_CONSOLE = yes;
    BINFMT_ELF = yes;
    BINFMT_SCRIPT = yes;
    BLK_DEV_INITRD = yes;
    RD_GZIP = yes;
    PROC_FS = yes;
    SYSFS = yes;
    TMPFS = yes;
    SHMEM = yes;
    DEVTMPFS = yes;
    DEVTMPFS_MOUNT = yes;
    UNIX98_PTYS = yes;
    MULTIUSER = yes;
    SYSVIPC = yes;
    COMPAT_32BIT_TIME = yes;
    ADVISE_SYSCALLS = yes;
    FUTEX = yes;
    POSIX_TIMERS = yes;
    EPOLL = yes;
    FILE_LOCKING = yes;
    INOTIFY_USER = yes;
    SIGNALFD = yes;
    TIMERFD = yes;
    EVENTFD = yes;

    # Match the Nixpkgs builder's per-module certificate generation.
    FW_LOADER = yes;
    MODULES = yes;
    MODULE_UNLOAD = yes;
    MODULE_SIG = yes;
    MODULE_SIG_ALL = yes;
    MODULE_SIG_KEY = freeform "";

    PCI = yes;
    BLOCK = yes;
    SWAP = yes;
    SCSI = yes;
    BLK_DEV_SD = yes;
    ATA = yes;
    ATA_SFF = yes;
    ATA_BMDMA = yes;
    ATA_PIIX = yes;
    PATA_LEGACY = yes;
    PATA_OLDPIIX = yes;
    EXT4_FS = yes;

    VT = yes;
    VT_CONSOLE = yes;
    VGA_CONSOLE = yes;
    INPUT = yes;
    INPUT_EVDEV = yes;
    INPUT_KEYBOARD = yes;
    KEYBOARD_ATKBD = yes;
    INPUT_MOUSE = yes;
    MOUSE_PS2 = yes;
    SERIO_I8042 = yes;
    FB = yes;
    FB_DEVICE = yes;
    # Give the compositor and console a single owner of the VBE aperture.
    DRM = yes;
    DRM_VESADRM = yes;
    DRM_FBDEV_EMULATION = yes;
    FRAMEBUFFER_CONSOLE = yes;
    FB_NEOMAGIC = module;

    NET = yes;
    UNIX = yes;
    INET = yes;
    PACKET = yes;
    NETDEVICES = yes;
    NET_CORE = yes;
    DUMMY = module;
    PCCARD = yes;
    CARDBUS = yes;
    PCMCIA = module;
    YENTA = module;
    YENTA_TOSHIBA = yes;
    ETHERNET = yes;
    NET_VENDOR_8390 = yes;
    PCMCIA_PCNET = module;
  };
}
