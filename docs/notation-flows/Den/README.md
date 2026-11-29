# Den（3 个 id：`den1` `blp` `iblp`）

## 1 范围

1.1 本族规定在带标记条目的行列表上做坏行复制与 comp 展开的行为：沿父链 `seqFrom` 收集条目、`copy` 迁移标记、`compTo` / `compFrom` 造新行，再序列化回 `(条目…)步长` 串。

1.2 三 id 全是 `TextCaps` 且经 `textAlterNotation` 注册，活入口为第二参数。`iblp` 是 `blp` 的逆运算（注册标签含「逆」，`src/OmegaY/Fam/Den/Family.hs:16`）。

1.3 本族展开动作与 `docs/diagrams/04-kernel-flow/` 第五链（基础序列系）的取坏部、复制、回写动作同构；本族数据结构为行/条目表，非整数序列。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；其他族的实现；`TextCaps` 之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Notation/Types.hs`（第 45-46、64 行）：`expandNotation` 的 `TextCaps` 分支与 `textAlterNotation` 丢弃第一支的规则。
- `src/OmegaY/Fam/Den/Family.hs`（第 12-13、14-15、16-17 行）：三个 id 的注册闭包。
- `src/OmegaY/Fam/Den/Share.hs`（第 104 行）：共用解析原语与 `pleasantUntil`。
- `src/OmegaY/Fam/Den/Den1.hs`（第 23、42、66、87、98、137、158、178、253、262、272、286、292、293、296-304、313、314、315、317、318、320、323 行）：`den1` 实现。
- `src/OmegaY/Fam/Den/Blp.hs`（第 23、34、53、61、72、83、118、146、186、217、274、281、289、295、296、297-329、332、354、375、376、377、379、380、381、383、386 行）：`blp` 实现。
- `src/OmegaY/Fam/Den/Iblp.hs`（第 11、20、31、53、54、77、124、152-193、195、230、287、294、302、308、310、311、343、346-348、347、351、367、368、369、371、372、374、377 行）：`iblp` 实现。
- `src/OmegaY/Registry.hs`（`idOrder`）：本族 3 个 id 的登记次序。
- 《00-common.md》4.2、4.6：工具类型分派与注册构造器的接线规则。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。本族 3 个 id 共用一套解析原语与展开骨架，分属 `Den1`、`Blp`、`Iblp` 三个实现模块。

3.2 行列表 / 条目
以多行组织、每行由步长与条目构成的表达式；条目可带标记，标记经 `copy` 随复制段迁移。

3.3 父链（`seqFrom`）
沿条目父标号回溯收集的父条目链；`blp` 返回链列表，`iblp` 返回 `Maybe`。

3.4 标记迁移（`copy` / `migrate`）
复制段时把源段标记条目迁移到新行的动作；迁移判定按 `seqFrom` 或 `activeMarked` 进行。

3.5 comp 展开（`compTo` / `compFrom` / `buildT`）
逐行收集标记条目（`compTo`），满足短行条件时由 `buildT` 取向量，再由 `compFrom` 造新行的步骤。

3.6 坏根 / 坏行
展开定位失效的根或行；失效情形包括步长越界、步长值为 0、非极限。坏根失效时经 `cut` 砍末行短路。

3.7 极限（`isLimit`）
行列表是否为极限形态的判定；非极限支按 `term` 计复制次数。

3.8 活入口
经 `textAlterNotation` 注册时实际被调用的第二参数；第一参数为未接线残枝。

3.9 残枝（未接线函数）
保留在源码、且未经注册表接线的函数分支；残枝不参与运行。

3.10 兜底
实现函数在输入为负或缺省时自行采用的替代值，如 `term' = max 1 term`。

3.11 逆运算
`iblp` 相对 `blp` 的反向展开关系；结构上逐条镜像 `blp` 的行、`seqFrom`、`applyRow`、`copy`、`compTo`、`compFrom`，实现差异见 4.4.6。

3.12 分叉
自共用骨架某一步起，因注册参数或实现模块不同而进入不同分支的行为。

3.13 共用骨架
本族 3 个 id 共同执行的实现步骤序列，即 4.1 所列 4.1.1 至 4.1.6。

## 4 要求

### 4.1 共用骨架

4.1.1 不校验直接展开：三个 id 全是 `TextCaps`，`expandNotation` 不做区间/空文本校验，直接 `expand text term ++ suffix`（`src/OmegaY/Notation/Types.hs:64`）；入口统一 `term' = max 1 term`。

4.1.2 文本解析：共用 `src/OmegaY/Fam/Den/Share.hs` 原语（`skipSpaces` `peek` `parseDigits` `atV` `atE` `pleasantUntil` `apValue` 等）；`parse` 失败返回 `Nothing`，各入口坍缩成自己的解析错误串；解析成功得到行列表表达式。

