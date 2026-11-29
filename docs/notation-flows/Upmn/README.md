# Upmn（4 个 id：`up1mn`、`up2mn-v1a`、`up2mn-v1b`、`up2mn-v1b-plus`）

## 1 范围

1.1 本族规定把 `Expr` 列（条目 `(value, sep)`）按父链/竖直序列判定提升项，再按 `term` 复制列，并显示为同形态 MN 序列或矩阵文本的行为。

1.2 本族与 Dbms 族的关系：本族同族复用 `Fam/Upmn/SmnShare.hs`，并跨族复用 `Fam/Dbms/Common.hs` 与 `Fam/Dbms/MnUp2.hs` 的解析、显示、展开助手；Dbms 族自有 id 的实现由 Dbms 族手册展开，本册不规定。四个 id 全部经 `textAlterNotation` 注册，活入口为第二个参数 `expandAlter`。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 的第四链，即序数系链：解析 `Expr` 列 → 比较/求父 → 重写列 → 拼接。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；Dbms 族自有 id 的实现；`TextCaps` 之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Notation/Types.hs`（第 61、64 行）：`expandNotation` 及其 `TextCaps` 分支。
- `src/OmegaY/Fam/Dbms/Common.hs`（第 19-20 行）：`errParse` 错误文本与 `skipSp` / `parseCol` 等解析助手。
- `src/OmegaY/Fam/Dbms/MnUp2.hs`（第 100、107、112、414、447、475、490-493 行）：`parseExpr`、`displayExpr`、`Expr` / `Col` / `setAt`、`exprValid`、`up2mnExpand`（含 `mnComputeUp1` / `up2mnComputeUp2` / `up2mnCopyCol`）。
- `src/OmegaY/Fam/Upmn/Family.hs`（第 10-11、12-13、14-15、16-17 行）：本族四个 id 的装配。
- `src/OmegaY/Fam/Upmn/Up1Mn.hs`（实现，第 13、16、20、23、96、101、111、113、124、126、128、129-130、131-132、133、135、138、139 行）。
- `src/OmegaY/Fam/Upmn/Up2MnV1a.hs`（实现，第 12、53、76、92-132、143、147、148、152、153、154、156、157-158、159、161、164、165 行）。
- `src/OmegaY/Fam/Upmn/Up2MnV1b.hs`（实现，第 13、14、15、17、18、19、20、22-23、25-26 行）。
- `src/OmegaY/Fam/Upmn/SmnShare.hs`（第 210 行）：`smnExpand`，填充幽灵条目 → 按 `index` 反复 `extend` → 可选砍末列 → 清幽灵；仅被 `up2mn-v1a` 的有限分支调用。
- `src/OmegaY/Registry.hs`（`idOrder`）：本族 id 的登记次序。
- `docs/notation-flows/00-common.md`（4.2、4.6）：工具类型分派与注册构造器的接线规则。
- `docs/diagrams/04-kernel-flow/`：序数系链的图示。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。

3.2 `Expr` 列
解析结果类型 `Expr = [Col]`，列内条目为 `(value, sep)`；`Up1Mn` 剥掉 `sep` 后得纯整数 `IExpr = [[Int]]`。

3.3 活入口
同一文件内存在两支实现函数时，实际经注册表被调用的一支。本族活入口为 `expandAlter`（第二支），第一支 `expandText` 被 `textAlterNotation` 丢弃、未接线。

3.4 残枝
原实现中未经注册表接线、不参与运行的函数分支。本族各 `expandText` 属残枝。

3.5 幽灵条目
`smnExpand` 在有限支路中临时填充、展开后清除的条目。

3.6 提升项与提升位
按父链/竖直序列判定出的应予提升的条目；无限列上的提升位由 `up2mnComputeUp2` 计算。

3.7 复制列
`copyColumn` / `copyColumnV1a` / `up2mnCopyCol` 按 `w ∈ [1..index]` 向尾部追加列的动作。

3.8 `longer` / `shorter`
注册闭包携带的布尔参数；活入口传 `longer = True`，故 `shorter = not longer = False`；展开完按 `shorter` 决定是否再砍末列。

3.9 共用骨架
本族全部 id 共同执行的步骤序列，即 4.1 所列 4.1.1 至 4.1.6。

3.10 分叉
自共用骨架某一步起，因实现模块或实参不同而进入不同分支的行为。

## 4 要求

### 4.1 共用骨架

4.1.1 解析：`parseExpr`（`MnUp2.hs:107`）把文本解析成 0-based `Expr = [Col]`，条目 `(value, sep)`；解析失败时返回 `errP`（即 `errParse`，`Common.hs:19-20`）。

4.1.2 空表达式：`null e` 成立时应直接返回空串 `""`，该返回不构成错误。

4.1.3 下标合法性：各 id 自行检查条目值越界（`v < 0 || v >= length e`，或复用 `exprValid`，`MnUp2.hs:112`）；不合法时返回 `errP`。

4.1.4 末列空：`null (last e)` 成立时应砍末列后经 `displayExpr` 输出。

4.1.5 本体展开：`term' = if term < 1 then 1 else term`（各 `expandTextImpl` 首步，把 `term` 夹到大于等于 1）；`shorter = not longer`——活入口 `expandAlter` 传 `longer = True`，故 `shorter = False`；展开完按 `shorter` 决定是否再砍末列。

