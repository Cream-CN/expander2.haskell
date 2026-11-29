# Mrss（2 个 id：`mrss121`、`omega-y-sequence`）

## 1 范围

1.1 本族规定两条互不相同的展开算法：`mrss121` 在 `Expr` 树上执行 MrSS1.2.1 坏根定位与坏部复制；`omega-y-sequence` 在 `EntryGraph` 条目池上执行 ω-Y sequence 展开。

1.2 本族与 YMagma、Yseq、Xy 族的关系：`omega-y-sequence` 与 YMagma 族两条共用 `src/OmegaY/Fam/Mrss/OmegaYSeq.hs` 流水和 `EntryGraph` 节点池。`src/OmegaY/Fam/Mrss/Family.hs:11-17` 的 `familyNotations` 实际返回 4 个记号：`mrss121Notation`、`omegaYSeqNotation`、`omegaYMediumNotation`、`omegaYStrongNotation`；后两条在手册归类上属 YMagma 族（见 `docs/notation-flows/YMagma/README.md`），本族细目只写前 2 个。两条在册 id 之间不共用算法骨架：`mrss121` 走 `Mrss.hs` 的 `Expr` 树文本支，`omega-y-sequence` 走 `OmegaYSeq.hs` 的图展开支。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的两条链：`mrss121` 对应第五链，即基础序列系链的「找坏根 → 复制提升」同构动作（数据结构为 `Expr` 树而非整数序列）；`omega-y-sequence` 对应第二链，即 ω-Y / MrSS 系链。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；YMagma、Yseq、Xy 族的实现；`TextCaps`、`SeqCaps` 分派层之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Notation/Types.hs`（第 75、79 行）：`SeqCaps` 分支的 `term` 拦截与空序列拦截。
- `src/OmegaY/Parse.hs`（第 16、65 行）：`parseSequence` 序列解析与 `seqToString` 序列化。
- `src/OmegaY/Mrss.hs`（实现，第 29-33、35-37、39-41、43-46、49-70、72-83、95-97、118-121、135-140、146-159、158、159、161-162、165-178、168、173-176、181-191、183、184、187、190、193-198、197、201-205、204、205 行）。
- `src/OmegaY/Fam/Mrss/Mrss121.hs`（第 9-11 行）：`mrss121Notation` 注册。
- `src/OmegaY/Fam/Mrss/OmegaYSeq.hs`（实现，第 19-20、84-99、101-110、123-164、287-302、375-376、378-426、380、384、388、394、400、404、407、428-436、438-474、476-488、589-599、597、599、601-602、610-613 行）。
- `src/OmegaY/Fam/Mrss/Family.hs`（第 4-11、11-17 行）：`familyNotations` 导入与返回清单。
- `src/OmegaY/Fam/Mrss/EpsilonY.hs`（第 10、14 行）、`src/OmegaY/Fam/Mrss/GY.hs`（第 10、14 行）、`src/OmegaY/Fam/Mrss/XyV1.hs`（第 10、14 行）、`src/OmegaY/Fam/Mrss/XyV2.hs`（第 10、14 行）、`src/OmegaY/Fam/Mrss/XyV3.hs`（第 10、14 行）：恒等残枝，见 4.3。
- `src/OmegaY/Registry.hs`（第 45、56、57 行）：`notationPool` 装配顺序与生效归属。
- `docs/notation-flows/00-common.md`（4.2、4.3）：工具类型分派与通用错误文本。
- `docs/notation-flows/YMagma/README.md`、`docs/notation-flows/Yseq/README.md`、`docs/notation-flows/Xy/README.md`：相关族手册。
- `docs/diagrams/04-kernel-flow/`：基础序列系链与 ω-Y / MrSS 系链的图示。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。本族两条在册 id 不共用算法骨架。

3.2 `Expr` 树
嵌套表达式结构，节点为 `Atom` 或 `Node`；`mrss121` 的坏部为嵌套 `Expr`，平移经 `addValue` 完成。

3.3 坏根
`findBadRoot` 在序列中定位的根节点位置；坏部自根位置起截取。

3.4 坏部复制提升
以坏根为基准计算差值 `difference`，按 `term` 轮次复制坏部条目并平移取值的动作。

3.5 条目池（`EntryGraph`）
`EntryGraph.hs` 提供的节点池，`omega-y-sequence` 与 YMagma 族两条共享。

3.6 残枝
未经注册表接线、不参与运行的函数分支。本族目录下五份恒等残枝见 4.3。

3.7 恒等残枝
展开函数体直接返回输入序列的残枝，形如 `expandX seq _term = seq`。

3.8 `Kind`
驱动收集分派、phantom 取值与 `eff` 计算的分支参数，取 `KindSeq`、`KindMedium`、`KindStrong` 三者之一。

3.9 分叉
自共用骨架某一步起，因 `Kind` 或实现模块不同而进入不同分支的行为。

## 4 要求

### 4.1 `mrss121`（MrSS1.2.1，`idOrder` 第 12 位）

4.1.1 模块与工具类型：族为 Mrss；模块 `src/OmegaY/Fam/Mrss/Mrss121.hs`，展开实现位于 `src/OmegaY/Mrss.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.1.2 入口函数：`Mrss.mrssExpandText`（`Mrss.hs:201-205`；注册 `Mrss121.hs:9-11`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.1.3 输入与输出：输入为 `1,(2,3),4` 形态的 `Expr` 文本，并给定 `--term`；输出为同形态 `Expr` 文本；解析失败输出 `[]`。

