#!/usr/bin/env python3
"""BTBMS / ωMN / ω-Y 三向互译器随机差分 + 往返校验。

对照口径：

  * 参考实现（Python ``134258a.py``）为唯一裁判；Haskell CLI 逐字节比对。
  * 错误映射：参考 ``OutOfRange`` -> kRangeError；``ValueError`` / 解析失败 ->
    kParseError；参考实现自身崩溃（IndexError 等）或超时 -> 按 kRangeError 口径。
  * 任何 Haskell 侧非零退出、超时、stderr 输出都记为不一致。

用法：
    python3 test/translator/fuzz_btbms_omn.py [--bin .build-linux-b/expander2-hs] \
        [--trials 2000] [--seed 7]
"""
import argparse
import hashlib
import os
import random
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))

DEFAULT_REF = "/home/user/Doubao/chats/38457247070564354/work/ref/134258a.py"
FALLBACK_REF = "/home/user/.doubao/agent_mode/workspace/.sessions/38457247070564354/attachments/134258a.py"
REF_SHA256 = "bb7cf3ca51e6cd48b5fad390b944960f9a34a3a7c337c8e231091a2c63f218f8"

K_PARSE = "互译失败：无法解析输入"
K_RANGE = "互译失败：输入超出该互译器的适用范围"

TIDS = [
    "btbms-to-omn",
    "omn-to-btbms",
    "btbms-to-omega-y",
    "omega-y-to-btbms",
    "omega-y-to-omn",
    "omn-to-omega-y",
]

WORKER = r"""
import importlib.util, sys
ref_path = sys.argv[1]
spec = importlib.util.spec_from_file_location("btbms_ref", ref_path)
ref = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ref)
tid, src = sys.stdin.read().split("\t", 1)

def seq(s):
    return [int(x) for x in s.split(",") if x != ""]

def join(t):
    return ",".join(str(v) for v in t)

try:
    if tid == "btbms-to-omn":
        out = ref.btbms_to_omn(src)
    elif tid == "omn-to-btbms":
        out = ref.omn_to_btbms(src)
    elif tid == "omega-y-to-omn":
        out = ref.omega_y_to_omn(seq(src))
    elif tid == "omn-to-omega-y":
        out = join(ref.omn_to_omega_y(src))
    elif tid == "omega-y-to-btbms":
        out = ref.omega_y_to_btbms(seq(src))
    elif tid == "btbms-to-omega-y":
        out = join(ref.btbms_to_omega_y(src))
    else:
        raise ValueError("unknown tid")
    sys.stdout.write("OK\t" + out)
except ref.OutOfRange:
    sys.stdout.write("ERR\t" + %(RANGE)s)
except ValueError:
    sys.stdout.write("ERR\t" + %(PARSE)s)
except Exception:
    sys.stdout.write("ERR\t" + %(RANGE)s)
""" % {"RANGE": repr(K_RANGE), "PARSE": repr(K_PARSE)}


def resolve_ref():
    for path in [os.environ.get("PY_REF"), DEFAULT_REF, FALLBACK_REF]:
        if path and os.path.exists(path):
            with open(path, "rb") as f:
                digest = hashlib.sha256(f.read()).hexdigest()
            if digest != REF_SHA256:
                raise SystemExit(f"参考实现 sha256 不符：{path}")
            return path
    raise SystemExit("找不到可用的 Python 参考实现（可设置 PY_REF）")


def ref_call(ref_path, tid, src, timeout=3.0):
    try:
        p = subprocess.run(
            [sys.executable, "-c", WORKER, ref_path],
            input=(tid + "\t" + src).encode("utf-8"),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=timeout,
        )
    except subprocess.TimeoutExpired:
        return K_RANGE
    if p.returncode != 0:
        return K_RANGE
    out = p.stdout.decode("utf-8")
    if "\t" not in out:
        return K_RANGE
    _, value = out.split("\t", 1)
    return value


