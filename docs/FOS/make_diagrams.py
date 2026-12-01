#!/usr/bin/env python3
"""Generate FOS flowcharts (SVG) with graphviz.

Usage: python3 docs/FOS/make_diagrams.py
"""
import os
import subprocess

OUT = os.path.dirname(os.path.abspath(__file__))
DIA = os.path.join(OUT, "diagrams")
os.makedirs(DIA, exist_ok=True)

CHARTS = {
    "fosnn": """
digraph G {
  rankdir=TB;
  node [shape=box, fontsize=10];
  A [label="parse expr / build item tree"];
  B [label="last item + per-level tail"];
  C [label="last-item 2nd-level tail == 0 ?"];
  D [label="bad root = predecessor in bottom row"];
  E [label="LCMNPC + p/q denuclei"];
  F [label="exists p,q,f with FS_f == q-denucleus ?"];
  G [label="bad root = rightmost such item"];
  H [label="restore branch items level 1/2/3..."];
  I [label="expand tail chain (successor / FS / E[f+n])"];
  J [label="copy other items of bad part"];
  K [label="promote residencies"];
  L [label="standardize LCMNPC + non-c items"];
  M [label="output"];
  A -> B -> C;
  C -> D [label="yes"];
  C -> E [label="no"];
  E -> F;
  F -> G [label="yes"];
  F -> H [label="no"];
  H -> F [label="retry"];
  G -> I;
  D -> I;
  I -> J -> K -> L -> M;
}
""",
    "bfos": """
digraph G {
  rankdir=TB;
  node [shape=box, fontsize=10];
  A [label="parse expr"];
  B [label="level v = last natural order (minus 1 if 1)"];
  C [label="v == 0 ?"];
  D [label="predecessor: drop trailing 1"];
  E [label="v == 1 ?"];
  F [label="bad root = parent of last item"];
  G [label="take (v-1)-order subsequence"];
  H [label="subsequence level >= 3 ?"];
  I [label="take top sequence down to level 2"];
  J [label="waiting element = last inner of last item"];
  K [label="waiting == 1 ?"];
  L [label="bad root = rightmost predecessor of last item"];
  M [label="waiting == m-th successor of first inner ?"];
  N [label="bad root = rightmost (last minus waiting) high parent"];
  O [label="take one more m-order subsequence"];
  P [label="copy bad part n times"];
  Q [label="subsequence used ?"];
  R [label="return by coincidence addition"];
  S [label="output"];
  A -> B -> C;
  C -> D [label="yes"];
  C -> E [label="no"];
  E -> F [label="yes"];
  E -> G [label="no"];
  G -> H;
  H -> G [label="yes"];
  H -> I [label="no"];
  I -> J -> K;
  K -> L [label="yes"];
  K -> M [label="no"];
  M -> N [label="yes"];
  M -> O [label="no"];
  O -> J;
  F -> P; L -> P; N -> P;
  P -> Q;
  Q -> R [label="yes"];
  Q -> S [label="no"];
  R -> S;
}
""",
    "fos7xx": """
digraph G {
  rankdir=TB;
  node [shape=box, fontsize=10];
  A [label="1.1 level v (2nd/3rd item chain)"];
  B [label="1.2 fix item form / equivalence"];
  C [label="1.3 root sets order 3..v, row d=0"];
  D [label="2.1 next subsequence order s"];
  E [label="2.2 chain residual"];
  F [label="2.3 grandfather residual (d>=1)"];
  G [label="2.4 find bad root"];
  H [label="2.4.1 root-set element / root-set residual"];
  I [label="2.4.2/2.4.3 expandable ?"];
  J [label="3.1 advance residuals (1/2/3)"];
  K [label="3.2 delete last inner, copy unit n times, drop last item"];
  L [label="3.3 return by coincidence addition"];
  M [label="output"];
  N [label="2.5 take s-order subsequence, d+1"];
  A -> B -> C -> D -> E -> F -> G -> H -> I;
  I -> J [label="yes"];
  I -> N [label="no"];
  N -> D;
  J -> K -> L -> M;
}
""",
    "pas": """
digraph G {
  rankdir=TB;
  node [shape=box, fontsize=10];
  A [label="parse columns / items / numbers"];
  B [label="check value and item constraints"];
  C [label="parents: first item / non-first item, virtual column"];
  D [label="lower last item once or more until not contained"];
  E [label="copy source 1/2 and tolerances"];
  F [label="expand last column 1/2, other columns by position ref"];
  G [label="postprocess: drop contained, drop 0, all-zero column = 0"];
  H [label="output"];
  A -> B -> C -> D -> E -> F -> G -> H;
}
""",
    "ppmpn": """
digraph G {
  rankdir=TB;
  node [shape=box, fontsize=10];
  A [label="parse columns / items / coordinates x(a,b)c"];
  B [label="compare positions / columns / items"];
  C [label="parent / ancestor / left-right leg chains"];
  D [label="last item, copy length n=x-w"];
  E [label="ascension matrix U=sgn(sgn(s-w)+1)"];
  F [label="copy and output"];
  A -> B -> C -> D -> E -> F;
}
""",
}

for name, src in CHARTS.items():
    dot = os.path.join(DIA, name + ".dot")
    svg = os.path.join(DIA, name + ".svg")
    with open(dot, "w", encoding="utf-8") as f:
        f.write(src)
    subprocess.run(["dot", "-Tsvg", dot, "-o", svg], check=True)
    print("wrote", svg)