4.1.6 输出：`displayExpr`（`MnUp2.hs:100`）把 `Expr` 拼回 `(v,...)` 文本；四个 id 的后缀均为 `""`。

### 4.2 `up1mn`（UP1MN）

4.2.1 模块与工具类型：族为 Upmn；模块 `src/OmegaY/Fam/Upmn/Up1Mn.hs`（注册 `Family.hs:10-11`）；工具类型为文本型 `TextCaps`（`textAlterNotation`），后缀为 `""`。

4.2.2 入口函数：`Up1Mn.expandAlter`（`Up1Mn.hs:138`），由 `expandNotation` 的 `TextCaps` 分支调用；同族 `expandText`（`Up1Mn.hs:135`）被 `textAlterNotation` 丢弃、未接线。

4.2.3 输入与输出：输入为 MN 序列文本（条目不带分隔符），并给定 `--term`；输出为同形态序列文本。

4.2.4 term 与 param 语义：`term` 经 `term' = max 1 term`（`Up1Mn.hs:124`）作为复制次数 `index`；`shorter = False`（活入口 `longer = True`，`Up1Mn.hs:139`）；`param` 不参与。

4.2.5 实施步骤：

a）`parseIntExpr`（`Up1Mn.hs:13`）：先 `parseExpr`，要求所有条目 `sep == 0`（`Up1Mn.hs:16`），否则返回 `Nothing`；通过后剥掉 sep 得 `IExpr = [[Int]]`。

b）返回 `Nothing` 时取 `errP`（`Up1Mn.hs:126`）；`null e` 成立时返回 `""`（`Up1Mn.hs:128`）。

c）越界检查：任一 `v < 0 || v >= length e` 成立时取 `errP`（`Up1Mn.hs:129-130`）。

d）`null (last e)` 成立时返回 `displayIntExpr (init e)`（`Up1Mn.hs:131-132`）。

e）否则执行 `expand e term' (not longer)`（`Up1Mn.hs:133` → 定义 `Up1Mn.hs:101`）：`r = last rc`；`upList = computeUp expr r (length rc - 1)`（`Up1Mn.hs:111`，`computeUp` `Up1Mn.hs:23`）；`newCol = init rc ++ drop (length rc - 1) (expr !! r)`（`Up1Mn.hs:113`）；`foldl addCopy` 按 `w ∈ [1..index]`、`i ∈ [r+1..right]` 用 `copyColumn`（`Up1Mn.hs:96`）复制列；`shorter` 为真再 `init`。

f）`displayIntExpr`（`Up1Mn.hs:20`）套回 `displayExpr` 输出。

