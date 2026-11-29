# expander2.haskell

[![Haskell](https://img.shields.io/badge/Haskell-%235D4F85?logo=haskell&labelColor=333333)](https://www.haskell.org/)[![GHC](https://img.shields.io/badge/GHC-9.14.1-%235D4F85?logo=haskell&labelColor=333333)](https://www.haskell.org/ghc/)


原仓库：`Cream-CN/Expander2`，将计算部分移植为 Haskell

声明：该项目的绝大多数代码系使用人工智能合成

## 互译器（Translator）

与"展开器（记号）"并列的一类功能：**不展开**，只在两种记号的写法之间转换，
保持所表达的序数不变。契约与扩展规则见 [`docs/互译器规范.md`](docs/互译器规范.md)，
实现见 `src/OmegaY/Translator/`。

```bash
expander2-hs --translators                       # 列出全部互译器（id / 展示名 / 方向）
expander2-hs --translate btbms-to-omn            # 从 stdin 读，输出 ωMN
expander2-hs --translate omn-to-btbms --file in.txt
```

九条内置互译器：

| id | 方向 | 覆盖范围 | 来源 |
| --- | --- | --- | --- |
| `identity` | 任意 → 相同 | 任意文本，逐字节原样返回 | C++ `kTranslatorTable` |
| `0y-to-bms` / `bms-to-0y` | 0-Y 序列 ↔ BMS 矩阵 | 正整数序列，分层 ≤ 64 | C++ `translator_0y_bms.hpp` |
| `btbms-to-omn` / `omn-to-btbms` | BTBMS ↔ ωMN | `[0, V(ω²))`，`V(ω²) = (0)(1^(2)(2))` | Python `134258a.py` |
| `btbms-to-omega-y` / `omega-y-to-btbms` | BTBMS ↔ ω-Y 序列 | `[0, Y(1,3,4,2,5,8))` | Python `134258a.py` |
| `omega-y-to-omn` / `omn-to-omega-y` | ω-Y 序列 ↔ ωMN | `[0, Y(1,3,4,2,5,8))` | Python `134258a.py` |

错误文本与 C++ 逐字一致：`互译失败：无法解析输入` / `互译失败：输入超出该互译器的适用范围` /
`互译失败：该表达式暂不支持互译`；互译器是纯函数、全函数，任何输入都不抛异常。

自检：

```bash
python3 test/translator/run.py --bin .build/expander2-hs
```

## 版本与版权

```bash
expander2-hs --version      # 版本号 + 编译器 + 构建档 + 编译时刻（UTC）
expander2-hs --copyright    # 版权横幅与致谢名单
expander2-hs --license      # GPLv3 全文；终端里每 22 行一屏，空格/回车继续，q 退出
```

`--license` 在输出被重定向时（`| less`、`> LICENSE.txt`）不分页，整篇直出，与仓库
根目录 `LICENSE` 逐字节一致。版本号与编译时刻在 `src/OmegaY/Info.hs`（编译期取
UTC 时间戳），许可证正文在 `src/OmegaY/LicenseText.hs`（由 `LICENSE` 生成）。
用 `-DDEBUG` 编译时，横幅里的构建档显示 `Debug`，否则为 `Release`。

## 许可证

本项目以 **GNU 通用公共许可证第 3 版（GPLv3）** 发布，完整条款见 [LICENSE](LICENSE)。
本程序不提供任何担保，包括适销性与特定用途适用性的暗示担保。
