# Aw2mn（4 个 id：`a-omega2-mn-2`、`weak-a-omega2-mn-2`、`a-omega2-mn-3`、`weak-a-omega2-mn-3`）

## 1 范围

1.1 本族规定把以括号、逗号、分号书写的序数表达式解析为 `Expr`（列至 entry 至分隔 `Sep` 构成的山结构），按 `term` 轮次执行前驱减法与列复制延展，并显示为字符串的行为。

1.2 本族与 Mn 族的关系：Mn 族的 `omega-mn`、`s-omega2-mn` 与本族同属序数系链；本族不复用 Mn 的共享模块，解析与比较全部在 `Aw2mnShare.hs` 内自行实现。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的第四链，即序数系链，链内族为 MN、DBMS、TON、AW2MN。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见 `docs/notation-flows/00-common.md` 4.1、4.2）；Mn 族的实现；`TextCaps` 之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Notation/Types.hs`（第 61、64 行）：`expandNotation` 及其 `TextCaps` 分支。
- `src/OmegaY/Fam/Aw2mn/Aw2mn.hs`（装配，第 10、11、16-19、20-21、22、25、27-28 行）。
- `src/OmegaY/Fam/Aw2mn/Aw2mnShare.hs`（实现，第 37、44、117、261、284、313-336、337-359、364、384、392、485、487、488-490、511、553、557-560、565 行）。
- `src/OmegaY/Registry.hs`（`idOrder`）：本族四个 id 的登记次序。
- `docs/notation-flows/00-common.md`（4.2、4.6）：工具类型分派与注册构造器的接线规则。
- `docs/diagrams/04-kernel-flow/`：序数系链的图示。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。本族四个 id 共用一份内核。

3.2 山结构（mountain）
由列构成的嵌套结构，每列由 entry 组成，相邻 entry 之间以分隔（`Sep`）划分；其显示形式为 `mountainDisplay` 的输出串。

3.3 entry
山结构中承载值的单元，构造形式为 `Entry 值 列号 标记`。

3.4 分隔（`Sep`）
相邻 entry 之间的分隔项，可为空分隔。

3.5 坏根列行
`parent`（`Aw2mnShare.hs:261`）在延展步骤中定位的列行，作为前驱减法的定位起点。

3.6 前驱减法（`subtract1`）
按 `SubtractKind` 分叉的减法步骤，定义见 `Aw2mnShare.hs:284`。

3.7 列复制延展（`extend`、`buildCol`）
按参考列复制列内容并延展山结构的步骤，定义见 `Aw2mnShare.hs:384`、`392`、`511`。

3.8 参考列
`getReferences`（`Aw2mnShare.hs:364`）取出的列，用于延展时的比较。

3.9 强版本与弱版本
由布尔参数 `weak` 区分的两种变体：`weak = False` 为强版本，`weak = True` 为弱版本。

3.10 值域校验（`validValueRange`）
对解析结果施加的约束：每个 entry 的值大于等于 1，且不超过列数（`Aw2mnShare.hs:565`）。

3.11 `kParseFail`
解析或值域校验失败时返回的标记；在 `TextCaps` 路径下表现为普通返回串。

3.12 共用骨架
本族四个 id 共同执行的步骤序列，即 4.1 所列 4.1.1 至 4.1.7。

3.13 分叉
自共用骨架某一步起，因注册参数不同而进入不同分支的行为。

## 4 要求

### 4.1 共用骨架

4.1.1 入口分派

a）`expandNotation`（`src/OmegaY/Notation/Types.hs:61`）的 `TextCaps` 分支不做任何校验，直接调用注册进 `nCaps` 的展开函数（`Types.hs:64`）。

b）四个 id 均经 `aw2mnNotation`（`src/OmegaY/Fam/Aw2mn/Aw2mn.hs:25`）以 `textAlterNotation` 注册。

c）第一支 `expandImpl weak kind False` 被构造器丢弃，未接线；活入口为第二支 `expandImpl weak kind True`（`Aw2mn.hs:27-28`；接线规则见 `docs/notation-flows/00-common.md` 4.6）。

4.1.2 参数归一：`expandImpl weak kind longer text term0`（`Aw2mn.hs:10`）应先取 `term = max 1 term0`（`Aw2mn.hs:11`）。

4.1.3 解析：`parse text`（`src/OmegaY/Fam/Aw2mn/Aw2mnShare.hs:117`）返回 `Nothing` 时应返回 `kParseFail`；返回 `Just parsed` 时应取 `e = pExpr parsed`（`Aw2mnShare.hs:37`）。

4.1.4 空结构与值域短路

a）`null e` 成立时应返回 `""`。

b）`null (last e)` 成立时应返回 `mountainDisplay (take (length e - 1) e)`（`Aw2mn.hs:16-19`）。

c）`not (validValueRange e)` 成立时应返回 `kParseFail`（`Aw2mn.hs:20-21`）。

4.1.5 展开调用：上述短路均不成立时，应返回 `mountainDisplay (expand e term (not longer) weak kind)`（`Aw2mn.hs:22`）。活入口的第二支闭包取 `longer = True`，故 `shorter = not longer = False`。

4.1.6 展开循环：`expand`（`Aw2mnShare.hs:553`）的 `loop` 应自 1 至 `index` 逐轮执行 `extend a False weak kind`；`shorter = False` 时应在末尾再执行 `extend a1 True weak kind`（`Aw2mnShare.hs:557-560`）。

4.1.7 单轮延展：`extend` 与 `extend'`（`Aw2mnShare.hs:384`、`392`）应依次执行下列步骤。

