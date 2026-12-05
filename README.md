# expander2.haskell

[![Haskell](https://img.shields.io/badge/Haskell-%235D4F85?logo=haskell&labelColor=333333)](https://www.haskell.org/)[![GHC](https://img.shields.io/badge/GHC-9.14.1-%235D4F85?logo=haskell&labelColor=333333)](https://www.haskell.org/ghc/)

## CI 状态

每个平台一个 workflow（GitHub 徽章不支持按 job 过滤），徽章跟踪默认分支：

| linux (kitty) | macos-arm64 | macos-x86_64 | freebsd | windows |
|---|---|---|---|---|
| [![linux](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci.yml) | [![macos-arm64](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-macos-arm64.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-macos-arm64.yml) | [![macos-x86_64](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-macos-x86_64.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-macos-x86_64.yml) | [![freebsd](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-freebsd.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-freebsd.yml) | [![windows](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-windows.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-windows.yml) |

linux 跑完整 kitty 键盘端到端套件（`test/tui_pty_test.py`）；macOS 双架构额外构建原生二进制产物
（`expander2-hs-macos-arm64` / `expander2-hs-macos-x86_64`），freebsd 产出 `expander2-hs-freebsd-x86_64`，
其余平台产物 `expander2-hs-linux` / `expander2-hs-windows`。

`push` 只在 `main` 触发 CI（一次全跑约 30 分钟机时）；开发分支要跑就开 PR 到 `main`，
或在 Actions 页面手动 `Run workflow`（`workflow_dispatch`）。


## 构建

发布版和调试版各有一套固定入口，参数真源都是 `ghc-flags.mk`；同一模式内换脚本不会重编（缓存互通）。

| 模式 | 产物 | 参数 |
|---|---|---|
| release | `.build/expander2-hs` | `-Profile fast\|strong\|extreme(默认)\|compat` 的 `-O2…` 开通 |
| debug | `.debug-build/expander2-hs-d` | 固定 `-O0 -g3`，强制关 LLVM |

- PowerShell：`.\build-release.ps1` / `.\build-debug.ps1`
- cmd.exe：`build-release.cmd` / `build-debug.cmd`
- POSIX：`./build-release.sh` / `./build-debug.sh`（sh / dash / bash / zsh / ksh、WSL、Git Bash、macOS、Linux）
- fish：`./build-release.fish` / `./build-debug.fish`

也可以直接用通用入口，加 `-Mode`（`--mode`）：`build.sh -Mode debug`、`build.cmd -Mode release` 等。

```sh
.\build-release.ps1 -Profile fast -Jobs 6   # Windows PowerShell 发布版
build-debug.cmd -Jobs 6                     # Windows cmd 调试版
./build-debug.sh -Jobs 6                    # 任意 POSIX shell 调试版
```

档位：`fast` / `strong` / `extreme`（默认）/ `compat`；`-Llvm auto|on|off`、`-Ghc <path>`、
`-Info`（只打印命令）、`-Clean`（只删本模式的产物目录，release 删 `.build*`、debug 删 `.debug-build*`）。
换机器或排错先用 `-Profile compat`；`make` / `make fast` / `make PROFILE=strong` 走 release。

同一入口 `app/Main.hs` 一次编译得到 CLI、交互提示符（`--repl`，或 stdin 是终端时自动进入）和
TUI（提示符里键入 `tui`，或 `--tui` 直接进入）。默认目标终端是 **kitty（POSIX）**；Windows Terminal / conhost / ConPTY
属于附加兼容面，只保证能编译、能进入、基本键可用。Windows 上 stdin 不是 Win32 控制台时
（mintty / MSYS2 / Cygwin pty、管道等），终端层自动退回 VT 转义序列输入。mintty 默认字符集
跟随系统 ANSI 代码页（中文 Windows 为 CP936/GBK），回退路径会跟着用 `localeEncoding`；
mintty 配成 UTF-8 时用 `EXPANDER2_TTY_ENCODING=utf-8` 显式覆盖。

原仓库：`Cream-CN/Expander2`，将计算部分移植为 Haskell

声明：该项目的绝大多数代码系使用人工智能合成

__Copyright(C) 2026 Cream-CN,ylc1145,5bccf,5bwt1__

Rewritted form ``Cream-CN/Expander2``.

License GPLv3+: GNU GPL version 3 or later :
__<https://gnu.org/licenses/gpl.html>__

This is free software: you are free to change and redistribute it.

There is **NO WARRANTY**, to the extent permitted by law.

Thanks List:
Smilelee-lyx (GitHub) : Portions of the code were rewritten from smilelee-lyx/ne-rewritten:
<https://github.com/smilelee-lyx/ne-rewritten>

zball: 134258a Translators' code is rewritten from the code of 134258a.py
