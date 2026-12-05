# TUI 模式（`tui`）——ne-rewritten 界面的 Haskell 还原

在提示符里键入 `tui` 进入，`Ctrl+X` 退出。假设终端是 kitty，全程只用键盘。

```
$ .build/expander2-hs          # 在 kitty 里直接运行 → 自动进提示符
expander2-hs> tui              # 进入 TUI
expander2-hs> Ctrl+X           # 退出，回到提示符
```

`--repl` 可强制进入提示符（在管道/脚本里也能用），`--tui` 直接进入 TUI（不经过提示符，
便于脚本和 CI）。其余参数仍走原来的 CLI，语义没变。

## 为什么会有这个模式

两个仓库讲的是同一件事：`ne-rewritten` 是记号展开器的重构版界面（TypeScript/Vue），
`expander2.haskell` 是它的 Haskell 内核移植（纯 CLI，本来没有提示符、没有界面）。
这个 TUI 把两边的长处接起来：**界面照 ne-rewritten，数据与展开引擎用 expander2 的 Haskell 实现**。

## 界面分区（自上而下对应 ne-rewritten）

| ne-rewritten | 本 TUI | 说明 |
|---|---|---|
| 记号导航栏 | 第 1 行：分组（`▲/▼` 标当前组） | 对应 grouped 模式；`←→` 换组 |
| 同上（第二排） | 第 2 行：组内记号列表 | `↑↓` 换记号，即时生效 |
| 分隔线 | `─` | `--color-border` #ccc |
| 设置栏 SettingsBar | `记号 / 项数 / 基本列 / 参数 / 层级` | 项数即「最大搜索基本列项数」 |
| 初始变体栏 | —（expander2 无 variant 概念） | 缺口，见下 |
| 表达式 + 光标 | `表达式:` 行 | 直接键入，Enter 重建树 |
| 说明行 | `说明:` 行（13px 灰的等价） | 显示 tags 与分组 |
| 展开树 preview | 可滚动树区 | `├─ / └─` + `▶/▼` + `k:` 基本列标号 |
| 致谢行 credit | 状态栏上方的消息行 | 展开/导出等操作反馈 |
| 左下角保存指示 | 状态栏左侧快捷键提示 | 随焦点切换文案 |

树线是 ne-rewritten CSS 的终端等价：每级缩进 3 列（24px），`│  ` 竖线 1px（#ddd），
`├─ ` / `└─ ` 14px 横线，末子不留竖线；折叠图标用 `▶`/`▼`（与源码一致，不是 `▸/▾`）。

## 键盘映射（kitty，纯键盘）

> 本节以 kitty 为准。mintty / MSYS2 pty / 管道回退没有 kitty 键盘协议，
> `Shift+Enter`、`Shift+↑/↓` 会退化成普通 `Enter` / 方向键；其余键正常。

全局

- `Ctrl+X` 退出 TUI（任何区域、包括弹窗和查找框内都有效：按键处理第一步就判它）
- `Tab` / `Shift+Tab` 在四个区域间循环：记号导航 → 设置栏 → 表达式 → 展开树
- `Ctrl+N` / `Ctrl+E` / `Ctrl+T` 直接跳到导航 / 表达式 / 树
- `Ctrl+K` 快捷键面板（`Esc` 关闭）
- `Ctrl+R` 重建/重置展开树、`Ctrl+S` 导出树到 `ne-tui-<id>.txt`
- `Ctrl+G` 浅色/暗色主题切换
- `Ctrl+Y` 说明行展开/收起（对应 ne-rewritten 的「显示说明 / 隐藏说明」）
- `Ctrl+D` 调试面板：记号/分组/标签/参数范围/表达式/项数层级/选中路径/子项数/树规模/最近消息
- `/` 查找记号（模糊匹配 id / 名称 / tags，`Enter` 跳转）

记号导航

- `←/→` 切换分组，`↑/↓` 切换记号（立即重建），`Enter` 转到表达式行

设置栏

- `↑/↓` 调整当前字段（项数 1–99、参数按该记号 `(min,max,default)` 夹取、层级 0–3）
- `←/→` 在 项数 / 参数 / 层级 之间切换字段（无参数记号自动跳过参数）

