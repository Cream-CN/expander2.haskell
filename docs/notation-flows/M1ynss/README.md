# M1ynss（8 个 id：`-1y-(n+1)ss`、`t--1y-(n+1)ss`、`bt1ynss`、`bt2ynss`、`bt3ynss`、`btlynss`、`abs-bm1ynss`、`rel-bm1ynss`）

## 1 范围

1.1 本族规定 `-1Y` 记号在「列 + 父标号」树上的复制展开行为：先建父表、定位根列、计算提升向量，再按 `term` 次复制提升复制波，最后拼接为括号串。

1.2 本族是全注册表唯一的参数化族（`ParamCaps`）。源码未走 `parseCol` / `cmpOrd` 那套 `Expr` 列接口，而在自有的嵌套树（`Node/Column`、`BtNode/BtColumn`）上本地实现父表比较，并与 `-1Y` 递归嵌套（`step` 子树 / `higher` 子树）交织。与矩阵系 Bms 相比，二者均为「定位坏根 + 复制坏部」；Bms 在矩阵上做列标准化与行补零，本族在树结构上做父表与层遍历。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的第四链（序数系）旁支：父链整理 → 定位根 → 提升复制 → 拼接。

1.4 本族不规定命令行参数采集与工具类型分派（见 `docs/notation-flows/00-common.md` 4.1、4.2）；不规定其他族的实现；不规定 `ParamCaps` 之外的校验。

## 2 规范性引用文件

- `src/OmegaY/Notation/Types.hs`（第 67-72、57-58 行）：`ParamCaps` 区间校验与 `paramAlterNotation` 接线规则。
- `src/OmegaY/Fam/M1ynss/PP.hs`（第 20 行）：解析 monad 与 `kParseError`。
- `src/OmegaY/Fam/M1ynss/Flat.hs`、`Tm1.hs`、`Bt.hs`、`Bt3.hs`、`Btl.hs`、`Bm1.hs`：实现模块。
- `src/OmegaY/Fam/M1ynss/Family.hs`（第 48、55、57-64 行）：变体传入与注册方式。
- `src/OmegaY/Registry.hs`（`idOrder`）：本族 id 登记次序。
- `docs/notation-flows/00-common.md`（4.2、4.6）：工具类型分派与注册构造器接线规则。
- `docs/diagrams/04-kernel-flow/`：序数系链图示。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。本族 8 个 id 共用一套父表、根定位、提升与复制波内核。

3.2 共用骨架
本族 8 个 id 共同执行的步骤序列，即 4.1 所列 4.1.1 至 4.1.7。

3.3 父表（parents）
记录每列父标号来源关系的表，由 `parents` / `btComputeParents` / `computeParents` / `brComputeParents` 等函数构造。

3.4 根（root）
父表定位出的根列，由 `root` / `btRoot` / `brRoot` 等函数定位；无根时砍末列。

3.5 提升向量（ascensionVector）
按父表与根计算出的各列提升方向向量，对应 `ascensionVector` / `btAscensionVector` / `brAscensionVector`。

3.6 阈值树（ascensionThresholds）
与提升向量配套的阈值结构，对应 `ascensionThresholds` / `btThresholds` / `brThresholds`。

3.7 复制波（addWave / ascendReplace）
按 `term'` 次折叠执行的复制步骤，对应 `addWave` / `btAscendReplace` / `brAscendReplace` / `ascendReplace`。

3.8 兜底
实现函数在输入缺省、为零或越界时自行采用的替代值或替代路径，如 `max 1 term`。

3.9 活入口（生效函数）
同一文件内存在两支实现函数时，实际经注册表被调用的一支。

3.10 残枝
原实现中某项特性被移除后仍保留在源码、且未经注册表接线的函数分支，不参与运行。

3.11 分叉
自共用骨架某一步起，因注册参数或变体不同而进入不同分支的行为。

3.12 父标号（`arr` / `n`）
`n` 是每列父标号数组的宽度，即列内前 `n` 个整数槽位；不是展开层数，也不是嵌套深度。

