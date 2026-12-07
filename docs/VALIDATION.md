# UI 级输入校验（照抄原 `Expander.cpp`）

## 1 范围

1.1 本文规定 MFC 原版程序在界面层对输入的校验逻辑：先由界面校验输入，再调用展开；不合法输入不进入展开，而弹 `MessageBoxW` 显示固定文案。

1.2 Haskell 侧把这层逻辑单独实现为 `OmegaY.Notation.Types.uiExpand`，仅作为库函数保留；当前 CLI 只有一个入口，走 `expandNotation`（不做界面层校验），没有 `--ui` 开关。

1.3 本文不规定 CLI 路径的校验行为。

## 2 规范性引用文件

- `Expander.cpp`：原版 MFC 程序界面校验与 `MessageBoxW` 文案来源。
- `src/OmegaY/Notation/Types.hs`：`uiExpand`。
- `test/oracle/refui.cpp`：UI 级预言机。
- `test/build_oracle.sh`：预言机构建脚本。
- `test/filter_legal.py`、`test/filter_all.sh`：首轮语料过滤脚本（已随入口移除）。
- `coverage.json`：逐记号对拍结果记录。

## 3 术语和定义

3.1 界面层校验

展开调用之前，由界面程序对输入表达式施加的合法性检查；检查不通过时弹出固定文案，不进入展开。

3.2 界面分支

按记号能力分派的三条校验路径：文本型 `has_text`、参数化 `has_text_n`、序列型 `else`。

3.3 预言机（refui）

`test/oracle/refui`，复刻原版三条界面分支的 C++ 参考程序，作为对拍基准。

3.4 UB（`skipped_ub`）

原版 C++ 自身越界或崩溃的输入；该类输入没有参考输出，不参与比较。

3.5 长文案 / 短文案

文本型与参数化分支使用的带换行提示文案为长文案；序列型分支使用的简短提示文案为短文案。

3.6 尾逗号

序列表达式末尾多出的逗号，如 `1,2,`；MrSS 文法不接受该形式。

3.7 逐字符扫描

`upms` 列写法解析时逐字符判定列边界、数字累加与负号生效条件的扫描方式。

## 4 要求

### 4.1 界面层的三条分支

表 1 记录三条分支的适用记号、检查顺序与逐字提示文本。

| 分支 | 适用记号 | 检查顺序 | 提示文本（逐字） |
|---|---|---|---|
| 文本型 `has_text` | BMS 族、BM-like、GMS、MrSS121、TON 族、Den、DBMS/MN 矩阵文本… | 项数能否 `stoi` → 项数 `<1` → 文本为空 | `term must be an integer,\nso why did you type it like that` / `term must be a positive integer,\nare you trying to write the sequence backwards into memory?` / `sequence must not be empty` |
| 参数化 `has_text_n` | `-1y-(n+1)ss`、`t--1y-…`、`bt1/2/3ynss`、`btlynss`、`abs/rel-bm1ynss` | 项数与参数能否 `stoi` → 项数 `<1` → 参数越界 → 文本为空 | `term and param must both be integers,\nso why did you type it like that` / same long form as above / `parameter must be between {min} and {max} (inclusive, integers only)` / `sequence must not be empty` |
| 序列型 `else` | `omega-y-medium/strong/sequence`、`mrss121` 等序列记号 | 项数能否 `stoi` → 项数 `<1` → `parse_sequence` 结果为空 | `term must be an integer` / `term must be a positive integer` / `sequence must not be empty` |

4.1.1 注：文本型与参数化分支使用带换行的长文案，序列型使用短文案；该差异为原程序既有，照抄不统一。

4.1.2 `std::stoi` 语义：允许前导空白与 `+`/`-`，遇非数字停止（`12abc` → 12），无数字或越出 `int` 范围则抛异常，进入“必须是整数”文案分支。

### 4.2 记号内部的合法性规则

4.2.1 界面层通过后，展开函数自身还会判定合法性，规则见表 2。

| 记号族 | 规则 | 不合法时的输出 |
|---|---|---|
| `bms-v1`…`bms-v4` | `parse_matrix` 能否解析；再按版本做 `is_standard` 判定 | `parse failed; check for full-width parentheses or commas`；`input matrix is not a standard expression` |
| `upms` | 省略尾随零的列写法，逐字符扫描（`(` 切列、`)` 收列，数字位跨非数字字符继续累加，`-` 仅在未读数字时生效，`,` 处重置） | 空矩阵 → `parse failed; check for full-width parentheses or commas`；展开成空矩阵 → `successor expansion is an empty matrix, or the bad root could not be located` |
| BM-like / GMS / Tree 等矩阵文本 | `bmlike::parse` 失败 | `parse failed; check for full-width parentheses or commas`（GMS 的 `GmsError` 也收敛到这句） |
| TON 族（`ton-*`） | TON 文法：`0` / `Ω` / `Ω<n>` / `C` 后缀 | `parse failed; check that the input is TON text (0 / Ω / Ω<n> / C suffix) and contains no full-width characters` |
| `den1` / `blp` / `iblp` | Den 文本文法 | `parse failed; check for full-width parentheses or commas`（`den1` 用 `… commas or semicolons`） |
| MN / DBMS / Aw2mn 族 | 矩阵文本（`ord` 记法） | `parse failed; check for full-width parentheses, commas or semicolons` |
| `mrss121`、Y 序列族 | MrSS 表达式文法：原子数字、`(…,…)` 列、`,` 分隔；逗号后应还有元素 | 解析失败 → 输出 `[]`（原实现不报错，只返回空） |
| 序列型记号 | `parse_sequence`：按 `,` 切分、段内空白剔除、非数字段丢弃 | 结果为空 → `sequence must not be empty` |
| 参数化记号 | 参数范围来自元数据（`0–25` 或 `1–25`） | 越界 → `parameter must be between {min} and {max} (inclusive, integers only)` |
| 全部记号（运行时兜底） | 展开期抛出同步异常（原实现对应输入上是未定义行为 / 硬崩） | `expansion failed: illegal expression: …`；CLI 前缀 `ERR:`。判据见 `docs/CONTRACT.md` 4.5.3.1 |