a）由 `parent`（`Aw2mnShare.hs:261`）定位坏根列行。

b）计算 `magmaChecksList`。

c）执行 `subtract1`（`Aw2mnShare.hs:284`），按 `kind` 分叉。

d）由 `getReferences`（`Aw2mnShare.hs:364`）取参考列。

e）计算 `stretchThreshold` 与 `stretchValue`。

f）执行 `stretched`（`Aw2mnShare.hs:485`），按 `weak` 分叉。

g）由 `buildCol`（`Aw2mnShare.hs:511`）复制延展列。

### 4.2 `a-omega2-mn-2`（显示名 Aω2MN2，`idOrder` 第 111 位）

4.2.1 模块与工具类型：族为 Aw2mn；装配模块 `src/OmegaY/Fam/Aw2mn/Aw2mn.hs`，实现模块 `src/OmegaY/Fam/Aw2mn/Aw2mnShare.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.2.2 入口函数：`expandImpl False V2 True`（`Aw2mn.hs:10`，第二支 alter；`Aw2mn.hs:27` 处的 `False` 支未接线），由 `expandNotation` 的 `TextCaps` 分支调用。

4.2.3 输入与输出：输入为括号、逗号、分号书写的序数表达式文本，并给定 `--term`；输出为山结构显示串。

4.2.4 term 与 param 语义：`term` 即 `expand` 的 `index`，表示展开轮次，先经 `max 1 term0` 归一（`Aw2mn.hs:11`）；`param` 不参与，`TextCaps` 不读取 `nParam`。

4.2.5 实施步骤：执行 4.1.2 至 4.1.7，无自有步骤。

4.2.6 分叉：`kind = V2`，进入 `subtract1` 的 V2 分支；`weak = False`，进入 `stretched` 的强版本判据。

a）`subtract1` 的 V2 分支（`Aw2mnShare.hs:313-336`）：`mountainIsLimit` 成立且位于顶部分隔时，计算 `brSep = sFunc`、`j` 与 `collectEntries`，垂直比较成立时才追加 `Entry topRightValue j True`；`mountainIsOne` 不成立时截取 `init topRightSep`，仅当 `alpha == wv'` 时才追加带 `truncated` 的非标记 entry；`mountainIsOne` 成立时直接弹出，不追加。

b）`stretched`（`Aw2mnShare.hs:487`）在 `weak = False` 时跳过弱版本放行判据，按其后的三条比较决定是否补 `sv` 个空分隔。

4.2.7 错误：`parse` 失败或 `validValueRange` 不通过时，返回 `解析失败，请确认你没有使用全角括号，逗号，分号`（`Aw2mnShare.hs:44`，`kParseFail`）。该串在 `TextCaps` 路径下作为普通返回串输出，不携带 `ERR:` 前缀，也不构成 `Either` 的 `Left`。

### 4.3 `weak-a-omega2-mn-2`（显示名 wAω2MN2，`idOrder` 第 112 位）

4.3.1 模块与工具类型：族为 Aw2mn；模块为 `src/OmegaY/Fam/Aw2mn/Aw2mn.hs` 与 `src/OmegaY/Fam/Aw2mn/Aw2mnShare.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.3.2 入口函数：`expandImpl True V2 True`（`Aw2mn.hs:10`，第二支 alter），由 `expandNotation` 的 `TextCaps` 分支调用。

4.3.3 输入与输出：同 4.2.3。

4.3.4 term 与 param 语义：与 `a-omega2-mn-2` 相同，`term = max 1 term0` 作 `index`，`param` 不参与。

4.3.5 实施步骤：执行 4.1.2 至 4.1.7，其中 `kind = V2`、`weak = True`。

4.3.6 分叉：与 `a-omega2-mn-2` 的差异仅为 `weak` 布尔。

a）`subtract1` 仍走 V2 分支（`Aw2mnShare.hs:313-336`）。

b）`stretched` 在 `weak && verticalCompare ((v0 !! x) !! y) (topVerticals !! br) >= 0` 成立时直接保留 `entrySep`、不做分隔拉伸（`Aw2mnShare.hs:487`）；强版本无此放行判据。

4.3.7 错误：同 4.2.7：解析失败或值域校验不通过时返回 `解析失败，请确认你没有使用全角括号，逗号，分号`（`Aw2mnShare.hs:44`）。

### 4.4 `a-omega2-mn-3`（显示名 Aω2MN3，`idOrder` 第 113 位）

4.4.1 模块与工具类型：族为 Aw2mn；模块为 `src/OmegaY/Fam/Aw2mn/Aw2mn.hs` 与 `src/OmegaY/Fam/Aw2mn/Aw2mnShare.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.4.2 入口函数：`expandImpl False V3 True`（`Aw2mn.hs:10`，第二支 alter），由 `expandNotation` 的 `TextCaps` 分支调用。