3.13 嵌套树结构分组
本族按列子结构分为四组：`Flat` 平面列数组；`Tm1` 递归嵌套 `Node`；`Bm1` 复用 `Tm1` 的 `Node` 与 Parser；`Bt` / `Bt3` / `Btl` 列子结构为 `higher` 数组。`step` 与 `higher` 为两类子表达式位置。

3.14 `kParseError`
解析失败时坍缩返回的标记串，文本见 `PP.hs:20`。

3.15 极限（`isLimit` / `brIsLimit` / `btIsLimit`）
判定当前列或子树是否为极限项的谓词；非极限时走砍末列或零轮展开分支。

## 4 要求

### 4.1 共用骨架

4.1.1 区间校验：8 个 id 全是 `ParamCaps`，`expandNotation` 先查 `nParam` 的 `(mn, mx)`，越界返回 `参数必须是 <mn> 到 <mx> 之间的整数`（`src/OmegaY/Notation/Types.hs:67-72`）；通过后才调族实现。区间两种：`(0, 25, 0, "n (0-25):")` 与 `(1, 25, 1, "n (1-25):")`，逐 id 见 4.2 至 4.9。

4.1.2 入口兜底：各入口统一 `term' = max 1 term`（CLI 的 `--term 0` 或缺省 0 兜底为 1）；参数 `n` 在入口处再钳制一次（`max 0/min 25` 或 `max 1/min 25`）；例外是 `Bt.expandBt` 不做内部钳制，区间只由 `Types` 把关。

4.1.3 手写递归下降解析：共用 `src/OmegaY/Fam/M1ynss/PP.hs` 的解析 monad（`runP` `sp` `peek` `atEnd` `numTok` `err`）；解析失败统一坍缩为 `kParseError` = `解析失败，请确认你没有使用全角括号，逗号`（`PP.hs:20`）；解析后应吃完全文（`atEnd`），否则 `err`。

4.1.4 展开内核：父表 `parents`/`btComputeParents`/`computeParents` → 根 `root`/`btRoot`/`brRoot` → 提升向量 `ascensionVector`/`btAscensionVector`/`brAscensionVector` 与阈值树 `ascensionThresholds`/`btThresholds`/`brThresholds` → 按 `term'` 次折叠复制波（`addWave`/`btAscendReplace`/`brAscendReplace`/`ascendReplace`）；空表、非极限或无根时砍末列（`popLast`/`btPopLast`/`brPopLast`/`init`）。

4.1.5 渲染输出：`render`/`display`/`btDisplay`/`brDisplay` 把树拼回括号串；8 个 id 后缀全为 `""`。

4.1.6 参数 `n` 与 `term` 的量：`n` 是每列父标号数组的宽度（列内前 `n` 个整数槽位），不是展开层数，也不是嵌套深度；`term` 才是复制波次数（内核 `fs` 的 `index`）。嵌套深度由输入表达式本身的树结构决定，不由参数控制。

4.1.7 族内四组结构：

a）`Flat`：平面列数组，`step` 是整数下标，无嵌套子表达式。

b）`Tm1`：递归嵌套 `Node`，`step` 是子 `Node`；极限判定在 `step` 子树上做，`fs` 可下钻子树。

c）`Bm1`：复用 `Tm1` 的 `Node` 与 Parser，父表顶层父分两支——`abs` 绝对比较 + 排除祖先链，`rel` 阈值树 + 相对 key + `fill_top`。

d）`Bt` / `Bt3` / `Btl`：列子结构是 `higher` 数组（多个子表达式），显示 `*^expr` 前缀；`Bt1` 绝对父、`Bt2` 相对 key 父；`Bt3` 用竖直高度比较与 critical 列挑选；`Btl` 带 `mark` 字段与 `Lower/Higher/Star/Mark/MarkStar` 类型分派。

### 4.2 `-1y-(n+1)ss`（显示名 (-1)Y-(n+1)SS 负一 Y 序列系统）

4.2.1 模块与工具类型：族为 M1ynss；模块 `src/OmegaY/Fam/M1ynss/Flat.hs`；参数化 `ParamCaps(0–25，默认 0)`，后缀 `""`。

