# 内存审计协议

## 1 范围

1.1 本文规定 14 族并行内存审计的统一口径，包括施工约束、基线与语料、探针构建、逐例差分、内存测量、内存问题与时间问题的判读口径，以及交付文档的固定章节。各族应按本文施工与交付，不应自创验收方式。

1.2 本文不规定各族的展开算法；各具体族的核查结论、改动与测量数据见各族 `docs\MEMORY_<族>.md`。

1.3 本文所有路径相对仓库根 `D:\expander\expander2.haskell`。

1.4 本项目是 C++ 版 `D:\expander\Expander-Dev` 的 Haskell 移植（GC 语言）。原始诉求如下：

> 有些结构会浪费内存，以 xyv3 为例子，它的代码会持有大量已经没用的对象阻止 gc 执行，
> 先修这个问题，然后研究别的进行内存优化。

## 2 规范性引用文件

- `.bench\base_tree\`：本轮开工前的 src/app/test 完整副本。
- `.bench\probeBase<族>.exe`：各族基线探针二进制。
- `.bench\diff_fam.py`：逐例二进制差分器。
- `.bench\ids.txt`：各族 id 清单汇总。
- `test\corpus\`：测量语料目录。
- `test\omegaY.sh`：语料组合指定脚本。
- `app\Probe<族>.hs`：差分基线探针源码。
- `.bench\NodeXy.hs`、`.bench\ScaleXy.hs`：存活节点计数参考写法。
- `docs\MEMORY_<族>.md`：各族交付报告。

## 3 术语和定义

### 3.1 基线

`.bench\base_tree\` 中本轮开工前的 src/app/test 完整副本，以及据其构建的基线探针，是本轮改动的唯一对照物。

### 3.2 探针（probe）

经 GHC 编译、承载 `app\Probe<族>.hs` 的可执行文件；分基线探针与改后探针两类。

### 3.3 逐例二进制差分

同一 stdin 分别喂入基线探针与改后探针，比较退出码、stdout 原始字节、stderr 原始字节的验收方式。

### 3.4 内存问题

保留已死对象、路径复制、装箱副本、大结构整块重建、无谓的 `IntMap` 插入/删除、把整个中间结果留在闭包里等堆占用形态，判读口径见 4.4。

### 3.5 时间问题

由 `init xs ++ [x]`、`++ [[x]]` 逐列重建导致的 O(n²)、重复遍历、重复格式化等算法复杂度形态，不计入内存账。

### 3.6 共享底座

`src\OmegaY\EntryGraph.hs`、`src\OmegaY\Matrix.hs`、`src\OmegaY\MVec.hs`、`src\OmegaY\Fam\Xy\Common.hs`、`src\OmegaY\Notation\*.hs` 等跨族共用模块，修改权限见 4.1.4。

### 3.7 样板

`Xy` 族的 `xy-v3`，已修完并通过验证，作为本轮其他族的参照；其改造内容记录于 6.4。

### 3.8 提案

本族认为需改动共享底座或需专项重构、但本轮不落笔的建议，写入本族报告的"提案"一节。

### 3.9 插桩探针

为统计存活节点或分配量而新建的探针文件，如 `app\Probe<族>Stats.hs`、`.bench\Stats<族>.hs`，不参与差分验收链路。

## 4 要求

### 4.1 施工约束

4.1.1 非法输入行为保持原样。不合法输入（如 `1,4×…` 触发 `Prelude.!!: negative index`）对应的用例应继续崩溃、报同样的错，不改属明确要求。不应加防御性 `atI`，不应 clamp，不应改成返回 0，不应把 ERR 变成正常输出。判据为 "ERR 集合与文本逐字不变"，而非 "消灭 ERR"。报告中凡引用此类用例，应以斜体标注并说明不修。

4.1.2 应只优化内存/分配，不改扩张语义；任何 stdout/stderr/退出码变化均视为失败。

4.1.3 不应执行 `git commit` / `stash` / `reset` / `checkout` / `clean`；不应改 `.bench\base_tree`；不应全文件重排格式；文件应保持 CRLF、无 BOM；不应新增依赖包。

4.1.4 共享文件仅允许「底座」子代理修改，清单为 `src\OmegaY\EntryGraph.hs`、`src\OmegaY\Matrix.hs`、`src\OmegaY\MVec.hs`、`src\OmegaY\Fam\Xy\Common.hs`、`src\OmegaY\Notation\*.hs`。其余族若认为需改共享底座，只能提案（写进自己报告的"提案"一节），不应落笔。

4.1.5 不应修改 `app\Probe<族>.hs`（差分基线的一部分）；需要统计插桩时应新建文件（如 `app\Probe<族>Stats.hs` 或 `.bench\Stats<族>.hs`）。

4.1.6 编译目录应独享：`-outputdir .bench\obj<族>`，不应与别的族共用。

4.1.7 应只改本族 `src\OmegaY\Fam\<族>\` 下的模块以及本族文档。

### 4.2 基线与语料取用

4.2.1 基线为 `.bench\base_tree\`（本轮开工前的 src/app/test 完整副本），14 个基线探针二进制已构建完成，与本次改动无关，是唯一对照物。

4.2.2 取该族 id 应执行 `& .\.bench\probeBase<族>.exe --list`；id 清单亦汇总于 `.bench\ids.txt`。

4.2.3 语料位于 `test\corpus\`，默认取同名小写 `<族>.txt`；补充语料按 6.3 取用。若 `test\omegaY.sh` 里指定了别的组合，按它为准，并在报告里写明实际使用的语料文件。

### 4.3 探针构建

4.3.1 新探针应按下列命令构建：

```powershell
cd D:\expander\expander2.haskell
D:\sdk\ghc\ghcup\bin\ghc.exe -O0 -isrc -iapp -rtsopts --make `
  -outputdir .bench\obj<族> -o .bench\probe<族>.exe app\Probe<族>.hs
```

