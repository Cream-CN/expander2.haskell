# FBSS · Zω 序数序列 13（Haskell 移植）

署名：**满世界的百花香**

本目录记录 `FBSS-Zomega-v13.js` 向 OmegaY（Haskell）的移植。原文件是一个 1747 行的
IIFE，带 `register_notation` 接口；移植后由 `OmegaY.Fam.Fbss` 家族承接，并在
`OmegaY.Registry` 注册为文本记号 `fbss-ordinal-sequences-v13`，因此可以直接通过 `--id` 使用。

## 模块布局

| 模块 | 对应 JS | 职责 |
| --- | --- | --- |
| `OmegaY.Fam.Fbss.Col` | `makeBridge` 的列内核 | `Col = CNat | CArr`，Kleene 式 `cmpN/listCmp/wordCmp/colsCmp`、`tower/stair/starter/addPow/parentRows/rebuild`、`Cut`、`nativeTable/expandedSlots`、`projectHead` |
| `OmegaY.Fam.Fbss.Hco` | `makeOrdinalGloss` | 主项 `P{k,x}`、Veblen 标准形、`cmp/phi/sum`、`pairs/fromPairs`、`enc/dec/val`、`exprO/parseGloss` 的序数层、`fmt`、里程碑与 `cutoff` |
| `OmegaY.Fam.Fbss.Admission` | `finiteProofAdmission` | 证书自动机与有限证明准入 |
| `OmegaY.Fam.Fbss.Zomega` | `makeBridge` + 高段 + 依赖回填 + API | `Term/Block`、`cmp/sum/small/kind/word`、`step/calc`、高段 `classify/peak`、`deriveDep`、`raw/native/encode/decode/isGenerated`、`label/gloss/value/line`、`rank/recover/converted/expand`、`ingest/parseGloss/scalar` |
| `OmegaY.Fam.Fbss.Family` | `register_notation` | 注册条目 `fbss-ordinal-sequences-v13`，显示名带署名 |

## 用法

```bash
# 标签（原序列）
.build/expander2-hs --id fbss-ordinal-sequences-v13 --expr 'ω^ω'
# => (0,1,2)

# 展开 n 步（--term n，n >= 1）
.build/expander2-hs --id fbss-ordinal-sequences-v13 --expr 'e0' --term 2
# => (0,1,2)

# 读文件或 stdin 也可以；第一行按整段文本处理
```

支持的输入：本版显式记法（`ω`、`e0`、`ε₀`、`ζ0`、`φk(n)`、`sho/q`、`Z<k>`、
`BO/TSSO/QSSO/QiSSO`、`hco`）、括号列（`(0,1,ω)`）、`[n]` 展开后缀、`+`、`·`、
`^` 与上标数字，以及顶层逗号自动补括号等旧注读规则。

Haskell 侧额外接受希腊字母的 ASCII 输入别名；显示仍输出希腊字母：

| 希腊 | ASCII 别名 |
| --- | --- |
| `ω` | `w`、`omega` |
| `ε` | `e`、`eps`、`epsilon` |
| `ζ` | `z`、`zeta`（`z<数字>` 仍优先解释为 `Z<k>` 阶梯名） |
| `η` | `h`、`eta` |
| `φ` | `f`、`phi`；`ϕ` 仍直接接受 |

输入中的 `*` 等价于 `·`。

## 验证

- `test/fbss_probe.hs`：逐行 `op<TAB>文本[<TAB>n]`，输出一行；异常打印 `ERR: ...`。
- `test/fbss_js_ref.js`：原 JS 的差分驱动（`node test/fbss_js_ref.js <JS>`）。
- `test/diff_fbss.py`：100 条人工挑选用例（label/gloss/value/line/expand/limit/arity/cmp）。
- `test/fuzz_fbss.py`：随机文法用例，默认 332 条；换 `random.seed` 可扩展。
- `test/alias_fbss.py`：ASCII 别名与希腊写法在 label/gloss/value/line/whole/limit/
  arity/expand/cmp 各视图上的等价性检查（不对比 JS，因为 ASCII 别名是 Haskell 便利层）。

当前结果：`diff_fbss.py` 100/100、`fuzz_fbss.py`（seed 20261213）332/332、
（seed 424242）332/332、`alias_fbss.py` 170/170；`check_cli_regressions.py`、
`check_fds.py`（203/203）、`check_wbm.py`（84/84）通过；全仓 139 模块编译链接成功。
`check_list.py` 仅要求 C++ fixture 的 id 不缺失，新 id 计入 `other`。

本次别名工作同时补齐了 `enc` 的 `shell` 规则：全零词序列应压成有限自然数，
否则 `1` 会以嵌套列进入 `projectHead`，导致 `0,1,ω,ε₀` 这类结构列无法被识别为主块。

构建（Linux）：

```bash
export PATH=/home/user/.ghcup/bin:$PATH
export LIBRARY_PATH=/home/user/.local/lib:$LIBRARY_PATH   # 提供 libgmp
ghc -O0 -isrc -iapp -outputdir .build/full -o .build/expander2-hs app/Main.hs
```

构建（Windows PowerShell，GHC 9.14.1）：

```powershell
ghc -O0 -isrc -iapp -outputdir .build\full -o .build\expander2-hs.exe app\Main.hs
```

Windows 下运行差分测试需让 Python 使用 UTF-8，否则中文与希腊字母在管道里会被
按 cp936 解码：

```powershell
$env:PYTHONUTF8='1'; $env:PYTHONIOENCODING='utf-8'
python test\alias_fbss.py
```

## 已知简化

- 未移植 JS 的 `typeset('main'|'raw'|'value'|'ordinal')`（HTML/TeX 渲染）与
  `trace` 调试视图；文本视图（label/gloss/value/line）已完整对齐。
- `dependencyRules` 的 `Note` 文案简化（规则名与列数保留，说明文字未逐字复制）。
- 未实现 JS 的 `pool/write/load` 持久化与 `fuel/charge` 的全局预算；仅在高段
  生成域搜索中保留 400000 步的局部预算，防止异常输入造成不终止。
- 原 JS 的 `register_notation` 只注册一个 `id`；这里同样只注册 `fbss-ordinal-sequences-v13`，
  `--param` 不使用。