4.2.2 入口函数：`Flat.expand`（`Flat.hs:206`），由 `expandNotation` 的 `ParamCaps` 分支调用。

4.2.3 输入与输出：平面列序列 `(a,b,…)(c,d,…)`，每列前 `n` 个数为父标号、第 `n+1` 个数为 `step` 下标，加 `--term` → 同形态括号串。

4.2.4 term 与 param 语义：`term` = 复制波次数 `index`，`term' = max 1 term`（`Flat.hs:209`）；`param n` = 每列父标号 `arr` 长度，入口钳 `n = max 0 (min 25 n0)`（`Flat.hs:208`）。

4.2.5 实施步骤：

1. 兜底 `n` / `term'`（`Flat.hs:208-209`）
2. `runP text (parseExpr n)`（`Flat.hs:210`；`parseExpr` `Flat.hs:145`，`parseColumn` `Flat.hs:165`）
3. `Left _` → `kParseError`（`Flat.hs:211`）
4. `Right m` → `fs m term' n`（`Flat.hs:212`；`fs` `Flat.hs:109`）
5. `fs`：`parents e n`（`Flat.hs:26`）建父表；`root pcols n`（`Flat.hs:68`）定位根；无根 → `init` 砍末列（`Flat.hs:115`）；有根 → `ascensionVector`（`Flat.hs:79`）、`ascensionThresholds`（`Flat.hs:86`），`foldl addWave` 复制 `index` 次（`Flat.hs:123`）
6. `display`（`Flat.hs:142`）拼括号串

4.2.6 分叉：全族唯一平面结构，无嵌套子树、无极限递归；`addWave` 在 `b == n` 时改写 `step`（`Flat.hs:129-131`）。

4.2.7 错误：区间越界 → `参数必须是 0 到 25 之间的整数`（`Types.hs:70-72`）；解析失败 → `解析失败，请确认你没有使用全角括号，逗号`（`Flat.hs:211`，文本见 `PP.hs:20`）。

### 4.3 `t--1y-(n+1)ss`（显示名 T(n+1)SS 超限负一 Y 序列系统）

4.3.1 模块与工具类型：族为 M1ynss；模块 `src/OmegaY/Fam/M1ynss/Tm1.hs`；参数化 `ParamCaps(0–25，默认 0)`，后缀 `""`。

4.3.2 入口函数：`Tm1.expandTm1`（`Tm1.hs:362`），由 `expandNotation` 的 `ParamCaps` 分支调用。

4.3.3 输入与输出：嵌套列表达式，`step` 位置是子表达式（裸数字 / ω / `w` 或 `(...)` 嵌套），加 `--term` → 嵌套括号串；子层全零显示成数字、两列零/一显示 ω（`render` `Tm1.hs:236`）。

4.3.4 term 与 param 语义：`term' = max 1 term`（`Tm1.hs:365`）；`n` = `arr` 长度，钳 `max 0 (min 25 n0)`（`Tm1.hs:364`）。

4.3.5 实施步骤：

1. 兜底 `n` / `term'`（`Tm1.hs:364-365`）
2. `parseNode True n`（`Tm1.hs:368`；`parseNode` `Tm1.hs:259`，`parseColumn` `Tm1.hs:310`）；未吃完全文 → `err`（`Tm1.hs:371`）
3. `Left _` → `kParseError`（`Tm1.hs:373`）
4. `lnz m term' n`（`Tm1.hs:374`；`lnz` `Tm1.hs:228`）：`not isLimit` → `fs e 0 n`；否则 `fs e index n`
5. `fs`（`Tm1.hs:188`）：`step` 子树 `isLimit`（`Tm1.hs:83`）→ 递归 `fs` 进 `cStep` 子树（`Tm1.hs:194-198`）；否则 `parents`（`Tm1.hs:103`）/ `root`（`Tm1.hs:144`）/ `ascensionVector`（`Tm1.hs:155`）/ `ascensionThresholds`（`Tm1.hs:162`）/ `addWave`（`Tm1.hs:214`）
6. `render … True`（`Tm1.hs:236`）