4.2.6 分叉：本 id 独有纯整数 `IExpr` 路径与自实现 `computeUp`；不调用 `smnExpand` / `up2mnExpand`。

4.2.7 错误：解析失败或含分隔符时返回 `解析失败，请确认你没有使用全角括号，逗号，分号`（`Up1Mn.hs:126`，文本定义 `Dbms/Common.hs:20`）；下标越界返回同一文本（`Up1Mn.hs:129-130`）；其余仅见《00-common.md》4.2 所列三种工具类型分支。

### 4.3 `up2mn-v1a`（UP2MN v1A）

4.3.1 模块与工具类型：族为 Upmn；模块 `src/OmegaY/Fam/Upmn/Up2MnV1a.hs`（注册 `Family.hs:12-13`）；工具类型为文本型 `TextCaps`（`textAlterNotation`），后缀为 `""`。

4.3.2 入口函数：`Up2MnV1a.expandAlter`（`Up2MnV1a.hs:164`），由 `expandNotation` 的 `TextCaps` 分支调用；同族 `expandText`（`Up2MnV1a.hs:161`）未接线。

4.3.3 输入与输出：输入为 MN 矩阵文本（条目 `(value, sep)`），并给定 `--term`；输出为同形态矩阵文本。

4.3.4 term 与 param 语义：`term' = max 1 term`（`Up2MnV1a.hs:152`）作为复制次数 `index`；`shorter = False`（`Up2MnV1a.hs:165`）；`param` 不参与。

4.3.5 实施步骤：

a）`parseExpr text`（`Up2MnV1a.hs:153`）；返回 `Nothing` 时取 `errP`（`Up2MnV1a.hs:154`）；`null e` 成立时返回 `""`（`Up2MnV1a.hs:156`）。

b）越界检查：任一 `v < 0 || v >= length e` 成立时取 `errP`（`Up2MnV1a.hs:157-158`）。

c）`expand e term' (not longer)`（`Up2MnV1a.hs:159` → 定义 `Up2MnV1a.hs:143`）：`null m` 成立时原样返回；`null (last m)` 成立时 `init m`；末列不含无限条目（`hasInfinite`，`Up2MnV1a.hs:12`）时进入 `smnExpand m index shorter`（`Up2MnV1a.hs:147`）；含无限条目时进入 `expandInfinite`（`Up2MnV1a.hs:148` → `Up2MnV1a.hs:76`）。

d）`expandInfinite`：`exprVert` / `parents` 定根 `(ri, rj)`；`upArr` 按有限/无限列分别 `applyUp` 判定提升位（`Up2MnV1a.hs:92-132`）；`subtract1 m` 起底，`foldl addCopy` 按 `w ∈ [1..index]` 用 `copyColumnV1a`（`Up2MnV1a.hs:53`）复制列；`shorter` 为真再 `init`。

e）`displayExpr` 输出（`Up2MnV1a.hs:159`）。

4.3.6 分叉：共用骨架加双支路：有限支路走跨族/同族共享的 `smnExpand`，无限支路走本文件自实现的 `expandInfinite`（`copyColumnV1a` 带 `yOffset` 填充）。

4.3.7 错误：解析失败时返回 `解析失败，请确认你没有使用全角括号，逗号，分号`（`Up2MnV1a.hs:154`，文本定义 `Dbms/Common.hs:20`）；下标越界返回同一文本（`Up2MnV1a.hs:157-158`）；其余仅见《00-common.md》4.2 所列三种工具类型分支。

### 4.4 `up2mn-v1b`（UP2MN v1B）

4.4.1 模块与工具类型：族为 Upmn；模块 `src/OmegaY/Fam/Upmn/Up2MnV1b.hs`（注册 `Family.hs:14-15`）；工具类型为文本型 `TextCaps`（`textAlterNotation`），后缀为 `""`。

4.4.2 入口函数：`Up2MnV1b.expandAlter False`（`Up2MnV1b.hs:25-26`，注册闭包 `Family.hs:15`），由 `expandNotation` 的 `TextCaps` 分支调用；同族 `expandText False`（`Up2MnV1b.hs:22-23`）未接线。

