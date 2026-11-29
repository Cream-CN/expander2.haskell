# 00 通用骨架

## 1 范围

1.1 本文规定全部 119 个记号（id）在进入各族实现函数之前共同执行的流程，包括命令行参数采集、缺省值、表达式读入、注册表查表、按工具类型分派、通用错误文本，以及输入与输出的文本格式。

1.2 本文不规定各族实现函数内部的行为。展开、比较、显示等算法由各族手册规定；族手册仅规定该族进入实现函数之后发生的事项，本文所列流程不在族手册中重复陈述。

1.3 本文适用于 `expander2-hs` 命令行入口与 `Notation.Types` 分派层，不适用于 `uiExpand` 界面层路径（该路径的选择见 4.4.2）。

## 2 规范性引用文件

下列文件中的条款通过本文的引用而成为本文的条款。凡注行号者，以该行号处的定义或调用为准。

- `app/Main.hs`（第 24、37、47、50、51、53、54-55、58 行）：参数采集、缺省值、表达式读入、查表、分派与输出。
- `src/OmegaY/Registry.hs`（第 199 行，`Registry.byId`）：id 到记号配置的映射查询。
- `src/OmegaY/Notation/Types.hs`（第 43-46、54-58、61-80、70-72、75、79、89-92 行）：工具类型、注册构造器、分派函数与通用错误。
- `src/OmegaY/Parse.hs`（第 16、41、65、77、101-102、127-129、137 行）：序列与矩阵的解析及输出。
- `docs/diagrams/03-main-flow/`：4.1 所列流程的 22 节点图示。
- `docs/diagrams/04-kernel-flow/`：五条内核链的图示，族手册据此指认所属链。
- `docs/CONTRACT.md`：符合性判定基准。
- `docs/notation-flows/<族名>/README.md`：各族手册，逐族列出实现函数之后的行为与族内错误。

## 3 术语和定义

3.1 记号（notation）
由注册表登记、经 `--id` 选择的展开单元。本文所称 id 即记号的标识串。

3.2 工具类型（Caps）
记号在 `nCaps` 中携带的类型标签，取 `TextCaps`、`ParamCaps`、`SeqCaps` 三者之一，决定分派层的校验项与实现函数的签名。

3.3 接线
注册构造器把展开函数挂到 `nCaps` 上的动作。已接线的函数称生效函数，未接线的函数称死代码。

3.4 活入口（生效函数）
同一文件内存在两支实现函数时，实际经注册表被调用的一支。经 `textAlterNotation` 或 `paramAlterNotation` 注册者，活入口为第二个参数。

3.5 残枝
原实现中某项特性被移除后仍保留在源码、且未经注册表接线的函数分支。残枝不参与运行，手册应标为「未接线」。

3.6 兜底
实现函数在输入缺省、为零或越界时自行采用的替代值或替代路径，例如 `max 1 n0`。

3.7 固有异常（quirk）
与 C++ 参考实现保持一致、但不符合常规预期的行为。该行为的描述应照原样保留。

3.8 后缀（suffix）
`nCaps` 中携带的固定字符串，附加于族实现所返回串的末尾。

3.9 共用骨架
族手册所称的共用骨架，指该族全部 id 共同执行的实现步骤（族手册 4.1）。本文所称通用骨架，指全部记号共同执行的前置流程，即 4.1 至 4.6。二者分属不同层次，不得混称。

## 4 要求

### 4.1 调用流程

4.1.1 命令行接口按下式调用。

```
expander2-hs --id <id> [--term N] [--param N] [--file <path>]
```

4.1.2 参数采集由 `app/Main.hs:37`（`getArgs`）经 `collect`（`app/Main.hs:58`）执行。仅识别 `--help`、`--list`、`--id`、`--term`、`--param`、`--file`；其他 `--x` 形式应报「未知参数：x」，裸参数应报「多余的位置参数：x」。

