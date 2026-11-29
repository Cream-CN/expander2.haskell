# Ton（9 个 id：`ton-m` `ton-i` `ton-dr` `ton-drc` `ton-drp` `ton-drpc` `ton-ibp` `ton-mc` `ton-mpc`）

## 1 范围

1.1 本族规定把 TON 文本解析为树，在记忆化状态里逐步 `tonStep` → `expandBeta` 扩层，经 `stdFn` 做结构与序数判定，再拼接显示为字符串的行为。

1.2 九 id 共用 `TonCore` 的 TON 树解析 / 生成状态机，差别只在 `TonConfig` 四个字段（`tcMainStyle` / `tcIbpLimit` / `tcMark` / `tcStdFn`）。

1.3 本族对应 `docs/diagrams/04-kernel-flow/` 第四链，即序数系链：解析成树 → 比较/判定（本族为 `compareNoraise`/`compareRaise` + 各 `builtq*`）→ 前驱式退化（`tonStep`/`regressRepeated`）→ 重写/扩层（`expandBeta`）→ 拼接显示。

1.4 本族不规定下列内容：命令行参数采集与工具类型分派（见《00-common.md》4.1、4.2）；其他族的实现；`TextCaps` 之外的输入校验。

## 2 规范性引用文件

- `src/OmegaY/Notation/Types.hs`（第 61、64 行）：`expandNotation` 及其 `TextCaps` 分支。
- `src/OmegaY/Fam/Ton/Family.hs`（第 8-13、17、18、19、20、21、22、23、24、25 行）：`mkNot` 注册构造与各 id 注册闭包。
- `src/OmegaY/Fam/Ton/TonCore.hs`（第 154-163、167-171、173-177、181-212、223-226、230-236、238-244、246-253、410-411、415-427、429-445、449-488、490-500、504-532、543-549、551-556、558-581 行）：解析、状态机、生成器、判定调用与显示实现。
- `src/OmegaY/Fam/Ton/Variants.hs`（第 19-32、34-48、52-60、64-68、70-76、80-91、96-107、115-121、125-135、140-146、148-154、158-172、177-183、185-191、195-205、210-216、218-224、228-257、259-265、267-273、277-303、305-315、317-323、338-367、369-373、375-381、383-414、416-421、423-429 行）：九个 `TonConfig` 与各 `standardQ*` / `builtq*` 判定链。
- `src/OmegaY/Registry.hs`（`idOrder`）：本族 9 个 id 的登记次序。
- 《00-common.md》4.2、4.6：工具类型分派与注册构造器的接线规则。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。本族 9 个 id 共用一份 `TonCore` 状态机。

3.2 TON 树
解析产生的树结构，节点为 `TNode`，叶分数值叶、负叶 `negOneLeaf`、零叶；树由 `parseImpl` 构造，由 `expand` 分派。

3.3 `TonConfig` 四字段
控制分叉的注册参数：`tcMainStyle` 选 main/noraise 显示支，`tcIbpLimit` 选极限树形状，`tcMark` 选标记函数（或无标记），`tcStdFn` 选判定链。

3.4 记忆化生成器（`cacheFs`）
按 `flattenKey term` 查 `tsCache`、命中恢复 `GenState`、未命中起新状态并反复 `tonGenNext` 追加取值的生成机制（`TonCore.hs:504-532`）。

3.5 逐步生成
`tonGenNext`（`TonCore.hs:449-488`）经 `tonStep` 得新 beta 与 `ok`，按 `stdFn` 判据通过后由 `expandBeta` 扩一层；出循环时 mainStyle 先 `regressRepeated` 再输出。

3.6 判定链
`Variants.hs` 各 `standardQ*` 经 `stdMemo` 记忆化、`structOk`/`structOkN` 校验子结构与序条件后，进入各 `builtq*` 递归判定；比较操作为 `compareRaise` 与 `compareNoraise`。

