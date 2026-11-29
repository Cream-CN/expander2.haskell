# 逐记号流程手册索引（119 个 id）

## 1 范围

1.1 本索引把 `expander2-hs` 注册表中的 119 个记号按族归集，列明各 id 所属族、`Caps` 类型、入口函数、按真实执行顺序的函数调用、`term` / `param` 各自的量，以及全部错误分支的逐字文本。逐 id 细目见各族手册。

1.2 本索引不规定各族实现函数内部的算法。通用骨架（CLI → 分派 → 解析 → 输出、错误文本、构造器死代码规则）见 `docs/notation-flows/00-common.md`；单条 id 的字段规格见 `docs/notation-flows/_TEMPLATE.md`；覆盖核对表（119 条逐 id 核对与按族汇总）见 `docs/notation-flows/coverage.md`；既有结构图（模块调用 / 主流程 / 五条内核链）见 `../diagrams/README.md`。

1.3 本索引不适用于未列入表 1 的记号。

## 2 规范性引用文件

- `docs/notation-flows/00-common.md`：通用骨架与分派规则。
- `docs/notation-flows/_TEMPLATE.md`：族手册字段规格。
- `docs/notation-flows/coverage.md`：覆盖核对表。
- `../diagrams/README.md`：模块调用、主流程与五条内核链图示。
- `../diagrams/make_vsdx.ps1`：六张族流程图目录下原生 Visio 文件 `diagram.vsdx` 的生成器。
- `src/OmegaY/Registry.hs`：`idOrder` 注册次序。

## 3 术语和定义

3.1 族（family）
由同一实现内核与同一组注册参数产生的记号集合。

3.2 Caps（工具类型）
记号在 `nCaps` 中携带的类型标签，取 `TextCaps`、`ParamCaps`、`SeqCaps` 三者之一。

3.3 共用骨架
一族全部 id 共同执行的步骤序列。

3.4 分叉
自共用骨架某一步起，因注册参数不同而进入不同分支的行为。

3.5 残枝
原实现中某项特性被移除后仍保留在源码、且未经注册表接线的函数分支，不参与运行。

3.6 兜底
实现函数在输入缺省、为零或越界时自行采用的替代值或替代路径。

3.7 活入口（生效函数）
同一文件内存在两支实现函数时，实际经注册表被调用的一支。

## 4 要求

### 4.1 外壳分布

4.1.1 119 个 id 只有三种外壳：`TextCaps` 94 个，不做前置校验；`SeqCaps` 17 个，查 `term ≥ 1` 与空序列；`ParamCaps` 8 个，只查 `param` 区间。各外壳之间的差别位于族实现函数内；这些实现函数多为「一份骨架 + 一个开关/一张配置表」，真正独立的算法约三十条。

4.1.2 Caps 的实际分布由 `coverage.py` 的同款正则从定义处统计：`SeqCaps` 只出现在 SeqBasic 9 + YMagma 2 + Mrss 1（`omega-y-sequence`）+ Yseq 2 + Xy 3 = 17；`ParamCaps` 只在 M1ynss 8；其余 14 个族全是 `TextCaps`（含 `mrss121` 这一个例外——它在 Mrss 族里是文本型）。

### 4.2 族总表

表 1 族 → id 数 → 入口函数 → 算法骨架 → 对应内核链 → 族手册。

