# Gms（17 个 id：`gms-gbms-omega-p` `gms-gbms-pqss` `gms-gbms-qss` `gms-gbms-full` `gms-gbms-weird` `gms-upms-omega-p` `gms-upms-pqss` `gms-upms-qss` `gms-upms-full` `gms-upms-weird` `gms-lpms2-omega-p` `gms-lpms2-pqss` `gms-lpms2-qss` `gms-lpms2-full` `gms-lpms2-weird` `lpms` `lptss`）

## 1 范围

1.1 本族规定把 BM 矩阵文本解析为矩形矩阵，按 `term` 展开序号经 System 与 Proj 两组注册参数分叉执行增量列构造、候选比较与零行裁剪，再序列化回 BM 矩阵文本的行为。

1.2 本族由两套内核构成：前 15 个 `gms-*` id 为底层系统与投影的 3×5 笛卡尔积，共用同一份 `GmsCore` 内核；`lpms`、`lptss` 走另一条 `LpmsCore` 提升状态机路径。本族是全仓库唯一跨族复用 `Bmlike.Share.parseBm` 的族（`Common.hs:31`）；Bmlike 自己的 id 由 Bmlike 族手册规定，本册不写。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的第一链，即矩阵系链（父项链 → 取坏部 → 复制提升 → 序列化）。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；Bmlike 族的实现；`TextCaps` 之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Notation/Types.hs`（第 61、64 行）：`expandNotation` 及其 `TextCaps` 分支。
- `src/OmegaY/Fam/Gms/Family.hs`（第 10-11、12-13、14-15、16-17、18-19、20-21、22-23、24-25、26-27、28-29、30-31、32-33、34-35、36-37、38-39、40、41 行）：各 id 的注册闭包。
- `src/OmegaY/Fam/Gms/Common.hs`（第 50、64、93、126、136、150、156 行）：解析、比较、裁剪、序列化与矩阵转换原语。
- `src/OmegaY/Fam/Gms/GmsCore.hs`（第 21、87、128、149、194、302、382、399-409、400-401、403-405、407-409、413、425、445、456、457、459、461、463-466、468、470-472、474、476、478、487、496、499、502-503、506、508 行）：`runGms` 骨架与 System、Proj 分叉实现。
- `src/OmegaY/Fam/Gms/LpmsCore.hs`（第 14、17、39、61、309、336、451、510、662、664、678、680、681、683、686-687、692、693-695、696 行）：`runLpms` 提升状态机骨架。
- `src/OmegaY/Fam/Bmlike/Share.hs`（第 34、211 行）：`parseBm` 与解析失败文本。
- `src/OmegaY/Registry.hs`（`idOrder`）：本族 17 个 id 的登记次序。
- 《00-common.md》4.2、4.6：工具类型分派与注册构造器的接线规则。
- `docs/diagrams/04-kernel-flow/`：矩阵系链的图示。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。本族 17 个 id 分属 `GmsCore` 与 `LpmsCore` 两套内核。

3.2 BM 矩阵
以 `(a,b)(c,d)` 形式书写的二维整数矩阵文本，由 `parseBmExpr` 解析。

3.3 System 判据
`oldFiniteFs` 在 `index >= 2` 时按 `SysGBMS`、`SysUPMS`、`SysLPMS2` 取值选择增量列构造支路的分叉判据，行号见 `GmsCore.hs:399-409`。

3.4 Proj 判据
在候选比较与结果裁剪阶段按 `ProjOmegaP`、`ProjPQSS`、`ProjQSS`、`ProjFull`、`ProjWeirdlyFull` 取值选择比较次序与零行裁剪方式的分叉判据。

3.5 共用骨架
本族各 id 共同执行的实现步骤序列，即 4.1 所列 4.1.1 至 4.1.14。

3.6 分叉
自共用骨架某一步起，因注册参数不同而进入不同分支的行为。

3.7 活入口
同一文件内存在两支实现函数时，实际经注册表被调用的一支。

3.8 兜底
实现函数在输入缺省、为零或越界时自行采用的替代值或替代路径，例如 `max 0 n0`。

3.9 残枝（未接线函数）
原实现中某项特性被移除后仍保留在源码、且未经注册表接线的函数分支；残枝不参与运行。

3.10 提升状态机
`LpmsCore` 中经 `makePrep` 定位根列与层数、再由 `foldl stepState` 逐状态推进的提升展开路径。

3.11 父项链与极限上下文
`prepareLimitContext a`（`GmsCore.hs:87`）经 `computeParents`（`GmsCore.hs:21`）为有限序列构造建立的父项链与极限取值上下文。

3.12 增量列
System 支路为极限情形追加构造的列，如 `buildGbmsD` 产生的 `gbmsD`、`buildUpms` 产生的 `Y / v / D` 矩阵、`buildLpms2X` 产生的 X 列。

3.13 `kParseError`
解析失败或内核返回 `Nothing` 时返回的错误标记；在 `TextCaps` 路径下表现为普通返回串。

## 4 要求

### 4.1 共用骨架

4.1.1 解析（`runGms` 骨架第 1 步）：`parseBmExpr`（`src/OmegaY/Fam/Gms/Common.hs:156`，即 `Bmlike.Share.parseBm`，`src/OmegaY/Fam/Bmlike/Share.hs:211`）解析 BM 矩阵文本；返回 `Nothing` 时应返回 `kParseError`（`src/OmegaY/Fam/Gms/GmsCore.hs:499`）。

4.1.2 取矩形矩阵（`runGms` 骨架第 2 步）：`beMat e` 取矩形矩阵；`matCols m == 0` 时应直接返回空串 `""`（`GmsCore.hs:502-503`）。

4.1.3 矩阵转换（`runGms` 骨架第 3 步）：`fromMatrix m`（`Common.hs:150`）应把矩形 Matrix 转成列向量表 `FMat = [Col]`。

4.1.4 候选序号选取（`runGms` 骨架第 4 步）：`fs a term system proj`（`GmsCore.hs:506`，定义 `GmsCore.hs:476`）：`index < 0` 时应 `throwGms`（`GmsCore.hs:478`）；先经 `rawAdjustedFs a 0` 取基准，再由 `go` 按 `rawIndex` 递增取候选，以 `compareFor proj` 比较，相同则跳过、不同则接受为下一逻辑序号；`rawIndex > index + 10000` 时应 `throwGms`（`GmsCore.hs:487`）。

4.1.5 基准调整（`runGms` 骨架第 5 步）：`rawAdjustedFs`（`GmsCore.hs:468`）：`index >= 2` 时先取 `oldFiniteFs a 1` / `oldFiniteFs a 2`，按两者长度决定 `oldIndex`（`GmsCore.hs:470-472`）；再取 `oldFiniteFs a oldIndex system`；按 `trimEnabled proj` 决定结果是否经 `trimZeroRows`（`Common.hs:126`）。

4.1.6 有限序列构造（`runGms` 骨架第 6 步）：`oldFiniteFs`（`GmsCore.hs:382`）：空矩阵应返回 `[]`；末列全零（`isZeroCol`，`Common.hs:64`）时应砍末列；否则由 `prepareLimitContext a`（`GmsCore.hs:87`）建父项链与极限上下文（`computeParents`，`GmsCore.hs:21`）；`index == 0` 取 `lcAPrime`、`index == 1` 取 `lcFs1`；`index >= 2` 进入 System 判据（见 4.1.15）。

4.1.7 序列化（`runGms` 骨架第 7 步）：结果为 `Just result` 时应经 `fmatToString result`（`Common.hs:136`）；为 `Nothing` 时应返回 `kParseError`（`GmsCore.hs:508`）。

4.1.8 解析（`runLpms` 骨架第 1 步）：`parseBmExpr text`（`Common.hs:156`）；返回 `Nothing` 时应返回 `kParseError`（`src/OmegaY/Fam/Gms/LpmsCore.hs:683`）。

4.1.9 取矩形矩阵（`runLpms` 骨架第 2 步）：`beMat e`；`matCols m == 0` 时应返回 `""`（`LpmsCore.hs:686-687`）。

4.1.10 归一化（`runLpms` 骨架第 3 步）：`inp = fromMatrix m`（`Common.hs:150`）；`rows = maxRows inp`（`LpmsCore.hs:14`）；`std = standardize inp rows`（`LpmsCore.hs:17`）。

4.1.11 预检（`runLpms` 骨架第 4 步）：`legal inp && not (lastAllZero std)`（`LpmsCore.hs:692`；`legal` 见 `LpmsCore.hs:39`、`lastAllZero` 见 `LpmsCore.hs:61`）不成立时，应砍末列 `dropped = init inp`，返回 `fmatToString (standardize dropped rows)`（`LpmsCore.hs:693-695`）。

4.1.12 展开调用（`runLpms` 骨架第 5 步）：预检成立时应调用 `lpmsFs inp term`（`LpmsCore.hs:696`，定义 `LpmsCore.hs:662`）：`n = max 0 n0`（`LpmsCore.hs:664`）；`legal` 失败应返回 `[]`；末列全零应砍末列；`rows < 3 || val (last m) 2 == 0` 时应调用 `bmsFs m n rows`（`LpmsCore.hs:309`）；否则以 `lpmsFs (lpmsSingle m) n` 递归（`LpmsCore.hs:678`）。

4.1.13 提升状态机单轮（`runLpms` 骨架第 6 步）：`lpmsSingle`（`LpmsCore.hs:451`）：`makePrep`（`LpmsCore.hs:203`）定位根列 `root` 与层数 `t`，失败应返回 `[]`；成功后由 `foldl stepState`（`LpmsCore.hs:510`）跑提升状态机，收尾组装并 `standardize`。

4.1.14 序列化（`runLpms` 骨架第 7 步）：结果统一经 `fmatToString`（`Common.hs:136`）序列化。

4.1.15 分叉判据一：System（在 4.1.6 `oldFiniteFs` 内生效，`GmsCore.hs:399-409`）

a）`SysGBMS`（或 `lcK ctx <= 1`）：`buildGbmsD ctx`（`GmsCore.hs:128`）造 GBMS 增量列 `gbmsD`，交 `projectionRecurrence ctx gbmsD index`（`GmsCore.hs:149`）拼列。

b）`SysUPMS`：`buildUpms ctx`（`GmsCore.hs:194`）造 `Y / v / D` 矩阵，交 `projectionRecurrence ctx (urD upms) index`。

c）`SysLPMS2`：在 UPMS 结果上 `buildLpms2X ctx upms []`（`GmsCore.hs:302`）造 X 列，`next = lcFs1 ++ xMat`，再以 `oldFiniteFs next (index - 1) system` 递归一轮。

4.1.16 分叉判据二：Proj（在 4.1.4、4.1.5 步生效）

a）`trimEnabled proj`（`GmsCore.hs:456`）：仅 `ProjFull` / `ProjWeirdlyFull` 对结果 `trimZeroRows`（`GmsCore.hs:474`）。

b）`compareFor proj`（`GmsCore.hs:459`）：仅 `ProjWeirdlyFull` 先比 `rowCount`（`Common.hs:50`），其余走 `matCompare`（`Common.hs:93`）。

c）注：`limitBuilder`（`GmsCore.hs:413`）、`limitFull`（`GmsCore.hs:425`）、`limitWeirdlyFull`（`GmsCore.hs:445`）在族内有定义，但 `runGms` 活路径上没有调用点，属未接线的残枝。

### 4.2 `gms-gbms-omega-p`（显示名 GMS GBMS ω-P）

4.2.1 模块与工具类型：族为 Gms；装配模块 `src/OmegaY/Fam/Gms/Family.hs`（注册第 10-11 行），实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.2.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysGBMS G.ProjOmegaP`（`Family.hs:11`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.2.3 输入与输出：输入为 BM 矩阵文本 `(a,b)(c,d)` 并给定 `--term`；输出为 BM 矩阵文本。

