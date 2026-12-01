# FOS 冒烟记录

## 1 命令

```sh
ghc -O1 -isrc -iapp -outputdir .build -o .build/expander2-hs app/Main.hs
python3 docs/FOS/smoke.py
```

## 2 结果

- 语料：`test/corpus/fos_ordseq.txt`（26 条）+ `test/corpus/fos_bfos_l1.txt`（21 条）。
- 每条跑 `--term 1,2,3`。
- 合计 141 例，失败 0。

最后一行：

```
cases=141 fail=0
```

## 3 关键样例

表 1 ordseq（fos1 p3 规则）。

| 输入 | term | 输出 | 规则 |
|---|---|---|---|
| `(0)` | 1 | `()` | 规则 1/2 |
| `(0,1,0)` | 1 | `(0,1)` | 规则 2 |
| `(0,1,0,1,0)` | 4 | `(0,1,0,1)` | 规则 2 |
| `(0,(0,1,0,1,0,1),(0,1,0,1,0))` | 4 | `(0,(0,1,0,1,0,1),(0,1,0,1),0,...)` | 规则 3 |
| `(0,1,(0,1,2))` | 1 | 递归展开内层 | 规则 4 |

表 2 bfos-l1（一阶片段）。

| 输入 | term | 输出 | 说明 |
|---|---|---|---|
| `(0,1)` | 1 | `(0)` | 后继 |
| `(0,1,2)` | 3 | `(0,1,1,1)` | 坏根 1，坏部 `[1]` 复制 3 次 |
| `(0,1,2,2)` | 2 | `(0,1,2,1,2)` | 坏根 1，坏部 `[1,2]` 复制 2 次 |
| `(0,1,2,3)` | 2 | `(0,1,2,2)` | 坏根 2，坏部 `[2]` |
| `(0,(0,1))` | 2 | `ERR:FOS bFOS 仅实现一阶片段（输入含嵌套项）` | 边界 |

## 4 未验证项

4.1 `bfos-l1` 与完整 bFOS 的等价性只到一阶片段；二阶以上的次序列/顶序列/重合加法未实现，见 `OPEN.md` B-1..B-5。

4.2 `fos-ordseq` 的自然数简写（`n` 与 `(0,1,...,n-1)` 的互换）未做；输入中的自然数按原子处理。

4.3 无 C++ 预言机，未做逐字节差分。

## 5 组件级断言

5.1 `test/fos_unit.hs` 覆盖不能从 CLI 直接调用的组件：

```sh
GHC=~/.ghcup/tmp/ghcup-b68102725384ac49/ghc-9.14.1-x86_64-unknown-linux/bin/ghc
$GHC -O0 -isrc -outputdir .build-fos-unit -o .build-fos-unit/fos-unit test/fos_unit.hs \
  -L/tmp/libs -optl-Wl,-rpath,/tmp/libs
.build-fos-unit/fos-unit
```

5.2 结果：`subsequence1/fos1-p5`、`coincide/full-absorb`、`coincide/overlap`、`coincide/no-overlap`、`coincide/empty-left`、`coincide812/append-all` 全过。

5.3 `subsequence1` 的验收例是 fos1 p5 的七项序列，输出与原文逐字符一致；它是 bFOS 的一阶组件，不是完整 bFOS 展开。
