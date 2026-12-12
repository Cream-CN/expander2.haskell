#!/usr/bin/env python3
"""互译器 golden 自检：逐条跑 CLI，逐字节比对。

用例格式（test/translator/cases/<translator-id>.txt）：

    # 注释行、空行忽略
    <input>\t<expected>

约定：
  * input 与 expected 均不得含制表符与裸换行（表达式都是一行文本）；
  * expected 为空串时写一个空字段（行尾就是一个制表符）；
  * 比较时只去掉 CLI stdout 的最后一个行尾换行，其余逐字节比较。

用法：
    python3 test/translator/run.py --bin .build/expander2-hs
    python3 test/translator/run.py --bin .build/expander2-hs --only btbms-to-omn
"""
import argparse
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def load(path):
    cases = []
    with open(path, encoding="utf-8") as f:
        for lineno, raw in enumerate(f, 1):
            line = raw.rstrip("\n")
            if not line or line.lstrip().startswith("#"):
                continue
            if "\t" not in line:
                raise SystemExit(f"{path}:{lineno}: 缺少制表符分隔")
            src, dst = line.split("\t", 1)
            cases.append((lineno, src, dst))
    return cases


def run(bin_path, tid, src, timeout):
    try:
        p = subprocess.run(
            [bin_path, "--translate", tid],
            input=src.encode("utf-8"),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=timeout,
        )
    except subprocess.TimeoutExpired:
        return None, "", f"timed out after {timeout:g}s"
    out = p.stdout.decode("utf-8", errors="replace")
    # Windows 上 GHC 的 stdout 是文本模式，行尾是 CRLF；先剥 CRLF 再剥 LF。
    if out.endswith("\r\n"):
        out = out[:-2]
    elif out.endswith("\n"):
        out = out[:-1]
    return p.returncode, out, p.stderr.decode("utf-8", errors="replace")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", default=os.path.join(HERE, "..", "..", ".build", "expander2-hs"))
    ap.add_argument("--only", default=None)
    ap.add_argument("--timeout", type=float, default=5.0, help="seconds allowed per subprocess")
    args = ap.parse_args()
    if not 0 < args.timeout < float("inf"):
        ap.error("--timeout must be positive and finite")

    cases_dir = os.path.join(HERE, "cases")
    files = sorted(f for f in os.listdir(cases_dir) if f.endswith(".txt"))
    if args.only:
        files = [f for f in files if f[:-4] == args.only]
        if not files:
            raise SystemExit(f"没有 --only {args.only} 的用例文件")

    total = bad = 0
    for fname in files:
        tid = fname[:-4]
        n = 0
        for lineno, src, dst in load(os.path.join(cases_dir, fname)):
            total += 1
            n += 1
            rc, out, err = run(args.bin, tid, src, args.timeout)
            if rc != 0 or out != dst:
                bad += 1
                print(f"FAIL {tid}:{lineno}\n  in : {src!r}\n  exp: {dst!r}\n  got: {out!r} (rc={rc}) {err.strip()}")
        print(f"{tid}: {n} cases")
    print(f"\n{total - bad}/{total} passed")
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