| 族 | id 数 | 入口函数（族） | 算法骨架 | 对应内核链 | 族手册（含图） |
|---|---|---|---|---|---|
| SeqBasic | 9 | `expandPrss` / `expandPps1` / `expandPps4Variant` / `expandSecondPps4` / `expand2Pps4`（`empty` 是恒等） | 末项定坏根 → 砍出坏部 → 按 `term` 复制并位移接回 → `seqToString` | 五 基础序列系 | 小族速览 |
| YMagma | 2 | `OmegaYSeq.expandOmegaYMedium` / `expandOmegaYStrong` | `EntryGraph` 建节点池 → 量山取 b/t → 按 `Kind` 收弱/强边 → 逐轮复制 → `toSequence` | 二 ω-Y · MrSS | 小族速览 |
| Mrss | 2 | `Mrss.mrssExpandText` / `OmegaYSeq.expandOmegaYSeq` | `Expr` 树找坏根 → 复制平移坏部；`omega-y-sequence` 走图展开 + `KindSeq` | 二 | 小族速览 |
| Bms | 11 | `BT.bmsExpandTextWith ver` ×10 / `BT.upmsExpandText` | `parseMatrix` → 标准形检查 → `getBadSequence` → `postProcess` → `copyBadSequence` → `matrixToString` | 一 矩阵系 | [Bms](Bms/README.md) |
| Bmlike | 9 | `Bsm/Cms/Blm.expandText`；`Bhm/Dsm/Wmm.expandAlter` | `parseBm` → 选根 → 算 delta / expansion → 补列 → normalize | 一 | 小族速览 |
| Gms | 17 | `GmsCore.runGms Sys Proj`（15 个）/ `LpmsCore.runLpms` | `parseBm` → `fromMatrix` → `fs` 序号比较 → 递归下一轮 → 按投影裁零行 | 一 | [Gms](Gms/README.md) |
| Tree | 5 | `Tbm.expandText` / `Tupms.expandText` / `Btbm` 三支 | 超限多层 `Expr`：解析 → `isLimit` 分流 → 父链阈值复制列 | 一（超限变体） | 小族速览 |
| M1ynss | 8 | `Flat.expand` / `Tm1.expandTm1` / `Bm1.expandAbs｜Rel` / `Bt.expandBt` / `Bt3.expandBt3Alter` / `Btl.expandBtl` | 父表定位根 → 提升向量/阈值 → 复制波 → `render` | 四 序数系（树结构旁支） | [M1ynss](M1ynss/README.md) |
| Den | 3 | `Den1/Blp/Iblp.expandTextAlter` | 解析行表 → 极限短路 → `pleasantUntil` 复制 → `comp` 造行 | 四（行表变体） | 小族速览 |
| Ton | 9 | `TonCore.tonExpandText cfg`（9 张 cfg） | 解析 → `standardQ*` 判定 → `cacheFs` / `tonGenNext` 状态机 → 输出 | 四 | 小族速览 |
| Mn | 11 | `E0Mn.expandImpl` / `OmegaMn` / `PcfOmegaMn` / `TOmegaMn` / `NMn.expandImpl` / S 系三份 | 解析 Mountain → `isLimit` → `fs` 迭代 `rfl` / `extend` → `display` | 四 | [Mn](Mn/README.md) |
| Upmn | 4 | `Up1Mn` / `Up2MnV1a` / `Up2MnV1b.expandAlter` | 解析 + 值域校验 → 末列空砍列 → `computeUp` 定提升位 → 复制列 | 四 | 小族速览 |
| Dbms | 15 | 15 个 `expandAlter` | 解析 `Expr` → 越界/末列空短路 → `mergeCol` → `addCopy` 复制 → `display` | 四 | [Dbms](Dbms/README.md) |
| Aw2mn | 4 | `Aw2mn.expandImpl weak kind` | 解析 + 值域校验 → `subtract1`（V2/V3）→ `stretched`（weak 放行）→ 延展 `n` 轮 | 四 | 小族速览 |
| Yseq | 2 | `expandEpsilonY` / `expandGY` | 建山选 t/b → 跨维或弹脚 → 复制列 → 取各列顶值 | 二 | 小族速览 |
| Xy | 3 | `expandXyV1` / `expandXyV2` / `expandXyV3` | `World` arena 建树 → 画山 → 参考链/记忆化 → 复制列 → 取顶值 | 三 X-Y 系 | 小族速览 |
| G11242 | 5 | `Srd.expandSrd` / `Graph.expandRpd｜Ard｜Ard2` / `Ipd.expandIpd` | `M s a` 单子跑图：取控制边 → 求前驱 → 复制坏部 → 拼 seam | 三/四（图条目） | 小族速览 |
| 合计 | 119 | | | | |

### 4.3 贯穿全表的结构事实

4.3.1 校验只发生在 `Caps` 分派那一层（`Types.hs:61-80`）。`SeqCaps` 拦 `term < 1` 与空序列；`ParamCaps` 只拦 `param` 越界；`TextCaps` 不做拦截。故 94 个文本型 id 在 CLI 上收到空表达式、`--term 0` 均不报错，而由各自实现当作「空串」或「1 次」处理。

4.3.2 `textAlterNotation` / `paramAlterNotation` 丢弃第一个展开函数（`Types.hs:43-46`、`54-58`）。凡如此注册的 id，手册中的入口应为第二支；同文件里的 `expandText` / `expandFs` / `expandNFs` / `expandBt3` / `expandText`（Dbms、Upmn）均未接线，是 C++ 侧 `FS_alter` 移除后留下的残枝。受影响的 id：`bhm` `1/2/3-bm-bhm` `dsm` `wmm`（Bmlike）、`den1` `blp` `iblp`、`up1mn` `up2mn-*`、Dbms 全 15 个、`bt3ynss`、`btbw` 之外的 Mn 族 11 个。

4.3.3 实现里的 `term` 兜底各自负责：`max 1 term` 是几乎所有族的共同写法，故 CLI 的 `--term 0` 在文本型族里等价于 1；例外是 `2-pps4`、`spps4` 原样使用 `term`（它们的 `n == 0` / `totalLen <= 0` 分支在 CLI 上不可达）。