4.3.2 编译口径应一律 `-O0`，不应使用 `-O1`/`-O2`，也不应套用 `ghc-flags.mk` 的 extreme profile；基线探针与改后探针应使用同一套参数，报告里注明"在 -O0 下测得"。

4.3.3 各族应一次性调用编译，不应并发起两个 GHC。

### 4.4 判读口径：内存问题与时间问题

4.4.1 内存问题与时间问题应分开写，不应把纯算法复杂度混进"内存结论"。

4.4.2 内存问题的形态包括：保留已死对象（arena/Map/列表钉住临时节点）、路径复制、装箱副本、大结构整块重建、无谓的 `IntMap` 插入/删除、把整个中间结果留在闭包里。

4.4.3 时间问题的形态包括：`init xs ++ [x]`、`++ [[x]]` 逐列重建导致的 O(n²)、重复遍历、重复格式化。

4.4.4 只优化内存的改动若同时顺带改了复杂度，应明确标注"顺带的时间收益"，不应算进内存账。

### 4.5 交付文档结构

4.5.1 各族交付物为 `docs\MEMORY_<族>.md`（中文，Markdown，CRLF 无 BOM），应包含下列固定章节，缺一节视为未完成：

1) `## 结论摘要`：3~5 行，写明查了什么、改了什么、收益多少、风险多大。
2) `## 族结构地图`：表，列为模块 → 职责 → 节点/临时结构存在哪（`STRef`? `IntMap`? 列表? 元组?）。
3) `## 发现的内存问题`：表，列为 `文件:行` → 结构 → 为什么钉住死对象 → 可修/不可修 → 预估量级。
4) `## 已实施的改动`：逐处写明改前/改后要点与一行"为什么语义等价"的论证；没改代码就写"无（见族报告「发现的内存问题」一节，全部为不可修/提案）"。
5) `## 正确性证据`：原样贴 `cases/ok/mismatch` 汇总行、完整命令与报告文件路径。
6) `## 内存证据`：表，列为用例 → 改前 bytes allocated → 改后 → 变化% → 改前/改后 max residency → 耗时。
7) `## 未做项与提案`：尤其写明需要动共享底座的提案（具体改法与预期收益，不落笔）。
8) `## 时间问题（不计入内存结论）`：若有，逐条列出。
9) `## 非法输入说明`：以斜体标注哪些用例是非法的、为什么保持不修。

