-- 对应 C++ notation/registry.hpp
module OmegaY.Notation.Types
  ( Caps (..)
  , Notation (..)
  , seqNotation
  , textNotation
  , textAlterNotation
  , paramNotation
  , paramAlterNotation
  , expandNotation
  , uiExpand
  ) where

import OmegaY.Parse (parseIntStrict, parseSequence, seqToString)

data Caps
  = SeqCaps ([Int] -> Int -> [Int]) String
  | TextCaps (String -> Int -> String) String
  | ParamCaps (String -> Int -> Int -> String) String

data Notation = Notation
  { nId :: String
  , nName :: String
  , nTags :: [String]
  , nParam :: Maybe (Int, Int, Int, String)
  , nCaps :: Caps
  }

seqNotation :: String -> String -> [String] -> ([Int] -> Int -> [Int]) -> String -> Notation
seqNotation ident name tags expand suffix =
  Notation ident name tags Nothing (SeqCaps expand suffix)

textNotation :: String -> String -> [String] -> (String -> Int -> String) -> String -> Notation
textNotation ident name tags expand suffix =
  Notation ident name tags Nothing (TextCaps expand suffix)

-- 旧 FS 分支已从 C++ 侧移除，_expand 只为对齐调用点保留，展开一律走 alter。
textAlterNotation :: String -> String -> [String] -> (String -> Int -> String)
                  -> (String -> Int -> String) -> String -> Notation
textAlterNotation ident name tags _expand alter suffix =
  Notation ident name tags Nothing (TextCaps alter suffix)

paramNotation :: String -> String -> [String] -> (Int, Int, Int, String)
              -> (String -> Int -> Int -> String) -> String -> Notation
paramNotation ident name tags prm expand suffix =
  Notation ident name tags (Just prm) (ParamCaps expand suffix)

paramAlterNotation :: String -> String -> [String] -> (Int, Int, Int, String)
                   -> (String -> Int -> Int -> String) -> (String -> Int -> Int -> String)
                   -> String -> Notation
paramAlterNotation ident name tags prm _expand alter suffix =
  Notation ident name tags (Just prm) (ParamCaps alter suffix)

expandNotation :: Notation -> String -> Int -> Int -> Either String String
expandNotation n text term param =
  case nCaps n of
    TextCaps expand suffix -> Right (expand text term ++ suffix)
    ParamCaps expand suffix ->
      case nParam n of
        Just (mn, mx, _, _)
          | param < mn || param > mx ->
              Left
                ( "参数必须是 " ++ show mn ++ " 到 " ++ show mx
                    ++ " 之间的整数"
                )
        _ -> Right (expand text term param ++ suffix)
    SeqCaps expand suffix
      | term < 1 -> Left "项数必须为正整数"
      | otherwise ->
          let seq = parseSequence text
           in if null seq
                then Left "序列不能为空"
                else Right (seqToString (expand seq term) ++ suffix)

-- UI 层前置校验：提示语与判定顺序逐字复刻 Expander.cpp，CLI 不走这条路。
-- termRaw / paramRaw 是输入框原文，按 std::stoi 的成败语义判定。
uiErrTermNotInt, uiErrTermNotPos, uiErrTermParamNotInt :: String
uiErrTermNotInt = "项数必须是整数，\n所以说你为什么要这样输入"
uiErrTermNotPos = "项数必须为正整数，\n你难道要尝试向内存反方向写入序列吗"
uiErrTermParamNotInt = "项数与参数都必须是整数，\n所以说你为什么要这样输入"

uiExpand :: Notation -> String -> String -> String -> Either String String
uiExpand n termRaw paramRaw text =
  case nCaps n of
    TextCaps {} ->
      case parseIntStrict termRaw of
        Nothing -> Left uiErrTermNotInt
        Just term
          | term < 1 -> Left uiErrTermNotPos
          | null text -> Left "序列不能为空"
          | otherwise -> expandNotation n text term 0
    ParamCaps {} ->
      case (parseIntStrict termRaw, parseIntStrict paramRaw) of
        (Nothing, _) -> Left uiErrTermParamNotInt
        (_, Nothing) -> Left uiErrTermParamNotInt
        (Just term, Just param)
          | term < 1 -> Left uiErrTermNotPos
          | otherwise ->
              case nParam n of
                Just (mn, mx, _, _)
                  | param < mn || param > mx ->
                      Left
                        ( "参数必须是 " ++ show mn ++ " 到 " ++ show mx
                            ++ " 之间的整数"
                        )
                _ ->
                  if null text
                    then Left "序列不能为空"
                    else expandNotation n text term param
    SeqCaps {} ->
      case parseIntStrict termRaw of
        Nothing -> Left "项数必须是整数"
        Just term
          | term < 1 -> Left "项数必须为正整数"
          | null (parseSequence text) -> Left "序列不能为空"
          | otherwise -> expandNotation n text term 0
