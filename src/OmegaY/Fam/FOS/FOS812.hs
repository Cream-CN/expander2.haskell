-- First-order fragment over FOS 2.0 §7; gaps in docs/FOS/OPEN.md 1.5.
module OmegaY.Fam.FOS.FOS812
  ( expandFOS812L1
  , fos812L1Notation
  ) where

import OmegaY.Fam.FOS.Nested (parentIndex)
import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation, textNotation)

expandFOS812L1 :: Term -> Int -> Either String Term
expandFOS812L1 t n0 =
  case t of
    N _ -> Right t
    S [] -> Right (S [])
    S xs
      | any (not . isNat) xs -> Left errNested
      | otherwise ->
          let n = max 1 n0
              vals = [v | N v <- xs]
           in case reverse vals of
                [] -> Right (S [])
                1 : _ -> Right (S (init xs))
                _ ->
                  case parentIndex xs (length xs - 1) of
                    Nothing -> Right (S xs)
                    Just r ->
                      let badPart = take (length xs - 1 - r) (drop r xs)
                       in Right (S (take r xs ++ concat (replicate n badPart)))
 where
  errNested = "ERR:FOS812 implements only the first-order fragment (input contains nested terms)"

fos812L1Notation :: Notation
fos812L1Notation =
  textNotation
    "fos812-l1"
    "FOS812 first-order fragment"
    ["FOS", "FOS812", " first order", "fragment"]
    (\txt n ->
       case parseExpr txt of
         Left e -> e
         Right t ->
           case expandFOS812L1 t (max 1 n) of
             Left e -> e
             Right r -> renderTop r)
    ""