4.1.3 缺省值取 `opts0`（`app/Main.hs:24`）：`--term` 缺省为 0，`--param` 缺省为 0。

4.1.4 表达式读入见 `app/Main.hs:47`：给定 `--file` 时读取该文件，否则读取标准输入（`getContents`，整段文本原样读入）。

4.1.5 查表经 `app/Main.hs:50` 调用 `Registry.byId`（`src/OmegaY/Registry.hs:199`）。id 未登记时应打印 `ERR_NO_NOTATION`（`app/Main.hs:51`）并执行 `exitFailure`。

4.1.6 分派经 `app/Main.hs:53` 调用 `Notation.Types.expandNotation`（`src/OmegaY/Notation/Types.hs:61`）。分派层应按 4.2 的规定执行相应校验，再调用族实现。

4.1.7 输出见 `app/Main.hs:54-55`：返回 `Left` 时应打印 `ERR:<文本>`，返回 `Right` 时应打印结果串。

4.1.8 判据顺序：`byId` 应先于工具类型校验。id 写错时输出应仅为 `ERR_NO_NOTATION`，族内错误不应出现。

### 4.2 工具类型与分派

4.2.1 三种工具类型的构造者、实现签名与分派行为按表 1 执行（`Types.hs:61-80`）。表中单元格文字与代码片段逐字保留。

表 1 工具类型与分派行为

| 型 | 构造者 | 实现签名 | `expandNotation` 做的事 |
|---|---|---|---|
| `TextCaps` | `textNotation` / `textAlterNotation` | `String -> Int -> String`（文本, term） | 直接 `expand text term ++ suffix`，不做任何校验 |
| `ParamCaps` | `paramNotation` / `paramAlterNotation` | `String -> Int -> Int -> String`（文本, term, param） | 先查 `nParam` 的 `(mn,mx)` 区间，再 `expand text term param ++ suffix` |
| `SeqCaps` | `seqNotation` | `[Int] -> Int -> [Int]`（整数序列, term） | `term < 1` 先拦；再 `parseSequence text`，空则拦；最后 `seqToString (expand seq term) ++ suffix` |

4.2.2 `nParam` 的取值形如 `Just (min, max, default, label)`。四个字段依次用于：区间校验下界、区间校验上界、界面预填值、输入框标签。

### 4.3 通用错误文本

4.3.1 分派层产生的错误文本按表 2 逐字照抄，标点与措辞不作改写。

表 2 通用错误文本

| 条件 | 文本 | 出处 |
|---|---|---|
| `ParamCaps` 且 `param < mn` 或 `param > mx` | `参数必须是 <mn> 到 <mx> 之间的整数` | `Types.hs:70-72` |
| `SeqCaps` 且 `term < 1` | `项数必须为正整数` | `Types.hs:75` |
| `SeqCaps` 且 `parseSequence text` 为空 | `序列不能为空` | `Types.hs:79` |
| id 未注册 | `ERR_NO_NOTATION`（无 `ERR:` 前缀） | `app/Main.hs:51` |

4.3.2 `expandNotation` 仅产生表 2 前三行的文本。族实现可自行返回 `Left`，其错误文本由各族手册逐条列全。

### 4.4 未校验项与固有异常

4.4.1 `term` 的正负不经校验（`TextCaps` 与 `ParamCaps` 路径）。`--term 0` 或缺省值 0 应原样传入实现函数，由实现自行兜底，例如 `max 1 n0`。仅 `SeqCaps` 在 `Types.hs:75` 拦截 `term < 1`。

4.4.2 空文本不经校验（`TextCaps` 与 `ParamCaps` 路径）。空表达式应照常传入实现，通常展开为空串。界面层的三句提示语（`Types.hs:89-92`，例如 `项数必须是整数，\n所以说你为什么要这样输入`）属于 `uiExpand`，命令行路径不经该分支。

