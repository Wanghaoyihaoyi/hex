// One private full-duplex channel per MLX worker. Only the live loop owns the handle.
// No shell, listener, transcript in argv, inherited credentials or output files.
#import <Foundation/Foundation.h>
#include "hex_host.h"
#include <errno.h>
#include <fcntl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <unistd.h>

@interface HXPolish : NSObject {
@public
    NSTask *task;
    int fd;
    size_t used;
    uint8_t response[2048];
}
@end

@implementation HXPolish
- (void)dealloc {
    close(fd);
    if (task.running) [task terminate];
}
@end

static BOOL private_path(NSString *path, BOOL directory) {
    struct stat st;
    return lstat(path.fileSystemRepresentation, &st) == 0 && st.st_uid == getuid()
        && !(st.st_mode & 0022) && (directory ? S_ISDIR(st.st_mode) : S_ISREG(st.st_mode));
}

uint64_t hex_mac_polish_open(void) {
    @autoreleasepool {
        NSString *ident = NSBundle.mainBundle.bundleIdentifier;
        BOOL release = [ident isEqualToString:@"anomaly.hex"] || [ident isEqualToString:@"com.kitlangton.blood-hex"];
        NSString *root = [NSHomeDirectory() stringByAppendingPathComponent:release ? @".blood-hex" : @".blood-hex-dev"];
        NSString *dir = [root stringByAppendingPathComponent:@"polish"];
        NSString *script = [dir stringByAppendingPathComponent:@"worker.py"];
        NSString *venv = [dir stringByAppendingPathComponent:@"venv"];
        NSString *bin = [venv stringByAppendingPathComponent:@"bin"];
        NSString *python = [bin stringByAppendingPathComponent:@"python"];
        if (!private_path(root, YES) || !private_path(dir, YES) || !private_path(script, NO)
            || !private_path(venv, YES) || !private_path(bin, YES)
            || ![NSFileManager.defaultManager isExecutableFileAtPath:python]) return 0;

        int pair[2];
        if (socketpair(AF_UNIX, SOCK_STREAM, 0, pair) != 0) return 0;
        HXPolish *p = [HXPolish new];
        p->fd = pair[0];
        NSFileHandle *child = [[NSFileHandle alloc] initWithFileDescriptor:pair[1] closeOnDealloc:YES];
        int yes = 1;
        if (fcntl(p->fd, F_SETFD, FD_CLOEXEC) < 0 || fcntl(p->fd, F_SETFL, O_NONBLOCK) < 0
            || setsockopt(p->fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof(yes)) != 0) return 0;
        NSTask *task = [NSTask new];
        task.executableURL = [NSURL fileURLWithPath:python];
        task.currentDirectoryURL = [NSURL fileURLWithPath:dir];
        task.arguments = @[@"-I", @"-B", script];
        task.environment = @{@"HOME": NSHomeDirectory(), @"PATH": @"/usr/bin:/bin", @"TMPDIR": NSTemporaryDirectory()};
        task.standardInput = child;
        task.standardOutput = NSFileHandle.fileHandleWithNullDevice;
        task.standardError = NSFileHandle.fileHandleWithNullDevice;
        if (![task launchAndReturnError:nil]) return 0;
        [child closeFile];
        p->task = task;
        return (uint64_t)(uintptr_t)(__bridge_retained void *)p;
    }
}

uint64_t hex_mac_polish_submit(uint64_t handle, const uint8_t *text, uint64_t n) {
    HXPolish *p = (__bridge HXPolish *)(void *)(uintptr_t)handle;
    if (!p || !text || n == 0 || n > 1024 || memchr(text, '\n', n) || !p->task.running) return 0;
    uint8_t line[1025];
    memcpy(line, text, n);
    line[n] = '\n';
    return send(p->fd, line, n + 1, 0) == (ssize_t)n + 1;
}

// Zero means pending, UINT64_MAX means discard this channel.
uint64_t hex_mac_polish_poll(uint64_t handle, uint8_t *out, uint64_t cap) {
    HXPolish *p = (__bridge HXPolish *)(void *)(uintptr_t)handle;
    if (!p || !out) return UINT64_MAX;
    ssize_t n = recv(p->fd, p->response + p->used, sizeof(p->response) - p->used, 0);
    if (n < 0 && (errno == EAGAIN || errno == EINTR)) return 0;
    if (n <= 0) return UINT64_MAX;
    p->used += n;
    uint8_t *end = memchr(p->response, '\n', p->used);
    if (!end) return p->used == sizeof(p->response) ? UINT64_MAX : 0;
    if (p->used < 2 || p->used - 1 > cap || end != p->response + p->used - 1) return UINT64_MAX;
    size_t len = p->used - 1;
    memcpy(out, p->response, len);
    memset_s(p->response, sizeof(p->response), 0, p->used);
    p->used = 0;
    return len;
}

uint64_t hex_mac_polish_close(uint64_t handle) {
    if (handle) CFBridgingRelease((void *)(uintptr_t)handle);
    return 1;
}
