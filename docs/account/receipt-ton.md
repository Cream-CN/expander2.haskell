# TON 族移植回执

## 1 范围

1.1 本回执记录 TON 族 9 个 id 从 C++ 参考实现移植至 Haskell 的文件清单、注册 id、差分结果与语料口径。

1.2 本回执不规定族内展开算法；算法见族手册。

## 2 规范性引用文件

2.1 受检文件如下：

- `src/OmegaY/Fam/Ton/TonCore.hs` — 核心模块（TonNode ADT、flatten、compareRaise、raise、rConfig、parseImpl、displayNoraise/displayMain、regressRepeated、markMain/markMc/markFs、索引机器 collectSubtermIndex/collectSmallindex/collectSmallpart/getA2/getN、stdMemoized、FS 生成器 tonStep/tonGenNext/expandBeta/cacheFs、makeLimit、tonExpandText 入口）
- `src/OmegaY/Fam/Ton/Variants.hs` — 9 个变体的 standard_q/builtq 实现（TonConfig 记录驱动）
- `src/OmegaY/Fam/Ton/Family.hs` — 注册 9 个 id 的配置表
- `test/corpus/ton.txt` — 27 条语料（已剔除 `"0"` term≥1 的 oracle UB segfault 输入）

2.2 注册 id：`ton-m`、`ton-i`、`ton-dr`、`ton-drc`、`ton-drp`、`ton-drpc`、`ton-ibp`、`ton-mc`、`ton-mpc`。

## 3 术语和定义

3.1 回执

记录一次移植的文件清单、差分结果与已知差异的本文档。

3.2 差分（bad）

对拍记录中不符合基准的用例数；`bad=0` 表示全部通过。

3.3 语料

差分比对使用的输入表达式集合，每行一条表达式。

3.4 裁剪（剔除）

从语料中移除触发参考实现崩溃、无限循环或两侧行为存在边界差异的输入。

3.5 裸 leaf

不含任何嵌套结构的原子叶子表达式；本回执指输入 `"0"`。

3.6 oracle（预言机）

作为差分比对基准的 C++ 参考程序。

3.7 UB

原实现的未定义行为。

## 4 验证

### 4.1 差分口径

4.1.1 9 个 id（`ton-m`、`ton-i`、`ton-dr`、`ton-drc`、`ton-drp`、`ton-drpc`、`ton-ibp`、`ton-mc`、`ton-mpc`）全部 `bad=0`，逐 id 数据见 `coverage.json`。

### 4.2 语料裁剪

4.2.1 `test/corpus/ton.txt` 已剔除会让 C++ 预言机 segfault 的输入（`"0"` 裸 leaf、term≥1）。

## 5 记录

### 5.1 语料规模

5.1.1 `test/corpus/ton.txt` 共 27 条语料。