层级共四档，与 ne-rewritten 的「展开层级」下拉对应：`单次展开`（0）、`1 层展开`（1）、
`2 层展开`（2）、`3 层展开`（3）。展开规则与 ne-rewritten 的「兄弟链」语义对齐：

- **tier 0（单次）**：给当前节点追加 N 个基本列项（N = 设置栏「项数」）。
- **tier 1（1 层）**：先铺这 N 项，然后沿**末子链**往下钻——每步只给链上当前节点追加 1 项，
  一直钻到「展开不动」为止（对应 ne-rewritten「沿兄弟展开链继续到不能展开」）。
- **tier ≥ 2**：在 tier 1 的基础上，链上每个新节点再套一层 tier-1 展开
  （对应「铺完本层兄弟链后，对链上节点追加更深层」）。

纯计算无法被 timeout 打断，所以加了硬安全阀：**单条链最多 64 步、单次按键合计最多 512 项**；
触到上限时状态栏会注明「已达本次展开上限」。链的自然终止（展开不动）不算失败，只有首批的
坏项才报错。`Enter` 按当前层级展开，`Shift+Enter` 无视设置强制一层。

展开是**逐项容错**的：每个基本列项单独求值，某一项让上游 partial 函数抛异常（如
`Prelude.!!: negative index`）只会被记成「这一项失败」，不会拖垮整次展开，更不会结束进程。
状态栏按结果给三种文案：全成功 `已展开：… → +N 子项`、全失败
`无法展开：<id> <expr>（k=… : …）`、部分成功 `部分展开：… → +N 子项，M 项失败（…）`。
同理，上游把解析失败塞在 `Right "解析失败…"` 里返回时，TUI 会把它折成错误消息，
**不会**在树里生成一个内容为中文错误文案的假节点。

改「参数」时若数值真的变化，会清空当前展开树并提示「参数改为 N，已按新参数重置展开树」，
避免树上留着旧参数算出的子项。

展开树

- `↑/↓` 移动，`Shift+↑/↓` 跳过整棵子树，`Alt+↑/↓` 跳到上/下一个「已有分析」（已出过子项）的节点
- `Home/End` 首尾，`PgUp/PgDn` 翻页
- `Enter` 按当前「层级」展开；`Shift+Enter` 强制一层（等价 ne-rewritten 的 Shift+Enter）
- 未展开的节点行尾有红色 `(N)` 徽标（N=当前项数），已折叠的节点显示 `(+k)` 后代总数，
  对应 ne-rewritten 的 pending 徽标与折叠计数
- `←` 折叠当前节点或回到父节点；`→` 只展开显示（已有子项时把折叠的打开，不追加新批次）；
  `Space` / `Ctrl+H` 切换折叠；`Enter` 才会按层级追加子项（若节点是折叠的，会先展开显示）
- 表达式行、树、导出三处的「当前表达式」始终一致：改完文本直接离开会落成新根，
  `Ctrl+S` 导出时若文本还没落树，导出的是新表达式而不是旧树
- 节点前的 `k:` 是该子节点的**真实基本列项序号**（`fs(expr,k)`，k 从 1 起），
  与 ne-rewritten 悬停弹窗里 `n: 值` 的标号一致。序号记在节点上而不是按位置数：
  某项展开失败被跳过后，后续项的标号不会错位，续展开也从「上次试到的序号 + 1」继续，
  不会重复展开已经出过的项

表达式行

- 直接输入（含中文/宽字符），`Backspace` 退格，`Ctrl+U` 清空，`Home/End` 移动光标，
  `Enter` 重建树并把焦点交给树
- 表达式超过行宽时按显示宽度横向滚动（宽字符按 2 列计），光标始终留在可见区
- 离开表达式行（`Tab`、`Ctrl+N/T`、`↑/↓`）时若文本已经改过，树会自动换成新表达式的根，
  不会出现「上面写着新表达式、下面还是旧树」的错位

TUI 进入时用 `CSI > 1 u` 压入 kitty 键盘协议（flag 1：消歧转义码），退出时 `CSI < u` 弹出；
这样真实的 kitty 才会把 `Shift+Enter` 发成 CSI u（`\ESC[13;2u`），`Shift+↑/↓` 发成
`\ESC[1;2A/B`、`Alt+↑/↓` 发成 `\ESC[1;3A/B`。不支持的终端会忽略这条私有序列，
按键仍按传统编码工作。上述序列都已在 pty 测试里实测通过。若你的 kitty 关掉了 `report associated text`/CSI u，
`Ctrl+H` 与 `Space` 仍可完成同样的展开/折叠。