4.3.6 分叉：相对 `Flat` 多一层递归嵌套：极限判定落在 `step` 子树上，`fs` 可下钻子树；显示带 ω / 裸数字缩写。

4.3.7 错误：区间越界 → `参数必须是 0 到 25 之间的整数`（`Types.hs:70-72`）；解析失败 → `解析失败，请确认你没有使用全角括号，逗号`（`Tm1.hs:373`）。

### 4.4 `bt1ynss`（显示名 BT*(n+1)SS v1 超限星负一 Y 序列系统）

4.4.1 模块与工具类型：族为 M1ynss；模块 `src/OmegaY/Fam/M1ynss/Bt.hs`；参数化 `ParamCaps(1–25，默认 1)`，后缀 `""`。

4.4.2 入口函数：`Bt.expandBt Bt.Bt1`（`Bt.hs:637`；`Bt1` 变体由 `src/OmegaY/Fam/M1ynss/Family.hs:48` 传入），由 `expandNotation` 的 `ParamCaps` 分支调用。

4.4.3 输入与输出：列带 `*^子表达式` `higher` 数组的 BT 表达式，加 `--term` → 同形态串；子层空显示 `*`（`btTopDisplay` `Bt.hs:105`）。

4.4.4 term 与 param 语义：`term' = max 1 term`（`Bt.hs:639`）；`n` = `arr` 宽度；`expandBt` 入口不做 `n` 的内部钳制（`Bt.hs:638`），区间只由 `Types` 把关。

4.4.5 实施步骤：

1. 兜底 `term'`（`Bt.hs:639`）
2. `runP text (parseNode n)`（`Bt.hs:640`；`parseNode` `Bt.hs:644`，`parseColumn` `Bt.hs:671`，`readHigher` `Bt.hs:708`）；未吃完全文 → `kParseError`（`Bt.hs:642`）
3. `btDisplay (btFs e term' n variant)`（`Bt.hs:641`；`btDisplay` `Bt.hs:110`）
4. `btFs`（`Bt.hs:357`）：空表 → 原样；`not btIsLimit`（`Bt.hs:399`）→ `btPopLast`（`Bt.hs:230`）；否则 `btTailLayer`（`Bt.hs:267`）判特判：`isSpecial` → `btFsSpecial`（`Bt.hs:335`）；否则 `btComputeParents`（`Bt.hs:425`）→ `Bt1` 走 `bt1ComputeParents`（`Bt.hs:433`，`highestWithoutBase` 比较 + `forbidden` 祖先排除，`walkTopFn` `Bt.hs:473`）
5. `btRoot`（`Bt.hs:306`）/ `btRootLayer`（`Bt.hs:286`）/ `btThresholds`（`Bt.hs:183`）/ `btAscensionVector`（`Bt.hs:317`）/ `btCloneSlice`（`Bt.hs:226`）/ `btAscendReplace`（`Bt.hs:241`），`addWave` 折叠 `[index…1]`（`Bt.hs:396`）

4.4.6 分叉：BT 组共用 `btFs` 骨架；`Bt1` 父树求法 = 同趟下层父 + 顶层父（绝对 `higher` 比较 + 祖先链排除）。

4.4.7 错误：区间越界 → `参数必须是 1 到 25 之间的整数`（`Types.hs:70-72`）；解析失败 → `解析失败，请确认你没有使用全角括号，逗号`（`Bt.hs:642`）。

### 4.5 `bt2ynss`（显示名 strong BT*(n+1)SS v2 超限星负一 Y 序列系统）

4.5.1 模块与工具类型：族为 M1ynss；模块 `src/OmegaY/Fam/M1ynss/Bt.hs`；参数化 `ParamCaps(1–25，默认 1)`，后缀 `""`。

4.5.2 入口函数：`Bt.expandBt Bt.Bt2`（`Bt.hs:637`；`Family.hs:55` 传入 `Bt2`），由 `expandNotation` 的 `ParamCaps` 分支调用。