4.2.4 term 与 param 语义：`term` 即 `fs` 的展开序号 `index`，原样传入（`GmsCore.hs:506`），无 `max 1` 兜底；`index < 0` 走 `throwGms`；`param` 不参与。

4.2.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysGBMS`（`GmsCore.hs:400-401`），Proj 判据为 `ProjOmegaP`（标准比较、不裁零行）。

4.2.6 分叉：骨架加参数差异；System=GBMS 用 `buildGbmsD` 增量列，Proj=ω-P 走默认 `matCompare` 且不 `trimZeroRows`。

4.2.7 错误：解析失败或内核 `Nothing` 时返回 `解析失败，请确认你没有使用全角括号，逗号`（`GmsCore.hs:499` / `GmsCore.hs:508`，文本定义 `Bmlike/Share.hs:34`）；空矩阵返回空串 `""`（`GmsCore.hs:503`），非错误；工具类型分派见《00-common.md》4.2 所列三种工具类型分支（`TextCaps` 路径不做校验）。

### 4.3 `gms-gbms-pqss`（显示名 GMS GBMS pQSS）

4.3.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:12-13`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.3.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysGBMS G.ProjPQSS`（`Family.hs:13`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.3.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.3.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.3.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysGBMS`，Proj 判据为 `ProjPQSS`（标准比较、不裁零行）。

