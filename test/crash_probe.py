#!/usr/bin/env python3
"""CI 崩溃探针：确认 Guard 在栈溢出时写 dump 并以 70 退出。

用法：python3 test/crash_probe.py [expander2-hs 可执行文件]

编译 test/crash_probe.hs，在 EXPANDER_CRASH_DIR 下用 +RTS -K128K 触发栈溢出，
检查退出码 70 以及 expander2-crash-*.dump / .log。二进制参数只用于日志。
"""
import glob
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def main() -> int:
    exe_hint = sys.argv[1] if len(sys.argv) > 1 else "(not given)"
    ghc = os.environ.get("GHC") or shutil.which("ghc")
    if not ghc:
        print("crash probe: ghc not found", file=sys.stderr)
        return 2

    outdir = os.path.join(ROOT, ".crash-probe")
    probe = os.path.join(outdir, "crash-probe.exe" if os.name == "nt" else "crash-probe")
    os.makedirs(outdir, exist_ok=True)
    src = os.path.join(HERE, "crash_probe.hs")
    cmd = [ghc, "-O0", "-rtsopts", "-isrc", src, "-outputdir", outdir, "-o", probe]
    print("crash probe: compile ->", " ".join(cmd))
    r = subprocess.run(cmd, cwd=ROOT)
    if r.returncode != 0:
        print("crash probe: compile failed", file=sys.stderr)
        return 1

    crash_dir = os.environ.get("EXPANDER_CRASH_DIR")
    if not crash_dir:
        crash_dir = tempfile.mkdtemp(prefix="expander2-crash-")
    os.makedirs(crash_dir, exist_ok=True)
    env = dict(os.environ)
    env["EXPANDER_CRASH_DIR"] = crash_dir

    print("crash probe: run", probe, "+RTS -K128K", "crash_dir=", crash_dir)
    p = subprocess.run([probe, "+RTS", "-K128K", "-RTS"], env=env,
                       capture_output=True, text=True, timeout=300)
    tail = (p.stdout + p.stderr)[-600:]
    print(tail)
    dumps = glob.glob(os.path.join(crash_dir, "expander2-crash-*.dump"))
    logs = glob.glob(os.path.join(crash_dir, "expander2-crash-*.log"))
    ok = p.returncode == 70 and bool(dumps) and bool(logs)
    if not ok:
        print(f"crash probe FAILED: rc={p.returncode} dumps={dumps} logs={logs}",
              file=sys.stderr)
        return 1
    print(f"crash probe OK: rc=70 dump={os.path.basename(dumps[0])} "
          f"log={os.path.basename(logs[0])} (binary={exe_hint})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
