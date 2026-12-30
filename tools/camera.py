#!/usr/bin/env python3
"""Waits until the set of apps using a camera changes, prints it as JSON, and exits.

usage: camera.py '<last printed JSON>'
Sleeps on inotify, so it costs nothing while waiting. Only this user's processes can be seen.
"""
import ctypes, glob, json, os, select, struct, sys

IN_CLOSE_WRITE, IN_CLOSE_NOWRITE, IN_OPEN, IN_CREATE, IN_DELETE = 0x08, 0x10, 0x20, 0x100, 0x200
BACKGROUND = {"wireplumber"}  # opens cameras to list them


def apps():
    names = set()
    for link in glob.glob("/proc/[0-9]*/fd/*"):
        try:
            if os.readlink(link).startswith("/dev/video"):
                with open(link.split("/fd/")[0] + "/comm") as f:
                    names.add(f.read().strip())
        except OSError:
            continue  # gone already, or not ours
    return json.dumps(sorted(names - BACKGROUND))


def main():
    last = sys.argv[1] if len(sys.argv) > 1 else "[]"
    parent = os.getppid()
    libc = ctypes.CDLL(None, use_errno=True)
    fd = libc.inotify_init1(os.O_NONBLOCK | os.O_CLOEXEC)
    if fd < 0:
        sys.exit("inotify is not available")
    libc.inotify_add_watch(fd, b"/dev", IN_CREATE | IN_DELETE)
    watched = set()
    while True:
        cameras = set(glob.glob("/dev/video*"))
        for path in cameras - watched:
            libc.inotify_add_watch(fd, path.encode(), IN_OPEN | IN_CLOSE_WRITE | IN_CLOSE_NOWRITE)
        watched = cameras
        now = apps() if cameras else "[]"
        if now != last:
            print(now)
            return
        while not select.select([fd], [], [], 60)[0]:
            if os.getppid() != parent:
                return  # the panel is gone
        # Let short probes finish, then read everything that queued up.
        select.select([], [], [], 0.4)
        try:
            while os.read(fd, 65536):
                pass
        except BlockingIOError:
            pass


main()
