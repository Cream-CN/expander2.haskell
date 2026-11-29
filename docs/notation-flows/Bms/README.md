# Bms（11 个 id：`bms-v1` `bms-v2` `bms-v21` `bms-v22` `bms-v23` `bms-v3` `bms-v31` `bms-v32` `bms-v33` `bms-v4` `upms`）

## 1 范围

1.1 本族规定把 `(a,b)(c,d)[n]` 形式的矩阵文本经标准形检查、取坏序列、复制坏部迭代 `term` 次后，输出为 `(a,b)(c,d)` 矩阵文本的行为。

1.2 本族与其他矩阵系族的关系：10 个 BMS 版本共用 `BmsText.hs` 文本外壳与 `BmsCore.hs` 实现内核；`upms` 为另一条独立的坏根（后继型）分支，解析、坏根取法与回写均为自有实现。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的第一链（矩阵系），链内流程为 `parseMatrix` → 标准形检查 → `getBadSequence`（按版本选分支）→ `copyBadSequence` → `bmsExpand` 迭代 `term` 次 → `matrixToString`。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；其他族的实现；`TextCaps` 之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Fam/Bms/BmsText.hs`：BMS 文本外壳与 `upms` 文本外壳。
- `src/OmegaY/Fam/Bms/BmsCore.hs`：10 个 BMS 版本的实现内核。
- `src/OmegaY/Fam/Bms/UpmsCore.hs`：`upms` 的实现内核。
- `src/OmegaY/Fam/Bms/Family.hs`（第 25、31-40 行）：本族 id 的注册构造器。
- `src/OmegaY/Parse.hs`（第 77、137 行）：`parseMatrix` 与 `matrixToString`。
- `src/OmegaY/Notation/Types.hs`：`expandNotation` 及其 `TextCaps` 分支。
- `src/OmegaY/Registry.hs`（`idOrder`）：本族 id 的登记次序。
- 《00-common.md》4.2、4.6：工具类型分派与注册构造器的接线规则。
- `docs/diagrams/04-kernel-flow/`：矩阵系链的图示。

## 3 术语和定义

3.1 坏序列
`getBadSequence`（`BmsCore.hs:84`）定位出的待复制坏部及其增量，返回 `(bad, delta1, c2)`。

3.2 坏部
坏序列所指的末列区段，经 `copyBadSequence`（`BmsCore.hs:313`）复制回写。

3.3 坏根
`upms` 分支中 `findBadRoot`（`UpmsCore.hs:76`）定位的根列；由 `getBParent` 取坏根列 `root`。

3.4 标准形
`bmsIsStandard ver m`（`BmsCore.hs:391`）判定的矩阵形态；非标准时返回 `kNonStandard`。

3.5 C 标记数组（C）
`postProcess` 按版本计算的标记数组，供 `loopM` 加权回写；非 generic 三支（100/210/220）不调用 `postProcess`，C 保持初值 `c0`。

3.6 兜底
实现函数在输入缺省、为零或越界时自行采用的替代值或替代路径。BMS 版本对小于 1 的 `term` 兜底为 1；`upms` 不做该兜底。

3.7 残枝（未接线函数）
`Family.hs` 未把它接进任何 `nCaps` 的函数，只在本模块导出，不参与运行。

3.8 共用骨架
本族 10 个 BMS 版本共同执行的步骤序列，即 4.1.1 至 4.1.11。

3.9 分叉
自共用骨架某一步起，因注册参数 `Version`（`verCode`）不同而进入不同分支的行为。

## 4 要求

### 4.1 共用骨架

4.1.1 文本外壳第 1 步：`bmsExpandTextWith ver text cliTerm`（`BmsText.hs:24`）经 `parseMatrix text`（`BmsText.hs:25`；`src/OmegaY/Parse.hs:77`）得 `(m, mTerm)`，`[` 之后的十进制串即矩阵内自带 term。

4.1.2 文本外壳第 2 步：`matEmpty m`（`BmsText.hs:26`）成立时应返回 `kParseError`（`BmsText.hs:27`；错误文本见 4.2.7）。

4.1.3 文本外壳第 3 步：`BC.bmsIsStandard ver m`（`BmsText.hs:28`；`BmsCore.hs:391`）判定为非标准时应返回 `kNonStandard`（`BmsText.hs:29`）。标准形检查内部同样调用 `getBadSequence` / `copyBadSequence`，版本分叉口径与 4.1.7 至 4.1.11 所列 `bmsExpand` 一致（`BmsCore.hs:441,447`）。

4.1.4 文本外壳第 4 步：term 取值。`parsedTerm = mTerm`，有则用矩阵内的 term，没有则回退 `cliTerm`（`BmsText.hs:31-33`）；`t = if parsedTerm < 1 then 1 else parsedTerm`（`BmsText.hs:34`）。

4.1.5 文本外壳第 5 步：调用 `BC.bmsExpand ver m t`（`BmsText.hs:35`；`BmsCore.hs:366`）。

4.1.6 文本外壳第 6 步：`matrixToString result 0`（`BmsText.hs:36`；`Parse.hs:137`）。term 实参传 `0`，输出尾部不追加 `[term]`。

4.1.7 `bmsExpand` 内部第 1 步：`matRows m == 0 || matCols m == 0` 成立时应原样返回 `m`（`BmsCore.hs:367`）。

4.1.8 `bmsExpand` 内部第 2 步：`ver = verCode ver0`（`BmsCore.hs:369`；码表 `BmsCore.hs:17-27`）；`nr = matRows m`；`n = matCols m - 1`；`num = if term < 1 then 1 else term`（`BmsCore.hs:370-372`）；`delta0 = replicate nr 0`（`373`）；`c0` 为零数组、`c1` 把第 1 列置 1（`376-377`）。

4.1.9 `bmsExpand` 内部第 3 步：调用 `getBadSequence ver m delta0 c1 n nr`（`BmsCore.hs:378`；定义 `84`），返回 `(bad, delta1, c2)`。

4.1.10 `bmsExpand` 内部第 4 步：`bad <= 0` 时应截末列：列数大于 1 取 `matResizeCols (matCols m - 1) m`，否则取 `matResizeCols 0 m`（`BmsCore.hs:379-382`）。

4.1.11 `bmsExpand` 内部第 5 步：`bad > 0` 时应执行 `nn = n + bad * num`（`383`），`matResizeCols nn m`（`384`），调用 `copyBadSequence ver s1 delta1 c2 n nn nr bad`（`BmsCore.hs:385`；定义 `313`），再 `matResizeCols nn s2`（`386`）。

4.1.12 分叉点 1：`getBadSequence`（`BmsCore.hs:86-90`）。先判 `matAt s 0 n == 0`，成立时返回 `(0, delta0, c0)`（`85`，全版本共用）；否则按 verCode 进入表 1 所列分支。

表 1 分叉点 1 分支

| verCode | 分支函数 | 定义行 |
|---|---|---|
| 100 | `bs100` | `BmsCore.hs:100` |
| 210 | `bs210` | `BmsCore.hs:119` |
| 220 | `bs220` | `BmsCore.hs:143` |
| 其他 | `bsGeneric` | `BmsCore.hs:155` |

4.1.13 分叉点 2：`postProcess`（仅 `bsGeneric` 调用，`BmsCore.hs:178,184-191`）计算 C 标记数组；非 generic 三支（100/210/220）不进入此处，C 保持初值 `c0`。各 verCode 分支见表 2。

表 2 分叉点 2 分支

| verCode | 分支 | 定义行 |
|---|---|---|
| 200 | `p200or310` | `BmsCore.hs:193` |
| 310 | `p310`（先 `p200or310` 再 `checkK` 清零） | `BmsCore.hs:221` |
| 230 | `p230or320` | `BmsCore.hs:210` |
| 320 | `p320`（先 `p230or320` 再 `checkK` 清零） | `BmsCore.hs:235` |
| 330 | `p330` | `BmsCore.hs:249` |
| 400 | `p400` | `BmsCore.hs:279` |
| 300 | `_` 分支：返回 `c0`，C 不被使用 | `BmsCore.hs:191` |

4.1.14 分叉点 3：`copyBadSequence`（`BmsCore.hs:315-325`），各 verCode 的回写循环见表 3。

表 3 分叉点 3 回写分支

| verCode | 回写循环 | 定义行 | 回写规则 |
|---|---|---|---|
| 100 / 210 / 220 | `loopS` | `BmsCore.hs:327` | 新值 = 源列值 + `delta !! l`，不用 C |
| 200 / 230 / 310 / 320 / 330 / 400 | `loopM` | `BmsCore.hs:334` | 新值 = 源列值 + `(delta !! l) * cGet c nr l m`，m 在 1..bad 轮转 |
| 300 | `loopK` | `BmsCore.hs:343` | `findM` 定位 mM，按行条件 `cond` 决定是否加 `delta`，k 在 1..bad 轮转 |

4.1.15 版本对照：`verCode` 见 `BmsCore.hs:17-27`，注册见 `Family.hs:31-40`，各 id 的三处分叉点见表 4。

表 4 版本对照表

| id | Version | verCode | 分叉点 1 | 分叉点 2 | 分叉点 3 |
|---|---|---|---|---|---|
| `bms-v1` | V1 | 100 | `bs100` | 不调用（C 保持 `c0`） | `loopS` |
| `bms-v2` | V2 | 200 | `bsGeneric` | `p200or310` | `loopM` |
| `bms-v21` | V21 | 210 | `bs210` | 不调用（C 保持 `c0`） | `loopS` |
| `bms-v22` | V22 | 220 | `bs220` | 不调用（C 保持 `c0`） | `loopS` |
| `bms-v23` | V23 | 230 | `bsGeneric` | `p230or320` | `loopM` |
| `bms-v3` | V3 | 300 | `bsGeneric` | `_` → `c0`（C 不使用） | `loopK` |
| `bms-v31` | V31 | 310 | `bsGeneric` | `p310` | `loopM` |
| `bms-v32` | V32 | 320 | `bsGeneric` | `p320` | `loopM` |
| `bms-v33` | V33 | 330 | `bsGeneric` | `p330` | `loopM` |
| `bms-v4` | V4 | 400 | `bsGeneric` | `p400` | `loopM` |

### 4.2 `bms-v1`（显示名 BMS v1.0）

4.2.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.2.2 入口函数：`BT.bmsExpandTextWith BC.V1`（`BmsText.hs:24`，注册 `Family.hs:31`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.2.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本，尾部不追加 `[term]`。

4.2.4 term 与 param 语义：`term` 为坏部复制次数；矩阵内 `[n]` 优先于 `--term`，小于 1 时兜底为 1（`BmsText.hs:31-34`）；`param` 不参与。

4.2.5 实施步骤：

a）执行 4.1.1 至 4.1.4（解析、空矩阵判定、标准形检查、取 term）。

b）执行 4.1.7 至 4.1.8，`ver = verCode V1 = 100`（`BmsCore.hs:18,369`）。

c）分叉点 1 走 `bs100`（`BmsCore.hs:100`）：`row = nr - 1`（`104`）；`mVal = findFirstZero s n row`（`105`；`findFirstZero` 定义 `93`）；`goK 0` 从 `k=0` 扫到 `n`，找第一个使前 `mVal-1` 行都满足 `matAt s l (n-k) < matAt s l n` 的 `k`（`110-111`）；`bad = k`，`delta'` 各行取末列减该列差、lnz 行取 0（`113-115`）；C 保持 `c0`。

d）分叉点 3 走 `loopS`（`BmsCore.hs:327`）：逐列回写 `源列值 + (delta !! l)`（`330-332`）。

e）执行 4.1.11 收尾，经 4.1.6 的 `matrixToString` 输出。

4.2.6 分叉：骨架加版本参数；`bs100` 属回写不用 C 的旧版三支之一（与 v21/v22 同走 `loopS`），取坏列按各行列差比较。

4.2.7 错误：`解析失败，请确认你没有使用全角括号，逗号`（`BmsText.hs:18,27`）；`输入的矩阵为非标准表达式`（`BmsText.hs:21,29`）。

### 4.3 `bms-v2`（显示名 BMS v2.0）

4.3.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.3.2 入口函数：`BT.bmsExpandTextWith BC.V2`（`BmsText.hs:24`，注册 `Family.hs:32`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.3.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本。

4.3.4 term 与 param 语义：与 4.2.4 相同；`param` 不参与。

4.3.5 实施步骤：

a）执行 4.1.1 至 4.1.4；执行 4.1.7 至 4.1.8，`ver = 200`（`BmsCore.hs:19,369`）。

b）分叉点 1 走 `bsGeneric`（`BmsCore.hs:155`）：`findBad` 用 `scanL` 自左扫列找 `bad` 与 `delta1`（`161-176`）。

c）分叉点 2 走 `p200or310`（`BmsCore.hs:193`）：`stepK` 按 `k=1..bad` 填 C 第 `k+1` 列，`findL` 找左界（`196-208`），取值条件为 `matAt s r (n-bad) < matAt s r (n-bad+k)` 且 C 左邻为 1。

d）分叉点 3 走 `loopM`（`BmsCore.hs:334`）：回写 `源列值 + (delta !! l) * cGet c nr l m`（`337-339`）。

e）执行 4.1.11、4.1.6 收尾。

4.3.6 分叉：骨架加版本参数；本版本为首个 generic 取坏序列加按 C 标记加权回写的版本；其 C 算法即 `p310` 的基底。

4.3.7 错误：同 4.2.7 两条自有错误。

### 4.4 `bms-v21`（显示名 BMS v2.1）

4.4.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.4.2 入口函数：`BT.bmsExpandTextWith BC.V21`（`BmsText.hs:24`，注册 `Family.hs:33`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.4.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本。

4.4.4 term 与 param 语义：与 4.2.4 相同；`param` 不参与。

4.4.5 实施步骤：

a）执行 4.1.1 至 4.1.4；执行 4.1.7 至 4.1.8，`ver = 210`（`BmsCore.hs:21,369`）。

b）分叉点 1 走 `bs210`（`BmsCore.hs:119`）：`mVal = findFirstZero`（`124`）；`outer k curBad curDelta` 外层扫列（`125-137`）；`innerL k l` 先在第 0 行向左放宽出 `k1`（`138-141`），再 `all` 判定行差（`129`）；`delta` 同 `bs100` 口径（`131-135`）；C 保持 `c0`。

c）分叉点 3 走 `loopS`（`BmsCore.hs:327`）。

d）执行 4.1.11、4.1.6 收尾。

4.4.6 分叉：骨架加版本参数；取坏列前先在第 0 行经 `innerL` 放宽步长，其余与 `bs100` 同构；回写不用 C。

4.4.7 错误：同 4.2.7 两条自有错误。

### 4.5 `bms-v22`（显示名 BMS v2.2）

4.5.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.5.2 入口函数：`BT.bmsExpandTextWith BC.V22`（`BmsText.hs:24`，注册 `Family.hs:34`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.5.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本。

4.5.4 term 与 param 语义：与 4.2.4 相同；`param` 不参与。

4.5.5 实施步骤：

a）执行 4.1.1 至 4.1.4；执行 4.1.7 至 4.1.8，`ver = 220`（`BmsCore.hs:22,369`）。

b）分叉点 1 走 `bs220`（`BmsCore.hs:143`）：`mVal = findFirstZero`（`148`）；`l = getConcestor s mVal n`（`149`；`getConcestor` 定义 `69`）；`bad = if l >= 0 then n - l else 0`（`150`）；`delta'` 按列差（`151-153`）；C 保持 `c0`。

c）分叉点 3 走 `loopS`（`BmsCore.hs:327`）。

d）执行 4.1.11、4.1.6 收尾。

4.5.6 分叉：骨架加版本参数；坏列由「各层父项的公共祖先」`getConcestor` 决定，是 v22 独有判据；回写不用 C。

4.5.7 错误：同 4.2.7 两条自有错误。

### 4.6 `bms-v23`（显示名 BMS v2.3）

4.6.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.6.2 入口函数：`BT.bmsExpandTextWith BC.V23`（`BmsText.hs:24`，注册 `Family.hs:35`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.6.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本。

4.6.4 term 与 param 语义：与 4.2.4 相同；`param` 不参与。

4.6.5 实施步骤：

a）执行 4.1.1 至 4.1.4；执行 4.1.7 至 4.1.8，`ver = 230`（`BmsCore.hs:23,369`）。

b）分叉点 1 走 `bsGeneric`（`BmsCore.hs:155`）：`findBad` / `scanL` 取 `bad` 与 `delta1`（`161-176`）。

c）分叉点 2 走 `p230or320`（`BmsCore.hs:210`）：双层循环按行 `j`、列 `k` 填 C，`goP` 沿 `getParentIB`（`54`）递推判 1/0（`214-219`）。

d）分叉点 3 走 `loopM`（`BmsCore.hs:334`）。

e）执行 4.1.11、4.1.6 收尾。

4.6.6 分叉：骨架加版本参数；C 走 IB 祖先递推算法（`p320` 的基底），与 v2 的父项行比较算法不同。

4.6.7 错误：同 4.2.7 两条自有错误。

### 4.7 `bms-v3`（显示名 BMS v3.0）

4.7.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.7.2 入口函数：`BT.bmsExpandTextWith BC.V3`（`BmsText.hs:24`，注册 `Family.hs:36`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.7.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本。

4.7.4 term 与 param 语义：与 4.2.4 相同；`param` 不参与。

4.7.5 实施步骤：

a）执行 4.1.1 至 4.1.4；执行 4.1.7 至 4.1.8，`ver = 300`（`BmsCore.hs:24,369`）。

b）分叉点 1 走 `bsGeneric`（`BmsCore.hs:155`）：`findBad` / `scanL` 取 `bad` 与 `delta1`。

c）分叉点 2 落 `_` 分支：`postProcess` 直接返回 `c0`，C 不被使用（`BmsCore.hs:191`）。

d）分叉点 3 走 `loopK`（`BmsCore.hs:343`）：`findM` 定位 mM（`356-361`）；`cond = l == 0 || k == 1 || (matAt acc l (n-bad-mM) < matAt acc l (n-mM) && matAt acc l (n-mM) < matAt acc l n + (delta !! l))`（`349-351`），成立才加 `delta`；k 在 1..bad 轮转（`354`）。

e）执行 4.1.11、4.1.6 收尾。

4.7.6 分叉：骨架加版本参数；本版本是唯一走 `loopK` 的版本，回写条件不看 C，看相邻列的双行严格递增；C 数组虽按 200 路径算过但保持初值（`BmsCore.hs:191` 注释）。

4.7.7 错误：同 4.2.7 两条自有错误。

### 4.8 `bms-v31`（显示名 BMS v3.1）

4.8.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.8.2 入口函数：`BT.bmsExpandTextWith BC.V31`（`BmsText.hs:24`，注册 `Family.hs:37`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.8.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本。

4.8.4 term 与 param 语义：与 4.2.4 相同；`param` 不参与。

4.8.5 实施步骤：

a）执行 4.1.1 至 4.1.4；执行 4.1.7 至 4.1.8，`ver = 310`（`BmsCore.hs:25,369`）。

b）分叉点 1 走 `bsGeneric`（`BmsCore.hs:155`）。

c）分叉点 2 走 `p310`（`BmsCore.hs:221`）：先 `p200or310 c0`（`222`）；`mTop = findMTop` 找最顶非零行（`223-227`）；`checkK` 若某列在上部任一行 C=0，则把该列除首行外整列清零（`228-233`）。

d）分叉点 3 走 `loopM`（`BmsCore.hs:334`）。

e）执行 4.1.11、4.1.6 收尾。

4.8.6 分叉：骨架加版本参数；在 v2 的 `p200or310` 之上多加一轮「上部存在 0 即整列清零」的 `checkK` 修正。

4.8.7 错误：同 4.2.7 两条自有错误。

### 4.9 `bms-v32`（显示名 BMS v3.2）

4.9.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.9.2 入口函数：`BT.bmsExpandTextWith BC.V32`（`BmsText.hs:24`，注册 `Family.hs:38`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.9.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本。

4.9.4 term 与 param 语义：与 4.2.4 相同；`param` 不参与。

4.9.5 实施步骤：

a）执行 4.1.1 至 4.1.4；执行 4.1.7 至 4.1.8，`ver = 320`（`BmsCore.hs:26,369`）。

b）分叉点 1 走 `bsGeneric`（`BmsCore.hs:155`）。

c）分叉点 2 走 `p320`（`BmsCore.hs:235`）：先 `p230or320 c0`（`236`）；`findMTop` + `checkK` 同样做上部 0 整列清零（`237-247`）。

d）分叉点 3 走 `loopM`（`BmsCore.hs:334`）。

e）执行 4.1.11、4.1.6 收尾。

4.9.6 分叉：骨架加版本参数；在 v23 的 `p230or320` 之上多加一轮 `checkK` 清零修正，与 v31 对 v2 的关系对称。

4.9.7 错误：同 4.2.7 两条自有错误。

### 4.10 `bms-v33`（显示名 BMS v3.3）

4.10.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.10.2 入口函数：`BT.bmsExpandTextWith BC.V33`（`BmsText.hs:24`，注册 `Family.hs:39`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.10.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本。

4.10.4 term 与 param 语义：与 4.2.4 相同；`param` 不参与。

4.10.5 实施步骤：

a）执行 4.1.1 至 4.1.4；执行 4.1.7 至 4.1.8，`ver = 330`（`BmsCore.hs:27,369`）。

b）分叉点 1 走 `bsGeneric`（`BmsCore.hs:155`）。

c）分叉点 2 走 `p330`（`BmsCore.hs:249`）：先把 C 全清零（`250-252`）；`lmost` 取最顶非零行（`253`），置该行第 1 列 = 1（`254`）；`c3` 按 `getParentIB` 逆扫 `k=bad-1..0` 沿父列置位（`255-261`）；`c4` 把 1 向下铺到 `lmost` 行（`262-267`）；`c5` 再对其余行按父列关系补位（`268-276`）。

d）分叉点 3 走 `loopM`（`BmsCore.hs:334`）。

e）执行 4.1.11、4.1.6 收尾。

4.10.6 分叉：骨架加版本参数；C 算法为 v33 独有：先清零再从顶非零行单点向上/向下铺开。

4.10.7 错误：同 4.2.7 两条自有错误。

### 4.11 `bms-v4`（显示名 BMS v4.0）

4.11.1 模块与工具类型：族为 Bms；模块 `src/OmegaY/Fam/Bms/BmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.11.2 入口函数：`BT.bmsExpandTextWith BC.V4`（`BmsText.hs:24`，注册 `Family.hs:40`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.11.3 输入与输出：输入为 `(a,b)(c,d)[n]` 矩阵文本并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本。

4.11.4 term 与 param 语义：与 4.2.4 相同；`param` 不参与。

4.11.5 实施步骤：

a）执行 4.1.1 至 4.1.4；执行 4.1.7 至 4.1.8，`ver = 400`（`BmsCore.hs:27,369`）。

b）分叉点 1 走 `bsGeneric`（`BmsCore.hs:155`）。

c）分叉点 2 走 `p400`（`BmsCore.hs:279`）：外层 `l <- [bad,bad-1..2]`、内层 `m <- [0..row]` 调 `processM`（`280-281`）；`findPPQ` 经 `goN2` / `goO`（`289-307`）找 `(pp, q)`；`colIdx = bad - pp + 1`，`newVal = if cGet cAcc nr m colIdx == 1 && q == m then 1 else 0`（`287-288`）。

d）分叉点 3 走 `loopM`（`BmsCore.hs:334`）。

e）执行 4.1.11、4.1.6 收尾。

4.11.6 分叉：骨架加版本参数；C 算法为 v4 独有，按双层 `(l,m)` 与 `findPPQ` 比较结果逐格定 1/0。

4.11.7 错误：同 4.2.7 两条自有错误。

### 4.12 `upms`（显示名 UPMS）

4.12.1 模块与工具类型：族为 Bms；实现模块 `src/OmegaY/Fam/Bms/UpmsCore.hs`，文本外壳 `src/OmegaY/Fam/Bms/BmsText.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.12.2 入口函数：`BT.upmsExpandText`（`BmsText.hs:113`，注册 `Family.hs:25`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.12.3 输入与输出：输入为 `(a,b)(c,d)` 矩阵文本（无 `[n]` 解析口径，见 4.12.5）并给定 `--term`；输出为 `(a,b)(c,d)` 矩阵文本，列尾零按 `formatUpmsText` 裁掉。

4.12.4 term 与 param 语义：`term` 为坏部复制次数，`h = 1..term`；与 10 个 BMS 版本不同，`term < 1` 直接返回空矩阵（`UpmsCore.hs:291`），不做 `max 1` 兜底；`param` 不参与。

4.12.5 实施步骤：

a）`parseUpmsText text`（`BmsText.hs:114`；定义 `61`）逐字符扫描成 `Matrix`：按 `(` 切列、`)` 收列，数字位遇非数字不中断累加，`,` 重置当前值，空列补 0，短列尾部补 0（`70-93`）。

b）`matEmpty m`（`BmsText.hs:115`）成立时返回 `kParseError`（`116`）。

c）调用 `UC.upmsExpand m term`（`BmsText.hs:118`；`UpmsCore.hs:289`）：

1）行列 0 → `emptyMatrix`（`290`）；`term < 1` → `emptyMatrix`（`291`）。

2）`cols0` 转列列表（`295`）；`lastAllZero = all (== 0) (last cols0)`（`297`）。

3）末列全零（后继形）→ `cols1 = init cols0`，`colsToMatrix`（`300-301`）。

4）否则 `findBadRoot cols0 M.empty`（`303`；定义 `76`）：`findT` 找末列最底非零行 `t`（`80-84`），`getBParent` 取坏根列 `root`（`88`；`27`）；`Nothing` → `emptyMatrix`（`305`）。

5）`Just (BadRoot root t)`：`gCols = take root cols0`（`307`），`bCols` 取坏部（`308`），`computeDelta`（`309`；`96`），`computeVr` 算坏部验证根缓存 `vr`（`310`；`117`）。

6）`resultCols = gCols ++ bCols ++ concat [generateBh bCols delta t h root vr | h <- [1..term]]`（`311-316`；`generateBh` 定义 `275`）；`colsToMatrix resultCols`（`317`；`320`）。

d）`formatUpmsText result`（`BmsText.hs:119`；定义 `96`）：每列裁到最后一个非零行再包括号；`null out` → `kUpmsEmpty`（`120-121`）。

4.12.6 分叉：独立分支，不经过 4.1.1 至 4.1.6 的 `parseMatrix` / `bmsIsStandard` / `bmsExpand`，也不进入 4.1.7 至 4.1.11 的 `getBadSequence` / `copyBadSequence`；解析器为自有 `parseUpmsText`，坏根取法为 `findBadRoot`（`getBParent` + 祖先缓存 `getAAncestors`），回写为 `generateBh` 按 `vr` 标记乘 `h * delta`。

4.12.7 错误：`解析失败，请确认你没有使用全角括号，逗号`（`BmsText.hs:18,116`）；`后继形展开为空矩阵，或未能定位坏根`（`BmsText.hs:49,121`）；`term < 1` 与坏根 `Nothing` 都落成空矩阵、空串，不产生独立错误文本。

### 4.13 共用骨架与变体分叉的判定

4.13.1 纯共用骨架加版本参数分叉：10 个 BMS 版本为同一个 `bmsExpand` 入口，共用同一份 `getBadSequence`、`postProcess`、`copyBadSequence` 实现，差异仅由闭包传入的 `Version`（`verCode`）控制，作用位置限于 4.1.12 至 4.1.14 所列三处分叉点：取坏序列、算 C 标记、复制回写。

4.13.2 `upms` 为独立分支：不经过 BMS 文本外壳与 `bmsExpand`，解析、坏根取法与回写均为自有实现（见 4.12.6）。

4.13.3 未接线的残枝：`bmsTruncateFs`（`BmsText.hs:39`）与 `upmsTruncateFs`（`BmsText.hs:125`）只在本模块导出，`Family.hs` 未把它们接进任何 `nCaps`，不是入口函数。
