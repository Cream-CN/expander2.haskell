@echo off

setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul

set "MODE=release"
set "PROFILE="
set "LLVM=auto"
set "JOBS=0"
set "GHC_OVERRIDE="
set "RTSOPTS=-A64m"
set "DO_INFO=0"
set "DO_CLEAN=0"
set "OUTDIR=.build"
set "MK=ghc-flags.mk"
set "EXE=.exe"
set "LLVMFLAGS="
set "JOBSFLAG="

cd /d "%~dp0"
:parse
if "%~1"=="" goto parsed
set "ARG=%~1"
if /i "!ARG!"=="-Profile" goto take_profile
if /i "!ARG!"=="--profile" goto take_profile
if /i "!ARG!"=="-p" goto take_profile
if /i "!ARG:~0,10!"=="--profile=" ( set "PROFILE=!ARG:~10!" & shift & goto parse )
if /i "!ARG!"=="-Compat" ( set "PROFILE=compat" & shift & goto parse )
if /i "!ARG!"=="--compat" ( set "PROFILE=compat" & shift & goto parse )
if /i "!ARG!"=="-Mode" goto take_mode
if /i "!ARG!"=="--mode" goto take_mode
if /i "!ARG!"=="-m" goto take_mode
if /i "!ARG:~0,7!"=="--mode=" ( set "MODE=!ARG:~7!" & shift & goto parse )
if /i "!ARG!"=="-Llvm" goto take_llvm
if /i "!ARG!"=="--llvm" goto take_llvm
if /i "!ARG!"=="-l" goto take_llvm
if /i "!ARG:~0,7!"=="--llvm=" ( set "LLVM=!ARG:~7!" & shift & goto parse )
if /i "!ARG!"=="-Jobs" goto take_jobs
if /i "!ARG!"=="--jobs" goto take_jobs
if /i "!ARG!"=="-j" goto take_jobs
if /i "!ARG:~0,7!"=="--jobs=" ( set "JOBS=!ARG:~7!" & shift & goto parse )
if /i "!ARG!"=="-Ghc" goto take_ghc
if /i "!ARG!"=="--ghc" goto take_ghc
if /i "!ARG!"=="-g" goto take_ghc
if /i "!ARG:~0,6!"=="--ghc=" ( set "GHC_OVERRIDE=!ARG:~6!" & shift & goto parse )
if /i "!ARG!"=="-Rtsopts" goto take_rtsopts
if /i "!ARG!"=="--rtsopts" goto take_rtsopts
if /i "!ARG:~0,10!"=="--rtsopts=" ( set "RTSOPTS=!ARG:~10!" & shift & goto parse )
if /i "!ARG!"=="-Info" ( set "DO_INFO=1" & shift & goto parse )
if /i "!ARG!"=="--info" ( set "DO_INFO=1" & shift & goto parse )
if /i "!ARG!"=="-n" ( set "DO_INFO=1" & shift & goto parse )
if /i "!ARG!"=="-Clean" ( set "DO_CLEAN=1" & shift & goto parse )
if /i "!ARG!"=="--clean" ( set "DO_CLEAN=1" & shift & goto parse )
if /i "!ARG!"=="-Help" goto help
if /i "!ARG!"=="--help" goto help
if /i "!ARG!"=="-h" goto help
echo [build.cmd] 未知参数：!ARG!（用 -Help 看用法）
exit /b 2

:take_profile
if "%~2"=="" ( echo [build.cmd] -Profile 需要一个值（fast/strong/extreme/compat） & exit /b 2 )
set "PROFILE=%~2"
shift
shift
goto parse

:take_mode
if "%~2"=="" ( echo [build.cmd] -Mode 需要一个值（release/debug） & exit /b 2 )
set "MODE=%~2"
shift
shift
goto parse

:take_llvm
if "%~2"=="" ( echo [build.cmd] -Llvm 需要一个值（auto/on/off） & exit /b 2 )
set "LLVM=%~2"
shift
shift
goto parse

:take_jobs
if "%~2"=="" ( echo [build.cmd] -Jobs 需要一个值（0 = 不传 -j） & exit /b 2 )
set "JOBS=%~2"
shift
shift
goto parse

