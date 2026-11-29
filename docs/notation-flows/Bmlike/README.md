# Bmlike（9 个 id：`bsm` `bhm` `1-bm-bhm` `2-bm-bhm` `3-bm-bhm` `cms` `dsm` `blm` `wmm`）

## 1 范围

1.1 本族规定把 `(a,b)(c,d)` BM 矩阵文本经解析、标准/极限形检查、取坏根、复制坏部后序列化为 BM 矩阵文本的行为。

1.2 本族与其他矩阵系族的关系：本族为矩阵系中除 BMS 外的 BM 记号，共六套算法（BSM/BHM/CMS/DSM/BLM/wMM）9 个 id；共用 `Share.hs` 的解析、父项链、比较与标准化工具，各 id 的坏根选取与回写算法各自独立。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的第一链（矩阵系），链内流程为 `parseMatrix`（本族为 `parseBm`）→ 标准/极限形检查 → 取坏根 → 复制坏部 → 矩阵序列化。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；其他族的实现；`TextCaps` 之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Fam/Bmlike/Share.hs`：共用解析、父项链、比较与标准化工具。
- `src/OmegaY/Fam/Bmlike/Bsm.hs`、`Bhm.hs`、`Cms.hs`、`Dsm.hs`、`Blm.hs`、`Wmm.hs`：各 id 的实现模块。
- `src/OmegaY/Fam/Bmlike/Family.hs`（第 15-26 行）：本族 id 的注册构造器。
- `src/OmegaY/Notation/Types.hs`：`expandNotation` 及其 `TextCaps` 分支。
- 《00-common.md》4.2、4.6：工具类型分派与注册构造器的接线规则。
- `docs/diagrams/04-kernel-flow/`：矩阵系链的图示。

## 3 术语和定义

3.1 坏根
坏部复制所依据的根列或根项，由各 id 的选根判据定位。

3.2 坏部
坏根之后待复制回写的列区段。

3.3 父项链
`parentsOf`（`Share.hs:79`）、`parentAtOf`（`Share.hs:99`）构造的父项回溯链。

3.4 极限形（limit）
`isLimit m`（`Share.hs:135`）判定的形态，末列首行大于 0；非 limit 经 `dropLastColumn` 处理。

3.5 标准化
`standardizeMatrix 0`（`Share.hs:67`）对行高不足补 0 行；`normalizeMatrix`（`Share.hs:54`）按各列高度裁行。

3.6 活入口（生效函数）
同一文件内两支实现函数时，实际经注册表被调用的一支。经 `textAlterNotation` 注册者，活入口为第二个参数。

3.7 残枝（未接线函数）
未接入任何 `nCaps` 的第一支函数，不参与运行。

3.8 共用骨架
本族 9 个 id 在文本层共同执行的判定序列，即 4.1.1 至 4.1.6。

3.9 分叉
自共用骨架某一步起，因注册参数或选根判据不同而进入不同分支的行为。

3.10 后缀（suffix）
`nCaps` 中携带的固定字符串。本族九个 id 后缀均为 `""`。

## 4 要求

### 4.1 共用骨架

4.1.1 解析：入口先 `parseBm text`（`Share.hs:212`），去首尾空白，按 `()` 切列、逗号切数；返回 `Nothing` 时应取 `kParseError`（`Share.hs:34`，错误文本见 4.3.7）。

4.1.2 空矩阵判定：返回 `Just e` 后，`matCols (beMat e) == 0` 成立时应返回空串 `""`。各模块入口同款判定：`Bsm.hs:15`、`Bhm.hs:18`、`Cms.hs:18`、`Dsm.hs:21`、`Blm.hs:17`、`Wmm.hs:22`。

4.1.3 极限形判定：部分 id 再判 `isLimit m`（`Share.hs:135`：末列首行 > 0）；非 limit 时应 `dropLastColumn m`（`Share.hs:139`）后 `matrixToBmString`（`Share.hs:270`）。只有 `bhm` / `1..3-bm-bhm`（经 `fsWith`）/ `dsm` / `wmm` 走这条；`bsm` / `cms` / `blm` 没有 `isLimit` 判定。

4.1.4 标准化：进核心前应执行 `standardizeMatrix 0`（`Share.hs:67`，行高不足补 0 行）；结果侧按需执行 `normalizeMatrix`（`Share.hs:54`，按各列高度裁行）。

4.1.5 共用工具：父项链 `parentsOf`（`Share.hs:79`）、`parentAtOf`（`Share.hs:99`）、列/矩阵比较 `columnCompare`（`Share.hs:121`）/ `compareMat`（`Share.hs:125`）、`bm4Expand`（`Share.hs:165`）。

4.1.6 输出：矩阵形走 `matrixToBmString`（`Share.hs:270`，空列显示 `(0)`）；列列表形走各模块自带 `colsToString`（口径相同）。九个 id 后缀都是 `""`（`Family.hs:15-26`）。

### 4.2 注册口径：活入口

4.2.1 `textAlterNotation` 会丢弃第一个函数参数（见《00-common.md》4.6），活入口一律为第二个。各 id 的注册构造器、活入口与未接线残枝见表 1。

表 1 注册构造器与活入口

| id | 注册构造器 | 活入口（第二支） | 未接线的残枝（第一支） |
|---|---|---|---|
| `bsm` | `textAlterNotation`（`Family.hs:15`） | `Bsm.expandText`（两支同名同体） | 无独立残枝：第一支也是 `Bsm.expandText` |
| `bhm` | `textAlterNotation`（`Family.hs:16`） | `Bhm.expandAlter`（`Bhm.hs:29`） | `Bhm.expandFs`（`Bhm.hs:25`）未接线 |
| `1-bm-bhm` | `textAlterNotation`（`Family.hs:17-18`） | `Bhm.expandNAlter 1`（`Bhm.hs:37`） | `Bhm.expandNFs 1`（`Bhm.hs:33`）未接线 |
| `2-bm-bhm` | `textAlterNotation`（`Family.hs:19-20`） | `Bhm.expandNAlter 2`（`Bhm.hs:37`） | `Bhm.expandNFs 2`（`Bhm.hs:33`）未接线 |
| `3-bm-bhm` | `textAlterNotation`（`Family.hs:21-22`） | `Bhm.expandNAlter 3`（`Bhm.hs:37`） | `Bhm.expandNFs 3`（`Bhm.hs:33`）未接线 |
| `cms` | `textNotation`（`Family.hs:23`） | `Cms.expandText`（`Cms.hs:14`） | 无 |
| `dsm` | `textAlterNotation`（`Family.hs:24`） | `Dsm.expandAlter`（`Dsm.hs:14`） | `Dsm.expandFs`（`Dsm.hs:11`）未接线 |
| `blm` | `textNotation`（`Family.hs:25`） | `Blm.expandText`（`Blm.hs:13`） | 无 |
| `wmm` | `textAlterNotation`（`Family.hs:26`） | `Wmm.expandAlter`（`Wmm.hs:15`） | `Wmm.expandFs`（`Wmm.hs:12`）未接线 |

4.2.2 残枝与活入口的差别只在 `shorter` / `strong` 布尔位：FS 支传 `True`，alter 支传 `False`（`Bhm.hs:26,30,34,38`；`Dsm.hs:11,14`；`Wmm.hs:12,15`）。

### 4.3 `bsm`（显示名 BSM）

4.3.1 模块与工具类型：族为 Bmlike；模块 `src/OmegaY/Fam/Bmlike/Bsm.hs`；工具类型为文本型 `TextCaps`（注册走 `textAlterNotation`，两支同为 `Bsm.expandText`，`Family.hs:15`），后缀为 `""`。

4.3.2 入口函数：`Bsm.expandText`（`Bsm.hs:11`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.3.3 输入与输出：输入为 `(a,b)(c,d)` BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.3.4 term 与 param 语义：`term` 为坏部复制轮次，取 `if term < 1 then 1 else term`（`Bsm.hs:18`）；`param` 不参与。

4.3.5 实施步骤：

a）`parseBm`（`Bsm.hs:12`）；`Nothing` → `kParseError`（`13`）；`matCols == 0` → `""`（`15`）。

b）`bsmExpand`（`18`；定义 `86`）：`standardizeMatrix 0`（`87`）；`nc == 0` 原样返回（`89-90`）；`expandBody`（`91`；定义 `94`）。

c）`expandBody`：`parentsOf` 建父项链（`99`）；`prefix` 截掉末列（`100-101`）；`lastNonzero` 取末列最底非零行 `lnz`（`103-109`）；`specialRoots` 沿 `lnz` 行父项链回溯（`112-116`）；`roots` 沿 `lnz-1` 行回溯后按父项属于 `specialRoots` 过滤（`119-127`）。

d）`lnz < 0` 或 `null roots` → `prefix`（`130-131`）；否则 `pickAndExpand`（`132,139`）。

e）`pickRoot`（`152`）逐个候选根比较：属 `specialRoots` 的走末行以外行值比对（`157-160`），其余走 `expansionAppend` 造候选段再 `compareMat cand threshold < 0`（`162-164`）；选定 `rActual` 后 `delta`（`142`；定义 `38`）、`expansion`（`143`；定义 `49`）按 `term` 轮次补列。

f）顶行全零则裁掉（`145-147`），`normalizeMatrix`（`148`），`matrixToBmString`（`17`）。

4.3.6 分叉：共用 4.1 所列骨架；无 `isLimit` 判定。选根判据为 BSM 独有（特殊根 / 普通根两套比较），回写用 `ascending`（`24`）沿父链判上升。

4.3.7 错误：`解析失败，请确认你没有使用全角括号，逗号`（`Share.hs:34`，经 `Bsm.hs:13`）；空矩阵落成 `""`，无其它自有错误文本。

### 4.4 `bhm`（显示名 BHM）

4.4.1 模块与工具类型：族为 Bmlike；模块 `src/OmegaY/Fam/Bmlike/Bhm.hs`；工具类型为文本型 `TextCaps`（`textAlterNotation` 第二支，`Family.hs:16`），后缀为 `""`。

4.4.2 入口函数：`Bhm.expandAlter`（`Bhm.hs:29`），由 `expandNotation` 的 `TextCaps` 分支调用；另一支 `Bhm.expandFs`（`Bhm.hs:25`）未接线。

4.4.3 输入与输出：输入为 `(a,b)(c,d)` BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.4.4 term 与 param 语义：`term` 为展开轮次 `index`，`computeExpansion` 里 `w <- [1..index+1]`（`Bhm.hs:92`）；代码内不做 `max 1` 兜底；`param` 不参与。

4.4.5 实施步骤：

a）`fsWith text term False core`（`30`；定义 `14`）：`parseBm`（`15`）；`Nothing` → `kParseError`（`16`）；`matCols == 0` → `""`（`18`）；`not (isLimit m)` → `matrixToBmString (dropLastColumn m)`（`19`）；否则 `matrixToBmString (normalizeMatrix (core m term False))`（`20`）。

b）core = `\m idx _ -> bhmExpand m idx False`（`30`）；`bhmExpand`（定义 `107`）：`standardizeMatrix 0`（`108`）；`nc == 0` 原样（`110-111`）；`body`（`112`；定义 `115`）。

c）`body`：`parentsOf`（`120`）；`pr = parentAtOf pTab right top`（`121`）；`specialRoot`（`122`）；`rawRoots` / `roots`（`124-131`）；`top < 0` 或 `null roots` → `dropLastColumn m`（`134-135`）。

d）`aMap = ascensionThresholds`（`138`；定义 `48`）；`vMap = ascensionVector`（`139`；定义 `68`）；`threshold = extend`（`140`；定义 `100`）；`pick`（`147`）按 `compareMat cand threshold < 0` 选根。

e）`computeExpansion`（`145`；定义 `84`）：基底列 + `ascendVector`（`73`）补列，`shorter=False` 保留最后一轮（`93-95`）。

4.4.6 分叉：共用 4.1.3 所列 `isLimit` 出口；选根与阈值表为 BHM 本体。alter 支 `shorter=False`；未接线的 `expandFs` 是 `shorter=True` 版。

4.4.7 错误：`解析失败，请确认你没有使用全角括号，逗号`（`Share.hs:34`，经 `Bhm.hs:16`）；非 limit / 无坏根出口走 `dropLastColumn` 序列化，无独立错误文本。

### 4.5 `1-bm-bhm`（显示名 1BM-BHM）

4.5.1 模块与工具类型：族为 Bmlike；模块 `src/OmegaY/Fam/Bmlike/Bhm.hs`；工具类型为文本型 `TextCaps`（`textAlterNotation` 第二支，`Family.hs:17-18`），后缀为 `""`。

4.5.2 入口函数：`Bhm.expandNAlter 1`（`Bhm.hs:37`），由 `expandNotation` 的 `TextCaps` 分支调用；另一支 `Bhm.expandNFs 1`（`Bhm.hs:33`）未接线。

4.5.3 输入与输出：输入为 `(a,b)(c,d)` BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.5.4 term 与 param 语义：`term` 为展开轮次 `index`；固定参数 `n = 1`；`param` 不参与。

4.5.5 实施步骤：

a）`fsWith text term False (\m idx _ -> bmBhmExpand m idx 1 False)`（`38`）；`fsWith` 内判定同 4.4.5 a）。

b）`bmBhmExpand`（定义 `157`）：`standardizeMatrix 0`（`158`）；`nc == 0` 原样（`159-160`）；`top < 0` → `dropLastColumn m`（`163-164`）。

c）判据 `top < n`（`166`，`n = 1`）：成立 → `bm4Expand m index shorter`（`167`；`Share.hs:165`）；否则 → `bhmExpand m index shorter`（`168`，步骤同 4.4.5 c）至 e）。

4.5.6 分叉：在 BHM 本体前多一层 `top < n` 分流：行高不足固定阈值 `n=1` 时走 Share 的 `bm4Expand` 通用骨架，否则走 BHM 本体；`n` 在注册时写死。

4.5.7 错误：同 4.4.7（`kParseError` 经 `Bhm.hs:16`）。

### 4.6 `2-bm-bhm`（显示名 2BM-BHM）

4.6.1 模块与工具类型：族为 Bmlike；模块 `src/OmegaY/Fam/Bmlike/Bhm.hs`；工具类型为文本型 `TextCaps`（`textAlterNotation` 第二支，`Family.hs:19-20`），后缀为 `""`。

4.6.2 入口函数：`Bhm.expandNAlter 2`（`Bhm.hs:37`），由 `expandNotation` 的 `TextCaps` 分支调用；另一支 `Bhm.expandNFs 2`（`Bhm.hs:33`）未接线。

4.6.3 输入与输出：输入为 `(a,b)(c,d)` BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.6.4 term 与 param 语义：`term` 为展开轮次 `index`；固定参数 `n = 2`；`param` 不参与。

4.6.5 实施步骤：

a）`fsWith text term False (\m idx _ -> bmBhmExpand m idx 2 False)`（`38`）。

b）`bmBhmExpand`（`157`）：标准化、空矩阵、`top < 0` 判定同 4.5.5 b）。

c）判据 `top < n`（`166`，`n = 2`）：成立 → `bm4Expand`（`167`）；否则 → `bhmExpand`（`168`）。

4.6.6 分叉：与 4.5 同一份函数体，仅固定参数 `n = 2`，`top < 2` 才走 `bm4Expand`。

4.6.7 错误：同 4.4.7（`kParseError` 经 `Bhm.hs:16`）。

### 4.7 `3-bm-bhm`（显示名 3BM-BHM）

4.7.1 模块与工具类型：族为 Bmlike；模块 `src/OmegaY/Fam/Bmlike/Bhm.hs`；工具类型为文本型 `TextCaps`（`textAlterNotation` 第二支，`Family.hs:21-22`），后缀为 `""`。

4.7.2 入口函数：`Bhm.expandNAlter 3`（`Bhm.hs:37`），由 `expandNotation` 的 `TextCaps` 分支调用；另一支 `Bhm.expandNFs 3`（`Bhm.hs:33`）未接线。

4.7.3 输入与输出：输入为 `(a,b)(c,d)` BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.7.4 term 与 param 语义：`term` 为展开轮次 `index`；固定参数 `n = 3`；`param` 不参与。

4.7.5 实施步骤：

a）`fsWith text term False (\m idx _ -> bmBhmExpand m idx 3 False)`（`38`）。

b）`bmBhmExpand`（`157`）：标准化、空矩阵、`top < 0` 判定同 4.5.5 b）。

c）判据 `top < n`（`166`，`n = 3`）：成立 → `bm4Expand`（`167`）；否则 → `bhmExpand`（`168`）。

4.7.6 分叉：与 4.5 同一份函数体，仅固定参数 `n = 3`，`top < 3` 才走 `bm4Expand`。

4.7.7 错误：同 4.4.7（`kParseError` 经 `Bhm.hs:16`）。

### 4.8 `cms`（显示名 CMS）

4.8.1 模块与工具类型：族为 Bmlike；模块 `src/OmegaY/Fam/Bmlike/Cms.hs`；工具类型为文本型 `TextCaps`（`textNotation`，`Family.hs:23`），后缀为 `""`。

4.8.2 入口函数：`Cms.expandText`（`Cms.hs:14`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.8.3 输入与输出：输入为 `(a,b)(c,d)` BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本（变长列，列尾零由 `normalizeCols` 裁掉）。

4.8.4 term 与 param 语义：`term` 为复制轮次 `fsTerm`；`fsTerm <= 0` 直接返回前缀列（`Cms.hs:110`），不做 `max 1` 兜底；`param` 不参与。

4.8.5 实施步骤：

a）`parseBm`（`15`）；`Nothing` → `kParseError`（`16`）；`matCols == 0` → `""`（`18`）。

b）`expand (standardizeMatrix 0 m) term`（`20`；定义 `101`）→ `normalizeCols`（`25`）→ `colsToString`（`20,32`）。

c）`expand`：`m1 = matData input`（`121`）；`endcol = cols0 - 1`（`122`）；`child` 末列（`123`）；`lnz` 找末列最底非零行（`103-108`）。

d）`lnz < 0 || fsTerm <= 0` → `m2Prefix` 前缀列（`110-111`）；否则 `parentOf m1pc0 endcol lnz` 取坏根列 `br`（`114`；`parentOf` 定义 `52`）；`br < 0` → `[]`（`115-116`，C++ UB quirk，预言机观测为空）；否则 `mainBody`（`117`；定义 `127`）。

e）`mainBody`：`offset` 坏部列差（`127`）；`asc` 上升判定带 memo（`129-138`）；`pairs = n=1..fsTerm × col=br..endcol-1` 构造 `added` 列（`143-156`）；`m2 = 前缀 ++ added`（`158`）。

f）`colLoop` 从末列回扫找 `colFinal`，用 `lFunc`（`161-169`；`lFunc` 定义 `85`）判列是否保留；`colFinal == br` → `trimAtYmax m2`（`180-181`）；否则追加 `boosted` 提升末列（`184-190`），`buildD` 重写 `dCols`（`196-219`），`take c_ m2b ++ dCols`（`220`），再 `trimAtYmax`（`221`）。

4.8.6 分叉：共用 4.1 所列骨架；无 `isLimit` 判定、无 shorter 截断。独有 PCache 父项缓存 `parentOf` 与 `lFunc` 列保留判据，回写按 `asc` 上升标记乘 `offset * n`。

4.8.7 错误：`解析失败，请确认你没有使用全角括号，逗号`（`Share.hs:34`，经 `Cms.hs:16`）；`br < 0` 落成空列列表 → 空串，无独立错误文本。

### 4.9 `dsm`（显示名 DSM）

4.9.1 模块与工具类型：族为 Bmlike；模块 `src/OmegaY/Fam/Bmlike/Dsm.hs`；工具类型为文本型 `TextCaps`（`textAlterNotation` 第二支，`Family.hs:24`），后缀为 `""`。

4.9.2 入口函数：`Dsm.expandAlter`（`Dsm.hs:14`），由 `expandNotation` 的 `TextCaps` 分支调用；另一支 `Dsm.expandFs`（`Dsm.hs:11`）未接线。

4.9.3 输入与输出：输入为 `(a,b)(c,d)` BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.9.4 term 与 param 语义：`term` 为复制次数 `times`，`generateExpansion` 内 `addIter` / `addCols` 走 `[1..times]`（`Dsm.hs:117,142`）；`param` 不参与。

4.9.5 实施步骤：

a）`run text term False`（`14`；定义 `17`）：`parseBm`（`18`）；`Nothing` → `kParseError`（`19`）；`matCols == 0` → `""`（`21`）；`not (isLimit m)` → `matrixToBmString (dropLastColumn m)`（`22`）；否则 `expandNormal (toCols m) term`（`24`；`toCols` 定义 `411`），`shorter && not (null longer)` → `init longer`（`26`，alter 支 `shorter=False` 不裁）；`colsToString`（`25,399`）。

b）`expandNormal`（定义 `416`）：`null matrix` → `[]`（`418`）；末列全零 → 去掉末列（`419`）；`getBadItemInfo matrix`（`421`；定义 `291`）；`Nothing` → `[]`（`422`）。

c）`Just (BadInfo br bc pcm)`：`constructMatrixValues (generateExpansion pcm br bc times False)`（`425`；`generateExpansion` 定义 `92`，`constructMatrixValues` 定义 `73`）；`init full`（`426`）；`normalizeCols`（`427`）。

d）`getBadItemInfo`：`buildPrm` 造行优先父项表 PRM（`309`）；`goT` 找 `targetRow`（`332`）；父列 `< 0` → `Nothing`（`305-306`）；`buildBad` 经 `getPredecessor`（`54`）展开前驱池（`343-348`），`findChosen` 按 `colsCompare candSeg standardSeg < 0` 选坏项（`372-387`；`colsCompare` 定义 `262`）。

e）`generateExpansion`：`targetRow == badRow` → `smallExpansion`（`110,115`）；否则 `fullExpansion`（`111,140`）；`strong=False`（`425` 传入）。

4.9.6 分叉：共用 4.1.3 所列 `isLimit` 出口；独有对角线父项表 PRM、前驱池 `getPredecessor` 与小/完整两套展开。alter 支 `strong=False`、`shorter=False`；未接线的 `expandFs` 是 `True` 版。

4.9.7 错误：`解析失败，请确认你没有使用全角括号，逗号`（`Share.hs:34`，经 `Dsm.hs:19`）；`getBadItemInfo Nothing` 落成 `[]` → 空串，无独立错误文本。

### 4.10 `blm`（显示名 BLM）

4.10.1 模块与工具类型：族为 Bmlike；模块 `src/OmegaY/Fam/Bmlike/Blm.hs`；工具类型为文本型 `TextCaps`（`textNotation`，`Family.hs:25`），后缀为 `""`。

4.10.2 入口函数：`Blm.expandText`（`Blm.hs:13`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.10.3 输入与输出：输入为 `(a,b)(c,d)` BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本。

4.10.4 term 与 param 语义：`term` = `a`，第二轮逐列循环上界 `a * d7F`（`Blm.hs:237`）；`param` 不参与。

4.10.5 实施步骤：

a）`parseBm`（`14`）；`Nothing` → `kParseError`（`15`）；`matCols == 0` → `""`（`17`）。

b）`blmExpand (standardizeMatrix 0 m) term`（`19`；定义 `44`）→ `normalizeCols`（`19,24`）→ `colsToString`（`19,31`）。

c）`blmExpand` 走 `runST`：`d3` = 末列号、`d2` = 末行号（`48-49`）；`gv` 越界读 0（`50-53`）；各 `STRef` / 共享 `STUArray` 初始化（`55-66`）。

d）`loopD4`（`75`）扫末列：首处正下方为 0 的行触发 `loopD5`；`loopD5`（`84`）× `loopD6`（`90`）建 `c` 阈值、`c2` 父列表、`b2` 标记；`loopD11`/`loopD12`/`loopD13`/`loopD14`（`130-172`）做二级父链判定；`loopD16`/`loopD17`（`174-212`）回溯修正标记。

e）第二阶段：`cArr2` 按末列与根列差补 `c`（`217-229`）。

f）`loopD21`（`236`）：`d21 > a * d7F` 停（`237`）；逐列按 `b2Read` 与 `cArrF` 经 `applyD22`（`251`）造新列，`d3Ref` 递增（`270`）；`loopD21 1` 起（`273`），取回 `resultRef`（`274`）。

4.10.6 分叉：共用 4.1.1、4.1.4 所列解析/标准化；无 `isLimit` 判定、无 shorter/strong 分支。坏根分析与回写全部为 BLM 独有的 ST 可变数组多层循环（`loopD4`…`loopD21`），不复用 Share 的 `parentsOf` / `compareMat`。

4.10.7 错误：`解析失败，请确认你没有使用全角括号，逗号`（`Share.hs:34`，经 `Blm.hs:15`）；无其它自有错误文本。

### 4.11 `wmm`（显示名 wMM）

4.11.1 模块与工具类型：族为 Bmlike；模块 `src/OmegaY/Fam/Bmlike/Wmm.hs`；工具类型为文本型 `TextCaps`（`textAlterNotation` 第二支，`Family.hs:26`），后缀为 `""`。

4.11.2 入口函数：`Wmm.expandAlter`（`Wmm.hs:15`），由 `expandNotation` 的 `TextCaps` 分支调用；另一支 `Wmm.expandFs`（`Wmm.hs:12`）未接线。

4.11.3 输入与输出：输入为 `(a,b)(c,d)` BM 矩阵文本并给定 `--term`；输出为 BM 矩阵文本（稀疏列网格，不存在的列不输出）。

4.11.4 term 与 param 语义：`term` 为迭代次数 `fsterm`，`loopN` 从 `1` 跑到 `fsterm`（`Wmm.hs:264`）；`param` 不参与。

4.11.5 实施步骤：

a）`run text term False`（`15`；定义 `18`）：`parseBm`（`19`）；`Nothing` → `kParseError`（`20`）；`matCols == 0` → `""`（`22`）；`not (isLimit m)` → `matrixToBmString (dropLastColumn m)`（`23`）；否则 `wmmExpand m term`（`25`；定义 `192`）；`shorter` → `markLastNonexistent`（`26`；定义 `350`，alter 支 `False` 不调）；`gridToString`（`27,363`）。

b）`wmmExpand`：`m0` 包成稀疏 `Grid`（`196`）；`lnzX` / `lnzY` / `lnz` 取末列最底非零值（`198-200`）；`buildVertical` 建纵向序列 `vertM`（`203`；定义 `117`）。

c）`collection0` 沿 `parentOn` 父链收集末列各项到达 LNZ-1 的位置（`204-221`）；`counts` / `columns` / `r`（`224-228`）；`root` 按 `counts !! r == 1` 判单父或取最右收集列（`230-233`）；`width` / `height`（`235-236`）。

d）`a1` 把末列 LNZ 位减 1（`240-244`）；`a2 = appendRootSuffix` 把根列后缀拷到末列（`246-257`）。

e）`loopN a2 vertA 1`（`259`；定义 `263`）：`n > fsterm` 停；`oneIter`（`270`）：`referenceMap`（`274`；定义 `275`）按纵向比较建参照行映射，`addColumn`（`289`；定义 `290`）按 `[1..width]` 加列，`pushRow`（`298`）经 `ascGet`（`324`）判上升段取值。

4.11.6 分叉：共用 4.1.3 所列 `isLimit` 出口；独有稀疏 `Grid`、纵向序列 `verticalCompare` / `verticalIncrease`（`97,110`）与参照行映射。alter 支 `shorter=False`；未接线的 `expandFs` 是 `True` 版（会 `markLastNonexistent`）。

4.11.7 错误：`解析失败，请确认你没有使用全角括号，逗号`（`Share.hs:34`，经 `Wmm.hs:20`）；无其它自有错误文本。
