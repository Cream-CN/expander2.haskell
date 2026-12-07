# Yseq（2 个 id：`epsilon-y`、`g-y`）

## 1 范围

1.1 本族规定把整数序列建成自包含的 STRef entry 山（parent/head/foot/ref 链），画山后取坏根 `b` 与顶 `t`，按 `term` 轮次复制列并输出各列顶值的行为。

1.2 本族与 Mrss 族的关系：本族与 `Fam.Mrss.OmegaYSeq`（ω-Y sequence）同属第二链；区别是本族不经过 `EntryGraph`，节点池由各自模块内的 `EEnt` / `GEnt` STRef 实现。注册表归属：`src/OmegaY/Fam/Mrss/EpsilonY.hs` 与 `src/OmegaY/Fam/Mrss/GY.hs` 中亦有 `"epsilon-y"` / `"g-y"` 的字面 `seqNotation` 定义，但那两份为恒等残枝（`expandEpsilonY seq _term = seq`、`expandGY seq _term = seq`），且未被 `Fam.Mrss.Family` 导入；`Registry.notationPool` 装配顺序为 Mrss 在前、Yseq 在后（`src/OmegaY/Registry.hs:45`、`Registry.hs:56`），`poolMap = M.fromList` 后写覆盖先写，注册表实际生效的是 `Fam.Yseq` 这两份。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的第二链，即 ω-Y / MrSS 系链：节点池 → 画山 → 参考/弱强收集 → 复制边列 → `toSequence`。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；Mrss 族 `OmegaYSeq` 的实现；`SeqCaps` 之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Notation/Types.hs`（第 61、75、79 行）：`expandNotation` 及其 `SeqCaps` 分支的 `term` 拦截与空序列拦截。
- `src/OmegaY/Parse.hs`（第 16 行）：`parseSequence` 序列解析。
- `src/OmegaY/Fam/Yseq/EpsilonY.hs`（实现，第 118、133、170、183、220、249、335、374、420、459、488-490、593、629、630-631、633-635、638-643、644、652、654-659、661-673、675、686-702、707-728、726、730、733、734 行）。
- `src/OmegaY/Fam/Yseq/GY.hs`（实现，第 26-36、151、180、260、297、317、346、359、371、385-525、540、587-658、707、747、748-749、751-753、756-760、762、767-778、780、785-810、813-819、817、822、825、830、831 行）。
- `src/OmegaY/Fam/Mrss/EpsilonY.hs`（第 10、14 行）、`src/OmegaY/Fam/Mrss/GY.hs`（第 10、14 行）：未接线恒等残枝。
- `src/OmegaY/Registry.hs`（第 45、56 行）：`notationPool` 装配顺序。
- `docs/notation-flows/00-common.md`（4.2、4.3）：工具类型分派与通用错误文本。
- `docs/diagrams/04-kernel-flow/`：ω-Y / MrSS 系链的图示。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。本族两条 id 共用一段流程，但各写一套节点类型与内核。

3.2 STRef entry 山
由模块内 STRef 节点构成的山结构，节点挂 parent、head、foot、ref 等字段。

3.3 节点池
本族所称节点池为各模块内 `EEnt` / `GEnt` STRef 实现，不经 `EntryGraph`。

3.4 坏根 `b` 与顶 `t`
展开内核定位的坏部根节点与末列顶节点；`b` 由 `gP t` 取得，`t` 按末列顶值是否为 1 决定是否取其 head。

3.5 参考链 `ref`
`setElementRefrence` 沿 head/foot 为节点标定的参考字段。

3.6 残枝（恒等残枝）
未经注册表接线、不参与运行的函数分支；恒等残枝的函数体直接返回输入序列。

3.7 `d` / `f` 参数
闭包传入的两个参数，非注册表参数：`d` 为维度序列，`f` 控制复制循环范围（只补 `tCol` 或扫 `bCol+1..tCol`）。

3.8 共用骨架
本族全部 id 共同执行的步骤序列，即 4.1 所列 4.1.1 至 4.1.4。

3.9 分叉
自共用骨架某一步起，因实现模块或 `d`/`f` 参数不同而进入不同分支的行为。

3.10 运行时崩溃
由 `error` / 部分函数（`!!`、`last` 等）抛出的同步异常。原先是进程级硬崩；自 2026-12 起由 `OmegaY.Guard.guardExpand` 在 `expandNotation` 统一接住，转成 `Left "expansion failed: illegal expression: …"`（CLI 输出 `ERR:expansion failed: …`，同步异常不再导致非零退出码；栈/堆溢出另行写日志+dump 后退出 70）。判据见 `docs/CONTRACT.md` 4.5.3.1。

## 4 要求

### 4.1 共用骨架

4.1.1 外壳校验：`expandNotation`（`Types.hs:61`）的 `SeqCaps` 分支先拦 `term < 1`（`Types.hs:75`），`parseSequence`（`Parse.hs:16`）切序列，序列为空则拦下（`Types.hs:79`）。两个 id 均为 `SeqCaps`。

4.1.2 入口守门：`null seq || term < 1` 成立时应原样回显；否则经 `runST` 进入模块内节点池。

4.1.3 序列转节点池：各自模块的 `toSequence`（`EpsilonY.hs:220` / `GY.hs:151`），parent 指向左侧最近较小元素。

4.1.4 展开内核：`drawMountain` 画山 → 选 `t`（末列顶值为 1 时取其 head）→ `b = gP t` → `setElementRefrence` 定 ref、`setElementNo` 编号 → 跨维/脚部分支 → 末列减一 → 复制 b 列 → 按轮复制列 → 输出各列顶值。两份模块各写一份内核，只在山结构与字段集上有差异。

### 4.2 `epsilon-y`（ε-Y，`idOrder` 第 24 位）

4.2.1 模块与工具类型：族为 Yseq；模块 `src/OmegaY/Fam/Yseq/EpsilonY.hs`；工具类型为序列型 `SeqCaps`，后缀为 `""`。

4.2.2 入口函数：`expandEpsilonY`（`EpsilonY.hs:733`），由 `expandNotation` 的 `SeqCaps` 分支调用。

4.2.3 输入与输出：输入为逗号分隔整数序列，并给定 `--term`；输出为逗号分隔整数序列。

4.2.4 term 与 param 语义：`term` 为展开轮次，原样传入 `expandImpl`（无 `max 1` 兜底，但 `SeqCaps` 已在 `Types.hs:75` 拦住 `term < 1`）；`param` 不参与。

4.2.5 实施步骤：

a）守门 `term < 1 || null seq = seq`（`EpsilonY.hs:734`）。

b）`toSequence`（`EpsilonY.hs:220`）把序列建成 `EEnt` 节点序列。

c）`expandImpl s term [1] False`（`EpsilonY.hs:629`，`d=[1]`、`f=False`）：

- `null s` 成立时返回 `[]`（`EpsilonY.hs:630-631`）；末值 `<= 1` 时取 init 各值（`EpsilonY.hs:633-635`）。
- `drawMountainImpl`（`EpsilonY.hs:249`）画山；`t` 按末列顶值是否为 1 取 head（`EpsilonY.hs:638-643`）；`b <- gP t`（`EpsilonY.hs:644`）。
- `setElementRefrence`（`EpsilonY.hs:374`）定 `eref`；`setElementNo`（`EpsilonY.hs:420`，`b`）编号。
- 跨维分支：`tVal - bVal > 1 && length (proc d) == 1`（`EpsilonY.hs:652`）成立时进入 `getOdsImpl`（`EpsilonY.hs:335`）取外层山，`newD` 由 `divide` / `merge`（`EpsilonY.hs:118` / `133`）算出，递归 `expandImpl`（`EpsilonY.hs:654-659`）；否则看 `tFoot`：有脚则弹末列顶、`sF t Nothing`、parent 上移，`ex = []`（`EpsilonY.hs:661-673`），无脚直接 `ex = []`。
- 末列全部值减一（`EpsilonY.hs:675`）；`copyRange` 从 `bNo` 起把 b 列元素复制进末列（`EpsilonY.hs:686-702`）。
- `loopN` 跑 `n` 轮：`f=False` 分支只对 `tCol` 调 `copyCloumn`（`EpsilonY.hs:593`，调用点 `EpsilonY.hs:726`）；最后输出各列顶值（`EpsilonY.hs:730`）。

4.2.6 分叉：与 4.1 共用 4.1.1 至 4.1.3。本 id 的 `d=[1]`、`f=False`；`getFootRow`（`EpsilonY.hs:183`）在 `rowStandardization`（`EpsilonY.hs:170`）里递归试算标准化行；`copyElementImpl`（`EpsilonY.hs:459`）按 `f` 选列定位公式（`EpsilonY.hs:488-490`）。字段集只有 v/row/col/idx/no/id/par/head/foot/ref。

4.2.7 错误：仅《00-common.md》4.3 所列 `SeqCaps` 两条通用错误（`项数必须为正整数` / `序列不能为空`）；族内无自有 `Left` 或运行时错误。

### 4.3 `g-y`（G-Y，`idOrder` 第 65 位）

4.3.1 模块与工具类型：族为 Yseq；模块 `src/OmegaY/Fam/Yseq/GY.hs`；工具类型为序列型 `SeqCaps`，后缀为 `""`。

4.3.2 入口函数：`expandGY`（`GY.hs:830`），由 `expandNotation` 的 `SeqCaps` 分支调用。

4.3.3 输入与输出：输入为逗号分隔整数序列，并给定 `--term`；输出为逗号分隔整数序列。

4.3.4 term 与 param 语义：`term` 为展开轮次，原样传入；`param` 不参与。

4.3.5 实施步骤：

a）守门 `null seq || term < 1 = seq`（`GY.hs:831`）。

b）`expandImpl seq term [0] True`（`GY.hs:825`，`d=[0]`、`f=True`）：先 `toSequence`（`GY.hs:151`）建 `GEnt` 节点序列，再 `expandElements`（`GY.hs:747`）。

c）`expandElements` 主体：

- `null s` 成立时返回 `[]`（`GY.hs:748-749`）；末值 `<= 1` 时取 init 各值（`GY.hs:751-753`）。
- `drawMountain`（`GY.hs:180`）画山；`t` 按末列顶值是否为 1 取 head（`GY.hs:756-760`）；`bMay <- gP t`，`bMay = Nothing` 时执行 `error "gy: null b"`（`GY.hs:762`）。
- `setElementRefrence`（`GY.hs:297`）；`setElementNo`（`GY.hs:317`，`b`）。
- `expandDimensionSequnece`（`GY.hs:371`，源码拼写）：`pass1` / `pass2` 两遍扫列，经 `getTpElement`（`GY.hs:346`）、`getBootIndex`（`GY.hs:359`）记录 `gbs`/`gbr`/`goff`/`goffs`/`gmaxr`/`gex`/`gn` 等参考与偏移字段（`GY.hs:385-525`）。
- `tFoot` 有脚时弹末列顶、`sF t Nothing`、parent 上移（`GY.hs:767-778`）；末列值减一（`GY.hs:780`）。
- `copyRange` 从 `bNo` 起把 b 列元素复制进末列，新节点带 `gmaxr`/`gref`（`GY.hs:785-810`）。
- `loopN` 跑 `n` 轮：`loopJ` 从 `bCol+1` 到 `tCol` 逐列调 `copyCloumnImpl`（`GY.hs:707`，调用点 `GY.hs:817`，`ex` 传 `[]`）；输出各列顶值（`GY.hs:822`）。

4.3.6 分叉：与 ε-Y 共用山结构大框架；本 id 的 `d=[0]`、`f=True`（复制循环扫 `bCol+1..tCol` 整段列，不只 `tCol`）。独有内容：`getFootRow`（`GY.hs:260`）内部反复调 `expandImpl` 试算候选行；`expandDimensionSequnece` 的两遍参考/偏移计算；节点比 ε-Y 多 `bs`/`br`/`off`/`offs`/`maxR`/`ex`/`n` 一组字段（`GY.hs:26-36`）。`copyElementImpl`（`GY.hs:540`）的 `maxRow1` 按 `hasMax`/`hasOff`/`brMatch`/`itBs` 多条分支取行（`GY.hs:587-658`）。

4.3.7 错误：`SeqCaps` 两条通用错误之外，另有运行时崩溃：`gP t == Nothing` 时执行 `error "gy: null b"`（`GY.hs:762`）。该异常由 `OmegaY.Guard.guardExpand` 在 `expandNotation` 统一接住，输出 `ERR:expansion failed: illegal expression: gy: null b`；不会再让进程硬崩。

### 4.4 共用骨架与变体分叉的判定

4.4.1 共用骨架加两份独立实现：`epsilon-y` 与 `g-y` 走同一段「守门 → `toSequence` → 画山选 t/b → 定 ref/编号 → 跨维或脚部分支 → 末列减一 → 复制 b 列 → 按轮复制列 → 取顶值」流程，但 `EpsilonY.hs` 与 `GY.hs` 各写一套节点类型与内核，源码中没有共享的展开函数。

4.4.2 参数差异（闭包传入，非注册表参数）：`d`（ε-Y `[1]`，g-y `[0]`）与 `f`（ε-Y `False`，g-y `True`）；`f` 直接决定复制循环是只补 `tCol` 还是扫 `bCol+1..tCol`（`EpsilonY.hs:707-728` / `GY.hs:813-819`）。

4.4.3 g-y 独有：两遍 `expandDimensionSequnece` 参考/偏移记录、`getTpElement`/`getBootIndex` 参与定列、`copyElementImpl` 的多分支 `maxRow1`、`error "gy: null b"` 崩溃点；ε-Y 独有的是 `rowStandardization` 递归标准化行与 `divide`/`merge` 跨维 `newD` 计算。

4.4.4 全族共同点：输入为整数序列，输出为整数序列，`param` 一律不参与；两份模块内部都不返回 `Left`（g-y 的 `error` 除外）。
