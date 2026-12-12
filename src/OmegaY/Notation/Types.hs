-- Port of notation/registry.hpp.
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

import qualified OmegaY.Guard as Guard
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

-- | Unified entry: the whole result is forced; synchronous exceptions become Left "expansion failed: ...".
expandNotation :: Notation -> String -> Int -> Int -> Either String String
expandNotation n text term param =
  Guard.guardExpand (nId n) text term param (rawExpand n text term param)

rawExpand :: Notation -> String -> Int -> Int -> Either String String
rawExpand n text term param =
  case nCaps n of
    TextCaps expand suffix -> Right (expand text term ++ suffix)
    ParamCaps expand suffix ->
      case nParam n of
        Just (mn, mx, _, _)
          | param < mn || param > mx ->
              Left
                ( "parameter must be between " ++ show mn ++ " and " ++ show mx
                    ++ " (inclusive, integers only)"
                )
        _ -> Right (expand text term param ++ suffix)
    SeqCaps expand suffix
      | term < 1 -> Left "term must be a positive integer"
      | otherwise ->
          let seq = parseSequence text
           in if null seq
                then Left "sequence must not be empty"
                else Right (seqToString (expand seq term) ++ suffix)

-- UI-side pre-check mirroring Expander.cpp; the CLI bypasses it.
uiErrTermNotInt, uiErrTermNotPos, uiErrTermParamNotInt :: String
uiErrTermNotInt = "term must be an integer,\nso why did you type it like that"
uiErrTermNotPos = "term must be a positive integer,\nare you trying to write the sequence backwards into memory?"
uiErrTermParamNotInt = "term and param must both be integers,\nso why did you type it like that"

uiExpand :: Notation -> String -> String -> String -> Either String String
uiExpand n termRaw paramRaw text =
  case nCaps n of
    TextCaps {} ->
      case parseIntStrict termRaw of
        Nothing -> Left uiErrTermNotInt
        Just term
          | term < 1 -> Left uiErrTermNotPos
          | null text -> Left "sequence must not be empty"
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
                        ( "parameter must be between " ++ show mn ++ " and " ++ show mx
                            ++ " (inclusive, integers only)"
                        )
                _ ->
                  if null text
                    then Left "sequence must not be empty"
                    else expandNotation n text term param
    SeqCaps {} ->
      case parseIntStrict termRaw of
        Nothing -> Left "term must be an integer"
        Just term
          | term < 1 -> Left "term must be a positive integer"
          | null (parseSequence text) -> Left "sequence must not be empty"
          | otherwise -> expandNotation n text term 0