4.3.6 分叉：骨架加参数差异；System=GBMS，Proj=pQSS 走默认 `matCompare` 且不 `trimZeroRows`。

4.3.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.4 `gms-gbms-qss`（显示名 GMS GBMS QSS）

4.4.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:14-15`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.4.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysGBMS G.ProjQSS`（`Family.hs:15`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.4.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.4.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.4.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysGBMS`，Proj 判据为 `ProjQSS`（标准比较、不裁零行）。

4.4.6 分叉：骨架加参数差异；System=GBMS，Proj=QSS 走默认 `matCompare` 且不 `trimZeroRows`。

4.4.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.5 `gms-gbms-full`（显示名 GMS GBMS Full）

4.5.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:16-17`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.5.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysGBMS G.ProjFull`（`Family.hs:17`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.5.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.5.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.5.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysGBMS`，Proj 判据为 `ProjFull`：结果经 `trimZeroRows`（`GmsCore.hs:474`，`trimEnabled` `GmsCore.hs:457`），比较仍用 `matCompare`（`GmsCore.hs:461`）。

4.5.6 分叉：骨架加参数差异；System=GBMS，Proj=Full 是两个会裁零行的投影之一。

4.5.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.6 `gms-gbms-weird`（显示名 GMS GBMS Weirdly Full）