:take_ghc
if "%~2"=="" ( echo [build.cmd] -Ghc 需要一个路径 & exit /b 2 )
set "GHC_OVERRIDE=%~2"
shift
shift
goto parse

:take_rtsopts
if "%~2"=="" ( echo [build.cmd] -Rtsopts 需要一个值（例如 -A64m） & exit /b 2 )
set "RTSOPTS=%~2"
shift
shift
goto parse

:parsed

if /i not "%MODE%"=="release" if /i not "%MODE%"=="debug" (
  echo [build.cmd] MODE 必须是 release/debug，收到 '%MODE%'
  exit /b 2
)
if /i "%MODE%"=="debug" (
  set "OUTDIR=.debug-build"
  set "BINBASE=expander2-hs-d"
) else (
  set "OUTDIR=.build"
  set "BINBASE=expander2-hs"
)

if not exist "%MK%" (
  echo [build.cmd] 缺少 %MK%
  exit /b 2
)

if "%DO_CLEAN%"=="1" (
  for /d %%D in (%OUTDIR%*) do (
    rmdir /s /q "%%D"
    echo removed: %%D
  )
  exit /b 0
)

call :mk_get DEFAULT_PROFILE
set "DEFAULT_PROFILE=%MKVAL%"
call :mk_get GHC_HOME
set "GHC_HOME=%MKVAL%"
if defined GHC_HOME set "GHC_HOME=!GHC_HOME:/=\!"

if /i "%MODE%"=="debug" goto debug_flags

if not defined DEFAULT_PROFILE (
  echo [build.cmd] %MK% 里没有 DEFAULT_PROFILE
  exit /b 2
)
if "%PROFILE%"=="" set "PROFILE=%DEFAULT_PROFILE%"

call :check_profile
if errorlevel 1 exit /b 2
goto jobs_check

:debug_flags
if not "%PROFILE%"=="" echo [build.cmd] debug 模式忽略 -Profile %PROFILE%
set "PROFILE=debug"
set "OPTFLAGS=-O0 -g3"
set "LLVM=off"

:jobs_check
call :check_llvm
if errorlevel 1 exit /b 2

if "%JOBS%"=="" (
  echo [build.cmd] JOBS 必须是非负整数，收到空值
  exit /b 2
)
set "JOBS_BAD="
for /f "delims=0123456789" %%x in ("%JOBS%") do set "JOBS_BAD=1"
if defined JOBS_BAD (
  echo [build.cmd] JOBS 必须是非负整数，收到 '%JOBS%'
  exit /b 2
)

if /i "%MODE%"=="debug" goto flags_ready

call :mk_get PROFILE_%PROFILE%
set "OPTFLAGS=%MKVAL%"
if not defined OPTFLAGS (
  echo [build.cmd] %MK% 里没有 PROFILE_%PROFILE%
  exit /b 2
)

:flags_ready

if defined GHC_OVERRIDE (
  set "GHC=%GHC_OVERRIDE%"
) else if exist "%GHC_HOME%\ghc.exe" (
  set "GHC=%GHC_HOME%\ghc.exe"
) else if exist "%GHC_HOME%\ghc" (
  set "GHC=%GHC_HOME%\ghc"
) else (
  set "GHC=ghc"
)

if /i "%PROFILE%"=="compat" (
  set "LLVM=off"
)
set "LLVM_ERR="
if /i "%LLVM%"=="auto" call :llvm_auto
if /i "%LLVM%"=="on" call :llvm_required
if /i "%LLVM%"=="off" set "LLVMFLAGS="
if defined LLVM_ERR (
  echo [build.cmd] -Llvm on 但 PATH 里找不到 llc/opt
  exit /b 2
)

if not "%JOBS%"=="0" set "JOBSFLAG= -j%JOBS%"
set "BIN=%OUTDIR%\%BINBASE%%EXE%"

if "%DO_INFO%"=="0" goto build

echo ghc     : %GHC%
echo mode    : %MODE%
echo profile : %PROFILE%
echo flags   : %OPTFLAGS%%LLVMFLAGS% -rtsopts "-with-rtsopts=%RTSOPTS%" -isrc -iapp --make%JOBSFLAG% -outputdir "%OUTDIR%" -o "%BIN%" app\Main.hs
echo outdir  : %OUTDIR%
if defined LLVMFLAGS (echo llvm    : %LLVM% -^> on) else (echo llvm    : %LLVM% -^> off)
"%GHC%" --version
exit /b 0

