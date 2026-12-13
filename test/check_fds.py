#!/usr/bin/env python3
"""Regression check for the fds-fan-descendant-20261212 notation.

Each case in golden_fds.json was produced by the reference JavaScript
definition (FDS.ne-rewritten.js) and is replayed through the Haskell binary.
The last cases are rejections: the reference throws on the two "result too
long" inputs and silently returns garbage on the illegal address sequences
that the Haskell port refuses, so their expected text is the Haskell message.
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
    print("check_fds: binary not found: %s" % BIN, file=sys.stderr)
    sys.exit(2)

cases = json.load(open(os.path.join(HERE, "golden_fds.json"), encoding="utf-8"))
bad = 0
for c in cases:
    p = subprocess.run(
        [BIN, "--id", "fds-fan-descendant-20261212", "--term", str(c["term"])],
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
print("check_fds: %d/%d passed" % (len(cases) - bad, len(cases)))
sys.exit(1 if bad else 0)