3.7 mainStyle 支 / noraise 支
`expand` 按 `tcMainStyle` 分派的两支：`True` 为 main 支，输出经 `displayMain`；`False` 为 noraise 支，输出经 `displayNoraise`。

3.8 标记函数
`tcMark` 为 `Just markFn` 时附加的标记判定，取值为 `markMain`（`TonCore.hs:230-236`）或 `markMc`（`TonCore.hs:238-244`）；raised 与 `markFn sys` 同形时走 `markFs sys n`。

3.9 活入口
同一注册构造器两支 lambda 中实际经注册表被调用的一支；本族经 `textAlterNotation` 注册，活入口为第二参数。

3.10 兜底
实现函数在输入为负或缺省时自行采用的替代值，如 `term0 < 0` 时 `term = 0`。

3.11 分叉
自共用骨架某一步起，因 `TonConfig` 字段取值不同而进入不同分支的行为。

3.12 共用骨架
本族 9 个 id 共同执行的实现步骤序列，即 4.1 所列 4.1.1 至 4.1.8。

## 4 要求

### 4.1 共用骨架

4.1.1 注册与工具类型：9 个 id 都经 `Ton.Family.mkNot`（`src/OmegaY/Fam/Ton/Family.hs:8-13`）注册；`mkNot` 用 `textAlterNotation`，两支 lambda 同体（`\text term -> tonExpandText cfg text term`），按《00-common.md》4.6 活入口是第二参数；9 条全是 `TextCaps`，后缀 `""`，CLI 不校验空文本、不校验 `term` 正负。

4.1.2 入口（骨架第 1 步）：`tonExpandText cfg text term0`（`src/OmegaY/Fam/Ton/TonCore.hs:551-556`）：`term = if term0 < 0 then 0 else term0`（`553`）；`parseImpl text (tcMainStyle cfg)`（`181-212`）；返回 `Nothing` 时应返回解析失败 `Left`（文本见各 id 错误条款）；返回 `Just t` 时应执行 `evalState (expand cfg t term) initialTonState`（`556`；初始状态 `410-411`）。

4.1.3 解析（骨架第 2 步）：`parseImpl`（`181-212`）：`0` → 负叶 `negOneLeaf`；`Ω`——`mainStyle` 下读 `<n>` 数字成数值叶，非 mainStyle 成零叶；`C` 弹两叶合成 `TNode`；其余字符 / 括号不匹配 → `Nothing`。

4.1.4 分派两支（骨架第 3 步，`expand`，`558-581`）

a）`tcMainStyle = True`：`sys =` 叶值，否则 `maxValue t`（`561-563`）；`sys == kInf` → 直接构造 `n` 层 `TNode negOneLeaf` 树并 `displayMain`（`564-569`）；否则 `raise t sys`（`571`）；`tcMark` 为 `Just markFn` 且 `sys >= 1` 且 raised 与 `markFn sys` 同形（`flattenKey` 相等）→ `displayMain (markFs sys n)`（`572-574`）；否则 `cacheFs raised sys n True (tcStdFn cfg)` → `displayMain out`（`576-577`）。

b）`tcMainStyle = False`：`t' = if isInf t then makeLimit (tcIbpLimit cfg) else t`（`579`；`makeLimit` `543-549`）；`cacheFs t' 0 n False (tcStdFn cfg)` → `displayNoraise out`（`580-581`）。

4.1.5 记忆化生成器（骨架第 4 步，`cacheFs`，`504-532`）：按 `flattenKey term` 查 `tsCache`，命中则恢复 `GenState`；否则起 `GenState term True (flattenSize term)`；`length vals <= n` 时反复 `tonGenNext` 生成并追加，回填缓存，返回 `vals !! n`。

4.1.6 逐步生成（骨架第 5 步，`tonGenNext`，`449-488`）：`tonStep`（`415-427`，深链走 `walkSpine` `429-445`）得新 beta 与 `ok`；`flattenSize < gsLen + n*2` 内调 `stdFn`，通过则 `expandBeta`（`490-500`）扩一层；出循环时 mainStyle 先 `regressRepeated`（`223-226`）再输出。