### 4.4 骨架与分叉分类

4.4.1 A 类：同一函数体 + 一个参数/开关/配置表（改一行注册即换版本）。

a）`e0mn` / `strong-e0mn`：同一 `E0Mn.expandImpl`，只差 `strong :: Bool`。

b）`1-mn` / `2-mn` / `3-mn`：同一 `NMn.expandImpl n`，`n` 在函数体里未被读取，三个 id 行为完全一致。

c）`pps4` / `wpps4` / `tpps4` / `ewpps4`：同一 `expandPps4Variant`，只差 `findCol` 的循环（`loopN`/`loopW`/`loopEw`）与 `TPPS4` 的 `strongResult`。

d）Ton 全 9 个：同一 `tonExpandText`，只差 `TonConfig` 的四个字段。

e）Gms 前 15 个：同一 `runGms`，是 3 个系统 × 5 个投影的笛卡尔积；其中 `ProjOmegaP` / `PQSS` / `QSS` 三者行为无差别，只有 `Full`（裁零行）与 `WeirdlyFull`（行数优先比较）真正不同。

f）`lpms` / `lptss`：同一 `runLpms`，`isLptss` 在函数体里未被读取，两个 id 行为一致。

g）`up2mn-v1b` / `up2mn-v1b-plus`：同一 `Up2MnV1b.expandAlter plus`，只差一个 `Bool`。

h）Aw2mn 全 4 个：`weak :: Bool` × `SubtractKind`（V2/V3），两个维度各控制一个函数（`stretched` 的放行短路、`subtract1` 的减法分支）。

i）Bms 的 10 个版本：外壳与 `bmsExpand` 主流程共用，分叉只在 `getBadSequence` / `postProcess` / `copyBadSequence` 三处按 `verCode` 分派。

j）Bmlike 的 `1/2/3-bm-bhm`：同一 `bmBhmExpand`，只差阈值 `top < n` 走 `bm4Expand` 还是 `bhmExpand`。

4.4.2 B 类：同一版式骨架 + 各自的重写规则（结构同构，需逐条读）。

a）Dbms 的 σ 系列（`s1dbms`→`s2dbms`→`s-omega-dbms`→`-v2`→`-v3`→`s-omega-p1`→`s-omega2`→`s-omega-square`）：复制恒按 `v >= r` 偏移，分叉全集中在「高度类型 + `computeNewH` / `computeNewHeight` / `findLowerHP`」。

b）Dbms 的 `up2dbms-v1` / `v1b-plus` / `v1c`：共用 `expandWith` + `dbmsExpand`，只差 `v1flag` / `v1c` 两个开关。

c）Mn 的三个 S 变体（`s-omega2-mn` / `sa-omega2-mn` / `s-omega-pow-omega-mn`）：版式同构但各自文件内带副本，差异在条目是否带 `aeMark`、`sFn` 取阈值规则、`stretchDataTop` 回退。

d）Yseq 的 `epsilon-y` / `g-y`：同骨架，分叉参数是 `d`（`[1]` vs `[0]`）与 `f`（只补 tCol vs 扫整段）。

e）Tree 的 `btbm` / `btbm-weak` / `bbm`：同一 `runNotation` 外壳，`wFs` / `isSpecial` / `bIsSpecial` 各一支。

4.4.3 C 类：真正独立的实现（无共用骨架可套）。

`upms`（独立解析器 + `findBadRoot` + `generateBh`）、`mrss121`（`Expr` 树，不碰 `EntryGraph`）、`omega-mn`、`pcf-omega-mn`、`t-omega-mn`、`up1dbms`、`up2dbms-v2`、`ts-2-dbms`、`ts-omega-dbms`、`srd`、`ipd`、`bsm`、`cms`、`dsm`、`blm`、`wmm`、`tbm`、`tupms`、`den1`、`blp`、`iblp`、`xy-v1`/`v2`/`v3`（三份独立 arena）、`empty`、`prss`、`pps`、`spps4`、`2-pps4`。

### 4.5 族流程图

表 2 族流程图规模与内容。