def hs_call(bin_path, tid, src, timeout=5.0):
    try:
        p = subprocess.run(
            [bin_path, "--translate", tid],
            input=src.encode("utf-8"),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=timeout,
        )
    except subprocess.TimeoutExpired:
        return 124, "<HANG>", "timeout"
    out = p.stdout.decode("utf-8")
    if out.endswith("\n"):
        out = out[:-1]
    return p.returncode, out, p.stderr.decode("utf-8")


def rand_bt(rng):
    n = rng.randint(1, 12)
    cols = []
    for j in range(n):
        if j == 0:
            cols.append("0")
        else:
            k = rng.randint(1, 2)
            cols.append(",".join(str(rng.randint(1, j)) for _ in range(k)))
    return "".join("(" + c + ")" for c in cols)


def rand_mn(rng):
    n = rng.randint(1, 12)
    cols = []
    for j in range(n):
        if j == 0:
            cols.append("")
        else:
            k = rng.randint(1, 2)
            parts = []
            for _ in range(k):
                sep = rng.randint(0, 1)
                parts.append("," * (sep + 1) + str(rng.randint(1, j)))
            cols.append("".join(parts))
    return "".join("(" + c + ")" for c in cols)


def rand_seq(rng):
    n = rng.randint(1, 8)
    return ",".join(str(rng.randint(1, 5)) for _ in range(n))


def hostile(rng):
    pool = [
        "(", "()(", "abc", "(9)", "(-1)", "(1)", "",
        "(" * 300, "()" * 500, "1" * 5000, "," * 200,
        "(0)(0)(0)(0)", "()()()()", "1,2,3,4,5",
    ]
    return rng.choice(pool)


def gen_src(rng, tid):
    roll = rng.random()
    if roll < 0.12:
        return hostile(rng)
    if tid in ("btbms-to-omn", "btbms-to-omega-y"):
        return rand_bt(rng)
    if tid in ("omn-to-btbms", "omn-to-omega-y"):
        return rand_mn(rng)
    return rand_seq(rng)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", default=os.path.join(REPO_ROOT, ".build-linux-b", "expander2-hs"))
    ap.add_argument("--trials", type=int, default=2000)
    ap.add_argument("--seed", type=int, default=7)
    args = ap.parse_args()

    ref_path = resolve_ref()
    rng = random.Random(args.seed)

    mism = 0
    crashes = 0
    hangs = 0
    ref_err = 0
    round_total = 0
    round_bad = 0

    for i in range(args.trials):
        tid = TIDS[i % len(TIDS)]
        src = gen_src(rng, tid)
        expected = ref_call(ref_path, tid, src)
        if expected in (K_PARSE, K_RANGE):
            ref_err += 1
        rc, got, err = hs_call(args.bin, tid, src)
        if rc == 124:
            hangs += 1
            mism += 1
            print(f"HANG {tid} {src!r}", flush=True)
            continue
        if rc != 0 or err.strip():
            crashes += 1
            mism += 1
            print(f"CRASH {tid} {src!r} rc={rc} err={err.strip()!r}", flush=True)
            continue
        if got != expected:
            mism += 1
            print(f"DIFF {tid} {src!r}\n  exp={expected!r}\n  got={got!r}", flush=True)

        # 往返校验：域内 BTBMS -> ωMN -> BTBMS 恒等。
        if tid == "btbms-to-omn" and expected not in (K_PARSE, K_RANGE) and expected:
            rc2, back, _ = hs_call(args.bin, "omn-to-btbms", expected)
            round_total += 1
            if rc2 != 0 or back != src:
                round_bad += 1
                print(f"ROUND-TRIP BAD {src!r} -> {expected!r} -> {back!r}", flush=True)

    print(f"\ntrials={args.trials} mism={mism} crashes={crashes} hangs={hangs} "
          f"ref_err={ref_err}")
    print(f"round-trip: {round_total - round_bad}/{round_total} identity")
    return 1 if mism or round_bad else 0


if __name__ == "__main__":
    sys.exit(main())
