# FOS 族

## 1 这是什么

本目录是 `expander2-hs` 的 `FOS` 族实现与资料整理。FOS（Fundamental Ordinal Sequence，基本序数序列）是 googology 中的一类序数记号；本族按上传的三份文档逐条抽取规则，再落成 Haskell。

当前已接线的 id 只有两条：

| id | 显示名 | 覆盖范围 |
|---|---|---|
| `fos-ordseq` | FOS 序数序列内核 | fos1.pdf 第 3 页四条展开规则；输入必须是“序列项”，自然数按原子处理 |
| `bfos-l1` | bFOS 一阶片段 | fos2.pdf 第 6–7 页 / fos1.pdf 第 3–5 页的坏根复制；只接受一阶自然数序列，嵌套项明确报错 |

`FOSnn`、`zFOS`、`FOS729`、`FOS729 rev`、`FOS812`、`FOS910`、`FOS911`、`PAS`、`PPMPN` 的规则抽取与流程图已写在 `PLAN.md`、`OPEN.md` 与 `diagrams/`，但**尚未注册**：原文缺少可执行定义的点见 `OPEN.md`，按“不确定的不要猜”不落代码。

## 2 用法

```sh
printf '(0,1,0)' | .build/expander2-hs --id fos-ordseq --term 2
# (0,1)

printf '(0,1,2)' | .build/expander2-hs --id bfos-l1 --term 3
# (0,1,1,1)

printf '(0,(0,1))' | .build/expander2-hs --id bfos-l1 --term 2
# ERR:FOS bFOS 仅实现一阶片段（输入含嵌套项）
```

`--list` 可见两条 id；其余 id 未注册，避免出现“能跑但语义不对”的空壳。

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
| `src/OmegaY/Fam/FOS/Family.hs` | 族注册列表 |
| `src/OmegaY/Registry.hs` | 追加 `fos-ordseq`、`bfos-l1` 两条 id |
| `docs/FOS/PLAN.md` | 任务总表、11 个记号的清单与流程图（mermaid） |
| `docs/FOS/ASCII.md` | 纯 ASCII 记号规范 |
| `docs/FOS/OPEN.md` | 逐条未决点（编号 G/N/B/Z/P/Q） |
| `docs/FOS/SPEC_7XX.md` | FOS729/812/910/911 的规则抽取与版本差异表 |
| `docs/FOS/diagrams/*.svg` | 5 张流程图（FOSnn / bFOS / 7xx–9xx / PAS / PPMPN） |
| `test/corpus/fos_ordseq.txt` | ordseq 语料 |
| `test/corpus/fos_bfos_l1.txt` | bFOS 一阶语料 |

## 5 验证

5.1 构建（本机 GHC 9.14.1）：

```sh
ghc -O1 -isrc -iapp -outputdir .build -o .build/expander2-hs app/Main.hs
```

5.2 冒烟：

```sh
python3 docs/FOS/smoke.py
```

5.3 结果记录见 `TEST.md`。没有 C++ 预言机，因此不做逐字节差分；以“规则回指 + 文章示例 + 结构不变量”验收：

- `fos-ordseq`：fos1 p3 规则 2/3/4 的示例，含 `(0,ω·3,ω·2+1)[4]`；
- `bfos-l1`：后继 `(0,1) → (0)`；极限 `(0,1,2)[n] → (0,1,1,...,1)`；嵌套输入报错。

5.4 一阶次序列 `subsequence1` 已按 fos2 p6 的 `(m,A,m+1,B) → (m+1,B)` 实现，并复现 fos1 p5 的七项示例：

```text
(0,(0,1),(0,1,2),(0,1,2,2),(0,1,2,2,1),(0,1,2,2,1,2),(0,1,2,2,1,2,2))
-> ((1),(1,2),(1,2,2),(1),(1,2),(1,2,2))
```

该函数仍只是组件，未注册 id：bFOS 的“取次序列后如何提升回原阶”没有定义，不能单独构成展开。

5.5 限制：`fos-ordseq` 把自然数当原子，未实现 fos1 p3 的自然数简写 `n = (0,1,...,n-1)`（`OPEN.md` G-3）。具体后果是：当末项是自然数原子 `n>0` 时，规则 4 的 `b[x]` 在原文里没有定义（`n` 不是序列），本实现按“原子原样返回”处理，因此 `(0,1)`、`(0,1,2)` 这类以自然数结尾的表达式不会单步下降。只有末项是“以 0 结尾的序列”（规则 2/3）或以非零序列结尾（规则 4 递归）时才在规则 1–4 的完整语义内。`TEST.md` 中相关行是“原子语义”的记录，不是对文章数值例的验收。

5.6 组件级断言：`test/fos_unit.hs`（`subsequence1` 与重合加法），命令见 `TEST.md` 第 5 节。

## 6 下一步

6.1 需要作者/委托方提供 `OPEN.md` 第 9.2 条所列三类证据之一，才能继续 FOSnn / 729 / 812 / 910 / 911。

6.2 在拿到证据前，可以继续做的无争议工作：

- 把 `fos-ordseq` 的自然数简写层补上（`n ↔ (0,1,...,n-1)` 的双向转换与标准化）；
- 为 `bfos-l1` 补二阶次序列的**规范草案**（只写规则，不注册 id）；
- 把 5 张流程图细化为逐 id 的 11 张图。
