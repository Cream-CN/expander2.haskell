-- | 互译器注册表：唯一登记处，对齐 C++ 侧 @Expander.cpp@ 的 @kTranslatorTable@。
--
-- 新增互译器的流程见 @docs/互译器规范.md@：
--
--   1. 在 @src/OmegaY/Translator/<Name>.hs@ 实现互译函数（纯函数，
--      返回 @Either String String@，错误文本用 'kParseError' / 'kRangeError'
--      / 'kNotSupported'）；
--   2. 在本文件的 'translators' 末尾追加一条 'Translator' 条目；
--   3. 补文档与 golden 用例，跑 @test/translator/run.py@ 自检。
module OmegaY.Translator
  ( Translator (..)
  , translators
  , byTranslatorId
  , runTranslator
  ) where

import Data.List (find)
import OmegaY.Translator.Types

import qualified OmegaY.Translator.BtbmsOmn as BtbmsOmn
import qualified OmegaY.Translator.ZeroYBms as ZeroYBms

-- | 全部互译器（顺序即 UI 下拉框 / CLI 列表顺序）。
--
-- 前三条移植自 C++ 侧 @kTranslatorTable@（identity / 0y-to-bms / bms-to-0y）；
-- 其余六条的核心逻辑提取自 Python 参考实现 @134258a.py@（BTBMS / ωMN / ω-Y
-- 三向互译，覆盖 @[0, V(omega^2))@）。
translators :: [Translator]
translators =
  [ Translator
      { trDisplayName = "恒等互译器"
      , trId = "identity"
      , trSource = "任意"
      , trTarget = "相同（不改变）"
      , trDescription =
          "占位互译器：把输入原样返回，作为互译器框架的基线与调试工具。"
            ++ "选中它输入任意文本，点击“互译”后输出应与输入逐字节一致。"
      , trTranslate = id
      }
  , Translator
      { trDisplayName = "0-Y → BMS"
      , trId = "0y-to-bms"
      , trSource = "0-Y 序列"
      , trTarget = "BMS 矩阵"
      , trDescription =
          "用山脉图把 0-Y(a1,...,an) 互译为等价 BMS 矩阵文本 (a,b,c)(d,e,f)...；"
            ++ "输入为正整数逗号序列（可带 0-Y(...) 外壳）。"
      , trTranslate = renderResult . ZeroYBms.zeroYToBms
      }
  , Translator
      { trDisplayName = "BMS → 0-Y"
      , trId = "bms-to-0y"
      , trSource = "BMS 矩阵"
      , trTarget = "0-Y 序列"
      , trDescription =
          "反着用山脉图，把 BMS 矩阵文本 (a,b,c)(d,e,f)... 互译为等价的 0-Y 序列"
            ++ "（逗号分隔正整数）。"
      , trTranslate = renderResult . ZeroYBms.bmsToZeroY
      }
  , Translator
      { trDisplayName = "BTBMS → ωMN"
      , trId = "btbms-to-omn"
      , trSource = "BTBMS"
      , trTarget = "ωMN"
      , trDescription =
          "把 BTBMS 表达式互译为等价的 ωMN 写法（精确互译，覆盖 [0, V(ω²))，"
            ++ "V(ω²) = (0)(1^(2)(2)) = ()(,,1)(,2)(,1)(,4,,4)(,5,,4)）。"
      , trTranslate = renderResult . BtbmsOmn.btbmsToOmn
      }
  , Translator
      { trDisplayName = "ωMN → BTBMS"
      , trId = "omn-to-btbms"
      , trSource = "ωMN"
      , trTarget = "BTBMS"
      , trDescription =
          "把 ωMN 表达式互译为等价的 BTBMS 写法（精确互译，覆盖 [0, V(ω²))）。"
      , trTranslate = renderResult . BtbmsOmn.omnToBtbms
      }
  , Translator
      { trDisplayName = "BTBMS → ω-Y"
      , trId = "btbms-to-omega-y"
      , trSource = "BTBMS"
      , trTarget = "ω-Y 序列"
      , trDescription =
          "把 BTBMS 表达式互译为等价的 ω-Y 序列（逗号分隔正整数；覆盖 [0, Y(1,3,4,2,5,8))）。"
      , trTranslate = renderResult . BtbmsOmn.btbmsToOmegaY
      }
  , Translator
      { trDisplayName = "ω-Y → BTBMS"
      , trId = "omega-y-to-btbms"
      , trSource = "ω-Y 序列"
      , trTarget = "BTBMS"
      , trDescription =
          "把 ω-Y 序列互译为等价的 BTBMS 表达式（覆盖 [0, Y(1,3,4,2,5,8))）。"
      , trTranslate = renderResult . BtbmsOmn.omegaYToBtbms
      }
  , Translator
      { trDisplayName = "ω-Y → ωMN"
      , trId = "omega-y-to-omn"
      , trSource = "ω-Y 序列"
      , trTarget = "ωMN"
      , trDescription =
          "把 ω-Y 序列互译为等价的 ωMN 表达式（覆盖 [0, Y(1,3,4,2,5,8))）。"
      , trTranslate = renderResult . BtbmsOmn.omegaYToOmn
      }
  , Translator
      { trDisplayName = "ωMN → ω-Y"
      , trId = "omn-to-omega-y"
      , trSource = "ωMN"
      , trTarget = "ω-Y 序列"
      , trDescription =
          "把 ωMN 表达式互译为等价的 ω-Y 序列（覆盖 [0, Y(1,3,4,2,5,8))）。"
      , trTranslate = renderResult . BtbmsOmn.omnToOmegaY
      }
  ]

-- | 按 id 查互译器（id 全局唯一）。
byTranslatorId :: String -> Maybe Translator
byTranslatorId ident = find ((== ident) . trId) translators

-- | 跑一个互译器；错误文本与结果共用同一字符串通道（同 C++ 契约）。
runTranslator :: Translator -> String -> String
runTranslator = trTranslate
