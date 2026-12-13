#!/usr/bin/env python3
"""Regression check for the wired-bashicu-matrices-20261212 notation.

Every case in golden_wbm.json that expands was produced by the reference
JavaScript definition (WBM.ne-rewritten.js) and is replayed through the
Haskell binary. Rejection cases are pinned to the Haskell message:
  * inputs both sides reject (illegal column lists, non-standard matrices);
  * resource guards (column limit);
  * the Limit / empty-set branches that the port deliberately does not carry
    (see docs/Wbm.md).
"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def default_binary():
    base = os.path.join(os.path.dirname(HERE), ".build", "expander2-hs")
    if os.name == "nt" and not os.path.exists(base):
        base += ".exe"
    return base


BIN = sys.argv[1] if len(sys.argv) > 1 else default_binary()
if not os.path.exists(BIN):
    print("check_wbm: binary not found: %s" % BIN, file=sys.stderr)
    sys.exit(2)

cases = json.load(open(os.path.join(HERE, "golden_wbm.json"), encoding="utf-8"))
bad = 0
for c in cases:
    p = subprocess.run(
        [BIN, "--id", "wired-bashicu-matrices-20261212", "--term", str(c["term"])],
        input=c["expr"].encode("utf-8"),
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    got = p.stdout.decode("utf-8", "replace").rstrip("\r\n")
    if p.returncode != 0 or got != c["out"]:
        bad += 1
        print("FAIL expr=%r term=%d" % (c["expr"], c["term"]))
        print("  expected: %r" % c["out"])
        print("  got     : %r (exit %d)" % (got, p.returncode))
print("check_wbm: %d/%d passed" % (len(cases) - bad, len(cases)))
sys.exit(1 if bad else 0)