4.1.7 判定链（骨架第 6 步，`Variants.hs` 各 `standardQ*`）：`stdMemo`（`19-32`）按 `flattenKey` 记忆化 → `structOk`/`structOkN`（`34-48`）校验左右子结构与 `compareRaise` 序条件 → 进入各 `builtq*` 递归判定。

4.1.8 显示（骨架第 7 步）：`displayMain`（`173-177`）叶出 `Ω<v>` / 负叶 `0`，节点后缀 `C`；`displayNoraise`（`167-171`）叶只出 `0` / `Ω`，节点后缀 `C`。

### 4.2 配置分叉表（9 id 的唯一差别）

表 1 九个 id 的 `TonConfig` 取值与判定链，单元格文字与代码片段逐字保留。

| id | cfg（`Variants.hs`） | `tcMainStyle` | `tcIbpLimit` | `tcMark` | `tcStdFn`（`standardQ*` / `builtq*`） |
|---|---|---|---|---|---|
| `ton-m` | `tonMConfig` `70-76` | True | False | `Just markMain`（`TonCore.hs:230-236`） | `standardQMain` `64-68` / `builtqMain` `52-60` |
| `ton-i` | `tonIConfig` `115-121` | False | True | `Nothing` | `standardQI` `96-107` / `builtqI` `80-91` |
| `ton-dr` | `tonDrConfig` `148-154` | False | False | `Nothing` | `standardQDor` `140-146` / `builtqDor` `125-135` |
| `ton-drc` | `tonDrcConfig` `185-191` | False | False | `Nothing` | `standardQDrc` `177-183` / `builtqDrc` `158-172` |
| `ton-drp` | `tonDrpConfig` `218-224` | False | False | `Nothing` | `standardQDrp` `210-216` / `builtqDrp` `195-205` |
| `ton-drpc` | `tonDrpcConfig` `267-273` | False | False | `Nothing` | `standardQDrpc` `259-265` / `builtqDrpc` `228-257` |
| `ton-ibp` | `tonIbpConfig` `317-323` | False | True | `Nothing` | `standardQIbp` `305-315` / `builtqIbp` `277-303` |
| `ton-mc` | `tonMcConfig` `375-381` | True | False | `Just markMc`（`TonCore.hs:238-244`） | `standardQMc` `369-373` / `builtqMc` `338-367` |
| `ton-mpc` | `tonMpcConfig` `423-429` | True | False | `Just markMc` | `standardQMpc` `416-421` / `builtqMpc` `383-414` |

### 4.3 `ton-m`（TON，`idOrder` 第 72 位）

4.3.1 模块与工具类型：族为 Ton；配置模块 `src/OmegaY/Fam/Ton/Variants.hs`（`tonMConfig`），实现模块 `src/OmegaY/Fam/Ton/TonCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；`textAlterNotation` 注册（`Family.hs:17`），活入口为第二参数。

4.3.2 入口函数：`TonCore.tonExpandText tonMConfig`（`TonCore.hs:551`；注册 lambda `Family.hs:11-12`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.3.3 输入与输出：输入为 TON main 文本（`0` / `Ω<n>` / `C` 后缀）并给定 `--term`；输出为 `displayMain` 文本。

4.3.4 term 与 param 语义：`term` 即生成序号（`cacheFs` 取 `vals !! n`），`< 0` 兜底为 0（`TonCore.hs:553`）；`param` 不参与。

4.3.5 实施步骤：执行 4.1.2 至 4.1.8；mainStyle 支（4.1.4 a）；`tcMark = Just markMain`，`sys >= 1` 且 raised 同形于 `markMain sys` 时走 `markFs sys n`（`TonCore.hs:572-574, 246-253`）；`stdFn = standardQMain` → `builtqMain n a (rightChild a) (rightChild a)`（`Variants.hs:68`），`builtqMain` 按 `n` 递减递归 + `compareRaise` 比较（`52-60`）。

4.3.6 分叉：本族九 id 中唯一的 `markMain` 标记支；判定用带 `sys` 参数的 `structOkN` / `standardQMain`。

4.3.7 错误：解析失败返回 `解析失败，请确认输入是 TON 文本（0 / Ω / Ω<n> / C 后缀），且不是全角字符`（`TonCore.hs:555`）；无其它自有错误。

### 4.4 `ton-i`（TON_I，`idOrder` 第 73 位）

4.4.1 模块与工具类型：族为 Ton；配置模块 `Variants.hs`（`tonIConfig`），实现模块 `TonCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册见 `Family.hs:18`。

