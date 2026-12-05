# FOS 族

## 1 这是什么

本目录是 `expander2-hs` 的 `FOS` 族实现与资料整理。FOS（Fundamental Ordinal Sequence，基本序数序列）是 googology 中的一类序数记号；本族按上传的三份文档逐条抽取规则，再落成 Haskell。

当前已接线的 id 有三条规范片段 + 八条 `[Preview]` 假设版：

| id | 显示名 | 覆盖范围 |
|---|---|---|
| `fos-ordseq` | FOS 序数序列内核 | fos1.pdf 第 3 页四条展开规则；输入必须是“序列项”，自然数按原子处理 |
| `bfos-l1` | bFOS 一阶片段 | fos2.pdf 第 6–7 页 / fos1.pdf 第 3–5 页的坏根复制；只接受一阶自然数序列，嵌套项明确报错 |
| `fos812-l1` | FOS812 一阶片段 | FOS 2.0 §7 的 1.1–1.3、2.1、2.4.3、3.2 在一阶退化下的展开；域与 `bfos-l1` 相同，嵌套项明确报错 |
| `pv812-ps-strict` / `pv812-ps-loose` | [Preview]812 次序列严格/宽松 | OPEN 1.5.3 ① 的两种读法 |
| `pv812-one-struct` / `pv812-one-value` | [Preview]812 末内项结构1/值1 | OPEN 1.5.3 ③ 的两种读法 |
| `pv812-root-direct` / `pv812-root-proj` | [Preview]812 根集同层/投影 | OPEN 1.5.3 ② 的两种读法 |
| `pv812-pad-off` / `pv812-pad-on` | [Preview]812 不补齐/自然数补齐 | OPEN 1.5.3 ④ 的两种读法 |
| `pv729-find-first` / `pv729-find-skip` | [Preview]729 可找元素含/不含首位 | OPEN Z-6 的两种读法 |
| `pv729rev` / `pv729rev-ps-loose` | [Preview]729 阉割版（±次序列宽松） | 2.0 §6 |
| `pv812-basis-value` / `pv812-basis-shape` | [Preview]812 最小内项按值/按形状 | OPEN Z-3b |
| `pv812-ret-sub` / `pv812-ret-plain` | [Preview]812 返回带次序列/纯最大重合 | OPEN Z-8 |
| `pv910` / `pv910-root-proj` / `pv910-basis-shape` | [Preview]910 基线/根集投影/形状基准 | 2.0 §8 |
| `pv911` / `pv911-ns-off` / `pv911-basis-shape` | [Preview]911 基线/关 nₛ 左腿/形状基准 | 2.0 §9 |
| `pv-ppmpn-0209` / `pv-ppmpn-0312` / `pv-ppmpn-col0` / `pv-ppmpn-leg-max` | [Preview]pPMPN 坐标模型（末列展开） | 2.0 §11–12；OPEN Q-1 |
| `pv812-rem-map0` / `pv812-rem-map1` | [Preview]812 整链余项：映射项序号 0 起 / 1 起 | 2.0 §7.2–7.4；OPEN Z-4 |
| `pv812-rem-drop-del` / `pv812-rem-drop-zero` | [Preview]812 整链余项：“去掉末内项”删除 / 置 0 | 2.0 §7.4 3.1②；OPEN Z-7 |
| `pv812-rem-ret1` / `pv812-rem-retmax` | [Preview]812 整链余项：舍弃只删 1 项 / 删尽可能多 | 2.0 §7.4 3.3③；OPEN Z-8 |
| `pv812-remdump-map0` / `pv812-remdump-map1` | [Preview]812 余项诊断：映射项序号 0 起 / 1 起 | OPEN Z-4 |
| `pv812-remdump-drop-del` / `pv812-remdump-drop-zero` | [Preview]812 余项诊断：去掉末内项删除 / 置 0 | OPEN Z-7 |
| `pv812-remdump-ret1` / `pv812-remdump-retmax` | [Preview]812 余项诊断：舍弃只删 1 项 / 删尽可能多 | OPEN Z-8 |

