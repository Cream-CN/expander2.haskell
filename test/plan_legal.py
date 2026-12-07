#!/usr/bin/env python3
"""用前端（界面层）过滤器筛查语料，产出并执行删除计划。

判据不另立：逐 (语料, id) 调用 test/screen_legal.hs（内部走
OmegaY.Notation.Types.uiExpand + Repl.hs 同款 isErrOut 前缀判定）。

删除规则：某行只有在**所有**消费该语料的 id 下都不合法时才删除；
任一 id 认为它合法就保留（避免牺牲覆盖）。SLOW 按 docs/VALIDATION.md
§5.3.2 视为合法，保留。

用法:
  python3 test/plan_legal.py scan   <screen_legal.exe> <out.json>
  python3 test/plan_legal.py report <out.json>
  python3 test/plan_legal.py apply  <out.json> [--dry]
"""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CORPUS = os.path.join(ROOT, "test", "corpus")

sys.path.insert(0, HERE)
import golden_snap  # noqa: E402  复用测试实际消费的 (语料, id) 映射

PAIRS = {}


def add(corpus, ids):
    PAIRS.setdefault(corpus, set()).update(ids)


for c, ids in golden_snap.MATRIX_IDS.items():
    add(c, ids)
for _fam, (c, ids) in golden_snap.SMOKE_CORPUS.items():
    add(c, ids)
add("fos_812_preview.txt", sorted(golden_snap.FOS_PREVIEW))
add("base_seq.txt", ["g-y", "epsilon-y", "xy-v1", "xy-v2"])
add("xy3.txt", ["xy-v1", "xy-v2", "xy-v3"])

ILLEGAL = ("UI_ERR", "ERR_OUT", "CRASH")


def screen_one(args):
    exe, corpus, ident = args
    path = os.path.join(CORPUS, corpus)
    p = subprocess.run([exe, ident, path], stdout=subprocess.PIPE,
                       stderr=subprocess.PIPE)
    verdicts = {}
    for line in p.stdout.decode("utf-8", "replace").splitlines():
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        try:
            idx = int(parts[0])
        except ValueError:
            continue
        verdicts[idx] = [parts[1], parts[2]]
    return corpus, ident, verdicts, p.returncode, p.stderr.decode("utf-8", "replace")[:200]


def do_scan(exe, out):
    jobs = [(exe, c, i) for c, ids in sorted(PAIRS.items()) for i in sorted(ids)
            if os.path.exists(os.path.join(CORPUS, c))]
    print("pairs=%d" % len(jobs), flush=True)
    result = {}
    with ThreadPoolExecutor(max_workers=6) as pool:
        for n, (corpus, ident, verdicts, rc, err) in enumerate(pool.map(screen_one, jobs), 1):
            result.setdefault(corpus, {})[ident] = verdicts
            bad = sum(1 for v in verdicts.values() if v[0] in ILLEGAL)
            print("[%d/%d] %-22s x %-24s lines=%-5d illegal=%-5d rc=%d %s"
                  % (n, len(jobs), corpus, ident, len(verdicts), bad, rc, err), flush=True)
    json.dump(result, open(out, "w", encoding="utf-8"), ensure_ascii=False)
    print("wrote", out)


def do_report(path):
    data = json.load(open(path, encoding="utf-8"))
    print("%-22s %-26s %6s %8s %6s" % ("corpus", "id", "lines", "illegal", "slow"))
    tp = te = ti = 0
    for corpus in sorted(data):
        for ident in sorted(data[corpus]):
            v = data[corpus][ident]
            il = sum(1 for x in v.values() if x[0] in ILLEGAL)
            sl = sum(1 for x in v.values() if x[0] == "SLOW")
            tp += 1
            te += len(v)
            ti += il
            print("%-22s %-26s %6d %8d %6d" % (corpus, ident, len(v), il, sl))
    print("\nTOTAL pairs=%d evaluations=%d illegal=%d" % (tp, te, ti))


def do_apply(path, dry):
    data = json.load(open(path, encoding="utf-8"))
    grand = 0
    for corpus in sorted(data):
        ids = sorted(z for z in data[corpus] if data[corpus][z])
        if not ids:
            continue
        lines = open(os.path.join(CORPUS, corpus), encoding="utf-8").read().splitlines()
        nlines = len(lines)
        kill, samples = [], []
        for idx in range(1, nlines + 1):
            vs = []
            for z in ids:
                v = data[corpus][z].get(str(idx)) or data[corpus][z].get(idx)
                if v is None:
                    vs = None
                    break
                vs.append(v[0])
            if vs and all(x in ILLEGAL for x in vs):
                kill.append(idx)
                if len(samples) < 3:
                    samples.append((idx, lines[idx - 1], data[corpus][ids[0]][str(idx)][1][:30]))
        if not kill:
            print("%-22s 保留 %d 行，无删除" % (corpus, nlines))
            continue
        kill_set = set(kill)
        kept = [l for i, l in enumerate(lines, 1) if i not in kill_set]
        print("%-22s %d -> %d 行（删 %d，占 %.0f%%）"
              % (corpus, nlines, len(kept), len(kill), 100.0 * len(kill) / nlines))
        for idx, text, why in samples:
            print("     例 行%d: %r  原因=%s" % (idx, text[:60], why))
        if not dry:
            with open(os.path.join(CORPUS, corpus), "w", encoding="utf-8") as f:
                f.write("\n".join(kept) + ("\n" if kept else ""))
        grand += len(kill)
    print("\n%s 删除合计 %d 行" % ("[dry-run]" if dry else "[已写盘]", grand))


def main():
    mode = sys.argv[1]
    if mode == "scan":
        do_scan(sys.argv[2], sys.argv[3])
    elif mode == "report":
        do_report(sys.argv[2])
    elif mode == "apply":
        do_apply(sys.argv[2], "--dry" in sys.argv)
    else:
        print("unknown mode", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