| 图 | 规模 | 内容 |
|---|---|---|
| [Bms/diagram](Bms/diagram.svg) | 38 节点 / 46 边 | 10 个 BMS 版本靠 `getBadSequence` / `postProcess` / `copyBadSequence` 三处按 `verCode` 分派，`upms` 另起一条独立链 |
| [Gms/diagram](Gms/diagram.svg) | 32 节点 / 40 边 | 两级判断：先选 System（GBMS/UPMS/LPMS2），再选 Proj（裁零行 / 行数优先）；`lpms`/`lptss` 走另一条引擎 |
| [Dbms/diagram](Dbms/diagram.svg) | 33 节点 / 48 边 | up 组 / σ 组 / ts 组三条分组，15 个叶子节点各标自己的重写规则 |
| [Mn/diagram](Mn/diagram.svg) | 40 节点 / 59 边 | 五套骨架（Expr / Mountain / Pcf / TExpr / SMountain）并列，各自带解析失败与空/去末列出口 |
| [M1ynss/diagram](M1ynss/diagram.svg) | 22 节点 / 29 边 | 参数区间校验 → 8 个入口 → 递归嵌套判定 → 复制波 |
| [小族速览](00-small-families/diagram.svg) | 22 节点 / 34 边 | 其余 12 族 55 个 id 的骨架速览（按 `Caps` 型分三条lane，标出共享模块 `EntryGraph` / `Share.parseBm` 的接入口） |

4.5.1 每张图均可由 `nodes.csv` + `edges.csv` 再生；`diagram.drawio` 为主件，`diagram.svg` 为正交布线预览；全部 `validate_csv.py` 输出 `OK`，并经 `qc_diagrams.py` 复核（≤40 节点、label ≤20 字、判断边带标签、判断出边 ≤3）。

4.5.2 图画法与既有 `docs/diagrams/` 一致：不重复绘制 CLI 段（那是 `03-main-flow` 的 22 节点），每张图从「族实现函数被调用」开始；`04-kernel-flow` 的五条链在此还原为具体函数名。

## 5 验证

5.1 复查应执行下列命令。

```powershell
cd D:\expander\expander2.haskell
python docs\notation-flows\coverage.py --write   # 重新生成 coverage.md（119 条逐 id 打勾）
python docs\notation-flows\qc_diagrams.py        # 复核 6 张图的 CSV 与生成物
```

5.2 单张图重建以 Bms 为例，应执行下列命令。

```powershell
$skill="C:\Users\Administrator\AppData\Local\Doubao\User Data\Default\.doubao\agent_mode\workspace\.user_skills\visio-csv-diagram\scripts"
python "$skill\validate_csv.py"      docs\notation-flows\Bms
python "$skill\build_visio_source.py" docs\notation-flows\Bms --title "BMS 逐记号流程"
python docs\diagrams\render_preview.py docs\notation-flows\Bms
```

5.3 `coverage.py` 的判定方式：id 清单现场从 `src\OmegaY\Registry.hs` 的 `idOrder` 读（不写死 119 行），族归属从每个 id 的定义位置（`seqNotation "id"` / `nId = "id"` 等构造点所在的模块）反推，再与各族手册里的 ``### `id` `` 小标题对表；缺漏、多余、重复、族归属不符任一非零即失败退出。

## 6 记录

### 6.1 已按源码更正的三处

6.1.1 `docs/diagrams/README.md` 末尾称「`Fam.Yseq` 与 `Fam.Mrss` 的 id 集合有重叠，注册表按 `poolMap` 后者覆盖前者」。实际：`Fam/Mrss/EpsilonY.hs`、`Fam/Mrss/GY.hs`（以及 `Fam/Mrss/XyV1..3.hs`）里那几份是恒等残枝，且没有被 `Mrss.Family.familyNotations` 导入，未进入 `notationPool`；生效的只有 `Fam.Yseq` / `Fam.Xy` 那两份。

6.1.2 `omega-y-medium` / `omega-y-strong` 的接线实现不在 `src/OmegaY/Notation/YMagma.hs`。那两个 id 运行时打到 `Fam/Mrss/OmegaYSeq.hs:604-608` 的 `expandOmegaYMedium` / `expandOmegaYStrong`；`Notation/YMagma.hs:443-455` 是未被引用的并行副本（它那份 `[maxBound] → [1,1+t]` 特判运行时不可达）。手册 `docs/notation-flows/YMagma/README.md` 把副本与接线版的差异并列写明。

6.1.3 `docs/CONTRACT.md:73` 称 `OmegaY.Matrix` 是「行优先」，而 `src/OmegaY/Matrix.hs:1` 自己写的是列主序。读矩阵族（Bms/Gms/Bmlike/Tree）的 `matRows` / `matCols` / `matAt` 时以源码为准。

### 6.2 照搬的源码事实

6.2.1 另有两处源码自身的「看起来像 bug、但照搬」的事实，已在各条目如实记录：`Mrss.mrssExpandText` 解析失败时返回 `"[]"` 而非报错；Mn 族的错误串作为普通返回串打印，不带 `ERR:` 前缀（`br*`/`S*` 的 `errText` 走 `Main.hs:55` 的 `Right` 分支）。