4.4.3 输入与输出：输入为 MN 矩阵文本（条目 `(value, sep)`），并给定 `--term`；输出为同形态矩阵文本。

4.4.4 term 与 param 语义：`term' = max 1 term`（`Up2MnV1b.hs:13`）作为复制次数 `index`；`shorter = False`（`Up2MnV1b.hs:26`）；`plus = False`；`param` 不参与。

4.4.5 实施步骤：

a）`parseExpr text`（`Up2MnV1b.hs:14`）；返回 `Nothing` 时取 `errP`（`Up2MnV1b.hs:15`）；`null e` 成立时返回 `""`（`Up2MnV1b.hs:17`）。

b）`exprValid e`（`MnUp2.hs:112`）不成立时取 `errP`（`Up2MnV1b.hs:18`）。

c）`null (last e)` 成立时返回 `displayExpr (init e)`（`Up2MnV1b.hs:19`）。

d）否则执行 `up2mnExpand e term' (not longer) plus`（`Up2MnV1b.hs:20` → 定义 `MnUp2.hs:475`）：`exprVert` / `parents` 定根 `(ri, rj)`；有限列用 `mnComputeUp1`、无限列用 `up2mnComputeUp2 ... plus`（`MnUp2.hs:490-493`）；起底新列后 `foldl addCopy` 按 `w ∈ [1..index]` 用 `up2mnCopyCol`（`MnUp2.hs:414`）复制列；`shorter` 为真再 `init`。

e）`displayExpr` 输出（`Up2MnV1b.hs:20`）。

4.4.6 分叉：本体展开全部委托跨族复用的 `up2mnExpand`；本 id 与 `up2mn-v1b-plus` 的唯一区别是 `plus` 实参。

4.4.7 错误：解析失败时返回 `解析失败，请确认你没有使用全角括号，逗号，分号`（`Up2MnV1b.hs:15`，文本定义 `Dbms/Common.hs:20`）；`exprValid` 不通过返回同一文本（`Up2MnV1b.hs:18`）；其余仅见《00-common.md》4.2 所列三种工具类型分支。

### 4.5 `up2mn-v1b-plus`（UP2MN v1B+）

4.5.1 模块与工具类型：族为 Upmn；模块 `src/OmegaY/Fam/Upmn/Up2MnV1b.hs`（注册 `Family.hs:16-17`）；工具类型为文本型 `TextCaps`（`textAlterNotation`），后缀为 `""`。

4.5.2 入口函数：`Up2MnV1b.expandAlter True`（`Up2MnV1b.hs:25-26`，注册闭包 `Family.hs:17`），由 `expandNotation` 的 `TextCaps` 分支调用；同族 `expandText True`（`Up2MnV1b.hs:22-23`）未接线。

4.5.3 输入与输出：输入为 MN 矩阵文本（条目 `(value, sep)`），并给定 `--term`；输出为同形态矩阵文本。

4.5.4 term 与 param 语义：`term' = max 1 term`（`Up2MnV1b.hs:13`）作为复制次数 `index`；`shorter = False`（`Up2MnV1b.hs:26`）；`plus = True`；`param` 不参与。

4.5.5 实施步骤：与 `up2mn-v1b` 完全同骨架（解析 → `exprValid` → 末列空 → `up2mnExpand` → `displayExpr`），仅第 4 步把 `plus = True` 传入 `up2mnExpand`。

4.5.6 分叉：与 `up2mn-v1b` 共用同一份 `expandTextImpl` 与 `up2mnExpand`；`plus` 在实现里控制无限列提升位的继承：`up2mnComputeUp2` 中父列 `pi /= ri` 时，`plus` 为真继承父列提升位 `rs !! pi`，为假置 `0`（`MnUp2.hs:447`）。

4.5.7 错误：同 4.4.7（`Up2MnV1b.hs:15` / `Up2MnV1b.hs:18`，文本定义 `Dbms/Common.hs:20`）；其余仅见《00-common.md》4.2 所列三种工具类型分支。
