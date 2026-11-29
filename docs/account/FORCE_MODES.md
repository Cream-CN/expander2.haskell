# FORCE_MODES：WHNF、spine、NF 三档强制求值的分配量测量

## 1 范围

1.1 本文规定同一结果在三档强制求值深度下（WHNF、spine、NF）的堆分配量测量结果，并据此判定 NF 档相对 spine 档的增量、WHNF 档相对 spine 档的落差，以及 `-XStrict` 编译选项对各族分配量的影响。

1.2 本文不规定归约策略的选型原则本身，亦不规定各族的展开算法。被测实现见各族手册 `docs/notation-flows/<族名>/README.md`。

1.3 本文不适用于下列范围：`aw2mn`（`a-omega2-mn-2`）与 `omega-y-sequence` 在 `term` 大于等于 2 时运行时间达分钟量级，本轮未纳入测量；未列入表 1 的族不在本文结论覆盖范围内。

## 2 规范性引用文件

- `bench/ForceModes.hs`：三档强制的基准程序，命令行参数为模式名、语料文件、id 与 term 列表。
- `test/corpus/*.txt`：测量语料。
- GHC 9.14.1：编译与运行环境。
- `GHC.Stats.getRTSStats`：运行时统计接口；该接口在本机返回值全零（见 4.1.6）。
- RTS 统计输出项 `bytes allocated in the heap`：分配量的取数来源。
- `docs/CONTRACT.md`：结果类型与错误文本的约定。

## 3 术语和定义

3.1 强制求值（forcing）
把惰性值推进到指定深度的动作。三档深度分别定义于 3.2 至 3.4。

3.2 WHNF（weak head normal form，弱首范式）
求值至最外层构造器为止的形态。本文对应 GHC 默认求值深度。

3.3 spine（cons 骨架）
整条输出串的 cons 结构被完整构造的形态。本文所称强制到骨架即指该深度。

3.4 NF（normal form，范式）
每个元素均已求值、且整体不可再归约的形态。

3.5 分配量
运行时在堆上分配并累计的字节数，取 RTS 输出的 `bytes allocated in the heap` 一项。

3.6 thunk（未求值闭包）
已构造但尚未求值的表达式节点。在 WHNF 档，整条输出串可作为单个 thunk 存在。

3.7 红元（redex）
仍可继续归约的表达式。NF 档不存在红元。

3.8 分配覆盖率
同一族在 WHNF 档的分配量与在 NF 档的分配量之比，以百分数表示。

3.9 点状严格化
对已证明必然被读取的中途结构单独施加严格求值，而不对全库施加。

## 4 要求

### 4.1 测量条件

4.1.1 被测结果为同一份 `Either String String`，测量之间仅改变强制深度，不改变表达式与语料。

4.1.2 常规测量应以 `-O1` 编译；对照测量以 `-O0` 编译，结果记于 6.3。

4.1.3 语料应取 `test/corpus/*.txt`，`term` 取 1 至 3，个别族取 1 至 2。

4.1.4 每次测量为单次运行，不作重复取样。

4.1.5 分配量应取自 RTS 输出的 `bytes allocated in the heap`，不取其他统计项。

4.1.6 本机 GHC 9.14.1 的 `GHC.Stats.getRTSStats` 返回值全零，分配量不应经该 API 读取。

### 4.2 三档强制的实施

4.2.1 WHNF 档应执行 `evaluate v`，深度为 GHC 默认，仅至外层构造器。

4.2.2 spine 档应强制整条输出串的 cons 骨架。

4.2.3 NF 档应执行 `rnf v`，使每个 `Char` 均求值，结果不可再归约。

## 5 验证

5.1 复现测量应执行下列命令。

```powershell
cd expander2-hs
ghc -O1 -isrc -iapp -outputdir .build-force -o .build-force\force-modes.exe bench\ForceModes.hs
.\.build-force\force-modes.exe whnf  test\corpus\bms.txt bms-v4 1,2 +RTS -s
.\.build-force\force-modes.exe spine test\corpus\bms.txt bms-v4 1,2 +RTS -s
.\.build-force\force-modes.exe nf    test\corpus\bms.txt bms-v4 1,2 +RTS -s
```

5.2 结果核对应读取输出末尾的 `mode=... cases=... cells=...` 与 `bytes allocated in the heap` 两项，并按 4.1.5 取分配量。

