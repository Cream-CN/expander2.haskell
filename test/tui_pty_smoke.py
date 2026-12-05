#!/usr/bin/env python3
"""跨平台 pty 冒烟：进入 TUI、确认整屏重绘、Ctrl+X 回到提示符、quit。

Linux 上仍由 tui_pty_test.py 跑完整 kitty 键盘/导航套件；macOS 的 CI 先跑这一条，
确认 POSIX termios + pty 这条原生路径能真正起 TUI，而不是只验证管道 VT 回退。

用法：python3 test/tui_pty_smoke.py .build/expander2-hs
"""
import errno
import fcntl
import os
import pty
import select
import struct
import sys
import termios
import time

BIN = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".build/expander2-hs")
ROWS, COLS = 34, 110


def read_until(fd, buf, needle, timeout=30.0):
    deadline = time.time() + timeout
    while needle not in buf.decode("utf-8", "replace"):
        if time.time() > deadline:
            tail = buf.decode("utf-8", "replace")[-1600:]
            raise TimeoutError(f"等待 {needle!r} 超时；当前输出：\n{tail}")
        r, _, _ = select.select([fd], [], [], 0.2)
        if not r:
            continue
        try:
            data = os.read(fd, 65536)
        except OSError as e:
            if e.errno == errno.EIO:
                break
            raise
        if not data:
            break
        buf += data
    text = buf.decode("utf-8", "replace")
    if needle not in text:
        raise RuntimeError(f"未等到 {needle!r}；当前输出：\n{text[-1600:]}")
    return buf


def main():
    pid, fd = pty.fork()
    if pid == 0:
        os.environ["TERM"] = "xterm-kitty"
        os.environ.setdefault("LANG", "en_US.UTF-8")
        os.execv(BIN, [BIN])

    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))
    buf = b""
    try:
        buf = read_until(fd, buf, "expander2-hs>")
        os.write(fd, b"tui\r")
        buf = read_until(fd, buf, "Notation Explorer Rewritten")
        buf = read_until(fd, buf, "说明:")
        print("pty: TUI 已进入")
        os.write(fd, b"\x18")  # Ctrl+X
        buf = read_until(fd, buf, "已退出 TUI")
        buf = read_until(fd, buf, "expander2-hs>")
        os.write(fd, b"quit\r")
        print("pty smoke OK: enter / Ctrl+X / quit")
        return 0
    finally:
        try:
            os.close(fd)
        except OSError:
            pass
        try:
            os.waitpid(pid, 0)
        except ChildProcessError:
            pass


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (TimeoutError, RuntimeError) as e:
        print(f"pty smoke FAILED: {e}", file=sys.stderr)
        sys.exit(1)