4.1.4 term 与 param 语义：`term` 为坏部复制次数，经 `max 1 term0` 兜底（`Mrss.hs:205, 197`）；`param` 不参与（`TextCaps` 分支不读取 `nParam`）。

4.1.5 实施步骤：

a）`mrssParse text`（`Mrss.hs:29-33`；`parseSequenceUntil` `49-70`、`parseElement` `72-83`）；返回 `Nothing` 时输出 `"[]"`（`204`），不产生 `Left`。

b）`mrssExpand e (max 1 term0)`（`193-198`）→ `mrssStep seq term`（`181-191`）。

c）短路：`null seq` 成立时返回 `[]`（`183`）；`isOne (last seq)`（`95-97`，`Atom 1`）成立时返回 `init seq`（`184`）。

d）`findBadRoot`（`146-159`）：长度 `< 2` 时返回 `Nothing`；自 `length seq - 2` 倒扫——原子对 `cv < lv` 命中（`158`）；否则 `startsWith`（`135-140`）判定末项前缀包含候选（`159`）；返回 `Nothing` 时取 `init seq`（`187`）。

e）`difference`（`161-162`）= 末项 `lastValue` − 根 `lastValue` − 1；`bad = take (length seq - 1 - root) (drop root seq)`（`190`）。

f）`replaceLast`（`165-178`）：`result0 = init seq`；`copies = [addValue e (diff * i) | i <- [1..term], e <- bad]`（`168`，`addValue` `118-121` 只在最右分支加值）；`rootVal = lastValue (head bad)`；补足循环：末项 `lastValue` ≤ `rootVal` 且 `extra < term` 时再追加一份偏移 `diff*(term+extra+1)` 的 `bad`（`173-176`）。

g）`mrssToString`（`35-37`）序列化：空则 `[]`；`Atom` 显示数值；`Node` 包 `(...)`，逗号连接（`exprToString` `39-41`、`intercalateComma` `43-46`）。

4.1.6 分叉：本支为全族唯一的 `Expr` 树文本支，不触及 `EntryGraph`；与基础序列系的差别是坏部为嵌套 `Expr`、平移走 `addValue` 而非整数列位移。

4.1.7 错误：无自有 `Left`；解析失败坍缩成文本 `"[]"`（`Mrss.hs:204`）；`TextCaps` 路径不校验（见《00-common.md》4.2，空文本/负 `term` 不被 CLI 拦截）。

### 4.2 `omega-y-sequence`（ω-Y sequence，`idOrder` 第 23 位）

4.2.1 模块与工具类型：族为 Mrss；模块 `src/OmegaY/Fam/Mrss/OmegaYSeq.hs`；工具类型为序列型 `SeqCaps`，后缀为 `""`。