## 记号接口是怎么重组的

`src/OmegaY/Ne/NotationTable.hs` 把注册表 `OmegaY.Registry.notationPool` 的 160 个记号
按 Family 来源重排成 17 组（Basic、BMS、MRSS、BM-like、GMS、Tree、1ynss、DEN、Ton、
MN、UPMN、DBMS、AW2MN、Y-seq、XY、11242、FOS），组内顺序沿用 `idOrder`（C++ `kMetaArray`）。
对外只暴露一个「记号条目」抽象：

```haskell
data NeNotation = NeNotation
  { neId, neName, neGroup :: String
  , neDesc :: String            -- 一行说明
  , neTags :: [String]
  , neParam :: Maybe (Int, Int, Int, String)   -- (min, max, default, label)
  , neNotation :: Notation
  }

neExpand :: NeNotation -> String -> Int -> Int -> Either String String
neExpand n text term param = expandNotation (neNotation n) text term param
```

也就是说，ne-rewritten 里「记号定义 + `FS(expr, index)`」的调用形状，被压成了
`neExpand 记号 表达式 基本列序号 参数` 一个函数；界面只认这个接口，不直接碰
`SeqCaps / TextCaps / ParamCaps` 的三种能力分支。

默认表达式用**静态策略**：`defaultExprFor = overrideExpr（精确 id + 前缀表）<|> 分组惯用形状`。
BMS 系 `(0,0)(1,1)`、1ynss 系 `(1)(2)`、DEN 系 `(1,0)1;0`、Ton 系 `00C`、FOS 系 `(0,1)`、
SeqCaps 系 `1,2,3` 等；个别记号单独覆盖（`blp`/`iblp` → `(1,0)1`、`up2dbms-v2` → `(1)(2)`）。
**不在运行时逐候选试展开**——纯计算无法被 timeout 打断，某些记号会把界面卡死。
对全部记号的默认表达式做全量实测用的是内建命令 `check-defaults`（见下），现已做到
零 `CRASH`、零 `BADT`；个别新增的预览记号暂时没有默认表达式，会显示 `NONE`。

**术语提醒**：ne-rewritten 叫 `index`（基本列项序号），expander2 的形参叫 `term`，
源码注释写作「复制波数」。实测两者数值上是对齐的——`expandPrss seq k` 里
`n = max 1 k` 决定坏段复制份数，k 递增给出的就是基本列 `FS(k)` 的第 k 项
（`prss 0,0,1,1`：k=1 → `0,0,1`，k=2 → `0,0,1,0,1`），所以 TUI 直接把 k 当 term 用，
子节点标号 `k:` 就等于 ne-rewritten 弹窗里的 `n: 值`。这个名称差异在
`docs/spec-expander2-notation.md` 第 1 章有专门辨析，迁移时别把 term 当「展开次数」。

## 与 ne-rewritten 的差异（有意为之）

- **顶部标题条是新增的**：`Notation Explorer Rewritten · TUI — expander2-hs`，右侧常驻
  `Ctrl+X 退出`。ne-rewritten 没有这一条，但终端里需要一个「这是什么、怎么退出」的锚点。
- **分组行与记号行按终端宽度取窗口**：放不下时两侧补 `…`，永远保证当前分组/当前记号可见；
  80 列下 BMS 组的 10 个记号会显示成 `BMS: … BMS v3.0 … BMS v4.0 …` 这样的中段窗口。
- **窗口尺寸变化会自动重绘**：主循环每 150ms 醒一次比对 winsize，拖完窗口不用按键就刷新
  （不依赖 SIGWINCH，纯轮询，任何终端都适用）。
- **状态栏常驻快捷键提示**：按焦点区域换文案（导航/设置/表达式/树各一套），
  操作反馈（`✓ 已展开…`、`✗ 无法展开…`）复用同一行。
- **根节点会显示**。ne-rewritten 的根 `expr = null` 不渲染，只渲染 `root.children`；
  这里把根作为可折叠的一行显示，便于看出「当前展开的是哪个表达式」。