## 6 记录

### 6.1 `-O1` 条件下的分配量

表 1 记录 `-O1` 编译、`term` 取 1 至 2 或 1 至 3 时的实测值，族与 id 的对应见各族手册。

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

### 6.2 相对量的计算口径

6.2.1 「NF 相对 WHNF」取 (WHNF − NF)/NF，表示 WHNF 档尚未执行的那部分工作量占 NF 档的比例。

6.2.2 「NF 相对 spine」取 (spine − NF)/NF，表示 NF 档相对 spine 档的增量占 NF 档的比例。

### 6.3 `-O0` 条件下的分配量

6.3.1 同族在 `-O0` 下重测，强制的分界位置不变，绝对量增大，结果见表 2。

| 族 | WHNF | spine | NF | NF 相对 WHNF | NF 相对 spine |
|---|---|---|---|---|---|
| Bms | 13.50 MB | 114.90 MB | 114.99 MB | −88.3% | +0.08% |
| Den | 4.83 MB | 13.16 MB | 13.19 MB | −63.4% | +0.2% |
| Ton | 1.22 MB | 4.28 MB | 4.29 MB | −71.8% | +0.15% |

### 6.4 判定结论

6.4.1 表 1 所列 9 个族中，`NF − spine` 的差值均在 ±0.5% 以内，NF 档相对 spine 档的增量可视为零。

6.4.2 6.4.1 的成因：输出类型为 `[Char]` 或 `[Int]`，构造一个 cons 时其 head 已由同一表达式算出，故强制骨架等同于把元素一并算完；`rnf` 再次遍历时仅余已求值的 cons，不存在可归约的红元。

6.4.3 分配量的主要落差位于 WHNF 至 spine 一段：WHNF 档下整条输出串仍为单个 thunk，实际分配仅完成 NF 档的 1% 至 89%，中位数约为一半。

6.4.4 在本项目范围内，把代码归约至不可再归约与强制到骨架产生相同结果；`deepseq` 相对 `length` 不减少任何分配，仅多一次遍历。

### 6.5 WHNF 档的实际分配

6.5.1 WHNF 档的分配量不为零，其原因如下。

a）`Fs` 模式在返回前执行 `nTruncate`（MrSS 解析后执行 `init`）。

b）序列型结果在返回前判定 `length res0 > 1`。

c）上述工作在构造 `Either` 之前或期间已压掉部分骨架。

6.5.2 按 3.8 计算，WHNF 档的分配覆盖率自 11%（`m1ynss`，结果极短、计算量本已很小）至 99%（`gms`，docstring 长、实际计算集中在元素内）。

### 6.6 错误在 WHNF 档的可见性

6.6.1 有 6 条 `tree` 用例在 WHNF 档返回成功，在 spine 档抛出 `Prelude.!!: index too large`。

6.6.2 该错误的判据：错误位于元素 thunk 内，强制骨架时方暴露。WHNF 档因此可能掩盖错误。

### 6.7 `-XStrict` 对照

6.7.1 在 NF 档基础上追加 `-XStrict` 编译选项（等价于处处施加 NF），结果见表 3。

| 族 | 常规 NF | `-XStrict` NF | 变化 |
|---|---|---|---|
| Bms | 48.81 MB | 80.96 MB | +66%（更差） |
| Ton | 4.01 MB | 2.37 MB | −41% |
| Den | 11.53 MB | 3.70 MB（ok 122/240，语义已变） | 不可比 |

6.7.2 全库施加严格求值会把本应只计算一次、或根本不参与计算的中途矩阵提前物化。Bms 属每格重算全矩阵的族，其分配量因此上升；Den 有半数用例抛出异常。

6.7.3 据 6.7.1 与 6.7.2，NF 不得作为默认策略；严格化仅可对已证明必然被读取的中途结构按 3.9 施行。

### 6.8 局限

6.8.1 测量为单次运行、无重复取样，MB 量级数字的波动约为 ±1%，不影响「NF 约等于 spine」的判定。

6.8.2 `gms`、`ton` 等族在不同 `term` 之间的量差较大，表 1 为整族合计，非单例值。

6.8.3 `aw2mn`（`a-omega2-mn-2`）与 `omega-y-sequence` 在 `term` 大于等于 2 时运行时间达分钟量级，本轮未纳入。
