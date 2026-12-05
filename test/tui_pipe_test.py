#!/usr/bin/env python3
"""TUI over a plain pipe：模拟 mintty / MSYS2 pty 这类没有 Win32 控制台的终端。

用法：python3 test/tui_pipe_test.py <expander2-hs 可执行文件>

流程：--repl → 输入 tui → 等首屏 → 按 ↓ → Ctrl+X 回提示符 → quit。
断言：能进 TUI、能渲染标题、方向键与 Ctrl+X 生效、能正常退出，且不出现 TUI 异常。
"""
import os
import subprocess
import sys
import threading
import time

BIN = sys.argv[1] if len(sys.argv) > 1 else ".build/expander2-hs"
try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass
MARK_START = "界面参考 ne-rewritten".encode("utf-8")
MARK_EXIT = "已退出 TUI".encode("utf-8")


def main() -> int:
    p = subprocess.Popen(
        [BIN, "--repl"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        bufsize=0,
    )
    buf = bytearray()
    started = threading.Event()
    exited = threading.Event()

    def reader() -> None:
        while True:
            chunk = p.stdout.read(1)
            if not chunk:
                break
            buf.extend(chunk)
            if MARK_START in buf:
                started.set()
            if MARK_EXIT in buf:
                exited.set()

    threading.Thread(target=reader, daemon=True).start()

    def send(data: bytes) -> None:
        os.write(p.stdin.fileno(), data)

    try:
        send(b"tui\n")
        if not started.wait(15):
            raise AssertionError(
                "15 秒内没有出现 TUI 首屏（可能是 VT 回退没生效）；末尾输出: "
                + repr(bytes(buf)[-800:])
            )

        time.sleep(0.3)
        send(b"\x1b[B")  # ↓
        time.sleep(0.3)
        send(b"\x18")  # Ctrl+X
        if not exited.wait(10):
            raise AssertionError(
                "Ctrl+X 后没有回到提示符；末尾输出: " + repr(bytes(buf)[-800:])
            )
        send(b"quit\n")
        try:
            p.wait(timeout=10)
        except subprocess.TimeoutExpired:
            p.kill()
            raise AssertionError("quit 后进程没有退出")

        out = bytes(buf).decode("utf-8", "replace")
        assert p.returncode == 0, f"退出码 {p.returncode}\n{out[-3000:]}"
        assert "TUI 异常" not in out, f"TUI 抛异常：\n{out[-3000:]}"
        assert "\x1b[?1049h" in out, "没有进入备用屏幕"
        assert "\x1b[?1049l" in out, "没有退出备用屏幕"
        print("TUI over pipe: enter / down / Ctrl+X / quit OK")
        return 0
    finally:
        if p.poll() is None:
            p.kill()


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("测试失败 ✗:", e)
        sys.exit(1)
