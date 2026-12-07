#!/usr/bin/env python3
"""golden 快照收集/差分工具。

用法:
  python3 golden_snap.py collect <binary> <out.json>   # 收集基线输出
  python3 golden_snap.py diff   <binary> <gold.json>    # 与基线逐字节比对

覆盖面:
  A. 矩阵系全量: Bms/Bmlike/Gms 族 id × 族语料全行 × term 0..3
  B. 错误路径:   Bms id × base_seq 前 30 行 (序列输入 -> 解析失败文本)
  C. 全 id 冒烟: 160 个 id × 各自语料首 5 行 × term 1 (防跨族回归)
超时记 TIMEOUT 标记, 只要两次行为一致即算一致 (含超时本身可复现).
"""
import json
import subprocess
import sys
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CORPUS = os.path.join(ROOT, "test", "corpus")
TIMEOUT = 20

MATRIX_IDS = {
    "bms.txt": ["bms-v1", "bms-v2", "bms-v21", "bms-v22", "bms-v23",
                "bms-v3", "bms-v31", "bms-v32", "bms-v33", "bms-v4", "upms"],
    "bmlike.txt": ["bsm", "bhm", "blm", "cms", "dsm", "wmm",
                   "1-bm-bhm", "2-bm-bhm", "3-bm-bhm"],
    "gms.txt": ["gms-gbms-omega-p", "gms-gbms-pqss", "gms-gbms-qss",
                "gms-gbms-full", "gms-gbms-weird",
                "gms-upms-omega-p", "gms-upms-pqss", "gms-upms-qss",
                "gms-upms-full", "gms-upms-weird",
                "gms-lpms2-omega-p", "gms-lpms2-pqss", "gms-lpms2-qss",
                "gms-lpms2-full", "gms-lpms2-weird",
                "lpms", "lptss"],
}

SMOKE_CORPUS = {
    "SeqBasic": ("base_seq.txt", ["empty", "prss", "pps", "pps4", "wpps4",
                                   "tpps4", "ewpps4", "spps4", "2-pps4"]),
    "YMagma": ("mrss_seq.txt", ["omega-y-medium", "omega-y-strong"]),
    "Mrss": ("mrss_seq.txt", ["mrss121", "omega-y-sequence"]),
    "Yseq": ("mrss_seq.txt", ["epsilon-y", "g-y"]),
    "Tree": ("tree.txt", ["tbm", "tupms", "btbm", "btbm-weak", "bbm"]),
    "M1ynss": ("m1ynss.txt", ["-1y-(n+1)ss", "bt1ynss", "bt2ynss", "bt3ynss",
                               "btlynss", "abs-bm1ynss", "rel-bm1ynss",
                               "t--1y-(n+1)ss"]),
    "Den": ("den.txt", ["den1", "blp", "iblp"]),
    "Ton": ("ton.txt", ["ton-m", "ton-i", "ton-dr", "ton-drc", "ton-drp",
                        "ton-drpc", "ton-ibp", "ton-mc", "ton-mpc"]),
    "Mn": ("mn.txt", ["e0mn", "omega-mn", "t-omega-mn", "1-mn", "2-mn",
                      "3-mn", "s-omega2-mn", "s-omega-dbms", "sa-omega2-mn",
                      "s-omega-pow-omega-mn", "pcf-omega-mn"]),
    "Upmn": ("upmn.txt", ["up1mn", "up2mn-v1a", "up2mn-v1b",
                          "up2mn-v1b-plus"]),
    "Dbms": ("dbms.txt", ["up1dbms", "up2dbms-v1", "up2dbms-v1b-plus",
                           "up2dbms-v1c", "up2dbms-v2", "s1dbms", "s2dbms",
                           "s-omega-dbms", "s-omega-dbms-v2", "s-omega-dbms-v3",
                           "s-omega-p1-dbms", "s-omega2-dbms",
                           "s-omega-square-dbms", "ts-2-dbms",
                           "ts-omega-dbms"]),
    "Aw2mn": ("aw2mn.txt", ["a-omega2-mn-2", "a-omega2-mn-3",
                             "weak-a-omega2-mn-2", "weak-a-omega2-mn-3"]),
    "Xy": ("xy3.txt", ["xy-v1", "xy-v2", "xy-v3"]),
    "G11242": ("g11242/srd.txt", ["srd", "rpd", "ard", "ard2", "ipd"]),
    "FOS": ("fos_ordseq.txt", ["fos-ordseq", "fos812-l1", "blp", "bfos-l1"]),
}