`[Preview]` 记号是**假设版**：共享行引擎的明示近似（无余项、后继/返回近似，见 `OPEN.md` 1.7），只用于让作者比较两种读法的输出，不是规范实现。

`FOSnn`、`zFOS`、`FOS729`、`FOS729 rev`、完整 `FOS812`、`FOS910`、`FOS911`、`PAS`、`PPMPN` 的规则抽取与流程图已写在 `PLAN.md`、`OPEN.md`、`SPEC_FOS2.md` 与 `diagrams/`，但**尚未注册**：原文缺少可执行定义的点见 `OPEN.md`，按“不确定的不要猜”不落代码。

## 2 用法

```sh
printf '(0,1,0)' | .build/expander2-hs --id fos-ordseq --term 2
# (0,1)

printf '(0,1,2)' | .build/expander2-hs --id bfos-l1 --term 3
# (0,1,1,1)

printf '(0,(0,1))' | .build/expander2-hs --id bfos-l1 --term 2
# ERR:FOS bFOS 仅实现一阶片段（输入含嵌套项）

printf '(0,1,2,2)' | .build/expander2-hs --id fos812-l1 --term 2
# (0,1,2,1,2)

printf '(1,2)' | .build/expander2-hs --id pv812-pad-off --term 2
# ERR:[Preview] 表达式不合法：s 不存在且找不到预根（OPEN 1.5.3）（第0行）

printf '(1,2)' | .build/expander2-hs --id pv812-pad-on --term 2
# ((1),(1))
```

`--list` 可见三条规范 id 与八条 `[Preview]` id；其余 id 未注册，避免出现“能跑但语义不对”的空壳。

## 3 语法

纯 ASCII 嵌套序列：

```
term  = number | "(" [ term { "," term } ] ")"
expr  = term
```

`()` 是空序列；`(0,1,2)` 是三个自然数项；`(0,(0,1))` 是含嵌套项的序列。全角括号、全角逗号、负号一律解析失败。

完整对照见 `ASCII.md`。

## 4 文件

| 文件 | 内容 |
|---|---|
| `src/OmegaY/Fam/FOS/Syntax.hs` | AST、解析、打印、末数/阶数、结构比较 |
| `src/OmegaY/Fam/FOS/OrdSeq.hs` | fos1 p3 四条规则的展开内核 |
| `src/OmegaY/Fam/FOS/BFOS.hs` | bFOS 一阶片段 |
| `src/OmegaY/Fam/FOS/Nested.hs` | FOS 2.0 的嵌套项公共模型：阶/值/自然数按阶展开/父项/PS_k/次序列/根集 |
| `src/OmegaY/Fam/FOS/FOS812.hs` | FOS812 一阶片段 `fos812-l1` |
| `src/OmegaY/Fam/FOS/Preview.hs` | [Preview] 双读法假设版引擎与 8 个 `pv812-*` 记号 |
| `src/OmegaY/Fam/FOS/Family.hs` | 族注册列表 |
| `src/OmegaY/Registry.hs` | 追加 `fos-ordseq`、`bfos-l1`、`fos812-l1` 与 8 条 `pv812-*` id |
| `docs/FOS/PLAN.md` | 任务总表、11 个记号的清单与流程图（mermaid） |
| `docs/FOS/ASCII.md` | 纯 ASCII 记号规范 |
| `docs/FOS/OPEN.md` | 逐条未决点（编号 G/N/B/Z/P/Q） |
| `docs/FOS/SPEC_7XX.md` | FOS729/812/910/911 的规则抽取与版本差异表 |
| `docs/FOS/SPEC_FOS2.md` | 《FOS 2.0》全量规则抽取（补回 OMML 公式，第一手依据） |
| `docs/FOS/diagrams/*.svg` | 5 张流程图（FOSnn / bFOS / 7xx–9xx / PAS / PPMPN） |
| `test/corpus/fos_ordseq.txt` | ordseq 语料 |
| `test/corpus/fos_bfos_l1.txt` | bFOS 一阶语料 |
| `test/corpus/fos_812_l1.txt` | FOS812 一阶语料（含嵌套拒绝样例） |
| `test/corpus/fos_812_preview.txt` | [Preview] 双读法语料（12 条，8 个 id 共用） |

