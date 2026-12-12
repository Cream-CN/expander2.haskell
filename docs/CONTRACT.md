# expander2 到 Haskell 计算层移植契约（所有族共用）

## 1 范围

1.1 本文规定各记号族把 `cream-cn/expander2` 的计算层（`Header/common`、`Header/core`、`Header/notation`）移植为 Haskell 时共同遵守的行为约定、文件边界、构建与运行方式、差分口径、忠实度要点与验收要求。

1.2 本文不规定各族内部展开算法，亦不规定 MFC 界面部分（`Expander.cpp`、`.rc`、`.vcxproj`）的移植；算法实现见各族手册。

1.3 参考仓库为 `cream-cn/expander2`，该仓库仅供读取，不应修改；原 C++ 工程不随本仓库分发。Haskell 工程位于本仓库根目录。

1.4 唯一验收标准为与原实现逐字节一致，范围包括输出文本、后缀、错误文本以及原实现自身的固有异常。不应修改算法，不应修正看似缺陷的行为。

1.5 原实现已移除 `FS` 与 `FS_alter` 双模式及通用截断：每个记号只有一种保留末项的展开方式。

## 2 规范性引用文件

- `src/OmegaY/Fam/<Group>/Family.hs`：各族 `familyNotations` 列表。
- 共享模块：`src/OmegaY/{Matrix,Parse,MVec,Mrss,EntryGraph,Registry}.hs`、`src/OmegaY/Notation/{Types,SeqBasic,YMagma}.hs`、`app/Main.hs`、`test/*`。
- `test/oracle/ref.cpp`：C++ 计算层 CLI 预言机源码；`test/oracle/ref`：预言机可执行文件。
- `test/build_oracle.sh`：预言机重建脚本。
- `test/diff.py`：逐字节差分脚本。
- `test/corpus/`：语料文件目录。
- `src/OmegaY/Notation/Types.hs`：`Notation` 记录与 `expandNotation`。

## 3 术语和定义

3.1 计算层

C++ 工程中 `Header/common`、`Header/core`、`Header/notation` 三部分构成的展开计算逻辑。

3.2 预言机（oracle）

`test/oracle/ref`，C++ 计算层的 CLI，作为差分比对的参考实现。

3.3 逐字节一致

Haskell 输出与预言机输出在空白、全半角、换行数量上完全相同。

3.4 语料

差分比对使用的输入表达式集合，每行一条表达式。

## 4 要求

### 4.1 文件边界

4.1.1 实现方仅可在 `src/OmegaY/Fam/<Group>/` 下新增模块，并修改 `src/OmegaY/Fam/<Group>/Family.hs` 的 `familyNotations` 列表。

4.1.2 不应修改下列共享模块：`src/OmegaY/{Matrix,Parse,MVec,Mrss,EntryGraph,Registry}.hs`、`src/OmegaY/Notation/{Types,SeqBasic,YMagma}.hs`、`app/Main.hs`、`test/*`。确需新的共享能力时，应在本族目录内编写新模块。

4.1.3 每个族的增量编译应使用本族自己的输出目录（见 4.2），避免与其他族并发编译时相互覆盖。

### 4.2 构建与运行

4.2.1 工程入口为 `app/Main.hs`。发布版和调试版各有固定入口，参数真源都是 `ghc-flags.mk`：

```sh
.\build-release.ps1 -Profile fast           # Windows（PowerShell）-> .build\expander2-hs.exe
.\build-debug.ps1                           # Windows（PowerShell）-> .debug-build\expander2-hs-d.exe
build-release.cmd -Profile fast             # Windows（cmd.exe）
build-debug.cmd                             # Windows（cmd.exe）
./build-release.sh -Profile fast            # sh/bash/dash/zsh、WSL、Git Bash、macOS、Linux
./build-debug.sh                            # 同上，-O0 -g3 -DDEBUG
./build-release.fish -Profile fast          # fish（转交 build.sh）
./build-debug.fish                          # fish（转交 build.sh）
make PROFILE=fast                           # GNU make，release
printf '1,2,3' | ./.build/expander2-hs --id omega-y-sequence --term 2
```