4.4.3 输入与输出：同 4.2.3。

4.4.4 term 与 param 语义：与 4.2.4 相同，`term = max 1 term0` 作 `index`，`param` 不参与。

4.4.5 实施步骤：执行 4.1.2 至 4.1.7，其中 `kind = V3`、`weak = False`。

4.4.6 分叉：`kind = V3` 进入 `subtract1` 的 V3 分支（`Aw2mnShare.hs:337-359`）；`weak = False`，进入强版本判据。

a）`mountainIsOne` 成立时直接弹出，不追加。

b）`mountainIsOne` 不成立时先执行 `collectEntries`；`mountainIsLimit` 成立时自 `j0` 起循环补 `[]`，直至两条垂直序列相等，再追加 `Entry topRightValue jFinal True`。

c）`mountainIsLimit` 不成立时截取 `truncated`，仅在垂直比较结果大于 0 时才追加带 `truncated` 的非标记 entry。

d）V3 与 V2 的差异在于 `limit` 与 `one` 的判定先后顺序、补齐空分隔的循环方式，以及追加 entry 的标记条件。

4.4.7 错误：同 4.2.7（`Aw2mnShare.hs:44`）。

### 4.5 `weak-a-omega2-mn-3`（显示名 wAω2MN3，`idOrder` 第 114 位）

4.5.1 模块与工具类型：族为 Aw2mn；模块为 `src/OmegaY/Fam/Aw2mn/Aw2mn.hs` 与 `src/OmegaY/Fam/Aw2mn/Aw2mnShare.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`。

4.5.2 入口函数：`expandImpl True V3 True`（`Aw2mn.hs:10`，第二支 alter），由 `expandNotation` 的 `TextCaps` 分支调用。

4.5.3 输入与输出：同 4.2.3。

4.5.4 term 与 param 语义：与 4.2.4 相同，`term = max 1 term0` 作 `index`，`param` 不参与。

4.5.5 实施步骤：执行 4.1.2 至 4.1.7，其中 `kind = V3`、`weak = True`。

4.5.6 分叉：`subtract1` 走 V3 分支（`Aw2mnShare.hs:337-359`）；`stretched` 带弱版本放行短路（`Aw2mnShare.hs:487`）。本 id 的弱判据与 `weak-a-omega2-mn-2` 相同，减法分支与 `a-omega2-mn-3` 相同，构成 `weak ∈ {False, True}` 与 `kind ∈ {V2, V3}` 四种组合中的第四种。

4.5.7 错误：同 4.2.7（`Aw2mnShare.hs:44`）。

### 4.6 共用骨架与变体分叉的判定

4.6.1 纯共用骨架加注册参数分叉：四个 id 为同一个 `expandImpl weak kind longer`（`Aw2mn.hs:10`），共用同一份 `expand`、`extend`、`extend'`、`subtract1`、`getReferences`、`stretched` 实现，无第四份独立内核；差异仅由闭包传入的两个参数控制。

4.6.2 `weak` 布尔的作用位置限于 `stretched`（`Aw2mnShare.hs:485`）的拉伸判据：`Aw2mnShare.hs:487` 的 `weak && verticalCompare ((v0 !! x) !! y) (topVerticals !! br) >= 0` 是弱版本独有的放行短路；`weak = False` 时该条件不参与，`entrySep` 需继续通过其后的三条比较（`Aw2mnShare.hs:488-490`），方决定是否补空分隔。

4.6.3 `SubtractKind`（`V2`、`V3`）的作用位置限于 `subtract1`（`Aw2mnShare.hs:284`）的模式分支：V2 分支为 `Aw2mnShare.hs:313-336`，V3 分支为 `Aw2mnShare.hs:337-359`。两支对 `mountainIsLimit` 与 `mountainIsOne` 的判定顺序、`truncated` 的构造、补齐空分隔的循环，以及追加 entry 时的 `eMark` 条件各不相同。

4.6.4 `longer` 不是注册表参数，而是 `textAlterNotation` 两支闭包各自携带的布尔：活入口所在第二支取 `longer = True`，传至 `expand` 后得 `shorter = not longer = False`（`Aw2mn.hs:22`、`Aw2mnShare.hs:558-560`），即末尾不再以 `take` 去掉最后一列。

4.6.5 全族共同点：`TextCaps` 不校验空文本与 `term` 正负；`param` 一律不参与；族内不返回 `Either` 的 `Left`，解析失败与值域失败均返回 `kParseFail` 普通串。