FOS_PREVIEW = {
    "pv812-ps-strict", "pv812-ps-loose", "pv812-one-struct", "pv812-one-value",
    "pv812-root-direct", "pv812-root-proj", "pv812-pad-off", "pv812-pad-on",
    "pv729-find-first", "pv729-find-skip", "pv729rev", "pv729rev-ps-loose",
    "pv812-basis-value", "pv812-basis-shape", "pv812-ret-sub", "pv812-ret-plain",
    "pv910", "pv910-basis-shape", "pv910-root-proj", "pv911", "pv911-ns-off",
    "pv911-basis-shape", "pv-ppmpn-0209", "pv-ppmpn-0312", "pv-ppmpn-col0",
    "pv-ppmpn-leg-max", "pv812-rem-map0", "pv812-rem-map1",
    "pv812-rem-drop-del", "pv812-rem-drop-zero", "pv812-rem-ret1",
    "pv812-rem-retmax", "pv812-remdump-map0", "pv812-remdump-map1",
    "pv812-remdump-drop-del", "pv812-remdump-drop-zero",
    "pv812-remdump-ret1", "pv812-remdump-retmax",
}


LEGAL_MAP = {}
_map_path = os.path.join(HERE, "legal_map.json")
if os.path.exists(_map_path):
    with open(_map_path, encoding="utf-8") as _f:
        LEGAL_MAP = json.load(_f)


def is_illegal(ident, text):
    """前端（界面层）过滤器裁决：True = 该 (记号, 表达式) 组合不合法，不进入测试。"""
    return LEGAL_MAP.get(ident + "\t" + text) == 1


def norm(s):
    # 行尾归一化：Windows 上 GHC 文本模式句柄把 '\n' 翻译成 '\r\n'，Linux 不翻译。
    # golden 需要跨平台比对，按 check_list.py 的先例只比内容不比行尾。
    return s.replace("\r\n", "\n")


def run_one(binary, ident, term, text):
    try:
        p = subprocess.run(
            [binary, "--id", ident, "--term", str(term)],
            input=text.encode("utf-8"), stdout=subprocess.PIPE,
            stderr=subprocess.PIPE, timeout=TIMEOUT)
        return {"o": norm(p.stdout.decode("utf-8", "replace")), "r": p.returncode}
    except subprocess.TimeoutExpired:
        return {"o": "", "r": "TO"}


def key(ident, term, text):
    return "%s\tterm=%s\t%s" % (ident, term, text)


def build_cases():
    cases = []
    for corpus, ids in MATRIX_IDS.items():
        lines = [l.rstrip("\n") for l in
                 open(os.path.join(CORPUS, corpus), encoding="utf-8")]
        for ident in ids:
            for t in (0, 1, 2, 3):
                for ln in lines:
                    if is_illegal(ident, ln):
                        continue
                    cases.append((ident, t, ln))
    seqs = [l.rstrip("\n") for l in
            open(os.path.join(CORPUS, "base_seq.txt"), encoding="utf-8")][:30]
    for ident in ["bms-v4", "upms", "bsm", "cms", "gms-gbms-qss"]:
        for ln in seqs:
            if is_illegal(ident, ln):
                continue
            cases.append((ident, 1, ln))
    for fam, (corpus, ids) in SMOKE_CORPUS.items():
        lines = [l.rstrip("\n") for l in
                 open(os.path.join(CORPUS, corpus), encoding="utf-8")][:5]
        for ident in ids:
            for ln in lines:
                if is_illegal(ident, ln):
                    continue
                cases.append((ident, 1, ln))
    fos_lines = [l.rstrip("\n") for l in
                 open(os.path.join(CORPUS, "fos_812_preview.txt"),
                      encoding="utf-8")][:3]
    for ident in sorted(FOS_PREVIEW):
        for ln in fos_lines:
            if is_illegal(ident, ln):
                continue
            cases.append((ident, 1, ln))
    return cases


def main():
    mode, binary, path = sys.argv[1], sys.argv[2], sys.argv[3]
    binary = os.path.abspath(binary)
    cases = build_cases()
    if mode == "collect":
        golden = {}
        n_to = 0
        for i, (ident, t, ln) in enumerate(cases):
            res = run_one(binary, ident, t, ln)
            golden[key(ident, t, ln)] = res
            if res["r"] == "TO":
                n_to += 1
        with open(path, "w", encoding="utf-8") as f:
            json.dump(golden, f, ensure_ascii=False)
        print("collected %d cases (%d timeouts) -> %s"
              % (len(golden), n_to, path))
        return 0
    if mode == "diff":
        with open(path, encoding="utf-8") as f:
            golden = json.load(f)
        bad = 0
        for ident, t, ln in cases:
            k = key(ident, t, ln)
            g = golden.get(k)
            if g is None:
                print("MISSING GOLDEN:", k)
                bad += 1
                continue
            cur = run_one(binary, ident, t, ln)
            g_o = norm(g["o"])
            if cur["o"] != g_o or cur["r"] != g["r"]:
                bad += 1
                if bad <= 10:
                    print("MISMATCH", k)
                    print("  golden : %r (r=%s)" % (g_o[:120], g["r"]))
                    print("  current: %r (r=%s)" % (cur["o"][:120], cur["r"]))
        print("cases=%d mismatch=%d" % (len(cases), bad))
        return 0 if bad == 0 else 1
    print("unknown mode", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