也可以走通用入口加 `-Mode release|debug`（`build.sh`、`build.cmd`、`build.ps1`、`build.fish` 都认）。
发布版档位 `fast|strong|extreme(默认)|compat`；调试版固定 `-O0 -g3 -DDEBUG` 并强制关 LLVM，忽略档位。
可选 `-Llvm auto|on|off`、`-Jobs N`、`-Ghc <path>`、`-Info`（只打印命令）、
`-Clean`（只删本模式产物目录：release 删 `.build*`，debug 删 `.debug-build*`）。

```powershell
ghc -O1 -isrc -iapp -outputdir .build -o .build\expander2-hs.exe app\Main.hs
```

4.2.2 CLI 命令行如下：

```
expander2-hs --id <id> [--term N] [--param N] [--file <path>]   # 无 --file 时读 stdin
expander2-hs --list                                            # 输出 "<id>\t<display_name>"
```

4.2.3 工具链为 GHC 9.14.1；仅可使用随 GHC 分发的包（`base/bytestring/containers/text/array/process/time`），不应引入 `vector`、cabal 依赖或联网安装。

4.2.4 `--term` 与 `--param`（含 REPL 中对应位置参数）必须是有符号 32 位整数；越界或格式错误不回绕，也不替换成默认值。CLI 对不存在的记号/互译器先报相应 ID 错误，不尝试读取表达式文件。已登记的命令无法读取输入文件时报告输入错误，退出码 1，不产生崩溃转储。

### 4.3 差分预言机与语料口径

4.3.1 `test/oracle/ref` 是 C++ 计算层的 CLI（源码 `test/oracle/ref.cpp`），命令行为 `ref <id> <term> [param]`，表达式走 stdin。预言机丢失时可重建（约 35s，需要 `../Expander-Dev` 或 `EXPANDER_SRC` 指向 C++ 仓库）：

```sh
./test/build_oracle.sh
```

4.3.2 差分脚本逐字节比较完整 stdout：

```sh
python3 test/diff.py --bin .build/expander2-hs --ids mrss121,g-y \
    --corpus test/corpus/mrss.txt --terms 1,2,3 --params 0,1
```

4.3.3 语料文件每行一条表达式。实现方应按 C++ 语法构造覆盖面足够的有意义语料，至少包含：正常项、退化/边界项，以及会触发错误提示的非法输入（例如非标准矩阵、全角括号、空输入）。参数化记号还应覆盖 `param` 的上下界与越界；越界应给出 `ERR:参数必须是 <min> 到 <max> 之间的整数`。

### 4.4 共享基础模块

4.4.1 下列共享基础模块已实现，直接复用：

表 1 共享基础模块

| 模块 | 内容 |
|---|---|
| `OmegaY.Matrix` | `Matrix`（行优先二维 Int）、`buildMatrix/fromColumns/toColumns/matAt/matSet/...` |
| `OmegaY.Parse` | `parseSequence`（逗号切分、去空白、`stoi` 静默丢弃非法项）、`seqToString`、`parseMatrix`、`matrixToString` |
| `OmegaY.MVec` | `ST` 可变 Int 向量（对应 C++ `std::vector<int>` 的原地操作） |
| `OmegaY.Mrss` | MrSS 表达式树（`Expr`）的解析/打印/展开，即 `Header/common/mrssshare.hpp` |
| `OmegaY.EntryGraph` | 条目图（BMS/UPMS 系 `Entry` 图的等价结构） |
| `OmegaY.Notation.Types` | `Notation` 记录 + `expandNotation`（复刻 `INotation::expand` 的单展开、参数/序列分派与后缀拼接） |

4.4.2 `expandNotation` 已复刻下列语义，不应绕过：

a）文本型：直接走该记号的文本展开（对应 C++ 保留末项的分支）；最后拼 `suffix`。

b）参数化：先查 `param` 范围，越界返回错误文本；再展开；拼 `suffix`。

