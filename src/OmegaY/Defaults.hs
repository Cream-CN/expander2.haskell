-- | 默认表达式表：给每个记号挑一条能正常解析的示例，供 REPL 自检使用。
module OmegaY.Defaults
  ( defaultExprFor
  , defaultMayDiverge
  ) where

import Data.List (isPrefixOf, isSuffixOf)
import Data.Maybe (fromMaybe, listToMaybe)
import OmegaY.Ne.NotationTable (NeNotation (..))

defaultExprFor :: NeNotation -> String
defaultExprFor n = fromMaybe groupDef (overrideExpr n)
  where
    groupDef = fromMaybe "(0,0)(1,1)" (listToMaybe (groupCandidates (neGroup n)))

-- | 默认表达式按设计就会发散的记号。它们保留为终止性/求值行为的测试样例，
--   但自动自检不能真的去求值，否则纯计算无法被 timeout 打断。
defaultMayDiverge :: NeNotation -> Bool
defaultMayDiverge n = neId n `elem` ["pcf-omega-mn"]

-- | 各分组惯用的表达式形状（按展开成功率排序）。
groupCandidates :: String -> [String]
groupCandidates g = case g of
  "Basic" -> ["0,1,2", "1,2,3", "0"]
  "BMS" -> ["(0,0)(1,1)", "(0,0)", "(0)(1)"]
  "MRSS" -> ["1,1", "1,2", "0,1"]
  "BM-like" -> ["(1)(2)", "(0)(1)", "(1)"]
  "GMS" -> ["(0)(0,0)(1,0)", "(0)", "(0)(1)"]
  "Tree" -> ["()(1,1)", "()", "(1,1)"]
  "1ynss" -> ["(1)(2)", "(1)", "(0)(1)"]
  "DEN" -> ["(1,0)1;0", "1;0", "1"]
  "Ton" -> ["00C", "0C", "C"]
  "MN" -> ["()(,1)", "(,1)", "()"]
  "UPMN" -> ["(1)(2)", "(1)", "(0)(1)"]
  "DBMS" -> ["(1^1)(2^1)", "(1^1)", "(0)"]
  "AW2MN" -> ["(1)(2)", "(0)(1)", "(0)"]
  "Y-seq" -> ["1,1", "1,2", "1"]
  "XY" -> ["1,1", "1", "1,2"]
  "11242" -> ["[][(1,0,1)]", "[]", "[(1,0,1)]"]
  _ -> ["(0,1)", "()", "(0)", "0,1"]