4.4.2 入口函数：`TonCore.tonExpandText tonIConfig`（`TonCore.hs:551`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.4.3 输入与输出：输入为 TON noraise 文本并给定 `--term`；输出为 `displayNoraise` 文本。

4.4.4 term 与 param 语义：`term` 即生成序号；`param` 不参与。

4.4.5 实施步骤：执行 4.1.2 至 4.1.8；noraise 支（4.1.4 b）；`tcIbpLimit = True`，极限树走 `makeLimit True`（`TonCore.hs:579, 545-548`）；`tcMark = Nothing`；`stdFn = standardQI` → `collectSmallindex (rightChild a)` 取小索引路径（`Variants.hs:101`），`getA2`/`getN` 算 `nv`（`105-106`），`builtqI ex a nv ex`（`102`）。

4.4.6 分叉：与 `ton-ibp` 同用 `collectSmallindex` 路径采集；`builtqI` 按叶值 `<0`/`==0`/`>0` 三态与 `compareNoraise` 递归（`80-91`）。

4.4.7 错误：仅 4.3.7 所列解析失败文本（`TonCore.hs:555`）。

### 4.5 `ton-dr`（TON_DoR，`idOrder` 第 74 位）

4.5.1 模块与工具类型：族为 Ton；配置模块 `Variants.hs`（`tonDrConfig`），实现模块 `TonCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册见 `Family.hs:19`。

4.5.2 入口函数：`TonCore.tonExpandText tonDrConfig`（`TonCore.hs:551`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.5.3 输入与输出：输入为 TON noraise 文本并给定 `--term`；输出为 `displayNoraise` 文本。

4.5.4 term 与 param 语义：`term` 即生成序号；`param` 不参与。

4.5.5 实施步骤：执行 4.1.2 至 4.1.8；noraise 支；`tcIbpLimit = False`（极限树 `makeLimit False`，`TonCore.hs:549`）；`stdFn = standardQDor` → `collectSmallpart (rightChild a)` 取小子树（`Variants.hs:145`），`builtqDor x a x`（`146`）。

4.5.6 分叉：`builtqDor` 叶值 `<0` 时比较 `compareNoraise x b`，小值节点要求左右子树都通过（`125-135`）；不做 `rConfig` 配置比较。

4.5.7 错误：仅 4.3.7 所列解析失败文本（`TonCore.hs:555`）。

### 4.6 `ton-drc`（TON_DRC，`idOrder` 第 75 位）

4.6.1 模块与工具类型：族为 Ton；配置模块 `Variants.hs`（`tonDrcConfig`），实现模块 `TonCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册见 `Family.hs:20`。

4.6.2 入口函数：`TonCore.tonExpandText tonDrcConfig`（`TonCore.hs:551`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.6.3 输入与输出：输入为 TON noraise 文本并给定 `--term`；输出为 `displayNoraise` 文本。

4.6.4 term 与 param 语义：`term` 即生成序号；`param` 不参与。

4.6.5 实施步骤：执行 4.1.2 至 4.1.8；noraise 支；`tcIbpLimit = False`；`stdFn = standardQDrc` → `collectSmallpart` 采集（`Variants.hs:182`），`builtqDrc x a a x a`（`183`）。

