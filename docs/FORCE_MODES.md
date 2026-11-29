# FORCE_MODES —— WHNF / spine / NF 三档强制求值的实测

> 口径：同一份结果 @Either String String@，只改“强制到哪一层”。
> **Whnf** = `evaluate v`（GHC 默认深度，只到外层构造器）；
> **Spine** = 强制整条输出串的 cons 骨架；
> **Nf** = `rnf v`（每个 Char 都算完，真正不可再归约）。
> 分配量取 RTS 自己的 `bytes allocated in the heap`（本机 GHC 9.14.1 的
> `GHC.Stats.getRTSStats` 全零，故不走 API）。单次运行，`-O1`，语料为
> `test/corpus/*.txt`，term 1..3（个别族 1..2）。

## 结论

1. **NF 相对 spine 基本是零增量**：全部 9 个族里 `NF − spine` 都在 ±0.5% 内。
   原因是输出是 `[Char]`/`[Int]`，构造一个 cons 时 head 已经被同一个表达式算出来了，
   强制骨架等于把元素一起算完；`rnf` 再走一遍只剩已求值的 cons，没有可归约的红元。
2. **真正的落差全部在 WHNF → spine 这一段**：WHNF 状态下整条输出串还是一个 thunk，
   实际分配只做了 1%–89%，中位数约一半。
3. 因此在这个项目里，“把代码归约到不可再归约”与“强制到骨架”是**同一件事**；
   `deepseq` 不会比 `length` 多削掉任何东西，只会多一次遍历。

## 实测（-O1，term 1..2/1..3）

| 族 | id | cases | cells | WHNF | spine | NF | NF 相对 WHNF | NF 相对 spine |
|---|---|---|---|---|---|---|---|---|
| Bms | bms-v4 | 592 | 7375 | 10.82 MB | 48.82 MB | 48.81 MB | −77.8% | −0.01% |
| Dbms | ts-omega-dbms | 344 | 7658 | 5.35 MB | 9.11 MB | 9.12 MB | −41.4% | +0.08% |
| Den | den1 | 360 | 16145 | 5.34 MB | 11.56 MB | 11.53 MB | −53.7% | −0.2% |
| Gms | gms-gbms-full | 134 | 2189 | 2.23 MB | 158.30 MB | 158.28 MB | −98.6% | −0.01% |
| M1ynss | bt1ynss | 74 | 1332 | 1.26 MB | 1.43 MB | 1.42 MB | −11.2% | −0.5% |
| Mrss | mrss121 | 36 | 186 | 0.74 MB | 0.96 MB | 0.96 MB | −23.5% | +0.02% |
| Ton | ton-m | 81 | 2303 | 1.29 MB | 4.01 MB | 4.01 MB | −67.8% | −0.03% |
| Tree | btbm | 624 | 11063 | 8.07 MB | 11.64 MB | 11.64 MB | −30.7% | −0.05% |
| Upmn | up2mn-v1a | 298 | 6243 | 4.49 MB | 13.97 MB | 13.96 MB | −67.9% | −0.07% |

「NF 相对 WHNF」= (WHNF − NF)/NF，即 WHNF 状态下**还没做**的那部分工作量。

同一族在 `-O0` 下（强制的分界线没有移动，只是绝对量翻倍）：

| 族 | WHNF | spine | NF | NF 相对 WHNF | NF 相对 spine |
|---|---|---|---|---|---|
| Bms | 13.50 MB | 114.90 MB | 114.99 MB | −88.3% | +0.08% |
| Den | 4.83 MB | 13.16 MB | 13.19 MB | −63.4% | +0.2% |
| Ton | 1.22 MB | 4.28 MB | 4.29 MB | −71.8% | +0.15% |

## 一个反直觉的点：WHNF 不是“什么都不做”

`Fs` 模式在返回前要走 `nTruncate`（MrSS 解析后 `init`），序列型还要判 `length res0 > 1`，
这些都在构造 `Either` 之前/期间把骨架压掉了一部分。所以 WHNF 档的分配不是 0，
而是覆盖了 NF 的 11%（`m1ynss`，结果极短、计算本来就少）到 99%（`gms`，
docstring 长、真正计算全在元素里）。

另有 6 条 `tree` 用例在 WHNF 档“成功”、在 spine 档抛 `Prelude.!!: index too large`：
错误本来藏在元素 thunk 里，骨架一压就露出来——这正好是 WHNF 会掩盖错误的例子。

## 顺带测的：全库 `-XStrict`（等价于处处 NF）

同样的 NF 档，编译时加 `-XStrict`：

| 族 | 常规 NF | `-XStrict` NF | 变化 |
|---|---|---|---|
| Bms | 48.81 MB | 80.96 MB | **+66%**（更差） |
| Ton | 4.01 MB | 2.37 MB | −41% |
| Den | 11.53 MB | 3.70 MB（ok 122/240，语义已变） | 不可比 |

全 Strict 会把本来只算一次、或根本用不到的中途矩阵提前物化，Bms 这种“每格重算全矩阵”的族直接翻车；
Den 有一半用例直接抛异常。结论：不能拿 NF 当默认策略，只能对已经证明“必然被读”的中途结构做点状严格化。

## 复现

```powershell
cd expander2-hs
ghc -O1 -isrc -iapp -outputdir .build-force -o .build-force\force-modes.exe bench\ForceModes.hs
.\.build-force\force-modes.exe whnf  test\corpus\bms.txt bms-v4 1,2 +RTS -s
.\.build-force\force-modes.exe spine test\corpus\bms.txt bms-v4 1,2 +RTS -s
.\.build-force\force-modes.exe nf    test\corpus\bms.txt bms-v4 1,2 +RTS -s
```

读输出末尾的 `mode=... cases=... cells=...` 与 `bytes allocated in the heap`。

## 局限

- 单次运行、无重复取样，MB 级数字的抖动约 ±1%，不影响“NF ≈ spine”的判断；
- `gms` / `ton` 这类族不同 term 之间量差很大，表里是整族合计，不是单例；
- `aw2mn` / `a-omega2-mn-2`、`omega-y-sequence` 在 term ≥2 时会跑到分钟级，本轮没纳入。