## 5 验证

5.1 构建（本机 GHC 9.14.1）：

```sh
ghc -O1 -isrc -iapp -outputdir .build -o .build/expander2-hs app/Main.hs
```

`app/Main.hs` 会经 `OmegaY.Repl` 拉入 `OmegaY.Tui.Term`，该模块依赖 `System.Posix`，Windows 原生 GHC 无法链接。Windows 上做 FOS 验证时改用只含 CLI 的临时入口（见 `TEST.md` 第 6 节），FOS 模块本身与平台无关。

5.2 冒烟：

```sh
python3 docs/FOS/smoke.py
```

5.3 结果记录见 `TEST.md`。没有 C++ 预言机，因此不做逐字节差分；以“规则回指 + 文章示例 + 结构不变量”验收：

- `fos-ordseq`：fos1 p3 规则 2/3/4 的示例，含 `(0,ω·3,ω·2+1)[4]`；
- `bfos-l1`：后继 `(0,1) → (0)`；极限 `(0,1,2)[n] → (0,1,1,...,1)`；嵌套输入报错；
- `fos812-l1`：与 `bfos-l1` 同域同结果（一阶退化），另验证 `(1,2)[n] → n 个 1`、嵌套输入报错。

5.4 一阶次序列 `subsequence1` 已按 fos2 p6 的 `(m,A,m+1,B) → (m+1,B)` 实现，并复现 fos1 p5 的七项示例：

```text
(0,(0,1),(0,1,2),(0,1,2,2),(0,1,2,2,1),(0,1,2,2,1,2),(0,1,2,2,1,2,2))
-> ((1),(1,2),(1,2,2),(1),(1,2),(1,2,2))
```

该函数仍只是组件，未注册 id：bFOS 的“取次序列后如何提升回原阶”没有定义，不能单独构成展开。

5.5 限制：`fos-ordseq` 把自然数当原子，未实现 fos1 p3 的自然数简写 `n = (0,1,...,n-1)`（`OPEN.md` G-3）。具体后果是：当末项是自然数原子 `n>0` 时，规则 4 的 `b[x]` 在原文里没有定义（`n` 不是序列），本实现按“原子原样返回”处理，因此 `(0,1)`、`(0,1,2)` 这类以自然数结尾的表达式不会单步下降。只有末项是“以 0 结尾的序列”（规则 2/3）或以非零序列结尾（规则 4 递归）时才在规则 1–4 的完整语义内。`TEST.md` 中相关行是“原子语义”的记录，不是对文章数值例的验收。

5.6 组件级断言：`test/fos_unit.hs`（`subsequence1`、重合加法、`Nested` 组件、`fos812-l1`、`preview/*` 读法分歧）、`pv729/*`、`pv910-vs-911/*`、`ppmpn/*` 读法分歧，当前 42 项，命令见 `TEST.md` 第 5 节。

## 6 下一步

6.1 `FOS 2.0` 已补回 812/910/911 的公式，但仍有四处语义冲突（`OPEN.md` 1.5.3）：PS_k 可做性与 `(1,(1,2))`、根集的跨层“属于”、末内项“是 1”的层次、自然数简写的补齐。解决这四条才能做完整 812/910/911。

6.2 在解决前，可以继续做的无争议工作：

- 把 `fos-ordseq` 的自然数简写层补上（`n ↔ (0,1,...,n-1)` 的双向转换与标准化）；
- 用 `Nested.hs` 的 PS_k / 次序列组件，为完整 `FOS812` 写只读的规范草案与中间行样例（不注册 id）；
- 把 5 张流程图细化为逐 id 的 11 张图，并把 §4/§5 的旧 PDF 页码换成 `SPEC_FOS2.md` 的节号。
