#!/bin/sh
set -eu

RTSOPTS_DEFAULT="-A64m"
OUTDIR=".build"
MK="ghc-flags.mk"

MODE="release"
PROFILE=""
LLVM="auto"
JOBS=0
GHC_OVERRIDE=""
RTSOPTS="$RTSOPTS_DEFAULT"
DO_INFO=0
DO_CLEAN=0

say() { printf '%s\n' "$*"; }
warn() { printf '%s\n' "$*" >&2; }
die() { printf 'build.sh: %s\n' "$*" >&2; exit 2; }

usage() {
  cat <<'EOF'
expander2.haskell —— 一键构建（POSIX sh）

用法：
  ./build.sh                       release + DEFAULT_PROFILE（extreme）-> .build/expander2-hs
  ./build.sh -Mode debug           -O0 -g3 -> .debug-build/expander2-hs-d（关 LLVM）
  ./build.sh -Mode release         release（默认）
  ./build.sh -Profile fast         fast / strong / extreme / compat
  ./build.sh -Compat               等价 -Profile compat（强制 GHC NCG 后端）
  ./build.sh -Llvm off             auto（PATH 里有 llc/opt 才启用）/ on / off
  ./build.sh -Jobs 6               -j6；默认 0 = 不传 -j
  ./build.sh -Ghc /opt/ghc/bin/ghc 显式指定 GHC
  ./build.sh -Rtsopts -A32m        改 RTS 默认参数（默认 -A64m）
  ./build.sh -Info                 只打印将要执行的命令，不编译
  ./build.sh -Clean                删掉本模式产物目录（.build* / .debug-build*）后退出
  ./build.sh -Help                 这份说明

固定模式的入口：build-release.sh / build-debug.sh（同样有 .cmd .ps1 .fish 版本）。
也接受 GNU 风格：--mode=debug、--profile=fast、--llvm=off、--jobs 6、-j 6、-n、-h。
参数真源是 ghc-flags.mk，与 build.ps1 / build.cmd / Makefile 一致。
EOF
}

mk_get() {
  sed -n "s/^[[:space:]]*$1[[:space:]]*:=[[:space:]]*//p" "$MK" | sed -n '1{s/[[:space:]]*$//;p;}'
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    -Profile | --profile | -p)
      [ "$#" -ge 2 ] || die "$1 需要一个值（fast/strong/extreme/compat）"
      PROFILE=$2
      shift 2
      ;;
    --profile=*)
      PROFILE=${1#*=}
      shift
      ;;
    -Compat | --compat)
      PROFILE=compat
      shift
      ;;
    -Mode | --mode | -m)
      [ "$#" -ge 2 ] || die "$1 需要一个值（release/debug）"
      MODE=$2
      shift 2
      ;;
    --mode=*)
      MODE=${1#*=}
      shift
      ;;
    -Llvm | --llvm | -l)
      [ "$#" -ge 2 ] || die "$1 需要一个值（auto/on/off）"
      LLVM=$2
      shift 2
      ;;
    --llvm=*)
      LLVM=${1#*=}
      shift
      ;;
    -Jobs | --jobs | -j)
      [ "$#" -ge 2 ] || die "$1 需要一个值（0 = 不传 -j）"
      JOBS=$2
      shift 2
      ;;
    --jobs=*)
      JOBS=${1#*=}
      shift
      ;;
    -Ghc | --ghc | -g)
      [ "$#" -ge 2 ] || die "$1 需要一个路径"
      GHC_OVERRIDE=$2
      shift 2
      ;;
    --ghc=*)
      GHC_OVERRIDE=${1#*=}
      shift
      ;;
    -Rtsopts | --rtsopts)
      [ "$#" -ge 2 ] || die "$1 需要一个值（例如 -A64m）"
      RTSOPTS=$2
      shift 2
      ;;
    -Info | --info | -n)
      DO_INFO=1
      shift
      ;;
    -Clean | --clean)
      DO_CLEAN=1
      shift
      ;;
    -Help | --help | -h)
      usage
      exit 0
      ;;
    *)
      die "未知参数：$1（用 -Help 看用法）"
      ;;
  esac
done

CDPATH= cd -P -- "$(dirname -- "$0")"

case "$MODE" in
  release | debug) ;;
  *) die "MODE 必须是 release/debug，收到 '$MODE'" ;;
esac
if [ "$MODE" = debug ]; then
  OUTDIR=".debug-build"
  BINBASE="expander2-hs-d"
else
  OUTDIR=".build"
  BINBASE="expander2-hs"
fi

[ -f "$MK" ] || die "缺少 $MK"

if [ "$DO_CLEAN" -eq 1 ]; then
  for d in "$OUTDIR"*; do
    [ -e "$d" ] || continue
    rm -rf -- "$d"
    say "removed: $d"
  done
  exit 0
