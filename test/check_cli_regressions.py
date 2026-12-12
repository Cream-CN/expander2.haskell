#!/usr/bin/env python3
"""Exercise CLI, REPL and numerical translator boundaries with a bounded subprocess."""
import math
import pathlib
import subprocess
import sys
import tempfile

binary = str(pathlib.Path(sys.argv[1]).resolve())


def run(*args, data=b""):
    return subprocess.run([binary, *args], input=data, capture_output=True, timeout=10)


def text(data):
    return data.decode("utf-8").replace("\r\n", "\n")


def expect(condition, message):
    if not condition:
        raise AssertionError(message)


n = 34
matrix = "".join("(" + ",".join([str(j)] * n) + ")" for j in range(n))
expected = ",".join(str(math.comb(n + j, j)) for j in range(n))
result = run("--translate", "bms-to-0y", "--expr", matrix)
expect(result.returncode == 0 and text(result.stdout).rstrip("\n") == expected, result)
result = run("--translate", "0y-to-bms", data=expected.encode())
expect(result.returncode == 0 and text(result.stdout).rstrip("\n") == matrix, result)

# The reverse parser must report its row limit rather than silently zeroing excess rows.
for rows in (128, 129):
    matrix = "(" + ",".join(["0"] * rows) + ")(" + ",".join(["1"] * rows) + ")"
    result = run("--translate", "bms-to-0y", "--expr", matrix)
    expected_value = "1,129" if rows == 128 else "translation failed: input is outside this translator's scope"
    expect(result.returncode == 0 and text(result.stdout).strip() == expected_value, result)

bt, mn = "(0)(1)(1)(3^(4))", "()(,1)(,1)(,3,,3)"
forward = run("--translate", "btbms-to-omn", "--expr", bt)
expect(forward.returncode == 0 and text(forward.stdout).strip() == mn, forward)
backward = run("--translate", "omn-to-btbms", "--expr", mn)
expect(backward.returncode == 0 and text(backward.stdout).strip() == bt, backward)

wide = "(0)" + "(1)" * 300
wide_mn = "()" + "(,1)" * 300
forward = run("--translate", "btbms-to-omn", "--expr", wide)
expect(forward.returncode == 0 and text(forward.stdout).strip() == wide_mn, forward)
backward = run("--translate", "omn-to-btbms", "--expr", wide_mn)
expect(backward.returncode == 0 and text(backward.stdout).strip() == wide, backward)

result = run("--id", "empty", "--term", "1", "--expr", "1,2147483648,18446744073709551617,2")
expect(result.returncode == 0 and text(result.stdout).startswith("1,2 "), result)
result = run("--id", "empty", "--term", "1", "--expr", "-2147483648,-2147483649,2147483647,2147483648,1suffix")
expect(result.returncode == 0 and text(result.stdout).startswith("-2147483648,2147483647,1 "), result)
for expr in ("(0)(4294967297)", "(0)(1)[4294967297]"):
    result = run("--id", "bms-v1", "--term", "2", "--expr", expr)
    expect("parse failed;" in text(result.stdout), result)
result = run("--id", "prss", "--expr", "0,0,1,1", "--term", "18446744073709551617")
expect(result.returncode == 1 and "integer out of range" in text(result.stderr), result)

result = run("--repl", data=b"expand prss 0,0,1,1 nope\nexpand prss 0,0,1,1 2\nquit\n")
expect(result.returncode == 0 and "ERR:term: expected an integer" in text(result.stdout), result)
expect("0,0,1,0,1" in text(result.stdout), result)

data = "一行\r\nsecond\n\n".encode()
result = run("--translate", "identity", data=data)
expect(result.returncode == 0 and result.stdout == data, result)

with tempfile.TemporaryDirectory() as d:
    payload = pathlib.Path(d, "identity.dat")
    payload.write_bytes(data + bytes([0, 255]))
    result = run("--translate", "identity", "--file", str(payload))
    expect(result.returncode == 0 and result.stdout == payload.read_bytes(), result)
    missing = str(pathlib.Path(d, "absent.txt"))
    result = run("--id", "__missing_regression_id__", "--file", missing)
    expect(result.returncode == 1 and text(result.stdout).strip() == "ERR_NO_NOTATION", result)
    result = run("--id", "prss", "--file", missing)
    expect(result.returncode == 1 and "cannot read input" in text(result.stderr), result)

print("CLI/REPL regressions passed")
