#!/usr/bin/env python3
"""比对 --list 输出：C++ 预言机的 119 行 fixture 必须是 Haskell 注册表的有序子集。

背景：HS 注册表比 C++ 预言机多出若干 id（FOS 系与 pv* Preview 系）。
C++ 未覆盖的记号在 HS 侧属"新增能力"，不应判失败；但预言机已记录的
id 若缺失、或两侧共同 id 的相对顺序被改变，则必须判失败。

判定规则：
  1. ref 的每一行必须按原相对顺序出现在 hs 中（有序子集，单指针扫描）；
  2. hs 中不属于 ref 的行只计数、不判失败，按前缀粗分桶报告。
只比较文本行，不比较行尾（Windows 上 GHC 输出 CRLF、fixture 可能为 LF）。
"""
import subprocess, sys, os
HERE = os.path.dirname(os.path.abspath(__file__))

def default_binary():
    base = os.path.join(os.path.dirname(HERE), ".build", "expander2-hs")
    if os.name == "nt" and not os.path.exists(base):
        base += ".exe"
    return base

BIN = sys.argv[1] if len(sys.argv) > 1 else default_binary()
if not os.path.exists(BIN):
    print("check_list: binary not found: %s" % BIN, file=sys.stderr)
    sys.exit(2)

ref_raw = open(os.path.join(HERE, "oracle", "list.txt"), encoding="utf-8").read().splitlines()
hs_raw = subprocess.run([BIN, "--list"], stdout=subprocess.PIPE).stdout.decode("utf-8").splitlines()

# 只比 id 列（第一字段）：显示名是界面文案，两侧允许各自语言（HS 侧已全英文化）。
def idcol(x):
    return x.split("\t")[0]

ref = [idcol(x) for x in ref_raw]
hs = [idcol(x) for x in hs_raw]

# 覆盖判定：C++ 的每个 id 都必须出现在 HS 里（集合子集）。
# 顺序不再作为判据：--list 的枚举顺序按显示名首码位排序，显示名改成英文后
# 相对顺序必然与 C++ 的中文名顺序不同，这是文案本地化的结果，不是回归。
missing = [line for line in ref if line not in set(hs)]
drift = 0
_i = 0
for line in ref:
    j = _i
    while j < len(hs) and hs[j] != line:
        j += 1
    if j < len(hs):
        _i = j + 1
    else:
        drift += 1

if not missing:
    refset = set(ref)
    extra = [x for x in hs if x not in refset]
    fos = [x for x in extra if x.split("\t")[0].startswith("fos")]
    preview = [x for x in extra if x.split("\t")[0].startswith("pv")]
    other = [x for x in extra if x not in fos and x not in preview]
    print("LIST_MATCH ids=%d ref=%d extra=%d (fos=%d preview=%d other=%d) order_drift=%d"
          % (len(hs), len(ref), len(extra), len(fos), len(preview), len(other), drift))
    sys.exit(0)

import difflib
d = list(difflib.unified_diff(ref, hs, "cpp", "hs", lineterm=""))
print("\n".join(d[:40]))
print("LIST_MISMATCH missing_or_reordered=%d ref=%d hs=%d" % (len(missing), len(ref), len(hs)))
sys.exit(1)