fi

DEFAULT_PROFILE=$(mk_get DEFAULT_PROFILE)
GHC_HOME=$(mk_get GHC_HOME)

case "$LLVM" in
  auto | on | off) ;;
  *) die "LLVM 必须是 auto/on/off，收到 '$LLVM'" ;;
esac

case "$JOBS" in
  '' | *[!0-9]*) die "JOBS 必须是非负整数，收到 '$JOBS'" ;;
esac

if [ "$MODE" = debug ]; then
  [ -z "$PROFILE" ] || warn "debug 模式忽略 -Profile $PROFILE"
  PROFILE_LABEL=debug
  OPTFLAGS="-O0 -g3 -DDEBUG"
  LLVM=off
else
  [ -n "$DEFAULT_PROFILE" ] || die "$MK 里没有 DEFAULT_PROFILE"
  [ -n "$PROFILE" ] || PROFILE=$DEFAULT_PROFILE
  case "$PROFILE" in
    fast | strong | extreme | compat) ;;
    *) die "PROFILE 必须是 fast/strong/extreme/compat，收到 '$PROFILE'" ;;
  esac
  PROFILE_KEY=PROFILE_$(printf '%s' "$PROFILE" | tr 'a-z' 'A-Z')
  OPTFLAGS=$(mk_get "$PROFILE_KEY")
  [ -n "$OPTFLAGS" ] || die "$MK 里没有 $PROFILE_KEY"
  PROFILE_LABEL=$PROFILE
fi

GHC_LIKE=""
if [ -n "$GHC_OVERRIDE" ]; then
  GHC_LIKE=$GHC_OVERRIDE
elif [ -n "$GHC_HOME" ] && [ -x "$GHC_HOME/ghc" ]; then
  GHC_LIKE="$GHC_HOME/ghc"
elif [ -n "$GHC_HOME" ] && [ -x "$GHC_HOME/ghc.exe" ]; then
  GHC_LIKE="$GHC_HOME/ghc.exe"
elif command -v ghc >/dev/null 2>&1; then
  GHC_LIKE=$(command -v ghc)
elif command -v ghc.exe >/dev/null 2>&1; then
  GHC_LIKE=$(command -v ghc.exe)
else
  die "找不到 ghc：请安装 GHC 9.14.1，或用 -Ghc 指定路径（GHC_HOME='$GHC_HOME'）"
fi

EXE=""
case "$(uname -s 2>/dev/null || echo unknown)" in
  MINGW* | MSYS* | CYGWIN*) EXE=".exe" ;;
  *)
    case "$(basename -- "$GHC_LIKE")" in
      *.exe) EXE=".exe" ;;
    esac
    ;;
esac
BIN="$OUTDIR/$BINBASE$EXE"

LLVM_ON=0
case "$LLVM" in
  auto)
    if command -v llc >/dev/null 2>&1 && command -v opt >/dev/null 2>&1; then
      LLVM_ON=1
    fi
    ;;
  on)
    command -v llc >/dev/null 2>&1 && command -v opt >/dev/null 2>&1 ||
      die "-Llvm on 但 PATH 里找不到 llc/opt"
    LLVM_ON=1
    ;;
  off) LLVM_ON=0 ;;
esac
[ "$PROFILE_LABEL" = compat ] && LLVM_ON=0

LLVMFLAGS=""
if [ "$LLVM_ON" -eq 1 ]; then LLVMFLAGS="-fllvm -optlo=-O3 -optlc=-O3"; fi

set -- $OPTFLAGS $LLVMFLAGS -rtsopts "-with-rtsopts=$RTSOPTS" -isrc -iapp --make
if [ "$JOBS" -gt 0 ]; then set -- "$@" "-j$JOBS"; fi
set -- "$@" -outputdir "$OUTDIR" -o "$BIN" app/Main.hs

print_cmd() {
  printf '%s' "$GHC_LIKE"
  for a in "$@"; do printf ' %s' "$a"; done
  printf '\n'
}

if [ "$DO_INFO" -eq 1 ]; then
  say "ghc     : $GHC_LIKE"
  say "mode    : $MODE"
  say "profile : $PROFILE_LABEL"
  say "flags   : $*"
  say "outdir  : $OUTDIR"
  if [ "$LLVM_ON" -eq 1 ]; then say "llvm    : $LLVM -> on"; else say "llvm    : $LLVM -> off"; fi
  "$GHC_LIKE" --version
  exit 0
fi

mkdir -p -- "$OUTDIR"
print_cmd "$@"
if ! "$GHC_LIKE" "$@"; then
  status=$?
  warn "ghc 编译失败（exit $status）"
  exit 1
fi
say "built: $BIN  (mode=$MODE, profile=$PROFILE_LABEL, llvm=$([ "$LLVM_ON" -eq 1 ] && echo on || echo off))"