overrideExpr :: NeNotation -> Maybe String
overrideExpr n
  | Just v <- lookup i exactIds = Just v
  | i == "pcf-omega-mn" = Just "(1:1)"
  | i == "ipd" = Just "A1[2]"
  | Just v <- listToMaybe [v | (p, v) <- overrides, p `isPrefixOf` i] = Just v
  | "mn" `isSuffixOf` i = Just "(,1)"
  | otherwise = Nothing
  where
    i = neId n
    -- 实测校正过的具体 id（优先于按前缀的猜测）
    exactIds :: [(String, String)]
    exactIds =
      [ ("blp", "(1,0)1")
      , ("iblp", "(1,0)1")
      , ("up2dbms-v2", "(1)(2)")
      -- FOS：这些读法的“冲突样例”本身按设计就不合法（docs/FOS/OPEN.md 1.5.3），
      -- 默认表达式改用同语料里合法、且能正常展开的样例，避免 UI 一进去就报错。
      , ("pv812-one-struct", "(1,(1,2))")
      , ("pv812-root-direct", "(1,(1,2))")
      , ("pv812-pad-off", "(0,1,2,2)")
      , ("pv-ppmpn-0209", "(((1,0,1,1),(1,0,2,1)),((2,0,1,5),(1,0,1,1)))")
      , ("pv-ppmpn-0312", "(((1,0,1,1),(1,0,2,1)),((2,0,1,5),(1,0,1,1)))")
      , ("pv-ppmpn-col0", "(((1,0,1,1),(1,0,2,1)),((2,0,1,5),(1,0,1,1)))")
      , ("pv-ppmpn-leg-max", "(((1,0,1,1),(1,0,2,1)),((2,0,1,5),(1,0,1,1)))")
      -- Mn 的列条目必须写成 序号:序数；(,1) 是旧的分组猜测，解析器不接受。
      , ("e0mn", "(1:1)")
      , ("strong-e0mn", "(1:1)")
      , ("omega-marked-row-ms", "()(1^1)")
      , ("tms2.1.120822", "()")
      -- MnUp2 系（up2dbms / s*dbms / ts*dbms）用 (1)(2) 这种列文本，
      -- 不能直接喂 BMS 的 (1^1)(2^1)。
      , ("up2dbms-v1", "(1)(2)")
      , ("up2dbms-v1b-plus", "(1)(2)")
      , ("up2dbms-v1c", "(1)(2)")
      , ("s2dbms", "(1)(2)")
      , ("s-omega-dbms", "(1^(1,1))")
      , ("s-omega-dbms-v2", "(1^(1))")
      , ("s-omega-dbms-v3", "(1^(1@1))")
      , ("s-omega-p1-dbms", "(1^(1@w))")
      , ("s-omega2-dbms", "(1^(1@w))")
      , ("s-omega-square-dbms", "(1^(1@w))")
      , ("ts-2-dbms", "(0)(0)")
      , ("ts-omega-dbms", "(1^(1@w))")
      -- 11242 的文本型列列表
      , ("srd", "[0][][0]")
      , ("rpd", "A2[2][0]")
      , ("ard", "[][(0,0,0),(0,0,0)][(0,1,1)][]")
      ]
    overrides :: [(String, String)]
    overrides =
      [ ("empty", "1,2")
      , ("prss", "0,0,1,1")
      , ("pps", "0,0,1,1")
      , ("wpps4", "0,0,1,1")
      , ("tpps4", "0,0,1,1")
      , ("ewpps4", "0,0,1,1")
      , ("spps4", "0,0,1,1")
      , ("2-pps4", "0,0,1,1")
      , ("omega-y", "1,2")
      , ("mrss121", "1,1,2")
      , ("epsilon-y", "1,2")
      , ("g-y", "1,1")
      , ("xy-", "1,1")
      , ("bms", "(0,0)(1,1)")
      , ("upms", "(1)(2)")
      , ("bsm", "(1)(2)")
      , ("bhm", "(1)(2)")
      , ("1-bm-bhm", "(1)(2)")
      , ("2-bm-bhm", "(1)(2)")
      , ("3-bm-bhm", "(1)(2)")
      , ("cms", "(1)(2)")
      , ("dsm", "(1)(2)")
      , ("blm", "(1)(2)")
      , ("wmm", "(1)(2)")
      , ("gms", "(0)(0,0)(1,0)")
      , ("lpms", "(0,0)(1,0)")
      , ("lptss", "(0,0)(1,0)")
      , ("tbm", "()(1,1)")
      , ("tupms", "()(1,1)")
      , ("btbm", "()(1,1)")
      , ("bbm", "()(1,1)")
      , ("-1y-(n+1)ss", "(1)(2)")
      , ("t--1y-(n+1)ss", "(1)(2)")
      , ("bt1ynss", "(1)(2)")
      , ("bt2ynss", "(1)(2)")
      , ("bt3ynss", "(1)(2)")
      , ("btlynss", "(1)(2)")
      , ("abs-bm1ynss", "(1)(2)")
      , ("rel-bm1ynss", "(1)(2)")
      , ("den1", "(1,0)1;0")
      , ("ton-", "00C")
      , ("up1mn", "(1)(2)")
      , ("up2mn", "(1)(2)")
      , ("dbms", "(1^1)(2^1)")
      , ("a-omega2-mn", "()(,1)")
      , ("weak-a-omega2-mn", "()(,1)")
      , ("srd", "[][(1,0,1)]")
      , ("rpd", "[][(1,0,1)]")
      , ("ard", "[][(1,0,1)]")
      , ("fos-ordseq", "(0,1)")
      , ("bfos-l1", "(0,1)")
      , ("fos812-l1", "(0,1)")
      , ("pv812-ps-strict", "(1,(1,2))")
      , ("pv812-ps-loose", "(1,(1,2))")
      , ("pv812-one-struct", "(1,(1,(1)))")
      , ("pv812-one-value", "(1,(1,(1)))")
      , ("pv812-root-direct", "(1,(1,2),(1,2,2))")
      , ("pv812-root-proj", "(1,(1,2),(1,2,2))")
      , ("pv812-pad-off", "(1,2)")
      , ("pv812-pad-on", "(1,2)")
      ]
