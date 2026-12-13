# Mn（11 个 id：`e0mn` `strong-e0mn` `omega-mn` `pcf-omega-mn` `t-omega-mn` `1-mn` `2-mn` `3-mn` `s-omega2-mn` `sa-omega2-mn` `s-omega-pow-omega-mn`）

## 1 范围

1.1 本族规定把列结构表达式解析为内部树/山结构，按 `term` 次定位坏根列、重写列并复制拼接，再序列化回同形文本的行为。

1.2 本族 11 个 id 分落在五套骨架上（序数 Expr、整数分隔 Mountain、PCF `p:vertical`、递归 TExpr、多维 Sep Mountain）；各骨架复用的共享模块与入口文件见 2 规范性引用文件及 4.13 表 1。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的第四链，即序数系链；链内步骤为：解析列 → 比较/求前驱 → 重写列 → 拼接输出。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；其他族的实现；`TextCaps` 之外的输入校验。

## 2 规范性引用文件

下列文件中的条款通过本文的引用而成为本文的条款。凡注行号者，以该行号处的定义或调用为准。

- `src/OmegaY/Notation/Types.hs`（第 45-46、61、64 行）：`textAlterNotation` 构造器、`expandNotation` 及其 `TextCaps` 分支。
- `src/OmegaY/Fam/Mn/E0Mn.hs`（第 13、14、15、16、17、18、19、20、21-22、24、25、26、30、37 行）：序数 Expr 骨架实现。
- `src/OmegaY/Fam/Mn/MnOrdShare.hs`（第 84、87、106、151-154、156-157、219、249、347、409、476、477、511 行）：序数 Expr 骨架共享比较、前驱、迭代与序列化函数。
- `src/OmegaY/Fam/Mn/NMn.hs`（第 13、14、15、17、19、20、21、26 行）：整数分隔 Mountain 骨架的 `1-mn`、`2-mn`、`3-mn` 闭包装配。
- `src/OmegaY/Fam/Mn/OmegaMn.hs`（第 12、109、112、132、155、198、238、239、240、242、245、247、248、249、252、257 行）：`omega-mn` 本地副本实现。
- `src/OmegaY/Fam/Mn/SmnShare.hs`（第 106、112、219、249、286、317、320、379、398 行）：整数分隔 Mountain 骨架共享类型、比较、`fillGhost`/`clearGhost` 与 `expand`。
- `src/OmegaY/Fam/Mn/PcfOmegaMn.hs`（第 36-45、97、114、122、134、154、197、298、310、312、313、314、316、319、321、322、323、328 行）：PCF `p:vertical` 骨架实现。
- `src/OmegaY/Fam/Mn/TOmegaMn.hs`（第 18、54、105、112、124、128、168-201、274、280、282、283、284、286、289、291、292、293、298 行）：递归 TExpr 骨架实现。
- `src/OmegaY/Fam/Mn/SOmega2Mn.hs`（第 64、159、171、196、214、221-222、233、266、287、293、299、372、373、374、376、378、379、380、381、386 行）：多维 Sep Mountain 骨架基准版。
- `src/OmegaY/Fam/Mn/SAOmega2Mn.hs`（第 13、41-46、60、65、159、169、214-227、274、294、304、310、345、346、347、349、351、352、353、354、359 行）：带 mark 的 S 骨架变体。
- `src/OmegaY/Fam/Mn/SOmegaPowOmegaMn.hs`（第 52-55、63、157、164、176、269、289、299、305、324-336、390、391、392、394、396、397、398、399、404 行）：多维变体 S 骨架。
- `src/OmegaY/Fam/Mn/SOmega2Share.hs`（第 132、230 行）：未被任何模块 import 的 S 骨架共享副本。
- `src/OmegaY/Fam/Mn/Family.hs`（第 18、19、20 行）：`1-mn`、`2-mn`、`3-mn` 的闭包装配登记。
- `app/Main.hs`（第 55 行）：族内错误串的普通打印出口。
- `docs/notation-flows/00-common.md`（4.2、4.3、4.6）：工具类型分派、通用错误文本与注册构造器接线规则。
- `docs/diagrams/04-kernel-flow/`：序数系链的图示。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。本族 11 个 id 共用前置分派与短路顺序，展开内核按五套骨架划分。

3.2 骨架
本族按解析结构与实现内核划分的五套实现版式，即 4.13 表 1 所列序数 Expr、整数分隔 Mountain、PCF `p:vertical`、递归 TExpr、多维 Sep Mountain。

3.3 共用骨架
本族全部 id 进入实现函数之后共同执行的步骤序列，即 4.1 所列 4.1.1 至 4.1.5；各骨架解析器不同，短路顺序一致。

3.4 分叉
自共用骨架某一步起，因骨架类型、注册参数或布尔开关不同而进入不同分支的行为。

3.5 兜底
实现函数在输入缺省、为零或越界时自行采用的替代值或替代路径，例如 `term = max 1 term0`。

3.6 接线与活入口（未接线）
注册构造器把展开函数挂到 `nCaps` 上的动作为接线；同一文件内存在两支实现函数时，实际经注册表被调用的一支为活入口，被构造器丢弃、未经调用的一支为未接线。

