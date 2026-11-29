# UPMN 族移植回执

## 1 范围

1.1 本回执记录 UPMN 族 4 个 id 从 C++ 参考实现移植至 Haskell 的文件清单、跨族复用与修改、各 id 状态、差分结果与附带修复。

1.2 本回执不规定族内展开算法；算法见族手册。

## 2 规范性引用文件

2.1 新增文件均位于 `src/OmegaY/Fam/Upmn/`：

- `Up1Mn.hs` — up1mn（UP1MN），纯整数矩阵 `[[Int]]`，独立 compute_up 算法
- `Up2MnV1a.hs` — up2mn-v1a（UP2MN v1A），smnshare Mountain 类型，含 expand_infinite 分支
- `Up2MnV1b.hs` — up2mn-v1b / up2mn-v1b-plus 共用薄包装，plus 参数控制
- `Family.hs` — 注册 4 个 id

2.2 跨族 import：`OmegaY.Fam.Dbms.MnUp2`（复用 parseExpr/displayExpr/exprValid/exprVert/parents/copyCol/setToRelCol/relColCmp/mnComputeUp1/up2mnCopyCol/up2mnInfinityFs/up2mnExpand）。

2.3 修改：`OmegaY/Fam/Dbms/MnUp2.hs` 新增 up2mnInfinityFs/up2mnCopyCol/up2mnExpand/up2mnComputeUp2 导出，并修复 mnComputeUp1 的 walkJ 提前 continue 缺失（与 C++ `if (!result[p]) { result[i]=0; continue; }` 对齐）。

2.4 语料：`test/corpus/upmn.txt`（149 条，含 Limit/空列/非法输入/边界矩阵；已剔除 22 条触发 C++ 预言机死循环的行）。

## 3 术语和定义

3.1 回执

记录一次移植的文件清单、实现要点、差分结果与已知差异的本文档。

3.2 差分（mismatch）

Haskell 输出与预言机参考输出逐字节比对不一致的用例数；`mismatch=0` 表示全部匹配。

3.3 语料

差分比对使用的输入表达式集合，每行一条表达式。

3.4 薄包装

仅调用共享外壳或共享模块、自身不含独立算法的装配模块。

3.5 mode

差分比对的展开模式，本族取 `fs`、`alter` 两种。

3.6 变量遮蔽

局部标识符与外层同名标识符重名，导致外层绑定被隐藏的现象。

3.7 跨族复用

本族模块直接引用另一族模块中已实现的函数与类型。

## 4 验证

### 4.1 差分口径

4.1.1 4 个 id 全部 `mismatch=0`；`coverage.json` 中每个 id 均为 `ok=1192, bad=0, skipped_ub=0`（149 条语料 × 4 terms × 2 modes）。

### 4.2 语料裁剪

4.2.1 语料已剔除 22 条触发 C++ 预言机死循环的行（见 2.4）。

## 5 记录

### 5.1 各 id 状态

表 1 记录各 id 的模块与差分状态。

| id | 模块 | 状态 |
|---|---|---|
| up1mn | Up1Mn | mismatch=0 |
| up2mn-v1b | Up2MnV1b (plus=False) | mismatch=0 |
| up2mn-v1b-plus | Up2MnV1b (plus=True) | mismatch=0 |
| up2mn-v1a | Up2MnV1a | mismatch=0 |

### 5.2 附带修复

5.2.1 `MnUp2.hs` `mnComputeUp1`：补充 walkJ 后 `rs[p]==0` 时的提前 continue（C++ `continue` 语义），此前遗漏导致 up2mn-v1b/v1b-plus 在 `(2)(1,2)(1,2)` 类输入上 copy_column 错误地加 offset。

5.2.2 `Up1Mn.hs`：修复 computeUp 返回 `initial` 而非 `foldl applyI initial` 的 bug（变量遮蔽）。
