/* Freestanding 32-bit test init. Only the VM runs this program. */
#include <nolibc.h>
#include <linux/reboot.h>

static int show_file(const char *path)
{
    char buffer[1024];
    int fd = open(path, O_RDONLY);
    if (fd < 0)
        return -1;

    ssize_t n;
    while ((n = read(fd, buffer, sizeof(buffer))) > 0) {
        if (write(STDOUT_FILENO, buffer, n) != n)
            return -1;
    }
    close(fd);
    return n;
}

int main(void)
{
    struct utsname kernel;
    if (uname(&kernel) || mount("proc", "/proc", "proc", 0, NULL)) {
        perror("guest setup");
        return 1;
    }
    printf("Running kernel %s\n", kernel.release);
    if (show_file("/proc/cpuinfo") || show_file("/proc/meminfo")) {
        perror("guest information");
        return 1;
    }

    /* Load a real driver from this build without requiring a network card. */
    int fd = open("/dummy.ko", O_RDONLY);
    if (fd < 0 || syscall(__NR_finit_module, fd, "", 0)) {
        perror("loading dummy.ko");
        return 1;
    }
    close(fd);
    puts("Libretto module loaded");
    reboot(LINUX_REBOOT_CMD_RESTART);
    perror("reboot");
    return 1;
}