3.7 山结构（Mountain）
由列构成的嵌套结构，每列由条目组成；其显示形式为 `mountainDisplay` 或 `mountainDisplay'` 的输出串。

3.8 条目（entry）与分隔（sep）
山结构中承载值的单元为条目；条目之间的分隔项为分隔。整数分隔 Mountain 的分隔为逗号计数，PCF 骨架条目挂竖向 `[Int]`，递归 TExpr 的分隔本身可为嵌套 TExpr，多维 Sep Mountain 的分隔为多维列表。

3.9 前驱（`predecessor`）
极限条目之前的相邻条目定位，用于重写列时的比较与填充。

3.10 幽灵条目（ghost）
`fillGhost` 补入、`clearGhost` 过滤的 `value=0` 条目；仅在整数分隔 Mountain 骨架的共享 `expand` 链中出现。

3.11 岩浆标记 / 岩浆竖向
`magmaChecksList`、`magmaIndices`、`magmaVerticals` 等函数计算的标记或竖向，用于展开时的阈值判定与复制定位。

3.12 极限（`isLimit`）
经 `isLimitExpr`、`isLimitMountain`、`isLimit` 等判定为极限的表达式或条目；极限项进入展开主体，非极限项按短路规则去掉末列。

3.13 后缀（suffix）
`nCaps` 中携带的固定字符串，附加于族实现所返回串的末尾；本族 11 个 id 的后缀均为 `""`。

3.14 `errText`
族内错误串。解析失败或编号越界时，各 `expandImpl` 把 `errText` 当作普通结果串返回，不经 `Either` 的 `Left`，由 `Main.hs:55` 普通打印。

## 4 要求

### 4.1 共用骨架

4.1.1 Caps 分派：11 个 id 全部用 `textAlterNotation` 注册，进入 `expandNotation` 的 `TextCaps` 分支（`Types.hs:64`），该分支不做任何前置校验；`param` 全族不参与，后缀全为 `""`。

4.1.2 活入口：`textAlterNotation` 丢弃第一个展开参数、保留第二个（`Types.hs:45-46`）。各入口闭包第一支 `longer=False` 未接线；活支为第二支 `longer=True`，进入实现后 `not longer` 即 `shorter=False`。

4.1.3 term 兜底：实现内统一 `term = max 1 term0`，CLI 的 `--term 0` 或缺省 0 等价 1。

4.1.4 统一短路顺序（各骨架解析器不同，顺序一致）：解析失败 → 返回族内 `errText`；表达式为空 → 空串；末列为空（非极限）→ 去掉末列；否则进入各骨架的展开函数，最后序列化拼后缀。

4.1.5 族内错误不是 `Left`：各 `expandImpl` 返回普通 `String`，解析失败/编号越界时把 `errText` 当作结果串返回，由 `Main.hs:55` 普通打印，不加 `ERR:` 前缀；本族不产生《00-common.md》4.3 所列 ParamCaps 区间校验与 SeqCaps 两条校验错误。

### 4.2 `e0mn`（显示名 e0MN）

4.2.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/E0Mn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.2.2 入口函数：`E0Mn.expandImpl False True`（`E0Mn.hs:15`，签名 `E0Mn.hs:14`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl False False`（`E0Mn.hs:30`）是未接线的第一支。

4.2.3 输入与输出：输入为括号列文本（列内条目 `序号:序数`，条目间分号分隔），并给定 `--term`；输出为同形序数列文本。

4.2.4 term 与 param 语义：`term` 为 FS 迭代次数，`term = max 1 term0`（`E0Mn.hs:16`）；`param` 不参与。

4.2.5 实施步骤：

a）`parseExpr` 解析 Expr 列（`MnOrdShare.hs:409`）；`Nothing` → `errText`（`E0Mn.hs:18`）。

b）`null e` → 返回空串（`E0Mn.hs:21-22`）。

c）`isLimitExpr e` 判定（`MnOrdShare.hs:84`）；非极限 → `exprToPlain (predecessor e)`（`E0Mn.hs:24`，`predecessor` 见 `MnOrdShare.hs:87`）。

d）极限 → `fs e term (not longer) strong`（`E0Mn.hs:25`，`fs` 见 `MnOrdShare.hs:511`）；活支 `longer=True`，故 `shorter=False`，`strong=False`。

e）`exprToPlain` 序列化（`MnOrdShare.hs:347`）。

4.2.6 分叉：与 `strong-e0mn` 共用同一份 `expandImpl` 函数体；唯一开关是第 4 步传给 `fs` 的 `strong` 布尔。本 id 固定 `strong=False`：`down` 的 omit 判定走 `ordCompare xnL prevX <= 0`（`MnOrdShare.hs:477`），`shiftOrdNumbers` 走非 strong 分支（`MnOrdShare.hs:156-157`）。

4.2.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`E0Mn.hs:18`，普通结果串返回，非 `Left`）；无其它自有错误。

### 4.3 `strong-e0mn`（显示名 strong e0MN）

4.3.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/E0Mn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.3.2 入口函数：`E0Mn.expandImpl True True`（`E0Mn.hs:15`，签名 `E0Mn.hs:14`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl True False`（`E0Mn.hs:37`）是未接线的第一支。