4.1.3 极限 / 短路：空行表或坏根失效（步长越界、步长值为 0、非极限）→ `cut` 砍末行后直接 `toString`。

4.1.4 展开内核：`pleasantUntil`（`Share.hs:104`）找第一个「不愉快」行；`flag >= 0` → `copy flag` 复制该段；否则按 `term` 次 `copy (-1)`，再按布尔支 `cut` 或 `copy 1`；随后逐行 `compTo` 收集标记条目，满足短行条件时 `buildT` 取向量、`compFrom` 造新行。

4.1.5 序列化：`toString` 把行拼回 `(条目…)步长` 串，三 id 后缀全为 `""`。

4.1.6 term 语义：`term` 即非极限支下的复制次数（`copy (-1)` 迭代轮数），CLI 缺省 0 被 `max 1` 兜底为 1；`param` 不参与（`TextCaps` 分支不看 `nParam`）。

### 4.2 `den1`（DEN1）

4.2.1 模块与工具类型：族为 Den；实现模块 `src/OmegaY/Fam/Den/Den1.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册方式 `textAlterNotation`（`Family.hs:12-13`），活入口为第二参数。

4.2.2 入口函数：`Den1.expandTextAlter`（`Den1.hs:323`），由 `expandNotation` 的 `TextCaps` 分支调用；`Den1.expandText`（`Den1.hs:320`）未接线（`Types.hs:45-46` 丢弃 `_expand`）。

4.2.3 输入与输出：输入为 `(行值…)步长` 多行，尾部 `;父标号列表`；输出为 `(…)步长` 串再接 `;父串`（`toString` `Den1.hs:23`）。

4.2.4 term 与 param 语义：`term' = max 1 term`（`Den1.hs:313`）；`param` 不参与。

4.2.5 实施步骤

a）`parse text`（`Den1.hs:314`；`parse` `Den1.hs:66`，`parseRow` `Den1.hs:42`，`parseParents` `Den1.hs:87`）；返回 `Nothing` 时应返回 `解析失败，请确认你没有使用全角括号，逗号，分号`（`Den1.hs:315`）。

b）行数 `<= 1` 时应返回 `toString (Den1Expr [[]])`（`Den1.hs:317`）。

c）`expand e term' longer`（`Den1.hs:318`；`expand` `Den1.hs:272`，活支 `longer = True`）：空行表 / 坏根失效 → `cut`（`Den1.hs:98`）；`pleasantUntil` 得 `flag`（`Den1.hs:286`）；`flag >= 0` → `copy flag`（`Den1.hs:137`）；否则 `extend` 迭代 `fsTerm` 次（`Den1.hs:158`，折叠见 `Den1.hs:292`），`longer` → `copy e 1`，否则 `cut e`（`Den1.hs:293`）；复制区逐行 `fullcomp`（`Den1.hs:253` → `comp` `Den1.hs:178`，批处理 `Den1.hs:296-304`）。

d）`toString`（`Den1.hs:23`）。

4.2.6 分叉：本族三 id 中唯一带 `;` 父标号首行的结构；comp 走 `comp` 单行展开 + `fullcomp` 回溯 `build`（`Den1.hs:262`）；`expandText`（`longer = False`）是未接线的残枝。

4.2.7 错误：解析失败返回 `解析失败，请确认你没有使用全角括号，逗号，分号`（`Den1.hs:315`）；无其它自有错误；`TextCaps` 路径不做校验（见《00-common.md》4.2）。

### 4.3 `blp`（blp）

4.3.1 模块与工具类型：族为 Den；实现模块 `src/OmegaY/Fam/Den/Blp.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册方式 `textAlterNotation`（`Family.hs:14-15`），活入口为第二参数。

4.3.2 入口函数：`Blp.expandTextAlter`（`Blp.hs:386`），由 `expandNotation` 的 `TextCaps` 分支调用；`Blp.expandText`（`Blp.hs:383`）未接线。

4.3.3 输入与输出：输入为 `(带 * 标记条目, …)步长` 多行表达式；输出为同形态串（`toString` `Blp.hs:23`）。

4.3.4 term 与 param 语义：`term' = max 1 term`（`Blp.hs:375`）；`param` 不参与。

4.3.5 实施步骤

a）`parse`（`Blp.hs:376`；`parse` `Blp.hs:34`，`parseRow` `Blp.hs:53`，`parseEntries` `Blp.hs:61`）；返回 `Nothing` 时应返回 `解析失败，请确认你没有使用全角括号，逗号`（`Blp.hs:377`）。

b）空行表 → `toString (DenExpr [])`（`Blp.hs:379`）；`not isLimit`（`Blp.hs:354`）→ `toString (cut e)`（`Blp.hs:380`；`cut` `Blp.hs:72`）。