4.6.6 分叉：小值节点内先 `rConfig x xp` 与 `rConfig a ap` 做 raise 配置比较（`Variants.hs:166-167`；`rConfig` `TonCore.hs:154-163`），再递归左右子树（`168-172`）；这是与 `ton-dr` 的唯一结构差。

4.6.7 错误：仅 4.3.7 所列解析失败文本（`TonCore.hs:555`）。

### 4.7 `ton-drp`（TON_DRP，`idOrder` 第 76 位）

4.7.1 模块与工具类型：族为 Ton；配置模块 `Variants.hs`（`tonDrpConfig`），实现模块 `TonCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册见 `Family.hs:21`。

4.7.2 入口函数：`TonCore.tonExpandText tonDrpConfig`（`TonCore.hs:551`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.7.3 输入与输出：输入为 TON noraise 文本并给定 `--term`；输出为 `displayNoraise` 文本。

4.7.4 term 与 param 语义：`term` 即生成序号；`param` 不参与。

4.7.5 实施步骤：执行 4.1.2 至 4.1.8；noraise 支；`tcIbpLimit = False`；`stdFn = standardQDrp` → `collectSmallpart` 采集（`Variants.hs:215`），`builtqDrp x x a (rightChild a) negOneLeaf`（`216`）。

4.7.6 分叉：`builtqDrp` 带 passthrough 通道 `d`（初值 `negOneLeaf`），按 `compareNoraise a d` 决定是否把通道下传（`195-205`）；不做 `rConfig`。

4.7.7 错误：仅 4.3.7 所列解析失败文本（`TonCore.hs:555`）。

### 4.8 `ton-drpc`（TON_DRPC，`idOrder` 第 77 位）

4.8.1 模块与工具类型：族为 Ton；配置模块 `Variants.hs`（`tonDrpcConfig`），实现模块 `TonCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册见 `Family.hs:22`。

4.8.2 入口函数：`TonCore.tonExpandText tonDrpcConfig`（`TonCore.hs:551`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.8.3 输入与输出：输入为 TON noraise 文本并给定 `--term`；输出为 `displayNoraise` 文本。

4.8.4 term 与 param 语义：`term` 即生成序号；`param` 不参与。

4.8.5 实施步骤：执行 4.1.2 至 4.1.8；noraise 支；`tcIbpLimit = False`；`stdFn = standardQDrpc` → `collectSmallpart` 采集（`Variants.hs:264`），`builtqDrpc x a x a (rightChild a) negOneLeaf`（`265`）。

4.8.6 分叉：`builtqDrpc` 同时带 `rConfig` 配置比较与 passthrough 通道 `d`：否定支先算 `rConfig a ap`、`rConfig ai b` 比较（`235-237`）；递归支按通道与左右子树分派（`244-257`）；可视为 `ton-drc` 与 `ton-drp` 两支特征的合并。

4.8.7 错误：仅 4.3.7 所列解析失败文本（`TonCore.hs:555`）。

### 4.9 `ton-ibp`（TON_IBP，`idOrder` 第 78 位）

4.9.1 模块与工具类型：族为 Ton；配置模块 `Variants.hs`（`tonIbpConfig`），实现模块 `TonCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册见 `Family.hs:23`。

4.9.2 入口函数：`TonCore.tonExpandText tonIbpConfig`（`TonCore.hs:551`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.9.3 输入与输出：输入为 TON noraise 文本并给定 `--term`；输出为 `displayNoraise` 文本。

4.9.4 term 与 param 语义：`term` 即生成序号；`param` 不参与。

4.9.5 实施步骤：执行 4.1.2 至 4.1.8；noraise 支；`tcIbpLimit = True`（`makeLimit True`）；`stdFn = standardQIbp` → `collectSmallindex` 采集（`Variants.hs:310`），`getA2`/`getN` 算 `nv`（`312-313`），`builtqIbp ex a a2 nv`（`314`）。

4.9.6 分叉：`builtqIbp` 遍历全子项路径，除直接递归外还有 `checkY`/`yCheck`/`zCheck` 的前缀路径与子树前缀检查（`282-303`）；与 `ton-i` 共用路径采集，判定范围更大。

4.9.7 错误：仅 4.3.7 所列解析失败文本（`TonCore.hs:555`）。

### 4.10 `ton-mc`（TON_MC，`idOrder` 第 79 位）

4.10.1 模块与工具类型：族为 Ton；配置模块 `Variants.hs`（`tonMcConfig`），实现模块 `TonCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册见 `Family.hs:24`。