4.3.3 输入与输出：输入为括号列文本（条目 `序号:序数`，分号分隔），并给定 `--term`；输出为同形序数列文本。

4.3.4 term 与 param 语义：`term` 为 FS 迭代次数，`term = max 1 term0`（`E0Mn.hs:16`）；`param` 不参与。

4.3.5 实施步骤：

a）`parseExpr` 解析 Expr 列（`MnOrdShare.hs:409`）；`Nothing` → `errText`（`E0Mn.hs:18`）。

b）`null e` → 返回空串（`E0Mn.hs:21-22`）。

c）`isLimitExpr e` 判定（`MnOrdShare.hs:84`）；非极限 → `exprToPlain (predecessor e)`（`E0Mn.hs:24`）。

d）极限 → `fs e term (not longer) strong`（`E0Mn.hs:25`）；活支 `shorter=False`，`strong=True`。

e）`exprToPlain` 序列化（`MnOrdShare.hs:347`）。

4.3.6 分叉：与 `e0mn` 同骨架同函数体，只翻 `strong` 布尔：本 id 固定 `strong=True`。`down` 的 omit 判定改走 `ordEq xnL prevX`（`MnOrdShare.hs:476`）；`processRflCol` → `shiftOrdNumbers` 走 strong 递归分支（`MnOrdShare.hs:151-154`），序数指数也按 cutoff 平移。

4.3.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`E0Mn.hs:18`，普通结果串返回，非 `Left`）；无其它自有错误。

### 4.4 `omega-mn`（显示名 ωMN）

4.4.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/OmegaMn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.4.2 入口函数：`OmegaMn.expandImpl True`（`OmegaMn.hs:239`，签名 `OmegaMn.hs:238`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl False`（`OmegaMn.hs:257`）是未接线的第一支。

4.4.3 输入与输出：输入为 Mountain 列文本（条目前导逗号数即分隔层级，可带括号），并给定 `--term`；输出为同形 Mountain 文本。

4.4.4 term 与 param 语义：`term` 为展开迭代次数，`term = max 1 term0`（`OmegaMn.hs:240`）；`param` 不参与。

4.4.5 实施步骤：

a）`trimWS` 去首尾空白（`OmegaMn.hs:252`）；`null raw || raw == "0" || raw == "∅"` → 空串（`OmegaMn.hs:242`）。

b）`fromDisplayOmega` 解析 Mountain（`OmegaMn.hs:12`）；`Nothing` → `errText`（`OmegaMn.hs:245`）。

c）`null m` → 空串（`OmegaMn.hs:247`）；`not (isLimitMountain m)`（`OmegaMn.hs:109`，末列为空）→ `mountainDisplay (init m) False`（`OmegaMn.hs:248`，`mountainDisplay` 来自 `SmnShare.hs:106`）。

d）极限 → `expandOmega m term (not longer)`（`OmegaMn.hs:249`）；活支 `shorter=False`。

e）`expandOmega`（`OmegaMn.hs:112`）：取末列顶条目，`columnVerticals` 求竖向（复用 `SmnShare.hs:219`），`parent` 定位父列（复用 `SmnShare.hs:249`），`adjustRightmost` 调整末列（`OmegaMn.hs:132`），`magmaChecksList` 算岩浆标记（`OmegaMn.hs:155`），`expandLoop` 按 `index` 次复制列（`OmegaMn.hs:198`）。

f）`mountainDisplay` 序列化（`OmegaMn.hs:249`）。

4.4.6 分叉：类型、比较、`parent`、竖向提升、显示复用 `SmnShare`，但展开体是本地副本：不走 `SmnShare.expand` 的 `fillGhost` → `iterate extend` → `clearGhost` 链，而是本地 `expandOmega`/`expandLoop`；解析器也是本地 `fromDisplayOmega`，不用 `SmnShare.fromDisplay`。另比 `1-mn`/`2-mn`/`3-mn` 多一步 `"0"`/`"∅"` 空串短路。

4.4.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`OmegaMn.hs:245`，普通结果串返回，非 `Left`）；无其它自有错误。

### 4.5 `pcf-omega-mn`（显示名 PCF's ωMN）

4.5.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/PcfOmegaMn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.5.2 入口函数：`PcfOmegaMn.expandImpl True`（`PcfOmegaMn.hs:313`，签名 `PcfOmegaMn.hs:312`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl False`（`PcfOmegaMn.hs:328`）是未接线的第一支。

4.5.3 输入与输出：输入为 `(p:vertical,...)` 列文本，vertical 为 `ω^m*n+n` 形态序数竖向，并给定 `--term`；输出为同形 `p:vertical` 列文本。

4.5.4 term 与 param 语义：`term` 为复制轮数 `w ∈ [1..index]`，`term = max 1 term0`（`PcfOmegaMn.hs:314`）；`param` 不参与。

4.5.5 实施步骤：

