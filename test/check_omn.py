#!/usr/bin/env python3
"""Regression check for the omega-mn-ver-1-1-prototype notation.

Each case in golden_omn.json was produced by the reference JavaScript
definition (OmegaMN-ver-1.1-试作.js) and is replayed through the Haskell binary.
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
    print("check_omn: binary not found: %s" % BIN, file=sys.stderr)
    sys.exit(2)

cases = json.load(open(os.path.join(HERE, "golden_omn.json"), encoding="utf-8"))
bad = 0
for c in cases:
    p = subprocess.run(
        [BIN, "--id", "omega-mn-ver-1-1-prototype", "--term", str(c["term"])],
        input=c["expr"].encode("utf-8"),
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    got = p.stdout.decode("utf-8", "replace").rstrip("\r\n")
    if p.returncode != 0 or got != c["out"]:
        bad += 1
        print("FAIL expr=%r term=%d" % (c["expr"], c["term"]))
        print("  expected: %r" % c["out"])
        print("  got:      %r" % got)
        if p.returncode != 0:
            print("  exit:     %d" % p.returncode)

if bad:
    print("check_omn: %d/%d cases failed" % (bad, len(cases)))
    sys.exit(1)
print("check_omn: %d/%d cases ok" % (len(cases), len(cases)))