:build
if not exist "%OUTDIR%" mkdir "%OUTDIR%"
echo "%GHC%" %OPTFLAGS%%LLVMFLAGS% -rtsopts "-with-rtsopts=%RTSOPTS%" -isrc -iapp --make%JOBSFLAG% -outputdir "%OUTDIR%" -o "%BIN%" app\Main.hs
"%GHC%" %OPTFLAGS%%LLVMFLAGS% -rtsopts "-with-rtsopts=%RTSOPTS%" -isrc -iapp --make%JOBSFLAG% -outputdir "%OUTDIR%" -o "%BIN%" app\Main.hs
if errorlevel 1 (
  echo.
  echo [build.cmd] ghc 编译失败（exit %ERRORLEVEL%）
  exit /b 1
)
if defined LLVMFLAGS (
  echo built: %BIN%  (mode=%MODE%, profile=%PROFILE%, llvm=on^)
) else (
  echo built: %BIN%  (mode=%MODE%, profile=%PROFILE%, llvm=off^)
)
exit /b 0

:help
echo expander2.haskell —— 一键构建（cmd.exe）
echo.
echo   build.cmd                         release + DEFAULT_PROFILE（extreme）-^> .build\expander2-hs.exe
echo   build.cmd -Mode debug             -O0 -g3 -^> .debug-build\expander2-hs-d.exe（关 LLVM）
echo   build.cmd -Profile fast           fast / strong / extreme / compat
echo   build.cmd -Compat                 等价 -Profile compat
echo   build.cmd -Llvm off               auto / on / off
echo   build.cmd -Jobs 6                 -j6；默认 0 = 不传 -j
echo   build.cmd -Ghc D:\sdk\ghc\ghcup\bin\ghc.exe
echo   build.cmd -Rtsopts -A32m          改 RTS 默认参数
echo   build.cmd -Info                   只打印将要执行的命令
echo   build.cmd -Clean                  删掉 .build* 后退出
echo.
echo 固定模式的入口：build-release.cmd / build-debug.cmd
echo 也接受 GNU 风格：--mode=debug、--profile=fast、--llvm=off、--jobs 6、-j 6、-n、-h
exit /b 0

:check_profile
if /i "%PROFILE%"=="fast" exit /b 0
if /i "%PROFILE%"=="strong" exit /b 0
if /i "%PROFILE%"=="extreme" exit /b 0
if /i "%PROFILE%"=="compat" exit /b 0
echo [build.cmd] PROFILE 必须是 fast/strong/extreme/compat，收到 '%PROFILE%'
exit /b 1

:check_llvm
if /i "%LLVM%"=="auto" exit /b 0
if /i "%LLVM%"=="on" exit /b 0
if /i "%LLVM%"=="off" exit /b 0
echo [build.cmd] LLVM 必须是 auto/on/off，收到 '%LLVM%'
exit /b 1

:llvm_auto
set "LLVM_ON=0"
where llc >nul 2>nul || exit /b 0
where opt >nul 2>nul || exit /b 0
set "LLVM_ON=1"
set "LLVMFLAGS= -fllvm -optlo=-O3 -optlc=-O3"
exit /b 0

:llvm_required
set "LLVMFLAGS= -fllvm -optlo=-O3 -optlc=-O3"
where llc >nul 2>nul || set "LLVM_ERR=1"
where opt >nul 2>nul || set "LLVM_ERR=1"
exit /b 0

:mk_get
set "MKVAL="
for /f "usebackq tokens=* delims=" %%L in (`findstr /b /i /c:"%~1" "%MK%"`) do (
  set "LINE=%%L"
  set "MKVAL=!LINE:*:=!"
  if "!MKVAL:~0,1!"=="=" set "MKVAL=!MKVAL:~1!"
  for /f "tokens=*" %%V in ("!MKVAL!") do set "MKVAL=%%V"
  goto :mk_got
)
:mk_got
exit /b 0
