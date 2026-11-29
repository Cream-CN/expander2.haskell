# 覆盖核对表（119 个 id）

## 1 范围

1.1 本文记录注册表 119 个记号在各族手册中的书写覆盖情况，含按族汇总与逐 id 核对两表。

1.2 本文不规定记号的实现行为；记号的解析、展开与输出行为见各族手册。

1.3 本文由 `coverage.py` 现场生成，生成命令见 5.3。

## 2 规范性引用文件

- `src/OmegaY/Registry.hs`：id 顺序取自 `idOrder`。
- 各族 `Family.hs`：族归属取自其中出现的 id。
- 各族手册：「已写」列取手册里的 `### `id`` 小标题。
- `docs/notation-flows/coverage.py`：核对脚本。

## 3 术语和定义

3.1 id（记号）
由注册表登记、经 `--id` 选择的展开单元，标识串记为 id。

3.2 族归属
记号按其构造点所在模块归入的族，取自各族 `Family.hs`。

3.3 已写
该 id 在对应族手册中是否设有 `### `id`` 小节，取值 `OK` 或缺失标记。

3.4 覆盖
已写小节的 id 占注册表全部 id 的比例，按族与逐 id 两个口径核对。

## 4 要求

4.1 id 顺序应取 `src/OmegaY/Registry.hs` 的 `idOrder`；族归属应取各族 `Family.hs` 里出现的 id；「已写」列应取手册里的 `### `id`` 小标题。

## 5 记录

### 5.1 按族汇总

表 1 族 → id 数 → 手册文件。

| 族 | id 数 | 手册文件 |
|---|---|---|
| 00-small-families | 0 | `docs/notation-flows/00-small-families/README.md` |
| Aw2mn | 4 | `docs/notation-flows/Aw2mn/README.md` |
| Bmlike | 9 | `docs/notation-flows/Bmlike/README.md` |
| Bms | 11 | `docs/notation-flows/Bms/README.md` |
| Dbms | 15 | `docs/notation-flows/Dbms/README.md` |
| Den | 3 | `docs/notation-flows/Den/README.md` |
| G11242 | 5 | `docs/notation-flows/G11242/README.md` |
| Gms | 17 | `docs/notation-flows/Gms/README.md` |
| M1ynss | 8 | `docs/notation-flows/M1ynss/README.md` |
| Mn | 11 | `docs/notation-flows/Mn/README.md` |
| Mrss | 2 | `docs/notation-flows/Mrss/README.md` |
| SeqBasic | 9 | `docs/notation-flows/SeqBasic/README.md` |
| Ton | 9 | `docs/notation-flows/Ton/README.md` |
| Tree | 5 | `docs/notation-flows/Tree/README.md` |
| Upmn | 4 | `docs/notation-flows/Upmn/README.md` |
| Xy | 3 | `docs/notation-flows/Xy/README.md` |
| YMagma | 2 | `docs/notation-flows/YMagma/README.md` |
| Yseq | 2 | `docs/notation-flows/Yseq/README.md` |
| 合计 | 119 | 应为 119 |

### 5.2 逐 id 核对

表 2 逐 id 核对记录，次序与 `idOrder` 一致。

