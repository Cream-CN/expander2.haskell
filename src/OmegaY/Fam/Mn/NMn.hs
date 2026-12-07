module OmegaY.Fam.Mn.NMn
  ( nMnNotation
  ) where

import OmegaY.Notation.Types (Notation, textAlterNotation)
import OmegaY.Fam.Mn.SmnShare

errText :: String
errText = "parse failed; check for full-width parentheses, commas or semicolons"

expandImpl :: Int -> Bool -> String -> Int -> String
expandImpl n longer text term0 =
  let term = max 1 term0
   in case fromDisplay text of
               Nothing -> errText
               Just m
                 | null m -> ""
                 | null (last m) -> mountainDisplay (init m) False
                 | otherwise -> mountainDisplay (expand m term (not longer)) False

nMnNotation :: Int -> String -> String -> Notation
nMnNotation n ident name =
  textAlterNotation ident name []
    (expandImpl n False)
    (expandImpl n True)
    ""
