#!/usr/bin/env python3
"""把新 CLI 与改造前的原始 CLI 逐项比对：stdout / stderr / 退出码。

原始二进制由 `git show HEAD:app/Main.hs` 单独编译得到（.build/expander2-hs-orig），
不参与发布。用法：python3 test/cli_diff.py
"""
import os
import re
import subprocess
import sys

NEW = "./.build/expander2-hs"
OLD = "./.build/expander2-hs-orig"

CASES = [
    ("--list", None),
    ("--translators", None),
    ("--copyright", None),
    ("--id prss --term 2", "0,0,1,1\n"),
    ("--id prss --term 1", "0,0,1,1\n"),
    ("--id prss --term 5", "0,0,1,1\n"),
    ("--id bms-v1 --term 3", "(0,0)(1,1)\n"),
    ("--id prss --term 0", "0,0,1,1\n"),
    ("--id prss --term 2 --param 0", "0,0,1,1\n"),
    ("--id nosuch --term 1", "1\n"),
    ("--id prss --term 2", "not a seq\n"),
    ("--translate identity", "0,0,1,1\n"),
    ("--translate bms-to-0y", "(0,0)(1,1)\n"),
    ("--translate 0y-to-bms", "0,1,2,3\n"),
    ("--translate nosuch", "1\n"),
    ("", "0,0,1,1\n"),
]


def norm(text):
    """抹掉编译时间戳（旧二进制用「编译UTC+0」，新二进制用「built UTC+0」）。"""
    return re.sub(
        r"(?:编译UTC\+0|built UTC\+0) \d{4}-\d\d-\d\dT[\d:]+Z",
        "<stamp>",
        text,
    )


def usage_only(old, new):
    """新 usage 只多了 --expr 的写法与 --repl 一行，其余逐字相同。"""

    def shape(t):
        out = []
        for line in t.splitlines():
            if "--repl" in line:
                continue
            line = line.replace("--expr <text> | ", "").replace("未给 --expr/--file", "未给 --file")
            out.append(line)
        return out

    return shape(old) == shape(new)


def run(binary, args, stdin):
    p = subprocess.run(
        [binary] + (args.split() if args else []),
        input=stdin,
        capture_output=True,
        text=True,
        timeout=60,
    )
    return p.returncode, norm(p.stdout), norm(p.stderr)


def main():
    if not os.path.exists(OLD):
        print(f"缺少对照二进制 {OLD}；先按文档里的命令编译原始 Main.hs")
        return 2
    bad = 0
    for args, stdin in CASES:
        ro = run(OLD, args, stdin)
        rn = run(NEW, args, stdin)
        same = ro == rn
        label = args or "(无参数，表达式走 stdin)"
        if same:
            print(f"✓ 一致  {label}  rc={ro[0]}")
            continue
        # usage 文案的扩展是有意为之，单独判定
        if ro[0] == rn[0] and ro[1] == rn[1] and usage_only(ro[2], rn[2]):
            print(f"≈ 已知差异 {label}：usage 多了 --expr / --repl 两行，退出码与其他输出一致")
            continue
        bad += 1
        print(f"✗ 不一致 {label}")
        for name, a, b in (("rc", ro[0], rn[0]), ("out", ro[1], rn[1]), ("err", ro[2], rn[2])):
            if a != b:
                print(f"    {name} 旧={a!r}")
                print(f"    {name} 新={b!r}")
    print("\n全部一致 ✓" if bad == 0 else f"\n{bad} 项不一致")
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
