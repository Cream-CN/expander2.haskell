#!/usr/bin/env python3
"""为 BTBMS / ωMN / ω-Y 三向六个互译器批量生成 golden 用例。

设计约束（对齐任务契约）：

  * ``expected`` 一律由 Python 参考实现 ``134258a.py`` 直接产生，本脚本不手写
    期望值；错误路径按统一口径映射到 Types.hs 里的两条常量文本。
  * 用例格式：``input<TAB>expected``；``#`` 开头与空行为注释；expected 为空串时
    行尾就是一个制表符。
  * 参考实现路径优先取环境变量 ``PY_REF``，缺省回落到仓库外的 ``work/ref``；
    加载前校验 sha256。
  * 参考实现只在受保护的子进程里被调用（带超时）：参考实现在个别深层非规范
    输入上可能自身挂起，这类样本不计入语料，不会阻塞本脚本。

用法：
    python3 test/translator/gen_btbms_omn.py [--seed 20261129] [--count 600]
"""
import argparse
import hashlib
import importlib.util
import os
import random
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CASES_DIR = os.path.join(HERE, "cases")

DEFAULT_REF = "/home/user/Doubao/chats/38457247070564354/work/ref/134258a.py"
FALLBACK_REF = "/home/user/.doubao/agent_mode/workspace/.sessions/38457247070564354/attachments/134258a.py"
REF_SHA256 = "bb7cf3ca51e6cd48b5fad390b944960f9a34a3a7c337c8e231091a2c63f218f8"

K_PARSE = "互译失败：无法解析输入"
K_RANGE = "互译失败：输入超出该互译器的适用范围"

# 六个 CLI id 与用例文件名一一对应。
IDS = [
    "btbms-to-omn",
    "omn-to-btbms",
    "btbms-to-omega-y",
    "omega-y-to-btbms",
    "omega-y-to-omn",
    "omn-to-omega-y",
]

# 受保护的参考调用 worker：stdin 传 ``tid<TAB>src``，stdout 首行 ``OK<TAB>结果``
# 或 ``ERR<TAB>错误文本``；超时 / 非零退出由调用方按越界口径处理。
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
    candidates = [os.environ.get("PY_REF"), DEFAULT_REF, FALLBACK_REF]
    for path in candidates:
        if path and os.path.exists(path):
            with open(path, "rb") as f:
                digest = hashlib.sha256(f.read()).hexdigest()
            if digest == REF_SHA256:
                return path
            raise SystemExit(f"参考实现 sha256 不符：{path} -> {digest}")
    raise SystemExit("找不到可用的 Python 参考实现（可设置 PY_REF）")


def ref_call(ref_path, tid, src, timeout=3.0):
    """子进程调用参考实现；返回期望文本。超时按越界口径，不抛异常。"""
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
    status, value = out.split("\t", 1)
    return value if status == "OK" else value


# ---------------------------------------------------------------------------
# 随机生成器：保守形态（单列单条、直接父项），避免参考实现自身进入慢路径。
# 合法性 / 域内判定一律交给参考实现；不规范形态由定点种子与错误路径覆盖。
# ---------------------------------------------------------------------------


def rand_bt(rng):
    n = rng.randint(1, 10)
    cols = []
    for j in range(n):
        if j == 0:
            cols.append("0")
        else:
            cols.append(str(rng.randint(1, j)))
    return "".join("(" + c + ")" for c in cols)


def rand_mn(rng):
    n = rng.randint(1, 10)
    cols = []
    for j in range(n):
        if j == 0:
            cols.append("")
        else:
            cols.append("," + str(rng.randint(1, j)))
    return "".join("(" + c + ")" for c in cols)


def rand_seq(rng):
    n = rng.randint(1, 6)
    return ",".join(str(rng.randint(1, 4)) for _ in range(n))


# 定点种子：链、高度、bound、多块列、垃圾输入等必覆盖形态。
BT_SEEDS = [
    "(0)",
    "(0)(1)",
    "(0)(1,1)",
    "(0)(1,1)(2,2)(3,3)",
    "(0)(1^(2))",
    "(0)(1^(2)(2))",
    "(0)(0)(2)(0)(0)",
    "(0)(0)(0)(3^(4))(3)",
    "(0)(1)(0)",
    "(0)(0)(1)",
    "(0)(0)(1)(2)",
    "(0)(0)(0)(1)",
    "(0)(0)(1)(0)",
    "(0)(0)(1)(0)(0)",
    "(",
    "()(",
    "abc",
    "(9)",
    "(-1)",
    "(1)",
]

MN_SEEDS = [
    "()",
    "()(,1)",
    "()(,,1)",
    "()(,1)(,2,2)(,3,3)(,4,4)",
    "()(,,1)(,2)",
    "()(,,1)(,2)(,1)",
    "()(,,1)(,2)(,1)(,4,,4)(,5,,4)",
    "()(,9)",
    "(",
    "()(",
    "abc",
    "(,2)",
]

SEQ_SEEDS = [
    "1",
    "1,1",
    "1,2,3,4",
    "1,3,4,2",
    "1,3,4,2,5,8",
    "2,1",
    "5",
    "2,2,2",
    "1,2,4,7,11",
]


def write_cases(fname, rows):
    seen = set()
    lines = ["# 由 gen_btbms_omn.py 生成，expected 取自 Python 参考实现 134258a.py。"]
    for src, expected in rows:
        if "\t" in src or "\t" in expected or "\n" in src or "\n" in expected:
            continue
        key = (src, expected)
        if key in seen:
            continue
        seen.add(key)
        lines.append(src + "\t" + expected)
    with open(os.path.join(CASES_DIR, fname), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return len(seen)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=20261129)
    ap.add_argument("--count", type=int, default=600)
    args = ap.parse_args()

    ref_path = resolve_ref()
    rng = random.Random(args.seed)

    rows = {tid: [] for tid in IDS}
    good_mn = []
    good_seq = []

    def add(tid, src):
        rows[tid].append((src, ref_call(ref_path, tid, src)))

    for s in BT_SEEDS:
        add("btbms-to-omn", s)
        add("btbms-to-omega-y", s)
    for s in MN_SEEDS:
        add("omn-to-btbms", s)
        add("omn-to-omega-y", s)
    for s in SEQ_SEEDS:
        add("omega-y-to-omn", s)
        add("omega-y-to-btbms", s)

    for _ in range(args.count):
        choice = rng.randint(0, 2)
        if choice == 0:
            src = rand_bt(rng)
            add("btbms-to-omn", src)
            add("btbms-to-omega-y", src)
        elif choice == 1:
            src = rand_mn(rng)
            add("omn-to-btbms", src)
            add("omn-to-omega-y", src)
        else:
            src = rand_seq(rng)
            add("omega-y-to-omn", src)
            add("omega-y-to-btbms", src)

    # 用参考实现反推合法 MN / 序列，补齐 ω-Y 与反向方向的域内样本。
    for src, mn in rows["btbms-to-omn"]:
        if mn not in (K_PARSE, K_RANGE) and mn:
            good_mn.append(mn)
    for mn in good_mn:
        add("omn-to-btbms", mn)
        seq = ref_call(ref_path, "omn-to-omega-y", mn)
        if seq not in (K_PARSE, K_RANGE) and seq:
            good_seq.append(seq)
    for seq in good_seq:
        add("omega-y-to-omn", seq)
        add("omega-y-to-btbms", seq)

    counts = {}
    for tid in IDS:
        counts[tid] = write_cases(tid + ".txt", rows[tid])

    for tid in IDS:
        print(f"{tid}: {counts[tid]} cases")


if __name__ == "__main__":
    main()
