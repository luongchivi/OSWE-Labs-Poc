#!/usr/bin/env python
"""
Run the genuine startApplicationsManager.sh inside a pseudo-terminal and
answer the product's first-run prompts.

ManageEngine 12.9 (2016) asks for a shell EULA, then Java repeats an EULA
pager and a registration menu. The code uses System.in.skip(available()), so
preloading many lines of stdin does not work. This driver waits for each
prompt and writes exactly one answer. It works with CentOS 7's Python 2.7.
"""
from __future__ import print_function

import os
import pty
import select
import sys
import time


APP_HOME = "/opt/ME/AppManager12"
LOG_PATH = APP_HOME + "/logs/console-driver.log"


def send(fd, data):
    try:
        os.write(fd, data)
    except OSError:
        pass


def main():
    os.chdir(APP_HOME)
    logf = open(LOG_PATH, "wb")
    pid, fd = pty.fork()
    if pid == 0:
        os.environ["TERM"] = "dumb"
        os.execv("/bin/sh", ["sh", "startApplicationsManager.sh"])

    buf = b""
    while True:
        ready, _, _ = select.select([fd], [], [], 1.0)
        if not ready:
            continue
        try:
            data = os.read(fd, 4096)
        except OSError:
            break
        if not data:
            break

        logf.write(data)
        logf.flush()
        sys.stdout.write(data)
        sys.stdout.flush()
        buf += data
        if len(buf) > 131072:
            buf = buf[-65536:]

        marker = b"Press Enter to continue..."
        idx = buf.find(marker)
        if idx >= 0:
            buf = buf[idx + len(marker):]
            send(fd, b"\n")
            time.sleep(0.25)
            continue

        marker = b"Do you accept the LICENSE AGREEMENT"
        idx = buf.find(marker)
        if idx >= 0:
            buf = buf[idx + len(marker):]
            send(fd, b"y\n")
            time.sleep(0.25)
            continue

        marker = b"Choose an Option ::"
        idx = buf.find(marker)
        if idx >= 0:
            before = buf[max(0, idx - 800):idx]
            if b"Press f to start" in before:
                answer = b"f\n"
            elif b"Press t to start" in before:
                answer = b"t\n"
            else:
                answer = b"t\n"
            buf = buf[idx + len(marker):]
            send(fd, answer)
            time.sleep(0.25)
            continue

    try:
        _, status = os.waitpid(pid, 0)
        return status
    except OSError:
        return 0


if __name__ == "__main__":
    sys.exit(main())