### 4.3 解析口径要点

4.3.1 MrSS 尾逗号：`1,2,` 解析失败，输出 `[]`（文法要求逗号后应还有元素）。

4.3.2 UPMS 逐字符扫描：`((1),(2))` 是单列 `[1,2]`，不是两列；`(1,*)` 是 `[1]`，不是 `[1,0]`。

## 5 验证

### 5.1 对拍方式

5.1.1 `test/oracle/refui.cpp` 是 UI 级预言机：完全复刻 4.1 所列三条分支（含 `MessageBoxW` 文案与判定顺序），再调用 `INotation::expand`。错误文本里的换行统一转义成字面 `\n`，便于单行逐字节比较。

5.1.2 对拍命令如下：

```sh
sh test/build_oracle.sh                      # 同时产出 ref 与 refui
printf '(0,0)(1,1)' | test/oracle/refui bms-v4 0   # 界面语义：项数非法 → 固定文案
```

5.1.3 本仓库的 CLI 已不再暴露这条路径，`test/diff_ui.py` 也随之移除；界面层校验只以 `uiExpand` 的形式留在库里，需要时另行编写调用方。

### 5.2 对拍结果口径

5.2.1 119 个记号全部接入，`coverage.json` 逐记号 `bad=0`（口径即 4.1 的界面分支 + 4.2 各记号内部规则）。

5.2.2 11242 家族（`srd` / `rpd` / `ard` / `ard2` / `ipd`）为文本型分支；其中 `ipd` 内部还有自己的 `A0` / `A1[3]` / 完整列列表文法与预算错误文案。

5.2.3 原版 C++ 自身越界 / 崩溃的输入记为 `skipped_ub`，没有参考输出，不参与比较。

### 5.3 语料过滤口径

5.3.1 统一的 CLI 不再暴露界面层校验，`test/filter_legal.py` / `test/filter_all.sh` 已随入口一起移除。本节只记录第一轮做过的过滤口径，供需要复现者参考（调用 `refui` 即可，不必依赖 Haskell 侧）。

5.3.2 `test/filter_legal.py` 把 4.1、4.2 所列判定批量应用到语料文件：Haskell `--ui` 输出 `ERR:` 即不合法；`test/oracle/refui` 非零退出或超时视为原实现 UB，同样筛掉。Haskell 展开慢不属不合法，默认保留并写进 `.slow.txt`，只有加 `--drop-slow` 才筛掉。

5.3.3 过滤命令如下：

```sh
python3 test/filter_legal.py --bin .build/expander2-hs \
    --ids g-y,epsilon-y,xy-v1,xy-v2 --corpus test/corpus/base_seq.txt \
    --out test/corpus/legal/base_seq.txt --terms 1,2 --timeout 4 --jobs 6
./test/filter_all.sh                 # 12 族语料批量过滤
TERMS=1,2 TIMEOUT=6 ./test/filter_all.sh Ton Dbms
```

5.3.4 产物：`<out>` 为保留输入（原顺序），`<out>.dropped.txt` 为筛除明细（`行号<TAB>记号<TAB>原因<TAB>原文`），`<out>.slow.txt` 为 Haskell 侧超时但合法的输入。

5.3.5 CLI 另加 `--params`：输出 `id<TAB>参数范围/默认值<TAB>seq|text|text_n`，过滤脚本据此给参数化记号（如 `bt1ynss` 要求 1–25）选择合法默认参数，避免把合法输入误判成“参数越界”。该开关也随入口一起移除了；参数范围现在只能从 `src/OmegaY/Fam/*` 的元数据里查。

## 6 记录

### 6.1 首轮实测过滤结果

表 3 记录首轮语料过滤的保留与筛除数量。

| 语料 | 保留 | 筛掉 | 备注 |
|---|---|---|---|
| `base_seq.txt`（467 行，ids g-y/epsilon-y/xy-v1/xy-v2） | 349 | 118 | 另有 94 行 Haskell 展开超时但合法，已保留；去掉它们得到 `base_seq.diffsafe.txt`（254 行），Yseq/Xy 借此首次完成复跑 |
| `tree.txt` | 203 | 6 | |
| `aw2mn.txt` | 115 | 2 | 另 6 行 Haskell 超时保留 |
| 其余 9 族语料（bms/mrss/bmlike/gms/m1ynss/den/ton/mn/upmn/dbms） | 全部保留 | 0 | |
