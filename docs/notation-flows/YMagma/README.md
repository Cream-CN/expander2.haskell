# YMagma（2 个 id：`omega-y-medium`、`omega-y-strong`）

## 1 范围

1.1 本族规定在 `EntryGraph` 条目池上执行 ω-Y magma 展开的行为：把整数序列建成山脉图，定位坏根列（BR）与列宽，收集提升条目，按 `term` 轮次复制补边，重排回写后输出整数序列。

1.2 本族与 Mrss 族的关系：本族两条与 Mrss 族 `omega-y-sequence` 共用同一份 `src/OmegaY/Fam/Mrss/OmegaYSeq.hs` 流水和同一套 `src/OmegaY/EntryGraph.hs` 节点池；`EntryGraph.hs` 的节点池、`verticalCompare`/`verticalIncrease`/`dimensionDifference` 序运算子为三者共享。本目录名 `YMagma` 是 `docs/notation-flows/coverage.py:21-23` 声明式指定的归类（唯一一处声明式例外），不等于注册源码所在目录；注册源码位于 `src/OmegaY/Fam/Mrss/`。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的第二链，即 ω-Y / MrSS 系链：`EntryGraph` 节点池 → `fromSequence` + `drawMountain` → `findLower`/`findHigherEqual` → `collectWeak`/`collectStrong`（本支为 `collectUsual`/`collect1D`/`collectStrong`）→ `copySingleEdge`/`fillMagmaEdge` → `sortByY`/`rewire` → `toSequenceG`。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；Mrss 族 `omega-y-sequence` 的专属截末项行为（见 `docs/notation-flows/Mrss/README.md`）；`SeqCaps` 之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Notation/Types.hs`（第 75、79 行）：`SeqCaps` 分支的 `term` 拦截与空序列拦截。
- `src/OmegaY/Parse.hs`（第 16、65 行）：`parseSequence` 序列解析与 `seqToString` 序列化。
- `src/OmegaY/Registry.hs`（第 33-58、45 行）：`notationPool` 装配清单与 `Mrss.familyNotations` 接入位置。
- `src/OmegaY/Fam/Mrss/Family.hs`（第 4-7、15-16 行）：从 `OmegaYSeq.hs` 引入 `omegaYMediumNotation` / `omegaYStrongNotation` 并放入族列表。
- `src/OmegaY/Fam/Mrss/OmegaYSeq.hs`（实现，第 19-20、84-99、101-110、123-164、168-178、180-190、192-205、212-235、237-260、262-285、287-302、290、295-299、306-336、338-371、375-376、378、378-426、379、380、384、388、394、400、404、407、410、411-414、416、421、438-474、447-459、467-472、476-488、496-514、499、516-536、520-521、538-549、551-557、559-583、571-583、589、589-599、590、597、599、604-605、604-608、607-608、615-618、620-623 行）。
- `src/OmegaY/EntryGraph.hs`：条目池节点定义与序运算子。
- `src/OmegaY/Notation/YMagma.hs`（第 200-218、220-240、244-259、261-276、280-312、314-322、324-368、338-347、349-365、370-415、417-423、425-441、443-448、450-455 行）：未接线并行副本，见 4.4。
- `docs/notation-flows/00-common.md`（4.2、4.3）：工具类型分派与通用错误文本。
- `docs/diagrams/04-kernel-flow/`：ω-Y / MrSS 系链的图示。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。本族两条 id 共用一份内核。

3.2 条目池（`EntryGraph`）
`EntryGraph.hs` 提供的节点池，节点挂父链、`downR`/`upR`、`rightleg_up`/`leftleg_down` 等关系字段。

3.3 坏根列（BR）与列宽
`omegaYLimit` 在山脉图中定位的坏部根列位置 `br`、列宽 `width` 及列号偏移 `brx`，作为复制列的定位基准。

3.4 phantom 节点
`fromSequence` 在建图时附加的占位节点；`phantomVal` 在 `KindSeq` 支取 `kInfinity`，其余支取 0。

3.5 退化守卫
`omegaYLimit` 在建图后执行的边界判定；守卫成立时原样返回 `seq`，不进入复制展开。

3.6 收集分派（`collect`）
`collectMagma` 内按 `Kind` 与 `use1D` 判据把条目分派到 `collectStrong`、`collect1D` 或 `collectUsual` 的动作。

3.7 参考行
`findLower` 在末列定位的参考行 `ref`，以及 `findHigherEqual` 在 `ref` 上找到的参考行 `he`，用于补边与复制定位。

3.8 补边
`copySingleEdge` 复制节点、`fillMagmaEdge` 按维数自增补边的动作。

3.9 回写
`sortByY` 排序后，`rewire` 相邻互挂 `downR`/`upR` 并回填节点值的动作。

3.10 Kind
驱动收集分派与 phantom 取值的注册分支参数，取 `KindMedium`、`KindStrong`、`KindSeq` 三者之一。

3.11 共用骨架
本族两条 id 共同执行的步骤序列，即 4.1 所列 4.1.1 至 4.1.8。

3.12 分叉
自共用骨架某一步起，因 `Kind` 不同而进入不同分支的行为。

3.13 残枝（未接线副本）
未经 `notationPool` 引用、运行时不可达的并行实现；本族对应 `src/OmegaY/Notation/YMagma.hs`。

## 4 要求

### 4.1 共用骨架

下列步骤两条 id 共用，且与 Mrss 族 `omega-y-sequence` 共用（同一实现模块 `OmegaYSeq.hs`）。

4.1.1 外壳校验：`expandNotation` 的 `SeqCaps` 分支先拦 `term < 1`（`Types.hs:75`），`parseSequence`（`Parse.hs:16`）切序列，序列为空则拦下（`Types.hs:79`）。

4.1.2 入口短路（`expandOmegaY`，`OmegaYSeq.hs:589-599`）：`null seq` 成立时返回 `[]`；`last seq == 1` 成立时返回 `init seq`；`length seq == 1` 成立时返回 `seq`；否则计算 `eff`（Medium/Strong 支 `eff = term`，仅 `KindSeq` 支 `eff = term + length seq`，`OmegaYSeq.hs:597`），调 `omegaYLimitKind`（`OmegaYSeq.hs:375-376`）进入 `omegaYLimit`。

4.1.3 建图与退化守卫（`omegaYLimit`，`OmegaYSeq.hs:378-426`）：`phantomVal = if kind == KindSeq then kInfinity else 0`（`380`；`kInfinity = 2147483647`，`19-20`）；`fromSequence`（`84-99`）逐列建底节点与 phantom 节点并挂父链；`drawMountain`（`123-164`）沿父链上爬补父项条目。下列情形应原样返回 `seq`：`n0 == 0`（`384`）、末列空（`388`）、`br < 0`（`394`）、`brx` 越界或 `width <= 0`（`400`）、`br` 不在本列（`404`）、`br` 已是本列末位（`407`）。

4.1.4 重画坏部：取 `top`（`410`）；用 `init seq ++ [last seq - 1]` 建第二座山 `m1`（`411-414`），再次 `drawMountain`；`brx` 越界（`416`）、`br2 < 0`（`421`）守卫后，`collectMagma`（`438-474`）收集条目表，`loopN`（`476-488`）按轮次展开，`toSequenceG`（`101-110`）回收序列。

4.1.5 条目收集（`collectMagma`，`438-474`）：按列宽 `0..width` 起空表；`collect`（`287-302`）分派：`KindStrong` → `collectStrong`（`262-285`）；否则判 `use1D`——`verticalCompare (yOf we) [1] > 0 && dr >= 0 && dimensionDifference(yOf we, yOf de) == 0`（`295-299`）成立时进入 `collect1D`（`237-260`），否则进入 `collectUsual`（`212-235`）。`add`（`467-472`）只收 `dx ∈ (0, width]` 的条目；沿 `downR` 递归。

4.1.6 轮次复制（`loopN`，`476-488`；`loopDx` `496-514`）：轮次 `n = 1..term`；取末列，`findLower`（`168-178`）对每个 `top` 节点在末列定位参考行得 `ref`；`ref` 为空时停止。逐 `dx = 1..width`：列号 `colx = brx + n*width + dx`（`499`），`mResize` 后清空；`oneEntry`（`516-536`）对每个条目执行下列动作。

a）`copySingleEdge`（`338-371`，偏移 `n*width`）复制节点。

b）`findHigherEqual`（`180-190`）在 `ref` 上找参考行 `he`；`he < 0` 时跳过该条目（`520-521`）。

c）`loopUp`（`538-549`）沿 `rightleg_up` 逐级 `copySingleEdge` 复制到顶。

d）`yslice`（`192-205`）在左父列切片，`fillMagmaEdge`（`306-336`）按维数自增补边。

4.1.7 排序与回写：`sortByY`（`551-557`）按 `verticalCompare` 降序排本列；`rewire`（`559-583`）相邻互挂 `downR`/`upR`，首节点值置 1；中间节点值 = 上游值 + 上游 `leftleg_down` 的值（`571-583`，上游或左父缺失则跳过该节点）。

4.1.8 序列化：`toSequenceG`（`101-110`）每列取倒数第二个节点的值，不足两项补 0；`seqToString`（`Parse.hs:65`）后拼后缀，两条 id 后缀均为 `""`。

### 4.2 `omega-y-medium`（ω-Y (medium)，`idOrder` 第 10 位）

4.2.1 模块与工具类型：族为 YMagma；实现模块 `src/OmegaY/Fam/Mrss/OmegaYSeq.hs`（注册路径经 `src/OmegaY/Fam/Mrss/Family.hs:15`）；工具类型为序列型 `SeqCaps`，后缀为 `""`。

4.2.2 入口函数：`OmegaYSeq.expandOmegaYMedium`（`OmegaYSeq.hs:604-605`，注册对象 `omegaYMediumNotation` `OmegaYSeq.hs:615-618`），由 `expandNotation` 的 `SeqCaps` 分支调用。

4.2.3 输入与输出：输入为逗号分隔整数序列，并给定 `--term`；输出为逗号分隔整数序列。

4.2.4 term 与 param 语义：`term` 为 magma 展开轮次（`loopN` 的 `n = 1..term`）；Medium 支 `eff = term`（`OmegaYSeq.hs:597`）；`param` 不参与（`SeqCaps` 分支不读取 `nParam`）。

4.2.5 实施步骤：

a）执行 4.1.1 的外壳校验。

b）`expandOmegaY KindMedium`（`OmegaYSeq.hs:590`）进入 4.1.2 的短路判定。

c）`omegaYLimit KindMedium`（`379`）：建图、守卫、重画、`collectMagma`、`loopN`、`toSequenceG`，执行 4.1.3 至 4.1.7。

d）按 4.1.8 序列化输出。

4.2.6 分叉：与 `omega-y-strong` 共用全部骨架，唯一差别是 `Kind` 取 `KindMedium`：条目收集走非 Strong 支（`collect` 的 `use1D` 判定 → `collect1D`/`collectUsual`，`OmegaYSeq.hs:290-302`）；无 `KindStrong` 的 phantom 回填分支；结果不截末项（与 `omega-y-sequence` 的差别见 Mrss 族手册）。

4.2.7 错误：仅《00-common.md》4.3 所列 `SeqCaps` 两条通用错误（`项数必须为正整数` / `序列不能为空`）；族内不产生自有 `Left`。

### 4.3 `omega-y-strong`（ω-Y (strong)，`idOrder` 第 11 位）

4.3.1 模块与工具类型：族为 YMagma；实现模块 `src/OmegaY/Fam/Mrss/OmegaYSeq.hs`（注册路径经 `src/OmegaY/Fam/Mrss/Family.hs:16`）；工具类型为序列型 `SeqCaps`，后缀为 `""`。

4.3.2 入口函数：`OmegaYSeq.expandOmegaYStrong`（`OmegaYSeq.hs:607-608`，注册对象 `omegaYStrongNotation` `OmegaYSeq.hs:620-623`），由 `expandNotation` 的 `SeqCaps` 分支调用。

4.3.3 输入与输出：输入为逗号分隔整数序列，并给定 `--term`；输出为逗号分隔整数序列。

4.3.4 term 与 param 语义：`term` 为展开轮次；Strong 支 `eff = term`（`OmegaYSeq.hs:597`）；`param` 不参与。

4.3.5 实施步骤：

a）执行 4.1.1 的外壳校验。

b）`expandOmegaY KindStrong`（`590`）执行 4.1.2 短路判定。

c）`omegaYLimit KindStrong`（`379`）进入 `collectMagma` 的 Strong 分派，执行 4.1.3 至 4.1.7。

d）按 4.1.8 序列化输出。

4.3.6 分叉：与 medium 同骨架，`Kind = KindStrong`：`collectMagma` 在当前节点 `y` 为空时走 phantom 回填分支（`OmegaYSeq.hs:447-459`，右侧每列取 `last col` 入表）；否则 `collect` 直入 `collectStrong`（`290`）；结果不截末项。

4.3.7 错误：仅《00-common.md》4.3 所列 `SeqCaps` 两条通用错误；族内不产生自有 `Left`。

### 4.4 未接线副本：`src/OmegaY/Notation/YMagma.hs`

4.4.1 下列内容属于未进入 `notationPool` 的并行副本，运行时不可达；列出仅为对照源码时不致混淆。

4.4.2 注册对象：`omegaYMediumNotation`（`YMagma.hs:443-448`）、`omegaYStrongNotation`（`YMagma.hs:450-455`），均为 `seqNotation`，后缀 `""`。内联 lambda 的短路顺序为：`null seq` → `[]`；`seq == [maxBound :: Int]` → `[1, 1 + t]`；`last seq == 1` → `init seq`；否则 `magmaExpand Medium/Strong seq (max 1 t)`。

4.4.3 `magmaExpand`（`YMagma.hs:280-312`）流水与 OmegaYSeq 版同构：`newGraph`/`newMtn` → `fromSequence`（`76-92`）→ `drawMountain`（`120-155`）→ 定位 BR/宽度/`top` → `m1` 重画 → `findSameRow`（`314-322`）→ `buildEntries`（`324-368`）→ `loopN`（`370-415`）→ `toSequence`（`94-105`）。

4.4.4 收集分派：`Medium` → `mediumLoop` + `collectWeak`（`YMagma.hs:338-347, 200-218`）；`Strong` → `strongLoop` + `collectStrong`（`349-365, 220-240`），phantom 回填取右侧各列 `last col`。

4.4.5 回写：`sortCol`（`417-423`）排序，`rewire`（`425-441`）回写；补边 `copySingleEdge`（`244-259`）/ `fillMagmaEdge`（`261-276`）。

4.4.6 与接线版的可观察差异：副本有 `[maxBound]` 特判、单元素序列不短路、`term` 取 `max 1 t`；接线版（OmegaYSeq）单元素原样返回、无 `maxBound` 特判、`eff` 按 Kind 计。

### 4.5 共用骨架与独有分支的判定

4.5.1 共用骨架加参数分叉：`omega-y-medium` / `omega-y-strong` 共用同一份 `expandOmegaY` / `omegaYLimit` / `collectMagma` / `loopN`，分叉只在 `Kind`（`KindMedium` 与 `KindStrong`）驱动的收集分派与 phantom 回填。

4.5.2 无独有分支实现：两条 id 都没有独立于骨架的算法段。

4.5.3 跨族共用：本族两条与 Mrss 族 `omega-y-sequence` 共用 `OmegaYSeq.hs` 全部骨架；`EntryGraph.hs` 的节点池、`verticalCompare`/`verticalIncrease`/`dimensionDifference` 序运算子为三者共享。
