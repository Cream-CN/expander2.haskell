# `omega-mn-ver-1-1-prototype`

`omega-mn-ver-1-1-prototype`（显示名 `Omega Mountain Notation ver 1.1 prototype`，Mn 族）是
`ΩMN ver 1.1 试作`（`ΩMN-ver-1.1-试作.js`）在本仓库中的移植版本，只在文本型 `TextCaps`
入口上提供标准基本列。原型文件的署名原文是「由 忆汐Re1i 与 GPT-6 Astra 定义.」。

## 1 与原型的关系

1.1 本记号是原型 JavaScript 的直译，解析器、比较、树形校验、反射搬运（原型的 `actionExpr`）、
`down`/`rfl`/`fsRaw` 与文本输出逐函数对照实现；模块为 `src/OmegaY/Fam/Mn/OmegaMnV11.hs`。

1.2 原型中被本仓库裁掉、未移植的部分：

- `Limit` 哨兵与 `is_limit`：输入 `Limit` 一律 `ERR:SYNTAX`；展开结果不可能是极限。
- `Theta`/`Θ[k]`/`Psi`/`Ψ`/`Eta` 等辅助别名。项目里没有任何记号需要它们，留着就是死代码。
- `FS_short`、`FS_fast`、`nestedVariantRaw`、`fsVariant`：即原型的短基本列与快速变体，
  注册表里也没有对应的 alter 记号。
- HTML 渲染、`fromLegacy*`/`toLegacy*`、`shiftOrdNumbers`/`rowFS`/`down`/`rfl` 等调试导出。

1.3 保留的是标准基本列一条链：`parse` → `checkExpr` → `fsRaw`（variant 固定 `original`）→
`exprText`，与原型 `FS(x,n)` 后接 `stringify(x,{bareRows:true})` 等价。

## 2 语法

2.1 表达式由若干列拼接，列写作 `(条目;条目;…)`，条目写作 `列标:行`。

2.2 列标是从 1 起的整数，必须小于所在列的下标，因此**第一列必为空列 `()`**；同一列内列标严格递减、
行严格递增，行不能是 `0`。

2.3 行是序数或嵌套表达式：序数用 `ω`/`omega`/`w`（大小写不敏感）、`1`、`+`、`^`、`*`、`()`、
`↑↑`/`^^` 书写；嵌套表达式用 `{…}` 包裹，内部规则与顶层相同。

2.4 `--term n` 取标准基本列第 `n` 个成员；`n < 0` 给 `ERR:BAD_INTEGER`，`n > 1000` 给
`ERR:RESOURCE_LIMIT`。

2.5 输出里单行 PrSS 的行会被折叠成序数文本（`canonical`），非 PrSS 的行按列展开输出；嵌套行
按原型 `bareRows` 的习惯不加花括号，所以嵌套输出**不能反解回原结构**——这是原型固有行为，
不是移植缺漏。

## 3 错误码

3.1 所有失败都以 `ERR:<code>` 作为展开结果返回，不抛异常、不写日志：

| 码 | 触发点 |
|---|---|
| `SYNTAX` | 解析器：缺 `(`/`)`/`}`/`:`、序数残缺、尾随字符 |
| `ILLEGAL` | `checkExpr`：列标不小于列下标、同列列标不递减、行不递增、行是 `0` |
| `BAD_INTEGER` | `--term` 为负；解析出的列标小于 1；映射出的系数小于 1 |
| `BAD_CNF` | 序数指数不严格递减（只可能来自内部构造） |
| `NON_FOREST` | `forest`：列标的祖先链断开 |
| `NOT_PRSS` | `canonical`：不是单行 PrSS，回退成嵌套行（不是错误，内部捕获） |
| `DOMAIN` | `down`：末列为空 |
| `RELOCATION` | 反射搬运里列标或行锚点找不到映射 |
| `RESOURCE_LIMIT` | 第 4 章的五条上限 |

## 4 资源上限

4.1 上限与原型 `DEFAULT_LIMITS` 相同：`maxOps=2000000`、`maxColumns=20000`、
`maxDepth=256`、`maxFSIndex=1000`、`maxInputLength=200000`。

## 5 校验

5.1 `test/check_omn.py` 回放 `test/golden_omn.json`；该文件由原型 JavaScript 现算，覆盖普通序数、
嵌套行、相等块复制、错误码与 `term` 边界，共 384 例。

5.2 移植期另做过三批差分语料：22 188 例（浅层随机）、22 383 例（深层与相等块）、1 505 例
（非法与边界），与原型逐字节一致 0 处不一致；语料不入库，只保留 5.1 的精简快照。
