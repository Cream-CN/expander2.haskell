# expander2.haskell

[![Haskell](https://img.shields.io/badge/Haskell-%235D4F85?logo=haskell&labelColor=333333)](https://www.haskell.org/)[![GHC](https://img.shields.io/badge/GHC-9.14.1-%235D4F85?logo=haskell&labelColor=333333)](https://www.haskell.org/ghc/)

## GitHub Actions 状态

[![GNU/Linux](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci.yml)
[![MacOS-arm64](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-macos-arm64.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-macos-arm64.yml)
[![MacOS-x86_64](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-macos-x86_64.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-macos-x86_64.yml)
[![FreeBSD](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-freebsd.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-freebsd.yml)
[![OpenBSD](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-openbsd.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-openbsd.yml)
[![NetBSD](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-netbsd.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-netbsd.yml)
[![Windows](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-windows.yml/badge.svg)](https://github.com/cream-cn/expander2.haskell/actions/workflows/ci-windows.yml)
[![Release](https://img.shields.io/badge/release-%E4%B8%8B%E8%BD%BD-%232ea44f)](https://github.com/cream-cn/expander2.haskell/releases)

## 下载

预编译二进制在 [Releases](https://github.com/cream-cn/expander2.haskell/releases)：

- `nightly`：main 每轮 7 平台 CI 全绿后自动刷新的滚动预发布，同名 zip 直接覆盖。
- `v*` 标签：正式版本，打标签时重新构建，产物与标签源码严格对应。

每个平台一个 zip（`expander2-hs-<平台>.zip`），内含二进制、README 与 LICENSE。Windows 里是 `expander2-hs.exe`，其余平台是 `expander2-hs`。

Linux 产物在 `ubuntu-latest`（24.04）上构建，要求 glibc ≥ 2.38；更老的发行版请用 `build.sh` 在本机构建。

## 声明

原仓库：`Cream-CN/Expander2`，将计算部分移植为 Haskell

声明：该项目的绝大多数代码系使用人工智能合成

__Copyright(C) 2026 Cream-CN,ylc1145,5bccf,5bwt1__

Rewritted form ``Cream-CN/Expander2``.

License GPLv3+: GNU GPL version 3 or later :
__<https://gnu.org/licenses/gpl.html>__

This is free software: you are free to change and redistribute it.

There is **NO WARRANTY**, to the extent permitted by law.

## 致谢列表

FOS 由 3183`4139 定义

山脉记号等的代码和TUI引擎修改自[Smilelee-lyx/ne-rewritten](https://github.com/smilelee-lyx/ne-rewritten)

BMS v1–v4 展开引擎（`Fam/Bms/BmsCore.hs`）修改自[kyodaisuu/basmat](https://github.com/kyodaisuu/basmat)（GPL-3.0；`COPYING(BASMAT)` `AUTHORS(BASMAT)`）；同目录的 UPMS 等模块非 basmat 派生

转换器修改自zball的脚本