a）`trimWS` 去首尾空白（`PcfOmegaMn.hs:310`）；`null raw || raw == "0" || raw == "∅"` → 空串（`PcfOmegaMn.hs:316`）。

b）`fromDisplayPcf` 解析 PExpr（`PcfOmegaMn.hs:298`，先 `normalizeW` 把 `ω/w/W` 归一）；`Nothing` → `errText`（`PcfOmegaMn.hs:319`）。

c）`null e` → 空串（`PcfOmegaMn.hs:321`）；`null (last e)` → `displayExpr (init e)`（`PcfOmegaMn.hs:322`）。

d）极限 → `expandPcf e term (not longer)`（`PcfOmegaMn.hs:323`）；活支 `shorter=False`。

e）`expandPcf`（`PcfOmegaMn.hs:154`）：取末列顶条目得 `r/top`，`topSep` 取最高分隔位，`baseVertical` 求阈值竖向（`PcfOmegaMn.hs:97`），`normalizeCol` 标准化末列（`PcfOmegaMn.hs:114`），`magmaVerticals` 算各列岩浆竖向（`PcfOmegaMn.hs:134`），`copyColumn` 按 `w ∈ [1..index]`、`j ∈ [r+1..right]` 复制列（`PcfOmegaMn.hs:122`）。

f）`displayExpr` 序列化（`PcfOmegaMn.hs:197`）。

4.5.6 分叉：独立骨架，文件内自带一套 `verticalCompare`/`entryCompare`/`columnCompare`（`PcfOmegaMn.hs:36-45`）与竖向加减函数，不复用 `MnOrdShare` 也不复用 `SmnShare`；条目挂的是竖向 `[Int]` 而非整数 sep 或递归 Expr；无 ghost 填充、无递归分隔符展开。

4.5.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`PcfOmegaMn.hs:319`，普通结果串返回，非 `Left`）；无其它自有错误。

### 4.6 `t-omega-mn`（显示名 TωMN）

4.6.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/TOmegaMn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.6.2 入口函数：`TOmegaMn.expandImpl True`（`TOmegaMn.hs:283`，签名 `TOmegaMn.hs:282`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl False`（`TOmegaMn.hs:298`）是未接线的第一支。

4.6.3 输入与输出：输入为递归列文本（条目 `sep值`，sep 为逗号串或嵌套括号列），并给定 `--term`；输出为同形递归列文本。

4.6.4 term 与 param 语义：`term` 为外层展开迭代次数；递归进分隔符时次数由 `threshold` 另算，`term = max 1 term0`（`TOmegaMn.hs:284`）；`param` 不参与。

4.6.5 实施步骤：

a）`trimWS` 去首尾空白（`TOmegaMn.hs:280`）；`null raw || raw == "0" || raw == "∅"` → 空串（`TOmegaMn.hs:286`）。

b）`fromDisplayT` 解析 TExpr（`TOmegaMn.hs:274`，`parseExpr` 递归吃括号列）；`Nothing` → `errText`（`TOmegaMn.hs:289`）。

c）`null m` → 空串（`TOmegaMn.hs:291`）；`not (isLimit m)`（`TOmegaMn.hs:18`，末列为空）→ `mountainDisplay' (init m) False`（`TOmegaMn.hs:292`）。

d）极限 → `expand m term (not longer)`（`TOmegaMn.hs:293`）；活支 `shorter=False`。

e）`expand`（`TOmegaMn.hs:112`）：取末列顶条目，`columnVerticals` 求竖向，`parent` 定位父列；先判 `isLimit topRightSep`（`TOmegaMn.hs:124`）——分隔符本身是极限时，用 `threshold`（`TOmegaMn.hs:105`）算出加项后递归 `expand topRightSep`（`TOmegaMn.hs:128`）；否则走减一/替换分隔符、拼父列尾部、算 `magmaChecksList`、`stepN` 按 `index` 次建目标列（`TOmegaMn.hs:168-201`）。

f）`mountainDisplay'` 序列化（`TOmegaMn.hs:54`）。

4.6.6 分叉：独立骨架，条目分隔符本身是一棵 `TExpr`（可嵌套递归），文件内自带竖向比较/父链/引用函数；这是全族唯一会递归进分隔符内部展开的实现；不复用任何族内共享模块。

4.6.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`TOmegaMn.hs:289`，普通结果串返回，非 `Left`）；无其它自有错误。

### 4.7 `1-mn`（显示名 1MN）