4.5.3 输入与输出：同 4.4.3 的 BT `higher` 数组表达式 + `--term` → 同形态串。

4.5.4 term 与 param 语义：`term' = max 1 term`（`Bt.hs:639`）；`n` = `arr` 宽度，入口不做内部钳制（`Bt.hs:638`）。

4.5.5 实施步骤：

1. 兜底 `term'`、`parseNode n`、非全文结束判错，执行 4.4.5 第 1 至 3 步（`Bt.hs:639-642`）
2. `btFs`（`Bt.hs:357`）骨架同 4.4；分叉在 `btComputeParents` → `Bt2` 走 `bt2ComputeParents`（`Bt.hs:488`）：`bt2Lower`（`Bt.hs:493`）下层父 + `bt2FillTop`（`Bt.hs:595`）相对 key 填顶层父（`bt2ToRelative` `Bt.hs:540`、`bt2RelCompare` `Bt.hs:561`）
3. 根 / 阈值 / 提升 / 复制波同 4.4.5 第 5 步（`Bt.hs:306-396`）

4.5.6 分叉：与 `bt1ynss` 共用 `btFs` 全部后续步骤，唯一结构级区别是顶层父用相对 key 比较，不用绝对 `higher` 比较。

4.5.7 错误：区间越界 → `参数必须是 1 到 25 之间的整数`（`Types.hs:70-72`）；解析失败 → `解析失败，请确认你没有使用全角括号，逗号`（`Bt.hs:642`）。

### 4.6 `bt3ynss`（显示名 weak BT*(n+1)SS v3 超限星负一 Y 序列系统）

4.6.1 模块与工具类型：族为 M1ynss；模块 `src/OmegaY/Fam/M1ynss/Bt3.hs`；参数化 `ParamCaps(1–25，默认 1)`，后缀 `""`；注册方式 `paramAlterNotation`（`Family.hs:57-64`），活入口为第二参数。

4.6.2 入口函数：`Bt3.expandBt3Alter`（`Bt3.hs:599`），由 `expandNotation` 的 `ParamCaps` 分支调用；第一参数 `Bt3.expandBt3`（`Bt3.hs:590`）未接线（`Types.hs:57-58` 丢弃 `_expand`）。

4.6.3 输入与输出：同 BT `higher` 数组表达式 + `--term` → 同形态串。

4.6.4 term 与 param 语义：`term' = max 1 term`（`Bt3.hs:602`）；`n` 钳 `max 1 (min 25 n0)`（`Bt3.hs:601`）。

4.6.5 实施步骤：

1. 兜底 `n` / `term'`（`Bt3.hs:601-602`）
2. `parseNode n`（`Bt3.hs:603`；`parseNode` `Bt3.hs:617`）；未吃完全文 → `kParseError`（`Bt3.hs:605`）
3. `lnz True e term' n`（`Bt3.hs:604`；`lnz` `Bt3.hs:583`，`short_ = True`）→ `expand e index n True`（`Bt3.hs:497`，`lnzM1 = True` 启用 `skip1` / `skip2` 短分支，`Bt3.hs:523-562`）
4. `expand`：`computeParents`（`Bt3.hs:117`，`lowerTree` + `computeTopParents` `Bt3.hs:135` 竖直高度比较 `hHeightCmp` `Bt3.hs:166`）；`computeTail`（`Bt3.hs:336`）；`root`（`Bt3.hs:376`）；`isSpecial`（`Bt3.hs:412`）→ `fsSpecial`（`Bt3.hs:424`）；否则 `thresholds`（`Bt3.hs:184`）/ `ascensionVector`（`Bt3.hs:398`）/ `computeVertical`（`Bt3.hs:253`）/ `ascendReplace`（`Bt3.hs:443`，`pickM` 按 `heightCmp` 挑 critical 列，`Bt3.hs:460-468`）
5. `safeRun` 捕获运行时异常 → 返回空串（`Bt3.hs:609-614`）
6. `display`（`Bt3.hs:44`）

