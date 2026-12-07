-- 互译器唯一登记处：顺序即 CLI 与 UI 下拉框的顺序。新增一条要同时补 golden 用例，
-- 流程见 docs/互译器规范.md。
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

translators :: [Translator]
translators =
  [ Translator
      { trDisplayName = "identity translator"
      , trId = "identity"
      , trSource = "any"
      , trTarget = "same (unchanged)"
      , trDescription =
          "identity translator: returns the input unchanged; a baseline and debugging tool for the translator framework."
            ++ "select it and type any text; after clicking \"translate\" the output should match the input byte for byte."
      , trTranslate = id
      }
  , Translator
      { trDisplayName = "0-Y -> BMS"
      , trId = "0y-to-bms"
      , trSource = " 0-Y sequence"
      , trTarget = " BMS matrix"
      , trDescription =
          "uses the mountain diagram to translate 0-Y(a1,...,an) into the equivalent BMS matrix text (a,b,c)(d,e,f)...; "
            ++ "input is a comma-separated sequence of positive integers (optionally wrapped in 0-Y(...))."
      , trTranslate = renderResult . ZeroYBms.zeroYToBms
      }
  , Translator
      { trDisplayName = "BMS -> 0-Y"
      , trId = "bms-to-0y"
      , trSource = " BMS matrix"
      , trTarget = " 0-Y sequence"
      , trDescription =
          "uses the mountain diagram backwards to translate BMS matrix text (a,b,c)(d,e,f)... into the equivalent 0-Y sequence"
            ++ " (comma-separated positive integers)."
      , trTranslate = renderResult . ZeroYBms.bmsToZeroY
      }
  , Translator
      { trDisplayName = "BTBMS -> wMN"
      , trId = "btbms-to-omn"
      , trSource = "BTBMS"
      , trTarget = "wMN"
      , trDescription =
          "translates BTBMS expressions into the equivalent wMN form (exact translation, covers [0, V(w^2)), "
            ++ "V(w^2) = (0)(1^(2)(2)) = ()(,,1)(,2)(,1)(,4,,4)(,5,,4))."
      , trTranslate = renderResult . BtbmsOmn.btbmsToOmn
      }
  , Translator
      { trDisplayName = "wMN -> BTBMS"
      , trId = "omn-to-btbms"
      , trSource = "wMN"
      , trTarget = "BTBMS"
      , trDescription =
          "translates wMN expressions into the equivalent BTBMS form (exact translation, covers [0, V(w^2)))."
      , trTranslate = renderResult . BtbmsOmn.omnToBtbms
      }
  , Translator
      { trDisplayName = "BTBMS -> w-Y"
      , trId = "btbms-to-omega-y"
      , trSource = "BTBMS"
      , trTarget = "w-Y sequence"
      , trDescription =
          "translates BTBMS expressions into the equivalent w-Y sequence (comma-separated positive integers; covers [0, Y(1,3,4,2,5,8)))."
      , trTranslate = renderResult . BtbmsOmn.btbmsToOmegaY
      }
  , Translator
      { trDisplayName = "w-Y -> BTBMS"
      , trId = "omega-y-to-btbms"
      , trSource = "w-Y sequence"
      , trTarget = "BTBMS"
      , trDescription =
          "translates w-Y sequences into the equivalent BTBMS expression (covers [0, Y(1,3,4,2,5,8)))."
      , trTranslate = renderResult . BtbmsOmn.omegaYToBtbms
      }
  , Translator
      { trDisplayName = "w-Y -> wMN"
      , trId = "omega-y-to-omn"
      , trSource = "w-Y sequence"
      , trTarget = "wMN"
      , trDescription =
          "translates w-Y sequences into the equivalent wMN expression (covers [0, Y(1,3,4,2,5,8)))."
      , trTranslate = renderResult . BtbmsOmn.omegaYToOmn
      }
  , Translator
      { trDisplayName = "wMN -> w-Y"
      , trId = "omn-to-omega-y"
      , trSource = "wMN"
      , trTarget = "w-Y sequence"
      , trDescription =
          "translates wMN expressions into the equivalent w-Y sequence (covers [0, Y(1,3,4,2,5,8)))."
      , trTranslate = renderResult . BtbmsOmn.omnToOmegaY
      }
  ]

byTranslatorId :: String -> Maybe Translator
byTranslatorId ident = find ((== ident) . trId) translators

runTranslator :: Translator -> String -> String
runTranslator = trTranslate