4.7.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/NMn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.7.2 入口函数：`NMn.expandImpl 1 True`（`NMn.hs:14`，签名 `NMn.hs:13`；闭包由 `nMnNotation 1 "1-mn" "1MN"` 装配，`Family.hs:18`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl 1 False`（`NMn.hs:26`）是未接线的第一支。

4.7.3 输入与输出：输入为 Mountain 列文本（条目前导逗号数即分隔层级，可带括号），并给定 `--term`；输出为同形 Mountain 文本。

4.7.4 term 与 param 语义：`term` 为展开迭代次数，`term = max 1 term0`（`NMn.hs:15`）；`param` 不参与。注册传入的整数 `n=1` 被闭包捕获，函数体未读取（见 4.7.6）。

4.7.5 实施步骤：

a）`fromDisplay` 解析 Mountain（`SmnShare.hs:112`）；`Nothing` → `errText`（`NMn.hs:17`）。

b）`null m` → 空串（`NMn.hs:19`）；`null (last m)` → `mountainDisplay (init m) False`（`NMn.hs:20`）。

c）极限 → `expand m term (not longer)`（`NMn.hs:21`）；活支 `shorter=False`。

d）`SmnShare.expand`（`SmnShare.hs:398`）：先 `fillGhost` 补幽灵条目（`SmnShare.hs:286`），`iterate extend` 取第 `index` 次（`SmnShare.hs:379`），`shorter=False` 时 `subtract1 iter Nothing`（`SmnShare.hs:320`），最后 `clearGhost` 过滤 value=0 条目（`SmnShare.hs:317`）。

e）`mountainDisplay` 序列化（`SmnShare.hs:106`）。

4.7.6 分叉：与 `2-mn` `3-mn` 是同一函数 `expandImpl n`、同一套 `SmnShare` 骨架；分叉参数是注册时传入的整数 `n`，但函数体（`NMn.hs:14-21`）没有任何分支读取 `n`，三个 id 行为完全一致。与 `omega-mn` 虽同用 `SmnShare` 的类型与显示，但展开走共享 `expand`，不是 `omega-mn` 的本地 `expandOmega`。

4.7.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`NMn.hs:17`，普通结果串返回，非 `Left`）；无其它自有错误。

### 4.8 `2-mn`（显示名 2MN）

4.8.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/NMn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.8.2 入口函数：`NMn.expandImpl 2 True`（`NMn.hs:14`，签名 `NMn.hs:13`；闭包由 `nMnNotation 2 "2-mn" "2MN"` 装配，`Family.hs:19`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl 2 False`（`NMn.hs:26`）是未接线的第一支。

4.8.3 输入与输出：输入为 Mountain 列文本（条目前导逗号数即分隔层级，可带括号），并给定 `--term`；输出为同形 Mountain 文本。

4.8.4 term 与 param 语义：`term` 为展开迭代次数，`term = max 1 term0`（`NMn.hs:15`）；`param` 不参与。注册传入的整数 `n=2` 被闭包捕获，函数体未读取。

4.8.5 实施步骤：

a）`fromDisplay` 解析 Mountain（`SmnShare.hs:112`）；`Nothing` → `errText`（`NMn.hs:17`）。

b）`null m` → 空串（`NMn.hs:19`）；`null (last m)` → `mountainDisplay (init m) False`（`NMn.hs:20`）。

c）极限 → `expand m term (not longer)`（`NMn.hs:21`）；活支 `shorter=False`。

d）`SmnShare.expand`（`SmnShare.hs:398`）：`fillGhost`（`SmnShare.hs:286`）→ `iterate extend`（`SmnShare.hs:379`）→ `subtract1 iter Nothing`（`SmnShare.hs:320`）→ `clearGhost`（`SmnShare.hs:317`）。

e）`mountainDisplay` 序列化（`SmnShare.hs:106`）。

4.8.6 分叉：与 `1-mn` `3-mn` 同骨架同函数体；整数 `n=2` 仅闭包捕获、函数体未读取，行为与另两条一致，无独立判定或重写规则差异。

4.8.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`NMn.hs:17`，普通结果串返回，非 `Left`）；无其它自有错误。

### 4.9 `3-mn`（显示名 3MN）

4.9.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/NMn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.9.2 入口函数：`NMn.expandImpl 3 True`（`NMn.hs:14`，签名 `NMn.hs:13`；闭包由 `nMnNotation 3 "3-mn" "3MN"` 装配，`Family.hs:20`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl 3 False`（`NMn.hs:26`）是未接线的第一支。

4.9.3 输入与输出：输入为 Mountain 列文本（条目前导逗号数即分隔层级，可带括号），并给定 `--term`；输出为同形 Mountain 文本。

4.9.4 term 与 param 语义：`term` 为展开迭代次数，`term = max 1 term0`（`NMn.hs:15`）；`param` 不参与。注册传入的整数 `n=3` 被闭包捕获，函数体未读取。

4.9.5 实施步骤：

a）`fromDisplay` 解析 Mountain（`SmnShare.hs:112`）；`Nothing` → `errText`（`NMn.hs:17`）。

b）`null m` → 空串（`NMn.hs:19`）；`null (last m)` → `mountainDisplay (init m) False`（`NMn.hs:20`）。

c）极限 → `expand m term (not longer)`（`NMn.hs:21`）；活支 `shorter=False`。

d）`SmnShare.expand`（`SmnShare.hs:398`）：`fillGhost`（`SmnShare.hs:286`）→ `iterate extend`（`SmnShare.hs:379`）→ `subtract1 iter Nothing`（`SmnShare.hs:320`）→ `clearGhost`（`SmnShare.hs:317`）。

e）`mountainDisplay` 序列化（`SmnShare.hs:106`）。

4.9.6 分叉：与 `1-mn` `2-mn` 同骨架同函数体；整数 `n=3` 仅闭包捕获、函数体未读取，行为与另两条一致，无独立判定或重写规则差异。

4.9.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`NMn.hs:17`，普通结果串返回，非 `Left`）；无其它自有错误。

### 4.10 `s-omega2-mn`（显示名 Sω2MN）

4.10.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/SOmega2Mn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.10.2 入口函数：`SOmega2Mn.expandImpl True`（`SOmega2Mn.hs:373`，签名 `SOmega2Mn.hs:372`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl False`（`SOmega2Mn.hs:386`）是未接线的第一支。