4.2.2 入口函数：`OmegaYSeq.expandOmegaYSeq`（`OmegaYSeq.hs:601-602`；注册对象 `omegaYSeqNotation` `610-613`），由 `expandNotation` 的 `SeqCaps` 分支调用。

4.2.3 输入与输出：输入为逗号分隔整数序列，并给定 `--term`；输出为逗号分隔整数序列。

4.2.4 term 与 param 语义：`term` 参与 `eff = term + length seq`（`OmegaYSeq.hs:597`）；生成轮次由 `omegaYLimit` 内 `loopN` 按 `eff` 跑；`param` 不参与。

4.2.5 实施步骤：

a）`SeqCaps` 外壳：`term < 1` 拦下、`parseSequence` 切序列、空则拦下（`Types.hs:75, 79`）。

b）`expandOmegaY KindSeq`（`589-599`）：`null seq` → `[]`；`last seq == 1` → `init seq`；`length seq == 1` → `seq`；`eff = term + length seq`。

c）`omegaYLimitKind`（`375-376`）→ `omegaYLimit KindSeq`（`378-426`）：`phantomVal = kInfinity`（32 位 INT_MAX，`380, 19-20`）；`fromSequence`（`84-99`）、`drawMountain`（`123-164`）；退化守卫原样返回 `seq`（`384, 388, 394, 400, 404, 407`）；重画 `m1`、`findSameRow`（`428-436`）、`collectMagma`（`438-474`）、`loopN`（`476-488`）、`toSequenceG`（`101-110`）。

d）收尾：`KindSeq` 支结果 `length full >= 2` 时截末项 `init full`，否则原样（`599`）；`seqToString` 拼后缀 `""`。

4.2.6 分叉：与 YMagma 两条同骨架，三处 `KindSeq` 专属：phantom 取 `kInfinity`、`eff` 加序列长度、输出截末项；收集分派走 `collect` 的非 Strong 支（`collectUsual`/`collect1D`，`287-302`）。

4.2.7 错误：仅《00-common.md》4.3 所列 `SeqCaps` 两条通用错误（`项数必须为正整数` / `序列不能为空`）；族内不产生自有 `Left`。

### 4.3 注册归属与未接线残枝

4.3.1 同目录 `EpsilonY.hs` / `GY.hs` / `XyV1.hs` / `XyV2.hs` / `XyV3.hs` 中留有 `epsilon-y` / `g-y` / `xy-v1` / `xy-v2` / `xy-v3` 的字面 `seqNotation` 定义（`EpsilonY.hs:14`、`GY.hs:14`、`XyV1.hs:14`、`XyV2.hs:14`、`XyV3.hs:14`），五份均为恒等残枝：`expandEpsilonY seq _term = seq`（`EpsilonY.hs:10`）、`expandGY seq _term = seq`（`GY.hs:10`）、`expandXyV1/V2/V3 seq _term = seq`（`XyV1.hs:10`、`XyV2.hs:10`、`XyV3.hs:10`）。

4.3.2 `Mrss.Family.familyNotations` 只导入 `Mrss121` 与 `OmegaYSeq` 的四个名字（`Family.hs:4-11`），未导入这五份残枝；它们不进 `notationPool`，与 Yseq / Xy 之间不存在 `poolMap` 后写覆盖先写的关系。

4.3.3 注册表唯一生效的拷贝在 `Fam.Yseq.Family`（`Registry.hs:56`；`Yseq/EpsilonY.hs`、`Yseq/GY.hs`）与 `Fam.Xy.Family`（`Registry.hs:57`；`Xy/XyV1..3.hs`）；这 5 个 id 的权威归属为 Yseq / Xy 族，本手册不为它们写细目。

### 4.4 共用骨架与独有分支的判定

4.4.1 独有实现：`mrss121` 整条独立（`Expr` 树 + `mrssParse`/`mrssExpand`/`replaceLast`），不与图展开支共享任何内核函数。

4.4.2 共用骨架加 `Kind` 分叉：`omega-y-sequence` 与 YMagma 族两条共用 `OmegaYSeq.hs` 全套骨架，差别只在 `Kind`（`KindSeq` / `KindMedium` / `KindStrong`）驱动的 phantom 取值、`eff` 计算、收集分派与是否截末项。