4.10.2 入口函数：`TonCore.tonExpandText tonMcConfig`（`TonCore.hs:551`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.10.3 输入与输出：输入为 TON main 文本并给定 `--term`；输出为 `displayMain` 文本。

4.10.4 term 与 param 语义：`term` 即生成序号；`param` 不参与。

4.10.5 实施步骤：执行 4.1.2 至 4.1.8；mainStyle 支；`tcMark = Just markMc`（`TonCore.hs:238-244`）；`stdFn = standardQMc` → `structOkN standardQMc n a`，`builtqMc (rightChild a) a n`（`Variants.hs:371-373`）。

4.10.6 分叉：`builtqMc` 对每个子项路径做 `rConfig` 比较，`refreshTotest` 取待检子树、`searchY`/`checkY` 做前缀与待检集判定（`338-367`）；标记函数是 `markMc` 而非 `markMain`。

4.10.7 错误：仅 4.3.7 所列解析失败文本（`TonCore.hs:555`）。

### 4.11 `ton-mpc`（TON_MPC，`idOrder` 第 80 位）

4.11.1 模块与工具类型：族为 Ton；配置模块 `Variants.hs`（`tonMpcConfig`），实现模块 `TonCore.hs`；工具类型为文本型 `TextCaps`，后缀为 `""`；注册见 `Family.hs:25`。

4.11.2 入口函数：`TonCore.tonExpandText tonMpcConfig`（`TonCore.hs:551`），由 `expandNotation` 的 `TextCaps` 分支调用。

4.11.3 输入与输出：输入为 TON main 文本并给定 `--term`；输出为 `displayMain` 文本。

4.11.4 term 与 param 语义：`term` 即生成序号；`param` 不参与。

4.11.5 实施步骤：执行 4.1.2 至 4.1.8；mainStyle 支；`tcMark = Just markMc`；`stdFn = standardQMpc`：先算 `rc = rConfig (rightChild a) a`（`Variants.hs:418`），`structOkN standardQMpc n a`，`builtqMpc (rightChild a) a rc n`（`421`）。

4.11.6 分叉：`builtqMpc` 在 `builtqMc` 的 `rConfig`/`refreshTotest`/`searchY` 判定之外，递归出口多一条 `compareRaise (rConfig (extractPath a y) parent) rc == LT` 的 `rc` 比较（`Variants.hs:413`）；这是与 `ton-mc` 的唯一结构差。

4.11.7 错误：仅 4.3.7 所列解析失败文本（`TonCore.hs:555`）。

### 4.12 共用骨架与变体分叉的判定

4.12.1 纯共用骨架加配置分叉：9 条全部同一份 `tonExpandText` / `expand` / `cacheFs` / `tonGenNext` 状态机；分叉只在 `TonConfig` 四字段——`tcMainStyle` 选 main/noraise 显示支，`tcIbpLimit` 选极限树形状，`tcMark` 选标记函数（或无标记），`tcStdFn` 选判定链。

4.12.2 配置簇

a）main 支：`ton-m` / `ton-mc` / `ton-mpc`（`markMain` 或 `markMc`）。

b）noraise 支：其余 6 条，其中 `ton-i` / `ton-ibp` 用 `collectSmallindex` + `getA2/getN`，`ton-dr`/`ton-drc`/`ton-drp`/`ton-drpc` 用 `collectSmallpart`。

4.12.3 无独有实现分支：没有任何一条 id 绕过 `TonCore` 状态机另起算法；`builtq*` 之间的差异都收在 `tcStdFn` 之内。