4.6.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:18-19`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.6.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysGBMS G.ProjWeirdlyFull`（`Family.hs:19`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.6.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.6.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.6.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysGBMS`，Proj 判据为 `ProjWeirdlyFull`：结果裁零行（`GmsCore.hs:474`），且比较先比 `rowCount`、相同再 `matCompare`（`GmsCore.hs:463-466`）。

4.6.6 分叉：骨架加参数差异；System=GBMS，Proj=WeirdlyFull 是唯一改比较次序的投影，同时裁零行。

4.6.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.7 `gms-upms-omega-p`（显示名 GMS UPMS ω-P）

4.7.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:20-21`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.7.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysUPMS G.ProjOmegaP`（`Family.hs:21`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.7.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.7.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.7.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysUPMS`（`GmsCore.hs:403-405`），Proj 判据为 `ProjOmegaP`（标准比较、不裁零行）。

4.7.6 分叉：骨架加参数差异；System=UPMS 先 `buildUpms` 造 `Y/v/D`，Proj=ω-P 走默认比较。

4.7.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.8 `gms-upms-pqss`（显示名 GMS UPMS pQSS）

4.8.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:22-23`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.8.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysUPMS G.ProjPQSS`（`Family.hs:23`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.8.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.8.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.8.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysUPMS`，Proj 判据为 `ProjPQSS`（标准比较、不裁零行）。

4.8.6 分叉：骨架加参数差异；System=UPMS，Proj=pQSS 走默认比较。

4.8.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.9 `gms-upms-qss`（显示名 GMS UPMS QSS）

4.9.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:24-25`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.9.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysUPMS G.ProjQSS`（`Family.hs:25`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.9.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.9.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.9.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysUPMS`，Proj 判据为 `ProjQSS`（标准比较、不裁零行）。