4.5.2 每个数字都应能追到一条命令；不应估算，测不出来就写"未测"并说明原因。

4.5.3 若结论为"该族没有可优化点"，发现的内存问题一节仍应给出查过哪些结构、为何安全；不应为了凑数改代码。

## 5 验证

### 5.1 逐例二进制差分

5.1.1 仓库已备好 `.bench\diff_fam.py`：同一 stdin 分别喂基线与新探针，比较 (退出码, stdout 原始字节, stderr 原始字节)；"非法输入依旧崩溃"由此被自动保护。

5.1.2 差分命令如下：

```powershell
python .bench\diff_fam.py --base .bench\probeBase<族>.exe --new .bench\probe<族>.exe `
  --ids "<第 2 节的该族 id 全集，逗号分隔>" --corpus test\corpus\<语料> `
  --terms 0,1,2,3 --modes fs,alter --params 0 --workers 4 --out .bench\report<族>.txt
```

5.1.3 `--params` 取值：M1ynss 用 `0,1,2,25,26`；其余族用 `0`。

5.1.4 输出末行形如 `family cases=NNN ok=NNN mismatch=0`。`mismatch` 应为 0；报告里应原样贴这个汇总行，并留存 `.bench\report<族>.txt`。

5.1.5 报告应给出三个数：`cases`（总数）、`ok`、`mismatch`。

5.1.6 若新增了插桩探针（`app\Probe<族>Stats.hs`），验收仍只使用 `app\Probe<族>.hs` 这一条链路，插桩不应影响它。

### 5.2 内存测量

5.2.1 `GHC.Stats.allocated_bytes` 在 GHC 9.14 恒为 1216，不可用，不应使用。

5.2.2 逐例 `performGC` 会把 GC time 抬到秒级，属测量假象，不应使用。

5.2.3 唯一可信手段为 `+RTS -s` 输出的 "bytes allocated in the heap" 与 "maximum residency"；代表性用例各跑 3 次取中位数，报绝对值与百分比。

5.2.4 若需统计"存活节点/输出项"（样板用过的方式），可参考 `.bench\NodeXy.hs`、`.bench\ScaleXy.hs` 的写法，新建自己的文件，用 `-outputdir .bench\obj<族>Stats` 编译。

5.2.5 缩放实验允许自造长输入（如把语料里的片段重复拼长），但正确性验收只认官方语料。

## 6 记录

### 6.1 基线探针清单

表 1 列示 14 个族的基线探针与 id 数。

| 族 | 基线探针 | id 数 |
|---|---|---|
| Aw2mn | `.bench\probeBaseAw2mn.exe` | 4 |
| Bmlike | `.bench\probeBaseBmlike.exe` | 9 |
| Bms | `.bench\probeBaseBms.exe` | 11 |
| Dbms | `.bench\probeBaseDbms.exe` | 15 |
| Den | `.bench\probeBaseDen.exe` | 3 |
| Gms | `.bench\probeBaseGms.exe` | 17 |
| M1ynss | `.bench\probeBaseM1ynss.exe` | 8 |
| Mn | `.bench\probeBaseMn.exe` | 11 |
| Mrss | `.bench\probeBaseMrss.exe` | 4 |
| Ton | `.bench\probeBaseTon.exe` | 9 |
| Tree | `.bench\probeBaseTree.exe` | 5 |
| Upmn | `.bench\probeBaseUpmn.exe` | 4 |
| Xy | `.bench\probeBaseXy.exe` | 3 |
| Yseq | `.bench\probeBaseYseq.exe` | 2 |