c）`expand e term' shorter`（`Blp.hs:381`；`expand` `Blp.hs:274`，活支 `shorter = False`）：坏根失效 → `cut`（`Blp.hs:281`）；`pleasantUntil` 得 `flag`（`Blp.hs:289`）；`flag >= 0` → `copy flag`（`Blp.hs:118`，含 `migrate` 标记迁移 `Blp.hs:146` 与 `seqFrom` `Blp.hs:83`）；否则 `copy (-1)` 迭代 `index` 次（`Blp.hs:295`），`shorter` → `cut e`，否则 `copy e 1`（`Blp.hs:296`）；逐行 `compTo`（`Blp.hs:186`），满足短行条件再 `buildT`（`Blp.hs:332`）→ `compFrom`（`Blp.hs:217`），`already` 记录 t 向量（`Blp.hs:297-329`）。

d）`toString`（`Blp.hs:23`）。

4.3.6 分叉：行结构 `DenRow { drStep, drEntries }`，步长是独立字段；`seqFrom` 返回链列表（非 `Maybe`）；标记迁移在 `copy` 内按 `seqFrom` 判定；`expandText`（`shorter = True`）是残枝。

4.3.7 错误：解析失败返回 `解析失败，请确认你没有使用全角括号，逗号`（`Blp.hs:377`，不含「分号」）；无其它自有错误。

### 4.4 `iblp`（iblp）

4.4.1 模块与工具类型：族为 Den；实现模块 `src/OmegaY/Fam/Den/Iblp.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册方式 `textAlterNotation`（`Family.hs:16-17`），活入口为第二参数。

4.4.2 入口函数：`Iblp.expandTextAlter`（`Iblp.hs:377`），由 `expandNotation` 的 `TextCaps` 分支调用；`Iblp.expandText`（`Iblp.hs:374`）未接线。

4.4.3 输入与输出：输入为同 `blp` 形态（表头条目即步长）；输出为同形态串（`toString` `Iblp.hs:20`）。

4.4.4 term 与 param 语义：`term' = max 1 term`（`Iblp.hs:367`）；`param` 不参与。

4.4.5 实施步骤

a）`parse`（`Iblp.hs:368`；`parse` `Iblp.hs:31`，`parseEntries` `Iblp.hs:53`）；返回 `Nothing` 时应返回 `解析失败，请确认你没有使用全角括号，逗号`（`Iblp.hs:369`）。

b）空行表 → `toString (Den3Expr [])`（`Iblp.hs:371`）。

c）`expand e term' longer`（`Iblp.hs:372`；`expand` `Iblp.hs:287`，活支 `longer = True`）：坏根失效 → `cut`（`Iblp.hs:294`）；`pleasantUntil` 得 `flag`（`Iblp.hs:302`）；`flag >= 0` → `copy flag`（`Iblp.hs:124`）；否则 `copy (-1)` 迭代 `fsTerm` 次（`Iblp.hs:308`），`longer` → `copy e0 1` 并记 `len0`（`Iblp.hs:310`），否则 `cut e0`（`Iblp.hs:311`）；`loop` 逐行 `compTo`（`Iblp.hs:195`）→ `buildT`（`Iblp.hs:351`）→ `compFrom`（`Iblp.hs:230`），`r += |t|`（`Iblp.hs:343`）；`longer` 且 `len0 >= 0` → `take len0` 回切（`Iblp.hs:347`）。

d）`toString`（`Iblp.hs:20`）。

4.4.6 分叉：逆运算支；`seqFrom` 可空、允许空括号、循环步长与末尾回切为 `blp` 所无；`expandText`（`longer = False`）是残枝。逆运算关系以源码为准，结构上逐条镜像 `blp` 的行 / `seqFrom` / `applyRow` / `copy` / `compTo` / `compFrom`，实现差异如下。

a）每行步长收进表头条目（`Den3Row = [DenEntry]`，表头即 step，`Iblp.hs:11`）。

b）`seqFrom` 改返回 `Maybe`，无定义时给 `Nothing`（`Iblp.hs:77`）。

c）解析括号内允许为空（`Iblp.hs:54`）。

d）`copy` 的 `migrate` 在新表达式上重跑 `seqFrom`，按 `activeMarked` 判定是否回迁标记（`Iblp.hs:152-193`）。

e）展开主循环 `compTo` / `compFrom` 之后行下标按 `|t|` 前进（`Iblp.hs:343`）。

f）`longer` 支最后按记录长度 `len0` 回切（`Iblp.hs:346-348`）。

4.4.7 错误：解析失败返回 `解析失败，请确认你没有使用全角括号，逗号`（`Iblp.hs:369`）；无其它自有错误。