4.9.6 分叉：骨架加参数差异；System=UPMS，Proj=QSS 走默认比较。

4.9.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.10 `gms-upms-full`（显示名 GMS UPMS Full）

4.10.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:26-27`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.10.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysUPMS G.ProjFull`（`Family.hs:27`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.10.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.10.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.10.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysUPMS`，Proj 判据为 `ProjFull`：结果裁零行（`GmsCore.hs:474`），比较仍用 `matCompare`。

4.10.6 分叉：骨架加参数差异；System=UPMS，Proj=Full 裁零行。

4.10.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.11 `gms-upms-weird`（显示名 GMS UPMS Weirdly Full）

4.11.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:28-29`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.11.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysUPMS G.ProjWeirdlyFull`（`Family.hs:29`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.11.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.11.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.11.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysUPMS`，Proj 判据为 `ProjWeirdlyFull`：裁零行，比较先比 `rowCount`（`GmsCore.hs:463-466`）。

4.11.6 分叉：骨架加参数差异；System=UPMS，Proj=WeirdlyFull 改比较次序且裁零行。

4.11.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.12 `gms-lpms2-omega-p`（显示名 GMS LPMS2 ω-P）

4.12.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:30-31`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.12.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysLPMS2 G.ProjOmegaP`（`Family.hs:31`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.12.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.12.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.12.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysLPMS2`（`GmsCore.hs:407-409`）：`buildLpms2X` 造 X 列后 `oldFiniteFs` 递归一轮；Proj 判据为 `ProjOmegaP`（标准比较、不裁零行）。

4.12.6 分叉：骨架加参数差异；System=LPMS2 独有「造 X 列 + 递归」支路，Proj=ω-P 走默认比较。

4.12.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.13 `gms-lpms2-pqss`（显示名 GMS LPMS2 pQSS）

4.13.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:32-33`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.13.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysLPMS2 G.ProjPQSS`（`Family.hs:33`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.13.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.13.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.13.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysLPMS2`，Proj 判据为 `ProjPQSS`（标准比较、不裁零行）。

4.13.6 分叉：骨架加参数差异；System=LPMS2 递归支路，Proj=pQSS 走默认比较。

4.13.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.14 `gms-lpms2-qss`（显示名 GMS LPMS2 QSS）

4.14.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:34-35`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.14.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysLPMS2 G.ProjQSS`（`Family.hs:35`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.14.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.14.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.14.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysLPMS2`，Proj 判据为 `ProjQSS`（标准比较、不裁零行）。

4.14.6 分叉：骨架加参数差异；System=LPMS2 递归支路，Proj=QSS 走默认比较。

4.14.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.15 `gms-lpms2-full`（显示名 GMS LPMS2 Full）

4.15.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:36-37`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.15.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysLPMS2 G.ProjFull`（`Family.hs:37`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.15.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.15.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.15.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysLPMS2`，Proj 判据为 `ProjFull`：结果裁零行（`GmsCore.hs:474`），比较仍用 `matCompare`。