- **深展开的安全阀是新增的**。ne-rewritten 靠「连续 reject 超 `max_find_fs` 抛错」止链；
  本 TUI 的 Haskell 内核是纯计算、无法被 timeout 打断，所以改用硬上限（单链 64 步 /
  单次 512 项）止链。链的形状与 ne-rewritten 一致（末子兄弟链 + 链上更深层），但极端记号的
  节点数可能因上限而少于原版，状态栏会注明触顶。
- **带告警的输出仍可继续展开**：`empty` 之类的输出末尾会带「(尚在重构中)」。节点上保留这行
  告警，但再展开这个子节点时计算前会剥掉它，否则会被当成表达式的一部分而解析失败。
- **没有变体栏 / 反解析警告 / 图表 / LaTeX / xlsx 导入导出 / 自定义记号**。
  expander2 内核没有 variant、没有 diagram 数据，也没有 xlsx 依赖；`Ctrl+S` 导出的是纯文本树
  （写在当前目录 `ne-tui-<id>.txt`，逐行缩进 + `k:` 标号）。
- **配色是近似值**。`ne-rewritten` 的 28 个 CSS 变量在 TUI 里用 24-bit 真彩常量复刻了
  主要十几个（紫主色 #90f、橙分类 #f90、树悬停 #cff、选中 #cfc、边框 #ccc/#ddd 等），
  终端不支持真彩时降级为默认色。
- 记号分组采用 expander2 的 Family 目录口径；`omega-y-medium/strong` 注册源码在
  `Fam/Mrss` 下，所以归到 MRSS 组，而不是 UI 手册里的 YMagma。
- CLI 的 `usage` 文案多了 `--expr` 与 `--repl` 两行（`--expr` 在 REPL 里必需，否则会去读
  stdin 卡住）；其余参数语义、输出与退出码与原实现逐项对齐（`test/cli_diff.py`：14 组调用里
  13 组逐字一致，剩下 1 组只差 usage 这两行）。

## 自检命令

提示符里除了 `tui`，还有几条不进入界面的命令：

```
expander2-hs> list [关键词]        # 列出记号（id / 名称 / 分组）
expander2-hs> find <关键词>        # 模糊查找
expander2-hs> expand <id> <expr> [term] [param]
expander2-hs> check-defaults       # 160 条默认表达式逐条试展开，输出 id / 表达式 / 结果
expander2-hs> --<CLI 参数>         # 以 -- 开头的行按原 CLI 语义执行
expander2-hs> quit
```

`check-defaults` 是**手工全量自检**，不在 CI 里跑：160 条逐条试展开需要很久，而且
`pcf-omega-mn` 的默认表达式 `(1:1)` 会让纯计算直接卡住（`System.Timeout` 打断不了纯代码）。
输出里不应出现 `CRASH`（异常）、`BADT`（项数 1–3 解析失败）；`NONE` 表示该记号还没有
默认表达式（新增的预览记号可能暂时如此，不算失败）。CI 只跑 CLI 与提示符的固定冒烟。

另有一个 CLI 对拍脚本：`python3 test/cli_diff.py`。它把改造前的 `app/Main.hs`（`git show
HEAD:app/Main.hs`）单独编成 `.build/expander2-hs-orig`，与当前二进制跑同一批命令行
（`--list`、`--translators`、`--copyright`、展开若干 term/param、互译器、错误 id、无参数走 stdin 等），
逐项比 stdout / stderr / 退出码。比对时会抹掉编译时间戳，并把 usage 文案的扩展判为已知差异。

## 实际运行画面（104×26 真实 pty 捕获，去掉 ANSI 转义与行尾空白）

初始：

