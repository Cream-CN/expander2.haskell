#!/usr/bin/env python3
"""FOS 族冒烟：逐条跑语料，term 1..3，记录输出。

用法：
    python3 docs/FOS/smoke.py [--bin .build/expander2-hs]
"""
import argparse
import os
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
CASES = [
    ("fos-ordseq", "test/corpus/fos_ordseq.txt"),
    ("bfos-l1", "test/corpus/fos_bfos_l1.txt"),
    ("fos812-l1", "test/corpus/fos_812_l1.txt"),
    ("pv812-ps-strict", "test/corpus/fos_812_preview.txt"),
    ("pv812-ps-loose", "test/corpus/fos_812_preview.txt"),
    ("pv812-one-struct", "test/corpus/fos_812_preview.txt"),
    ("pv812-one-value", "test/corpus/fos_812_preview.txt"),
    ("pv812-root-direct", "test/corpus/fos_812_preview.txt"),
    ("pv812-root-proj", "test/corpus/fos_812_preview.txt"),
    ("pv812-pad-off", "test/corpus/fos_812_preview.txt"),
    ("pv812-pad-on", "test/corpus/fos_812_preview.txt"),
    ("pv729-find-first", "test/corpus/fos_preview2.txt"),
    ("pv729-find-skip", "test/corpus/fos_preview2.txt"),
    ("pv729rev", "test/corpus/fos_preview2.txt"),
    ("pv729rev-ps-loose", "test/corpus/fos_preview2.txt"),
    ("pv812-basis-value", "test/corpus/fos_preview2.txt"),
    ("pv812-basis-shape", "test/corpus/fos_preview2.txt"),
    ("pv812-ret-sub", "test/corpus/fos_preview2.txt"),
    ("pv812-ret-plain", "test/corpus/fos_preview2.txt"),
    ("pv910", "test/corpus/fos_preview2.txt"),
    ("pv910-basis-shape", "test/corpus/fos_preview2.txt"),
    ("pv910-root-proj", "test/corpus/fos_preview2.txt"),
    ("pv911", "test/corpus/fos_preview2.txt"),
    ("pv911-ns-off", "test/corpus/fos_preview2.txt"),
    ("pv911-basis-shape", "test/corpus/fos_preview2.txt"),
    ("pv-ppmpn-0209", "test/corpus/fos_ppmpn.txt"),
    ("pv-ppmpn-0312", "test/corpus/fos_ppmpn.txt"),
    ("pv-ppmpn-col0", "test/corpus/fos_ppmpn.txt"),
    ("pv-ppmpn-leg-max", "test/corpus/fos_ppmpn.txt"),
    ("pv812-rem-map0", "test/corpus/fos_rem.txt"),
    ("pv812-rem-map1", "test/corpus/fos_rem.txt"),
    ("pv812-rem-drop-del", "test/corpus/fos_rem.txt"),
    ("pv812-rem-drop-zero", "test/corpus/fos_rem.txt"),
    ("pv812-rem-ret1", "test/corpus/fos_rem.txt"),
    ("pv812-rem-retmax", "test/corpus/fos_rem.txt"),
    ("pv812-remdump-map0", "test/corpus/fos_rem.txt"),
    ("pv812-remdump-map1", "test/corpus/fos_rem.txt"),
    ("pv812-remdump-drop-del", "test/corpus/fos_rem.txt"),
    ("pv812-remdump-drop-zero", "test/corpus/fos_rem.txt"),
    ("pv812-remdump-ret1", "test/corpus/fos_rem.txt"),
    ("pv812-remdump-retmax", "test/corpus/fos_rem.txt"),
]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", default=str(ROOT / ".build/expander2-hs"))
    ap.add_argument("--terms", default="1,2,3")
    args = ap.parse_args()
    terms = [int(x) for x in args.terms.split(",") if x]
    if not os.path.exists(args.bin):
        print("missing binary:", args.bin, file=sys.stderr)
        return 2
    bad = 0
    total = 0
    for ident, corpus in CASES:
        path = ROOT / corpus
        for line in path.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            for term in terms:
                total += 1
                p = subprocess.run(
                    [args.bin, "--id", ident, "--term", str(term)],
                    input=line,
                    text=True,
                    capture_output=True,
                )
                out = p.stdout.strip()
                if p.returncode != 0 or not out:
                    bad += 1
                    print(f"FAIL {ident} {line!r} term={term} rc={p.returncode}")
                else:
                    print(f"{ident}\t{line}\t{term}\t{out}")
    print(f"cases={total} fail={bad}")
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