4.10.3 输入与输出：输入为列文本，条目 `sep值`，sep 为逗号/分号计数串，并给定 `--term`；输出为同形列文本。

4.10.4 term 与 param 语义：`term` 为 `extend` 迭代轮数（`iterate extend m !! index`），`term = max 1 term0`（`SOmega2Mn.hs:374`）；`param` 不参与。

4.10.5 实施步骤：

a）`fromDisplayS` 解析 SMountain（`SOmega2Mn.hs:299`）；`Nothing` → `errText`（`SOmega2Mn.hs:376`）。

b）`null m` → 空串（`SOmega2Mn.hs:378`）；编号越界检查：任一 `SEntry v _` 满足 `v < 0 || v > length m` → `errText`（`SOmega2Mn.hs:379`）。

c）`null (last m)` → `mountainDisplay (init m)`（`SOmega2Mn.hs:380`）。

d）极限 → `expandS m term (not longer)`（`SOmega2Mn.hs:381`）；活支 `shorter=False`。

e）`expandS`（`SOmega2Mn.hs:287`）：`iterate extend m !! index`；`shorter=False` 时再对结果做一次 `subtract1` + `stretchDataTop`（`SOmega2Mn.hs:293`）。单步 `extend`（`SOmega2Mn.hs:266`）：`columnVerticals` 求竖向、`parentP` 定位父列、`magmaIndices` 算岩浆列、`stretchDataList` 算每列拉伸数据（`SOmega2Mn.hs:196`）、`subtract1` 减一（`SOmega2Mn.hs:214`）、`copyColumn` 复制列（`SOmega2Mn.hs:233`）。

f）`mountainDisplay` 序列化（`SOmega2Mn.hs:64`）。

4.10.6 分叉：S 骨架基准版。`sFn`（`SOmega2Mn.hs:159`）按 bound 比较取阈值/拉伸到；`stretchDataTop`（`SOmega2Mn.hs:171`）按 `sepDimension topRightSep > 0` 分两支：高维走 `sFn` 取 threshold/stretchTo，一维则阈值为首项减一；`sdForce` 布尔决定 `subtract1` 是否补插新条目（`SOmega2Mn.hs:221-222`）。与 `sa-omega2-mn` 条目结构不同（本版无 mark 布尔），与 `s-omega-pow-omega-mn` 的 `sFn` 回退规则不同。

4.10.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`SOmega2Mn.hs:376`）；编号越界（`v < 0 || v > length m`）→ 同一 `errText`（`SOmega2Mn.hs:379`）；均为普通结果串返回，非 `Left`。

### 4.11 `sa-omega2-mn`（显示名 SAω2MN）