| # | id | 族 | 手册 | 已写 |
|---|---|---|---|---|
| 1 | `empty` | SeqBasic | `SeqBasic/README.md` | OK |
| 2 | `prss` | SeqBasic | `SeqBasic/README.md` | OK |
| 3 | `pps` | SeqBasic | `SeqBasic/README.md` | OK |
| 4 | `pps4` | SeqBasic | `SeqBasic/README.md` | OK |
| 5 | `wpps4` | SeqBasic | `SeqBasic/README.md` | OK |
| 6 | `tpps4` | SeqBasic | `SeqBasic/README.md` | OK |
| 7 | `ewpps4` | SeqBasic | `SeqBasic/README.md` | OK |
| 8 | `spps4` | SeqBasic | `SeqBasic/README.md` | OK |
| 9 | `2-pps4` | SeqBasic | `SeqBasic/README.md` | OK |
| 10 | `omega-y-medium` | YMagma | `YMagma/README.md` | OK |
| 11 | `omega-y-strong` | YMagma | `YMagma/README.md` | OK |
| 12 | `mrss121` | Mrss | `Mrss/README.md` | OK |
| 13 | `bms-v1` | Bms | `Bms/README.md` | OK |
| 14 | `bms-v2` | Bms | `Bms/README.md` | OK |
| 15 | `bms-v21` | Bms | `Bms/README.md` | OK |
| 16 | `bms-v22` | Bms | `Bms/README.md` | OK |
| 17 | `bms-v23` | Bms | `Bms/README.md` | OK |
| 18 | `bms-v3` | Bms | `Bms/README.md` | OK |
| 19 | `bms-v31` | Bms | `Bms/README.md` | OK |
| 20 | `bms-v32` | Bms | `Bms/README.md` | OK |
| 21 | `bms-v33` | Bms | `Bms/README.md` | OK |
| 22 | `bms-v4` | Bms | `Bms/README.md` | OK |
| 23 | `omega-y-sequence` | Mrss | `Mrss/README.md` | OK |
| 24 | `epsilon-y` | Yseq | `Yseq/README.md` | OK |
| 25 | `upms` | Bms | `Bms/README.md` | OK |
| 26 | `bsm` | Bmlike | `Bmlike/README.md` | OK |
| 27 | `bhm` | Bmlike | `Bmlike/README.md` | OK |
| 28 | `1-bm-bhm` | Bmlike | `Bmlike/README.md` | OK |
| 29 | `2-bm-bhm` | Bmlike | `Bmlike/README.md` | OK |
| 30 | `3-bm-bhm` | Bmlike | `Bmlike/README.md` | OK |
| 31 | `cms` | Bmlike | `Bmlike/README.md` | OK |
| 32 | `dsm` | Bmlike | `Bmlike/README.md` | OK |
| 33 | `blm` | Bmlike | `Bmlike/README.md` | OK |
| 34 | `wmm` | Bmlike | `Bmlike/README.md` | OK |
| 35 | `gms-gbms-omega-p` | Gms | `Gms/README.md` | OK |
| 36 | `gms-gbms-pqss` | Gms | `Gms/README.md` | OK |
| 37 | `gms-gbms-qss` | Gms | `Gms/README.md` | OK |
| 38 | `gms-gbms-full` | Gms | `Gms/README.md` | OK |
| 39 | `gms-gbms-weird` | Gms | `Gms/README.md` | OK |
| 40 | `gms-upms-omega-p` | Gms | `Gms/README.md` | OK |
| 41 | `gms-upms-pqss` | Gms | `Gms/README.md` | OK |
| 42 | `gms-upms-qss` | Gms | `Gms/README.md` | OK |
| 43 | `gms-upms-full` | Gms | `Gms/README.md` | OK |
| 44 | `gms-upms-weird` | Gms | `Gms/README.md` | OK |
| 45 | `gms-lpms2-omega-p` | Gms | `Gms/README.md` | OK |
| 46 | `gms-lpms2-pqss` | Gms | `Gms/README.md` | OK |
| 47 | `gms-lpms2-qss` | Gms | `Gms/README.md` | OK |
| 48 | `gms-lpms2-full` | Gms | `Gms/README.md` | OK |
| 49 | `gms-lpms2-weird` | Gms | `Gms/README.md` | OK |
| 50 | `lpms` | Gms | `Gms/README.md` | OK |
| 51 | `lptss` | Gms | `Gms/README.md` | OK |
| 52 | `tbm` | Tree | `Tree/README.md` | OK |
| 53 | `tupms` | Tree | `Tree/README.md` | OK |
| 54 | `btbm` | Tree | `Tree/README.md` | OK |
| 55 | `btbm-weak` | Tree | `Tree/README.md` | OK |
| 56 | `bbm` | Tree | `Tree/README.md` | OK |
| 57 | `-1y-(n+1)ss` | M1ynss | `M1ynss/README.md` | OK |
| 58 | `t--1y-(n+1)ss` | M1ynss | `M1ynss/README.md` | OK |
| 59 | `bt1ynss` | M1ynss | `M1ynss/README.md` | OK |
| 60 | `bt2ynss` | M1ynss | `M1ynss/README.md` | OK |
| 61 | `bt3ynss` | M1ynss | `M1ynss/README.md` | OK |
| 62 | `btlynss` | M1ynss | `M1ynss/README.md` | OK |
| 63 | `abs-bm1ynss` | M1ynss | `M1ynss/README.md` | OK |
| 64 | `rel-bm1ynss` | M1ynss | `M1ynss/README.md` | OK |
| 65 | `g-y` | Yseq | `Yseq/README.md` | OK |
| 66 | `xy-v1` | Xy | `Xy/README.md` | OK |
| 67 | `xy-v2` | Xy | `Xy/README.md` | OK |
| 68 | `xy-v3` | Xy | `Xy/README.md` | OK |
| 69 | `den1` | Den | `Den/README.md` | OK |
| 70 | `blp` | Den | `Den/README.md` | OK |
| 71 | `iblp` | Den | `Den/README.md` | OK |
| 72 | `ton-m` | Ton | `Ton/README.md` | OK |
| 73 | `ton-i` | Ton | `Ton/README.md` | OK |
| 74 | `ton-dr` | Ton | `Ton/README.md` | OK |
| 75 | `ton-drc` | Ton | `Ton/README.md` | OK |
| 76 | `ton-drp` | Ton | `Ton/README.md` | OK |
| 77 | `ton-drpc` | Ton | `Ton/README.md` | OK |
| 78 | `ton-ibp` | Ton | `Ton/README.md` | OK |
| 79 | `ton-mc` | Ton | `Ton/README.md` | OK |
| 80 | `ton-mpc` | Ton | `Ton/README.md` | OK |
| 81 | `e0mn` | Mn | `Mn/README.md` | OK |
| 82 | `strong-e0mn` | Mn | `Mn/README.md` | OK |
| 83 | `omega-mn` | Mn | `Mn/README.md` | OK |
| 84 | `pcf-omega-mn` | Mn | `Mn/README.md` | OK |
| 85 | `t-omega-mn` | Mn | `Mn/README.md` | OK |
| 86 | `1-mn` | Mn | `Mn/README.md` | OK |
| 87 | `2-mn` | Mn | `Mn/README.md` | OK |
| 88 | `3-mn` | Mn | `Mn/README.md` | OK |
| 89 | `s-omega2-mn` | Mn | `Mn/README.md` | OK |
| 90 | `sa-omega2-mn` | Mn | `Mn/README.md` | OK |
| 91 | `s-omega-pow-omega-mn` | Mn | `Mn/README.md` | OK |
| 92 | `up1mn` | Upmn | `Upmn/README.md` | OK |
| 93 | `up2mn-v1a` | Upmn | `Upmn/README.md` | OK |
| 94 | `up2mn-v1b` | Upmn | `Upmn/README.md` | OK |
| 95 | `up2mn-v1b-plus` | Upmn | `Upmn/README.md` | OK |
| 96 | `up1dbms` | Dbms | `Dbms/README.md` | OK |
| 97 | `up2dbms-v1` | Dbms | `Dbms/README.md` | OK |
| 98 | `up2dbms-v1b-plus` | Dbms | `Dbms/README.md` | OK |
| 99 | `up2dbms-v1c` | Dbms | `Dbms/README.md` | OK |
| 100 | `up2dbms-v2` | Dbms | `Dbms/README.md` | OK |
| 101 | `s1dbms` | Dbms | `Dbms/README.md` | OK |
| 102 | `s2dbms` | Dbms | `Dbms/README.md` | OK |
| 103 | `s-omega-dbms` | Dbms | `Dbms/README.md` | OK |
| 104 | `s-omega-dbms-v2` | Dbms | `Dbms/README.md` | OK |
| 105 | `s-omega-dbms-v3` | Dbms | `Dbms/README.md` | OK |
| 106 | `s-omega-p1-dbms` | Dbms | `Dbms/README.md` | OK |
| 107 | `s-omega2-dbms` | Dbms | `Dbms/README.md` | OK |
| 108 | `s-omega-square-dbms` | Dbms | `Dbms/README.md` | OK |
| 109 | `ts-2-dbms` | Dbms | `Dbms/README.md` | OK |
| 110 | `ts-omega-dbms` | Dbms | `Dbms/README.md` | OK |
| 111 | `a-omega2-mn-2` | Aw2mn | `Aw2mn/README.md` | OK |
| 112 | `weak-a-omega2-mn-2` | Aw2mn | `Aw2mn/README.md` | OK |
| 113 | `a-omega2-mn-3` | Aw2mn | `Aw2mn/README.md` | OK |
| 114 | `weak-a-omega2-mn-3` | Aw2mn | `Aw2mn/README.md` | OK |
| 115 | `srd` | G11242 | `G11242/README.md` | OK |
| 116 | `rpd` | G11242 | `G11242/README.md` | OK |
| 117 | `ard` | G11242 | `G11242/README.md` | OK |
| 118 | `ard2` | G11242 | `G11242/README.md` | OK |
| 119 | `ipd` | G11242 | `G11242/README.md` | OK |

### 5.3 生成命令

5.3.1 本表由 `coverage.py` 现场生成，命令为 `python docs/notation-flows/coverage.py --write`。