c）序列型：`term<1` → `项数必须为正整数`；空序列 → `序列不能为空`；展开后 `seqToString` 拼 `suffix`（不做 `init`）。

### 4.5 忠实度要点

4.5.1 逐字节：空白、全半角、换行数量都属于输出的一部分。矩阵型输出按 `matrixToString`。

4.5.2 错误文本等价：C++ 返回的错误文案在 Haskell 侧保留同样的触发条件与分支，但自 2026-12 起**程序内所有字符串统一为英文**（如 `parse failed; check for full-width parentheses or commas`），不再逐字照抄中文。

4.5.3 固有异常照搬：越界索引、整数除法、负数取模、`std::stoi` 的截断行为与遍历顺序应与原实现一致；原实现存在未定义行为时，以预言机实测行为为准。

4.5.3.1 运行时兜底（对 4.5.3 的显式例外）：原实现因未定义行为而崩溃（段错误、越界写、未捕获的 `std::terminate`）的输入，一律视为**非法输入**，不再复刻崩溃本身。Haskell 侧在展开入口统一兜底（`src/OmegaY/Guard.hs`）：

- 展开期的同步异常（`error`、`!!` 越界、数组越界、除零、模式匹配失败等）→ 输出 `ERR:expansion failed: illegal expression: …`，退出码 0；`Either` 的构造函数、`Left` 的错误消息、结果字符串三处都在 `try` 内强制求值，不留惰性炸弹；构造函数本身抛出（在 `case` 之前炸）与错误消息里的惰性异常同样收敛为这条 `Left`；
- 展开期的栈溢出 / 堆溢出 → **不在进程内恢复**：写 `.log` + `.dump`，打印 `[fatal] <异常> while expanding` 与两份文件路径，`exitWith (ExitFailure 70)`。理由：栈回卷后 Haskell 调用栈已丢失，继续返回“展开失败”会把资源耗尽伪装成普通非法输入；
- 真实 `SIGSEGV` / `SIGBUS` 不在此列：GHC 无法在故障指令重试前恢复（实测 RTS 报 `too many pending signals` 后 abort），本移植也没有 FFI，此类故障不存在于观测样本中；
- 展开期之外的异常 → 打印异常类型 / 消息 / 调用栈，写 `.log` + `.dump`，退出码 70。

该条只改变「崩溃 → 失败文案 / 资源耗尽 → 明确退出」的呈现方式，不改变任何合法输入上的展开结果；4.5.1 的逐字节要求仅对合法输入成立（4.5.2 已改为文案等价 + 全英文）。

4.5.4 整数语义：C++ `int` 是 32 位。可能出现溢出的地方用 `Int`（64 位）并在需要时模拟 32 位截断，以预言机为准验证。

4.5.5 性能：C++ 用原地 `std::vector` 与 `std::map/set` 的地方，Haskell 相应使用 `ST`+`MVec`、`Data.Map/Data.Set`，不对长序列做二次方级别的 `++`/`!!`。

## 5 验证

### 5.1 验收口径

5.1.1 对该族每个 id，应完成下列验收：

a）`expander2-hs --list` 的 id 集合覆盖该族 id 清单（CLI 注册表是全量，按 id 逐个跑即可）。

b）单一展开路径全部跑通；参数化记号覆盖 `param` 的 min/max/越界。

c）`term` 至少覆盖 1..4（含 `term=0` 的序列型报错路径）。

d）语料量：每族至少 `40 × id 数` 条输入（含非法输入），总计不少于 300 例。

e）`python3 test/diff.py ...` 输出 `mismatch=0`，并把该族语料存到 `test/corpus/<group>.txt`（供集成后复跑）。

## 6 记录

### 6.1 交付回执内容

6.1.1 每族交付回执应写清下列内容：

a）新增/修改的文件绝对路径清单。

b）每个 id 的模块名与实现要点（1 行）。

c）语料路径、实际用例数与 `mismatch` 数（原文粘贴 diff.py 最后一行）。

d）任何仍未覆盖的语法分支/已知差异，应明说，不应隐瞒。
