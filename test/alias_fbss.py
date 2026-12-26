#!/usr/bin/env python3
# 署名：满世界的百花香
#
# ASCII 别名等价性检查：同一序数分别用希腊写法和 ASCII 写法输入，Haskell 探针
# 各视图与展开结果必须一致。这里不对比 JS 参考端，因为 ASCII 别名是 Haskell
# 侧新增的输入便利层；JS 原文件只接受 ω/w、φ/ϕ、·/* 等既有写法。
import subprocess
import sys

pairs = [
    ("ω", "w"),
    ("ω", "omega"),
    ("ε0", "e0"),
    ("ε0", "eps0"),
    ("ε0", "epsilon0"),
    ("ε1", "e1"),
    ("ζ0", "zeta0"),
    ("ζ1", "zeta1"),
    ("η0", "h0"),
    ("η0", "eta0"),
    ("φ2(0)", "f2(0)"),
    ("φ2(0)", "phi2(0)"),
    ("φ2(1)", "f2(1)"),
    ("ω^ω", "w^w"),
    ("ω^ω", "omega^omega"),
    ("ω↑↑9", "w↑↑9"),
    ("ε0·ω", "e0*w"),
]

ops = ["label", "gloss", "value", "line", "whole", "limit", "arity"]

requests = []
expected = []  # (case label, probe line for Greek, probe line for ASCII)

for greek, ascii_ in pairs:
    for op in ops:
        requests.append(f"{op}\t{greek}")
        requests.append(f"{op}\t{ascii_}")
        expected.append((f"{op} {greek!r} vs {ascii_!r}", len(requests) - 2, len(requests) - 1))
    for n in (1, 2):
        requests.append(f"expand\t{greek}\t{n}")
        requests.append(f"expand\t{ascii_}\t{n}")
        expected.append((f"expand {greek!r} vs {ascii_!r} n={n}", len(requests) - 2, len(requests) - 1))
    requests.append(f"cmp\t{greek}\t{ascii_}")
    expected.append((f"cmp {greek!r} vs {ascii_!r}", len(requests) - 1, len(requests) - 1))

run = subprocess.run(
    [".build/fbss_probe.exe"],
    input="\n".join(requests) + "\n",
    text=True,
    capture_output=True,
)
if run.returncode != 0:
    print(run.stderr)
    sys.exit(1)

out = run.stdout.strip().split("\n")
bad = 0
for label, gi, ai in expected:
    g = out[gi] if gi < len(out) else "<missing>"
    a = out[ai] if ai < len(out) else "<missing>"
    if g.startswith("ERR:") or a.startswith("ERR:") or g != a:
        bad += 1
        print(f"MISMATCH {label}: greek={g!r} ascii={a!r}")

print(f"total={len(expected)} mismatches={bad}")
sys.exit(1 if bad else 0)
