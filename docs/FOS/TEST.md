# FOS 冒烟记录

## 1 命令

Unix（完整入口）：

```sh
ghc -O1 -isrc -iapp -outputdir .build -o .build/expander2-hs app/Main.hs
python3 docs/FOS/smoke.py
```

Windows 原生 GHC 见第 6 节；FOS 模块不带平台依赖，CLI-only 入口的结果与完整入口一致。

## 2 结果

- 语料：`test/corpus/fos_ordseq.txt`（26 条）+ `test/corpus/fos_bfos_l1.txt`（21 条）+ `test/corpus/fos_812_l1.txt`（22 条）+ `test/corpus/fos_812_preview.txt`（12 条 × 8 个 `pv812-*` id）+ `test/corpus/fos_preview2.txt`（6 条 × 14 个行引擎读法 id）+ `test/corpus/fos_ppmpn.txt`（3 条 × 4 个 `pv-ppmpn-*` id）。
- 每条跑 `--term 1,2,3`。
- 合计 1071 例，失败 0。

最后一行：

```
cases=1071 fail=0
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

表 3 fos812-l1（一阶片段，域与 bfos-l1 相同）。

| 输入 | term | 输出 | 说明 |
|---|---|---|---|
| `(0,1,2)` | 2 | `(0,1,1)` | 2.4.3 后继 + 3.2 坏部复制 |
| `(0,1,2,2)` | 2 | `(0,1,2,1,2)` | 与 bfos-l1 一致 |
| `(1,2)` | 2 | `(1,1)` | 坏根 0，坏部 `[1]` |
| `(0,(0,1))` | 2 | `ERR:FOS812 仅实现一阶片段（输入含嵌套项）` | 边界 |

表 4 [Preview] 双读法分歧样例（term=2；完整近似清单见 `OPEN.md` 1.7）。

| 输入 | 读法 A | 读法 B |
|---|---|---|
| `(1,2)` | `pv812-pad-off` → ERR（第0行） | `pv812-pad-on` → `((1),(1))` |
| `(1,(1,(1)))` | `pv812-one-struct` → ERR（第0行） | `pv812-one-value` → `(1,1)` |
| `(1,(1,2),(1,2,2))` | `pv812-root-direct` → ERR（第0行） | `pv812-root-proj` → `(1,(1,2),(1,2))` |
| `(1,(1,2,2))` | `pv812-ps-strict` → ERR（第0行） | `pv812-ps-loose` → ERR（第1行，次序列后停滞） |

## 4 未验证项

4.1 `bfos-l1` 与完整 bFOS 的等价性只到一阶片段；二阶以上的次序列/顶序列/重合加法未实现，见 `OPEN.md` B-1..B-5。

4.2 `fos812-l1` 只覆盖 2.0 §7 的一阶退化；2.2/2.3 余项、2.5 次序列、3.3 重合加法未接入，完整 812 的四处语义冲突见 `OPEN.md` 1.5.3。

4.2.1 `pv812-*` 是 [Preview] 假设版：行引擎带明示近似（无余项、后继/返回近似），输出只用于读法比较，**不是**对原文数值例的验收；近似清单见 `OPEN.md` 1.7。

4.3 `fos-ordseq` 的自然数简写（`n` 与 `(0,1,...,n-1)` 的互换）未做；输入中的自然数按原子处理。

4.4 无 C++ 预言机，未做逐字节差分。

## 5 组件级断言

5.1 `test/fos_unit.hs` 覆盖不能从 CLI 直接调用的组件：

```sh
ghc -O0 -isrc -outputdir .build-fos-unit -o .build-fos-unit/fos-unit.exe test/fos_unit.hs
.build-fos-unit/fos-unit.exe
```

5.2 结果：`subsequence1/fos1-p5`、`coincide/*`、`coincide812/append-all`、`nested/*`、`fos812-l1/*`、`preview/*`、`pv729/*`、`pv910-vs-911/*`、`ppmpn/*`、`pv812/z4-*`、`pv812/z7-*`、`pv812/z8-*`（双读法分歧断言）共 42 项，全过。

5.3 `subsequence1` 的验收例是 fos1 p5 的七项序列，输出与原文逐字符一致；它是 bFOS 的一阶组件，不是完整 bFOS 展开。

5.4 `Nested.hs` 的断言只验实现行为，不把 `seqLevel` 的近似当规范结论：2.0 §7.2 1.1 的“末内项直到 1”仍有 OPEN 1.5.3 ③④ 两层歧义。

## 6 Windows 原生 GHC 的验证方式

`app/Main.hs` 经 `OmegaY.Repl` 拉入 `OmegaY.Tui.Term`，后者 `import System.Posix.IO`，Windows 原生 GHC 没有 `unix` 包，完整入口无法链接。FOS 验证改用 CLI-only 临时入口：

```powershell
# cli_only_main.hs 只有三行：getArgs >>= cliMain
ghc -O1 -isrc -iapp -outputdir .build-cli -o .build-cli/expander2-hs.exe <cli_only_main.hs>
python docs\FOS\smoke.py --bin .build-cli\expander2-hs.exe
```

`OmegaY.Tui` 自身用临时 `System.Posix` 桩做过 `-fno-code` 类型检查（2026-12-04，通过；仅剩两处既有的 `-Woverlapping-patterns` 警告）。