4.15.6 分叉：骨架加参数差异；System=LPMS2 递归支路，Proj=Full 裁零行。

4.15.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.16 `gms-lpms2-weird`（显示名 GMS LPMS2 Weirdly Full）

4.16.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/GmsCore.hs`（注册 `Family.hs:38-39`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.16.2 入口函数：`GmsCore.runGms`（`GmsCore.hs:496`），注册闭包 `G.runGms G.SysLPMS2 G.ProjWeirdlyFull`（`Family.hs:39`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.16.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.16.4 term 与 param 语义：与 4.2.4 相同，`term` 即 `fs` 的 `index`；`param` 不参与。

4.16.5 实施步骤：执行 4.1.1 至 4.1.7；System 判据取 `SysLPMS2`，Proj 判据为 `ProjWeirdlyFull`：裁零行，比较先比 `rowCount`（`GmsCore.hs:463-466`）。

4.16.6 分叉：骨架加参数差异；System=LPMS2 递归支路，Proj=WeirdlyFull 改比较次序且裁零行。

4.16.7 错误：同 4.2.7（`GmsCore.hs:499` / `GmsCore.hs:508` / `GmsCore.hs:503`）。

### 4.17 `lpms`（显示名 LPMS）

4.17.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/LpmsCore.hs`（注册 `Family.hs:40`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.17.2 入口函数：`LpmsCore.runLpms`（`LpmsCore.hs:680`），注册闭包 `L.runLpms False`（`Family.hs:40`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.17.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.17.4 term 与 param 语义：`term` 进入 `lpmsFs` 为 `n0`，`n = max 0 n0`（`LpmsCore.hs:664`）；`bmsFs` 用 `n` 作为 B 部复制上界（`LpmsCore.hs:336`）；`param` 不参与。

4.17.5 实施步骤：执行 4.1.8 至 4.1.14；`runLpms` 首参 `isLptss = False`（`Family.hs:40`）。

4.17.6 分叉：与 `lptss` 共用同一份 `LpmsCore` 引擎；源码里 `isLptss` 形参在 `runLpms` 函数体内未被读取（`LpmsCore.hs:681` 绑定后无引用），两条路径在当前实现下行为一致。

4.17.7 错误：解析失败返回 `解析失败，请确认你没有使用全角括号，逗号`（`LpmsCore.hs:683`，文本定义 `Bmlike/Share.hs:34`）；空矩阵返回空串 `""`（`LpmsCore.hs:687`）；`legal` 失败 / `findRoot` / `makePrep` 失败时内部退化为 `[]` 或砍末列，不产生错误文本；工具类型分派见《00-common.md》4.2 所列三种工具类型分支。

### 4.18 `lptss`（显示名 LPTSS）

4.18.1 模块与工具类型：族为 Gms；实现模块 `src/OmegaY/Fam/Gms/LpmsCore.hs`（注册 `Family.hs:41`）；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.18.2 入口函数：`LpmsCore.runLpms`（`LpmsCore.hs:680`），注册闭包 `L.runLpms True`（`Family.hs:41`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.18.3 输入与输出：输入为 BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.18.4 term 与 param 语义：与 4.17.4 相同，`term` 进入 `lpmsFs` 的 `n0`，`n = max 0 n0`；`param` 不参与。

4.18.5 实施步骤：执行 4.1.8 至 4.1.14；`runLpms` 首参 `isLptss = True`（`Family.hs:41`）。

4.18.6 分叉：与 `lpms` 共用同一份 `LpmsCore` 引擎；`isLptss` 形参在函数体内未被读取（`LpmsCore.hs:681`），当前实现下与 `lpms` 无行为分叉。

4.18.7 错误：同 4.17.7（`LpmsCore.hs:683` / `LpmsCore.hs:687`）。