4.4.3 `ERR:` 前缀不影响退出码。`app/Main.hs:54` 仅执行 `putStrLn ("ERR:" ++ err)`，不再执行 `exitFailure`；仅 `ERR_NO_NOTATION` 导致非零退出。

4.4.4 4.4.1 至 4.4.3 所列行为属 3.7 定义的固有异常，其行为描述应保留，不作修正。

### 4.5 输入与输出文本格式

4.5.1 序列

4.5.1.1 输入为逗号分隔的整数。`parseSequence`（`src/OmegaY/Parse.hs:16`）应按 `,` 切分，去除空白后逐段 `stoi`（`Parse.hs:41`）。

4.5.1.2 解析失败的段应静默丢弃。全部段被丢弃时应得 `[]`，并触发「序列不能为空」。

4.5.1.3 输出由 `seqToString`（`Parse.hs:65`）产生：空序列打印 `[]`，其余以逗号连接。

4.5.2 矩阵

4.5.2.1 输入形式为 `(a,b)(c,d)[n]`。

4.5.2.2 `parseMatrix`（`Parse.hs:77`）的第一遍由 `maxRowCount` 统计括号内最大逗号数，据此确定行数；第二遍由 `secondPass` 逐列落数，短列补 0。

4.5.2.3 `[` 之后的十进制串即默认 term。

4.5.2.4 负号被吞掉：C++ 原实现的 `sign` 只赋值不使用（`Parse.hs:101-102`、`127-129`），故 `(-1,0)` 读作 `(1,0)`。该行为属 3.7 定义的固有异常。

4.5.2.5 输出由 `matrixToString`（`Parse.hs:137`）产生：仅当 `term > 0` 时在尾部追加 `[term]`。

4.5.3 后缀

4.5.3.1 族实现返回的串末尾应一律拼接 `suffix`，即 `nCaps` 中携带的串。多数 id 的 `suffix` 为 `""`，`empty` 的为 `"  (尚在重构中)"`。

4.5.3.2 后缀不受 term 影响，仅表示该版本的重构状态。

### 4.6 注册构造器与生效函数

4.6.1 四个注册构造器中有两个丢弃第一个展开函数参数（`Types.hs:43-46`、`Types.hs:54-58`）。接线结果按表 3 执行。

表 3 注册构造器与生效函数

| 构造器 | 注册进 `nCaps` 的函数 | 哪个是死代码 |
|---|---|---|
| `textNotation` | 第 1 个（`expand`） | 无 |
| `textAlterNotation` | 第 2 个（`alter`） | 第 1 个（`_expand`，FS 版）被丢弃 |
| `paramNotation` | 第 1 个（`expand`） | 无 |
| `paramAlterNotation` | 第 2 个（`alter`） | 第 1 个被丢弃 |

4.6.2 经 `textAlterNotation` 或 `paramAlterNotation` 注册的 id，其手册的入口条款应写第二个参数（`expandAlter`、`expandNAlter`、`expandTextAlter`、`expandBt3Alter` 等）。

4.6.3 将 `expandText`、`expandFs`、`expandBt3` 写为入口函数与注册表不符：该支未经接线，属 3.5 定义的残枝。该残枝由 C++ 侧 `FS_alter` 移除后遗留。

4.6.4 同一文件内两支实现函数并存时，手册应在入口条款写明另一支未接线。

### 4.7 与图示产物的接口

4.7.1 `docs/diagrams/03-main-flow/` 为 4.1 所列流程的 22 节点版本。族手册的流程图应自「族实现函数被调用」节点起画，不重复绘制命令行段。

4.7.2 `docs/diagrams/04-kernel-flow/` 列有五条内核链：矩阵系、ω-Y·MrSS 系、X-Y 系、序数系、基础序列系。族手册应在 1 范围内指认所属链。

## 5 验证

5.1 符合性以两项基准判定：与 C++ 参考实现逐字节一致；错误文本照抄。基准细则见 `docs/CONTRACT.md`。