4.6.6 分叉：BT 组里唯一用竖直高度比较求父树；alter 支 `short_ = True` 走 lnz_m1 跳过批；`expandBt3`（`short_ = False`）是注册表里未接上的残枝。

4.6.7 错误：区间越界 → `参数必须是 1 到 25 之间的整数`（`Types.hs:70-72`）；解析失败 → `解析失败，请确认你没有使用全角括号，逗号`（`Bt3.hs:605`）；运行时异常被 `safeRun` 捕获后返回空串（`Bt3.hs:613`），不产生 `ERR:` 文本。

### 4.7 `btlynss`（显示名 BTL(n+1)SS 带标记超限星负一 Y 序列系统）

4.7.1 模块与工具类型：族为 M1ynss；模块 `src/OmegaY/Fam/M1ynss/Btl.hs`；参数化 `ParamCaps(1–25，默认 1)`，后缀 `""`。

4.7.2 入口函数：`Btl.expandBtl`（`Btl.hs:431`），由 `expandNotation` 的 `ParamCaps` 分支调用。

4.7.3 输入与输出：列带 `mark` 标记与 `higher` 子树的 BTL 表达式（`(lower;mark^higher)`），加 `--term` → 同形态串。

4.7.4 term 与 param 语义：`term' = max 1 term`（`Btl.hs:434`）；`n` 钳 `max 1 (min 25 n0)`（`Btl.hs:433`）。

4.7.5 实施步骤：

1. 兜底 `n` / `term'`（`Btl.hs:433-434`）
2. `parseNode n`（`Btl.hs:435`；`parseNode` `Btl.hs:448`）；未吃完全文 → `kParseError`（`Btl.hs:437`）
3. `lnz e term' n`（`Btl.hs:436`；`lnz` `Btl.hs:424`）：`not isLimit` → `fs e 0 n`；否则 `fs e index n`
4. `fs`（`Btl.hs:370`）：`computeParents`（`Btl.hs:121`，`lowerEntry` `Btl.hs:144` + `typeInfo` `Btl.hs:159` 定 `BType`：`Lower/Higher/Star/Mark/MarkStar`）；`tailInfo`（`Btl.hs:209`）取末层类型；`Undef` → `popLast`（`Btl.hs:378`）；`Star` → `fsStar`（`Btl.hs:346`）；否则 `root`（`Btl.hs:227`）/ `rootLayer`（`Btl.hs:235`）/ `ascensionVector`（`Btl.hs:243`）/ `thresholds`（`Btl.hs:263`）/ `ascendReplace`（`Btl.hs:318`）；`Mark` 型单独切复制区（`Btl.hs:390-399`）
5. `safeRun` 捕获异常 → `kParseError`（`Btl.hs:439-444`）
6. `display`（`Btl.hs:46`）

4.7.6 分叉：唯一带 `mark` 字段与类型分派；`Mark` 型复制区构造与 `Higher` / `Star` 不同。

4.7.7 错误：区间越界 → `参数必须是 1 到 25 之间的整数`（`Types.hs:70-72`）；解析失败 → `解析失败，请确认你没有使用全角括号，逗号`（`Btl.hs:437`）；`error "illegal tail"`（`Btl.hs:181`）在 `safeRun` 内被捕获并坍缩为 `kParseError`（`Btl.hs:443`）。

### 4.8 `abs-bm1ynss`（显示名 AbsB(n+1)SS 绝对分支负一 Y 序列系统）

4.8.1 模块与工具类型：族为 M1ynss；模块 `src/OmegaY/Fam/M1ynss/Bm1.hs`；参数化 `ParamCaps(0–25，默认 0)`，后缀 `""`。

4.8.2 入口函数：`Bm1.expandAbs`（`Bm1.hs:438`）= `expandBm False`（`Bm1.hs:419`），由 `expandNotation` 的 `ParamCaps` 分支调用。

4.8.3 输入与输出：复用 `Tm1` 递归嵌套 `Node` 表达式 + `--term` → 嵌套串（`brRender` `Bm1.hs:402`）。