```
 Notation Explorer Rewritten · TUI — expander2-hs                                           Ctrl+X 退出
 Basic  BMS ▼  MRSS  BM-like  GMS  Tree  1ynss  DEN  Ton  MN  UPMN  DBMS  AW2MN  Y-seq  …   ←→ 切换分组
BMS:  BMS v1.0  BMS v2.0  BMS v2.1  BMS v2.2  BMS v2.3  BMS v3.0  BMS v3.1  BMS v3.2  …   ↑↓ 切换记号
────────────────────────────────────────────────────────────────────────────────────────────────────────
记号: BMS v1.0 (bms-v1)   项数: 3 基本列: 1-3   层级: 单次展开
表达式: (0,0)(1,1)
说明: BMS · 矩阵 · 旧版   分组: BMS   Ctrl+Y 收起
────────────────────────────────────────────────────────────────────────────────────────────────────────
   (0,0)(1,1) (3)
                             界面参考 ne-rewritten · 记号引擎 expander2-hs
记号导航: ←→ 分组  ↑↓ 记号  Enter 表达式  / 查找  Tab 区域  Ctrl+K 快捷键  Ctrl+X 退出
```

`Enter` 进入表达式、再 `Enter` 重建、再 `Enter` 展开 3 个基本列项：

```
▼ (0,0)(1,1)
├─    1: (0,0)(1,0) (3)
├─    2: (0,0)(1,0)(2,0) (3)
└─    3: (0,0)(1,0)(2,0)(3,0) (3)
✓ 已展开：BMS v1.0 (0,0)(1,1) → +3 子项
```

子节点前的 `1: / 2: / 3:` 就是基本列项序号 `k`（`fs(expr,k)`）；`▼/▶` 是折叠状态，
再按 `→` 或 `Enter` 会继续在子节点上展开。

## 构建与测试

默认目标终端是 **kitty（POSIX）**；Windows 终端属于附加兼容面，只保证能编、能进、基本键可用。
提示符和 TUI 与 CLI 是同一个入口 `app/Main.hs`，默认就编进产物：

```sh
./build.sh -Profile compat -Jobs 4          # Linux / macOS，默认目标（kitty） -> .build/expander2-hs
pwsh ./build.ps1 -Profile compat -Jobs 4    # Windows，附加兼容          -> .build/expander2-hs.exe
```

Windows 优先走 kernel32 控制台 API（`GetConsoleMode` / `ReadConsoleInputW` /
`GetConsoleScreenBufferInfo`），并在输出端打开 `ENABLE_VIRTUAL_TERMINAL_PROCESSING`，
所以同一套 ANSI 渲染在 Windows Terminal / conhost / ConPTY 里也能用；输入是按键事件而不是
kitty 转义序列，`Ctrl+X`、`Shift+Enter`、`Shift+↑/↓`、`Alt+↑/↓` 均有对应映射，
`Ctrl+H` 用 `VK_BACK + Ctrl` 识别。

如果 stdin 不是 Win32 控制台——**mintty / MSYS2 / Cygwin pty**、管道、以及一些低级 TTY
模拟器——`GetConsoleMode` 会失败，终端层自动退回 VT 转义序列输入（CSI / SS3 / CSI u /
xterm `modifyOtherKeys`），输出仍走同一套 ANSI。窗口尺寸优先读 `EXPANDER2_COLS` /
`EXPANDER2_ROWS`，其次 `COLUMNS` / `LINES`，都没有时按 80×24 处理。

**字符编码**：mintty 的默认字符集跟随 Windows 系统 ANSI 代码页（中文系统是 CP936/GBK），
而它会把继承来的 `LC_CTYPE`（常见是 `zh_CN.UTF-8`）原样传给子进程，不能据此判断终端真实
字符集。因此回退路径在 `TERM_PROGRAM=mintty` 时直接用 `localeEncoding`，避免 UTF-8 被
mintty 当 GBK 解码的双重乱码；管道、Windows Terminal、ConPTY 外壳仍默认 UTF-8。
如果 mintty 自己配成了 UTF-8，用 `EXPANDER2_TTY_ENCODING=utf-8` 覆盖（`locale` 可强制
回到系统代码页）：

```sh
EXPANDER2_TTY_ENCODING=utf-8 ./.build/expander2-hs --tui   # mintty / MSYS2，Charset=UTF-8
```

Windows 下验证 mintty 可以完全不占桌面：把窗口放到屏幕外再记日志，不弹可见窗口、也不影响
截图：

```powershell
mintty -p 5000,5000 -h never -o ConPTY=no -l D:\temp\tui.log `
  -e .\.build\expander2-hs.exe --tui