4.11.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/SAOmega2Mn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.11.2 入口函数：`SAOmega2Mn.expandImpl True`（`SAOmega2Mn.hs:346`，签名 `SAOmega2Mn.hs:345`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl False`（`SAOmega2Mn.hs:359`）是未接线的第一支。

4.11.3 输入与输出：输入为列文本，条目 `sep值`，带 mark 的条目写作 `sep*值`，并给定 `--term`；输出为同形列文本（mark 随复制保留）。

4.11.4 term 与 param 语义：`term` 为 `extend` 迭代轮数，`term = max 1 term0`（`SAOmega2Mn.hs:347`）；`param` 不参与。

4.11.5 实施步骤：

a）`fromDisplayA` 解析 AMountain（`SAOmega2Mn.hs:310`，遇 `*` 记 `aeMark=True`）；`Nothing` → `errText`（`SAOmega2Mn.hs:349`）。

b）`null m` → 空串（`SAOmega2Mn.hs:351`）；编号越界检查：任一 `AEntry v _ _` 满足 `v < 0 || v > length m` → `errText`（`SAOmega2Mn.hs:352`）。

c）`null (last m)` → `mountainDisplay (init m)`（`SAOmega2Mn.hs:353`）。

d）极限 → `expandA m term (not longer)`（`SAOmega2Mn.hs:354`）；活支 `shorter=False`。

e）`expandA`（`SAOmega2Mn.hs:294`）：`iterate extend m !! index`；`shorter=False` 时 `subtract1 current v (stretchDataTop current v)`（`SAOmega2Mn.hs:304`）。单步 `extend`（`SAOmega2Mn.hs:274`）：`parentP`/`magmaIndices`/`stretchDataList`/`subtract1`/`copyColumn` 同 S 骨架版式。

f）`mountainDisplay` 序列化（`SAOmega2Mn.hs:65`，mark 条目前缀 `*`，`SAOmega2Mn.hs:60`）。

4.11.6 分叉：与 `s-omega2-mn` 不是同一 id 的别名，是 S 骨架的带 mark 变体：条目类型多一个 `aeMark` 布尔（`SAOmega2Mn.hs:13`）。三处判定随之改变——`sFn`（`SAOmega2Mn.hs:159`）只取带 mark 的条目作阈值；`stretchDataTop`（`SAOmega2Mn.hs:169`）返回 `Maybe StretchData`，分隔符首项非 0 时为 `Nothing`；`subtract1` 的 `step2`（`SAOmega2Mn.hs:214-227`）是三分支：`sepIsOne` 直接弹出 / `sepDimension == 0` 减首项后按竖向比较决定补插 / 高维按 `sdForce` 补插带 mark 条目。`entryCompare` 末位再比 `aeMark`（`SAOmega2Mn.hs:41-46`）。

4.11.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`SAOmega2Mn.hs:349`）；编号越界（`v < 0 || v > length m`）→ 同一 `errText`（`SAOmega2Mn.hs:352`）；均为普通结果串返回，非 `Left`。

### 4.12 `s-omega-pow-omega-mn`（显示名 Sω^ωMN）

4.12.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/SOmegaPowOmegaMn.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.12.2 入口函数：`SOmegaPowOmegaMn.expandImpl True`（`SOmegaPowOmegaMn.hs:391`，签名 `SOmegaPowOmegaMn.hs:390`），由 `expandNotation` 的 `TextCaps` 分支调用；同文件 `expandImpl False`（`SOmegaPowOmegaMn.hs:404`）是未接线的第一支。

4.12.3 输入与输出：输入为列文本，条目 `sep值`；sep 除逗号/分号串外还支持 `[a,b,...]` 多维写法，并给定 `--term`；输出为同形列文本（多维 sep 显示为 `[...]`）。

4.12.4 term 与 param 语义：`term` 为 `extend` 迭代轮数，`term = max 1 term0`（`SOmegaPowOmegaMn.hs:392`）；`param` 不参与。

4.12.5 实施步骤：

a）`fromDisplayP` 解析 PMountain（`SOmegaPowOmegaMn.hs:305`，`parseSep` 支持 `[...]` 多维列表，`SOmegaPowOmegaMn.hs:324-336`）；`Nothing` → `errText`（`SOmegaPowOmegaMn.hs:394`）。

b）`null m` → 空串（`SOmegaPowOmegaMn.hs:396`）；编号越界检查：任一 `PEntry v _` 满足 `v < 0 || v > length m` → `errText`（`SOmegaPowOmegaMn.hs:397`）。

c）`null (last m)` → `mountainDisplay (init m)`（`SOmegaPowOmegaMn.hs:398`）。

d）极限 → `expandP m term (not longer)`（`SOmegaPowOmegaMn.hs:399`）；活支 `shorter=False`。

e）`expandP`（`SOmegaPowOmegaMn.hs:289`）：`iterate extend m !! index`；`shorter=False` 时 `subtract1 current v (stretchDataTop current v)`（`SOmegaPowOmegaMn.hs:299`）。单步 `extend`（`SOmegaPowOmegaMn.hs:269`）：`parentP`/`magmaIndices`/`stretchDataList`/`subtract1`/`copyColumn` 同 S 骨架版式。

f）`mountainDisplay` 序列化（`SOmegaPowOmegaMn.hs:63`，多维 sep 走 `[...]` 输出，`SOmegaPowOmegaMn.hs:52-55`）。

4.12.6 分叉：S 骨架的多维变体。两处规则与 `s-omega2-mn` 不同：`sFn`（`SOmegaPowOmegaMn.hs:164`）在越界或当前 sep 不低于 bound 时回退 `sDefault bound`（`SOmegaPowOmegaMn.hs:157`，把维度位减一，单维 1 则归空），而不是返回 `[]`；`stretchDataTop`（`SOmegaPowOmegaMn.hs:176`）三分支：`sepIsOne` → 不 force / `sepDimension > 0` → 按 stretchTo 与 `sepIncrease threshold (dim-1)` 比较定 force / 一维 → 按竖向比较定 force。

4.12.7 错误：解析失败 → `解析失败，请确认你没有使用全角括号，逗号，分号`（`SOmegaPowOmegaMn.hs:394`）；编号越界（`v < 0 || v > length m`）→ 同一 `errText`（`SOmegaPowOmegaMn.hs:397`）；均为普通结果串返回，非 `Left`。

### 4.13 共用骨架与变体分叉的判定

4.13.1 五套骨架的入口文件、复用共享模块与 id 归属见表 1。

表 1 骨架归属

| 骨架 | 入口文件 | 复用的共享模块 | id |
|---|---|---|---|
| 序数 Expr（`Entry a:Ordinal`） | `src/OmegaY/Fam/Mn/E0Mn.hs` | `src/OmegaY/Fam/Mn/MnOrdShare.hs` | `e0mn` `strong-e0mn` |
| 整数分隔 Mountain（`Entry value:int sep`） | `src/OmegaY/Fam/Mn/NMn.hs`、`src/OmegaY/Fam/Mn/OmegaMn.hs` | `src/OmegaY/Fam/Mn/SmnShare.hs` | `1-mn` `2-mn` `3-mn` `omega-mn` |
| PCF `p:vertical`（`PEntry p:[Int]`） | `src/OmegaY/Fam/Mn/PcfOmegaMn.hs` | 无（文件内自带比较/竖向函数） | `pcf-omega-mn` |
| 递归 TExpr（`TEntry value:TExpr sep`） | `src/OmegaY/Fam/Mn/TOmegaMn.hs` | 无（文件内自带竖向机制） | `t-omega-mn` |
| 多维 Sep Mountain（`SEntry value:[Int] sep`） | `src/OmegaY/Fam/Mn/SOmega2Mn.hs`、`src/OmegaY/Fam/Mn/SAOmega2Mn.hs`、`src/OmegaY/Fam/Mn/SOmegaPowOmegaMn.hs` | 无（三个文件各带一份同构副本） | `s-omega2-mn` `sa-omega2-mn` `s-omega-pow-omega-mn` |

4.13.2 注：`src/OmegaY/Fam/Mn/SOmega2Share.hs` 导出一整套 S 骨架，但 `src/` 内没有任何模块 import 它；其解析器 `fromDisplay` 是 TODO 桩（`SOmega2Share.hs:132` 直接 `Nothing`），`magmaIndices` 内还有 `error "break"`（`SOmega2Share.hs:230`）。三个 S 系 id 走的是各自文件内的副本，不经过该共享模块。

### 4.14 `omega-mn-ver-1-1-prototype`（显示名 Omega Mountain Notation ver 1.1 prototype）

4.14.1 模块与工具类型：族为 Mn；模块 `src/OmegaY/Fam/Mn/OmegaMnV11.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.14.2 入口函数：`OmegaMnV11.expandText`（`OmegaMnV11.hs`，签名 `String -> Int -> String`），由 `expandNotation` 的 `TextCaps` 分支调用；无 alter 入口。

