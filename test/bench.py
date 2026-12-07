#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""性能基准：对比两个 expander2-hs 二进制的分配量、MUT/GC 时间与墙钟。

用法:
    python3 test/bench.py <binary> --set prss|upms|agg --reps 3 --json out.json

所有测量串行执行；每个用例先跑一次预热丢弃，再取 reps 次的中位数。
RTS 统计通过 GHCRTS=-s 打开（二进制以 -rtsopts 编译）。
"""
import argparse
import json
import os
import re
import statistics
import subprocess
import sys
import time

R_ALLOC = re.compile(r"([\d,]+) bytes allocated in the heap")
R_RES = re.compile(r"([\d,]+) bytes maximum residency")
R_MUT = re.compile(r"MUT\s+time\s+([\d.]+)s")
R_GC = re.compile(r"GC\s+time\s+([\d.]+)s")
R_TOT = re.compile(r"Total\s+time\s+([\d.]+)s")

HERE = os.path.dirname(os.path.abspath(__file__))
CORPUS = os.path.join(HERE, "corpus")


def _num(s):
    return int(s.replace(",", ""))


def parse_stats(stderr, wall):
    d = {"wall": wall, "alloc": None, "res": None, "mut": None, "gc": None, "total": None}
    m = R_ALLOC.search(stderr)
    if m:
        d["alloc"] = _num(m.group(1))
    m = R_RES.search(stderr)
    if m:
        d["res"] = _num(m.group(1))
    m = R_MUT.search(stderr)
    if m:
        d["mut"] = float(m.group(1))
    m = R_GC.search(stderr)
    if m:
        d["gc"] = float(m.group(1))
    m = R_TOT.search(stderr)
    if m:
        d["total"] = float(m.group(1))
    return d


def run_cli(binary, ident, term, text, timeout):
    env = dict(os.environ, GHCRTS="-s")
    t0 = time.perf_counter()
    p = subprocess.run([binary, "--id", ident, "--term", str(term)],
                       input=text + "\n", capture_output=True, text=True,
                       timeout=timeout, env=env)
    wall = time.perf_counter() - t0
    d = parse_stats(p.stderr, wall)
    d["bytes_out"] = len(p.stdout)
    d["rc"] = p.returncode
    return d


def run_repl(binary, cmds, timeout):
    env = dict(os.environ, GHCRTS="-s")
    script = "\n".join(cmds + ["quit"]) + "\n"
    t0 = time.perf_counter()
    p = subprocess.run([binary, "--repl"], input=script, capture_output=True,
                       text=True, timeout=timeout, env=env)
    wall = time.perf_counter() - t0
    d = parse_stats(p.stderr, wall)
    d["bytes_out"] = len(p.stdout)
    d["rc"] = p.returncode
    return d


def median_of(runs):
    out = {}
    for k in ("wall", "alloc", "res", "mut", "gc", "total"):
        vals = [r[k] for r in runs if r.get(k) is not None]
        out[k] = statistics.median(vals) if vals else None
    out["bytes_out"] = runs[0].get("bytes_out")
    out["rc"] = runs[0].get("rc")
    return out


def bench(label, fn, reps):
    fn()  # 预热，丢弃
    runs = [fn() for _ in range(reps)]
    d = median_of(runs)
    d["label"] = label
    print("%-26s wall=%7.3fs  alloc=%10s  mut=%7.3fs  gc=%6.3fs  res=%9s  out=%d"
          % (label, d["wall"], d["alloc"], d["mut"] or 0, d["gc"] or 0,
             d["res"], d["bytes_out"] or 0), flush=True)
    return d


def upms_text(n):
    return "".join("(%d,%d)" % (i, i) for i in range(n))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("binary")
    ap.add_argument("--set", required=True)
    ap.add_argument("--reps", type=int, default=3)
    ap.add_argument("--json", default="")
    ap.add_argument("--timeout", type=int, default=600)
    args = ap.parse_args()
    binary = os.path.abspath(args.binary)
    res = []

    if args.set == "prss":
        for term in (1000, 2000, 4000, 8000, 16000, 32000):
            res.append(bench("prss term=%d" % term,
                             lambda t=term: run_cli(binary, "prss", t, "0,0,1,1", args.timeout),
                             args.reps))

    elif args.set == "upms":
        for n in (8, 16, 32, 64, 128):
            txt = upms_text(n)
            res.append(bench("upms cols=%d" % n,
                             lambda x=txt: run_cli(binary, "upms", 4, x, args.timeout),
                             args.reps))

    elif args.set == "agg":
        # 单进程 REPL 批量展开：摊掉启动开销，测的是纯计算
        plan = [("bms-v4", "bms.txt", 3), ("upms", "bms.txt", 3),
                ("bsm", "bmlike.txt", 4), ("cms", "bmlike.txt", 4),
                ("wmm", "bmlike.txt", 4), ("gms-gbms-full", "gms.txt", 3)]
        for ident, corpus, term in plan:
            lines = [l.rstrip("\n") for l in
                     open(os.path.join(CORPUS, corpus), encoding="utf-8") if l.strip()]
            cmds = ["expand %s %s %d" % (ident, ln, term) for ln in lines]
            res.append(bench("%s x%d" % (ident, len(lines)),
                             lambda c=cmds: run_repl(binary, c, args.timeout),
                             args.reps))

    else:
        sys.exit("未知 set: " + args.set)

    if args.json:
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump({"binary": binary, "set": args.set, "cases": res}, f,
                      ensure_ascii=False, indent=1)
        print("-> " + args.json)


if __name__ == "__main__":
    main()