### 6.2 id 全集

各族 id 全集如下，应全部使用，不应挑选：

- Aw2mn：`a-omega2-mn-2,weak-a-omega2-mn-2,a-omega2-mn-3,weak-a-omega2-mn-3`
- Bmlike：`bsm,bhm,1-bm-bhm,2-bm-bhm,3-bm-bhm,cms,dsm,blm,wmm`
- Bms：`bms-v1,bms-v2,bms-v21,bms-v22,bms-v23,bms-v3,bms-v31,bms-v32,bms-v33,bms-v4,upms`
- Dbms：`up1dbms,s1dbms,s2dbms,up2dbms-v1,up2dbms-v1b-plus,up2dbms-v1c,up2dbms-v2,s-omega-dbms,s-omega-dbms-v2,s-omega-dbms-v3,s-omega-p1-dbms,s-omega2-dbms,s-omega-square-dbms,ts-2-dbms,ts-omega-dbms`
- Den：`den1,blp,iblp`
- Gms：`gms-gbms-omega-p,gms-gbms-pqss,gms-gbms-qss,gms-gbms-full,gms-gbms-weird,gms-upms-omega-p,gms-upms-pqss,gms-upms-qss,gms-upms-full,gms-upms-weird,gms-lpms2-omega-p,gms-lpms2-pqss,gms-lpms2-qss,gms-lpms2-full,gms-lpms2-weird,lpms,lptss`
- M1ynss：`-1y-(n+1)ss,t--1y-(n+1)ss,abs-bm1ynss,rel-bm1ynss,bt1ynss,bt2ynss,bt3ynss,btlynss`
- Mn：`e0mn,strong-e0mn,omega-mn,1-mn,2-mn,3-mn,pcf-omega-mn,t-omega-mn,s-omega2-mn,sa-omega2-mn,s-omega-pow-omega-mn`
- Mrss：`mrss121,omega-y-sequence,omega-y-medium,omega-y-strong`
- Ton：`ton-m,ton-i,ton-dr,ton-drc,ton-drp,ton-drpc,ton-ibp,ton-mc,ton-mpc`
- Tree：`tbm,tupms,btbm,btbm-weak,bbm`
- Upmn：`up1mn,up2mn-v1a,up2mn-v1b,up2mn-v1b-plus`
- Xy：`xy-v1,xy-v2,xy-v3`
- Yseq：`epsilon-y,g-y`

### 6.3 补充语料

- Mrss → `mrss.txt` + `mrss_seq.txt`
- Yseq → `base_seq.txt` + `mrss_seq.txt`
- Xy → `xy3.txt`

### 6.4 已完成样板（xy-v3）

6.4.1 `Xy` 族的 `xy-v3` 已修完并通过验证，作为本轮样板，不应回退。改造内容如下：

a）把 arena 从 `STRef s (IntMap V3)` 换成可增长槽位数组 `STArray s Int V3` + 水位 `wNext`。

b）新增 `markArena` / `releaseTo`，在两处回退临时节点（`expand_impl` 画山前、`expandDimensionSequnece` 取 s 后）。

c）删掉死字段 `vOffset` 与 `offsets` 构造。

6.4.2 效果：5999 例语料快照逐字节一致；节点数 3.00→2.00 每输出项（4806→3204 @n=400/term3）；堆分配 96.26MB→73.35MB（−24%）。

6.4.3 仍未解决：`[[Int]]` 矩阵（`drawMountain`/`copyElement`/`copyCloumn`/`expandDimensionSequnece` 用 `init xs ++ [last xs ++ [eid]]`、`++ [[]]`、`++ [[first]]` 逐列重建 → O(n²)），n=800/term3 仍 1.4s。该问题属时间问题，不是内存问题，报告里应分开写。
