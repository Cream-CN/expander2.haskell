-- 只实现「最大重合」这一层，缺 fos2 p21 3.3① 的次序列比较，所以不是完整实现：
-- 不注册 id，也不能拿来当 3.3 的验收依据。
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

-- 3.3① 同阶重合加法的序列层版本：B 的剩余部分取次序列后与完整 B 的次序列比，
-- 前者更大才只接剩余部分，否则接完整 B。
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