```

`-o ConPTY=no` 走 Cygwin pty，和默认 mintty 的字符集路径一致；`-p` 放到屏幕外，日志里
可以直接断言 `界面参考` 等中文。

```sh
printf 'check-defaults\nquit\n' | ./.build/expander2-hs --repl   # 手工全量自检（可能被重记号卡住）
python3 test/tui_pty_test.py     # pty 端到端断言（仅 POSIX；CI 在 ubuntu 上跑）
python3 test/tui_pipe_test.py    # 管道 / mintty 类 VT 回退：进 TUI、↓、Ctrl+X、quit
python3 test/cli_diff.py         # CLI 与改造前实现对拍（需先编 .build/expander2-hs-orig）
```

GitHub Actions 见 `.github/workflows/ci.yml`：ubuntu（kitty/POSIX 主验证）与 windows（附加兼容）
双平台按 compat 档编译，跑 CLI / 提示符冒烟与 `tui_pipe_test.py`；ubuntu 额外跑
`tui_pty_test.py`。`tui_pipe_test.py` 在 Windows 上正好覆盖 mintty / MSYS2 pty 的
“非控制台 stdin”路径，在 Linux 上覆盖普通管道。

`test/tui_pty_test.py` 用一个真 pty 跑完整条路径：提示符 → `tui` → Enter 展开 →
树线/标号 → 嵌套展开 → `Shift+Enter`(CSI u) → `Ctrl+H` → `Space` → `/prss` 查找 →
设置栏改项数 → 层级调到 2 层并深展开 → 1 层末子链下钻 → `Ctrl+Y` → `Ctrl+D` + `Alt+↓` → `(N)` 徽标 →
解析错误不建节点 → 改参数重置树 → `Ctrl+K` → `Ctrl+G` → `Ctrl+X` 回提示符 →
窗口尺寸变化自动重绘 → `list` / `expand` / 错误 id / `--expr` CLI 行 / 缺表达式提示。
默认表全量自检不再放进 pty 测试，避免被 `pcf-omega-mn` 这类重记号拖死。

`--version` / `--copyright` 里的编译时间由 `OmegaY.Info` 的 Template Haskell 在编译期取。
GHC 用内容哈希判断是否重编译，`touch` 不会让时间戳刷新；要刷新就先
`ghc -O0 -fforce-recomp -isrc -outputdir .build -c src/OmegaY/Info.hs`，再链接主程序。

`test/probe_crash.py` 是手工探针：对 `up2dbms-v2` 输入会触发上游 `!!` 负索引的
`(0,0)(1,1)`，验证进程存活、状态栏只报「无法展开」；`test/check_defaults.hs` 是
runghc 版的全量默认表自检（较慢，平时用内建 `check-defaults` 即可）。

## 新增/改动的文件

- `app/Main.hs`：改为路由（`--repl` / `--tui` / 无参数且 stdin 是 TTY / 其余仍走 CLI）
- `src/OmegaY/Cli.hs`：原 CLI 主体搬出，新增 `cliRun`（REPL 用，不退出进程）与 `--expr`
- `src/OmegaY/Repl.hs`：提示符与命令分发（`tui`、`help`、`list`、`find`、`expand`、
  `translate`、`translators`、`check-defaults`、`--<CLI 参数>`、`quit`）
- `src/OmegaY/Tui.hs`：TUI 状态机、按键、渲染
- `src/OmegaY/Tui/Term.hs`：终端底层——POSIX 走 termios / ioctl；Windows 优先 kernel32
  控制台 API（GetConsoleMode / ReadConsoleInputW / GetConsoleScreenBufferInfo），
  stdin 不是控制台时自动退回 VT 转义序列（mintty / MSYS2 / Cygwin pty、管道）；
  mintty 下按系统代码页选编码，`EXPANDER2_TTY_ENCODING` 可覆盖
- `src/OmegaY/Ne/NotationTable.hs`：160 个记号按 17 组重组 + `neExpand`
- `test/tui_pty_test.py`：29 项 pty 端到端测试
- `test/tui_pipe_test.py`：管道 / mintty 类 VT 回退冒烟（进 TUI、↓、Ctrl+X、quit）
- `test/probe_crash.py`：上游异常容错探针
- `test/cli_diff.py`：新旧 CLI 逐项对拍（需要 `.build/expander2-hs-orig`）
- 规格文档：`docs/spec-ne-rewritten-ui.md`、`docs/spec-expander2-notation.md`