4.14.3 输入与输出：输入为列文本 `(列标:行…)`，行是序数或 `{…}` 嵌套列文本；输出为同形列文本。单行 PrSS 的行折叠为序数文本，嵌套行按 `bareRows` 习惯不加花括号。

4.14.4 term 与 param 语义：`term` 为标准基本列下标，`0 ≤ term ≤ 1000`，越界分别给 `ERR:BAD_INTEGER` 与 `ERR:RESOURCE_LIMIT`；`param` 不参与。

4.14.5 实施步骤：

a）`parseText`：`()` 起首的列扫描，列内 `列标:行` 以 `;`/`,` 分隔；行以 `{` 取嵌套列、以 `()` 起首取嵌套列或按顶层括号扫描切出序数文本，序数文本交给 `pOrdinalText`（`ω`/`omega`/`w`、`·`/`×` 归一化，`↑↑`/`^^` 塔、`^`/系数）。

b）`checkExpr`：列标 `1 ≤ p < 列下标+1`、同列列标严格递减、行严格递增、行非零；行按 `checkRow` 递归（CNF 走 `checkCnf`，嵌套走 `checkExpr`）。

c）`fsRaw`：末列为空或 `term = 0` 时 `init` 去末列；否则 `term-1` 次 `rfl` 再 `rfl` 带省略位。`rfl` 先 `down`（末列前驱、`rowFS` 取低一行、左腿列按 `compareRow` 追加），再按末列列标 `a` 与位移 `d` 复制 `e[a..end-1]` 并 `shiftRow`。

d）`shiftRow`/`actionRow`/`actionExpr`：CNF 行按系数映射 `q>a?q+d:q` 搬移；嵌套行走原型的反射搬运——`forest` 建树，兄弟块按 `sameBlock`（长度相同、列标平移、行经 `shiftRow` 后 `compareRow` 相等）分组，组内按 `f(组长)` 计复制次数，复制根只写 `L` 不写 `H`，`relocate` 对 `q>old` 取 `q+fresh-old`、否则查 `H`。

e）`canonical`：整列都空或只有 `1` 时试 `mnToCNF`（`forest` + 指数递减校验），失败只吞 `NOT_PRSS`/`NON_FOREST`，否则保留嵌套行。

f）`exprText` 序列化（`bareRows`）。

4.14.6 分叉与裁剪：本记号是原型 `ΩMN ver 1.1 试作`（`ΩMN-ver-1.1-试作.js`）的标准基本列一条链，原型里的 `Limit` 哨兵、`Theta`/`Psi` 别名、`FS_short`/`FS_fast` 与 HTML/legacy/调试导出全部不移植；输入 `Limit` 给 `ERR:SYNTAX`。

4.14.7 错误：解析/校验/搬运失败一律返回 `ERR:<code>`（`SYNTAX`、`ILLEGAL`、`BAD_INTEGER`、`BAD_CNF`、`NON_FOREST`、`DOMAIN`、`RELOCATION`、`RESOURCE_LIMIT`），不抛异常；上限见 `docs/OmegaMnV11.md` 第 4 章。