4.8.4 term 与 param 语义：`term' = max 1 term`（`Bm1.hs:422`）；`n` 钳 `max 0 (min 25 n0)`（`Bm1.hs:421`）。

4.8.5 实施步骤：

1. 兜底 `n` / `term'`（`Bm1.hs:421-422`）
2. `parseNode True n`（`Bm1.hs:425`；复用 `Tm1.parseNode`）；未吃完全文 → `err`（`Bm1.hs:428`）
3. `Left _` → `kParseError`（`Bm1.hs:430`）
4. 本地 `lnz`（`Bm1.hs:432-435`）：`not brIsLimit`（`Bm1.hs:19`）→ `brFs e 0 n rel`；否则 `brFs e idx n rel`
5. `brFs`（`Bm1.hs:345`）：空表 → 原样；`not brIsLimit` → `brPopLast`（`Bm1.hs:298`）；否则 `brComputeParents`（`Bm1.hs:333`，`rel = False` → `brAbs` `Bm1.hs:82`：绝对 `compareNode` 比较 + `forbidden` 祖先链排除，`topWalk` `Bm1.hs:117`）；`brTailLayer`（`Bm1.hs:244`）/ `brRoot`（`Bm1.hs:271`）/ `brRootLayer`（`Bm1.hs:256`）/ `brThresholds`（`Bm1.hs:129`）/ `brAscensionVector`（`Bm1.hs:281`）/ `cloneSlice`（`Bm1.hs:294`）/ `brAscendReplace`（`Bm1.hs:307`），复制波折叠 `[index…1]`（`Bm1.hs:378`）
6. `brRender … True`（`Bm1.hs:436`）

4.8.6 分叉：与 `rel-bm1ynss` 共用 `brFs` 骨架，仅父表顶层父求法不同；`abs` 支排除祖先链。

4.8.7 错误：区间越界 → `参数必须是 0 到 25 之间的整数`（`Types.hs:70-72`）；解析失败 → `解析失败，请确认你没有使用全角括号，逗号`（`Bm1.hs:430`）。

### 4.9 `rel-bm1ynss`（显示名 RelB(n+1)SS 相对分支负一 Y 序列系统）

4.9.1 模块与工具类型：族为 M1ynss；模块 `src/OmegaY/Fam/M1ynss/Bm1.hs`；参数化 `ParamCaps(0–25，默认 0)`，后缀 `""`。

4.9.2 入口函数：`Bm1.expandRel`（`Bm1.hs:441`）= `expandBm True`（`Bm1.hs:419`），由 `expandNotation` 的 `ParamCaps` 分支调用。

4.9.3 输入与输出：同 4.8.3 的嵌套 `Node` 表达式 + `--term` → 嵌套串。

4.9.4 term 与 param 语义：同 4.8.4，`term' = max 1 term`（`Bm1.hs:422`）；`n` 钳 `max 0 (min 25 n0)`（`Bm1.hs:421`）。

4.9.5 实施步骤：

1. 兜底、解析、本地 `lnz` 执行 4.8.5 第 1 至 4 步（`Bm1.hs:421-435`）
2. `brFs`（`Bm1.hs:345`）骨架同 `abs`；分叉在 `brComputeParents`：`rel = True` → `brLower`（`Bm1.hs:45`）下层父 + `brFillTop`（`Bm1.hs:215`）相对 key 填顶层父（`brToRelative` `Bm1.hs:169`、`brKeyCmp` `Bm1.hs:189`）
3. 尾层 / 根 / 阈值 / 提升 / 复制波同 4.8.5 第 5 步（`Bm1.hs:244-378`）

4.9.6 分叉：与 `abs-bm1ynss` 共用 `brFs` 全部后续步骤，唯一结构级区别是顶层父用相对 key（阈值树 + `fill_top`），不做绝对比较与祖先排除。

4.9.7 错误：区间越界 → `参数必须是 0 到 25 之间的整数`（`Types.hs:70-72`）；解析失败 → `解析失败，请确认你没有使用全角括号，逗号`（`Bm1.hs:430`）。
