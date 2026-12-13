-- Max-coincidence layer only; not registered, not a full 3.3 implementation.
module OmegaY.Fam.FOS.Coincide
  ( coincideAdd
  , coincideAddWith
  , coincideAdd812L1
  ) where

import OmegaY.Fam.FOS.BFOS (subsequence1)

import OmegaY.Fam.FOS.Syntax

coincideAddWith :: Term -> Term -> (Int, Term)
coincideAddWith a b =
  case [k | k <- [0 .. length xs], drop k xs == take (length xs - k) ys] of
    (k : _) -> (k, S (take k xs ++ ys))
    [] -> (length xs, S (xs ++ ys))
 where
  xs = asItems a
  ys = asItems b

coincideAdd :: Term -> Term -> Term
coincideAdd a b = snd (coincideAddWith a b)

coincideAdd812L1 :: Term -> Term -> Term
coincideAdd812L1 a b
  | null xs = S ys
  | cmpTerm subRem subFull == GT = S (xs ++ remB)
  | otherwise = S (xs ++ ys)
 where
  xs = asItems a
  ys = asItems b
  x = maxOverlap xs ys
  remB = drop x ys
  subRem = subsequence1 (S remB)
  subFull = subsequence1 (S ys)

maxOverlap :: [Term] -> [Term] -> Int
maxOverlap xs ys = maximum (0 : [x | x <- [1 .. min (length xs) (length ys)], drop (length xs - x) xs == take x ys])

asItems :: Term -> [Term]
asItems (S xs) = xs
asItems t = [t]
