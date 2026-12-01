-- | “最大重合拼接”的序列层草案。
--
--   注意：这不是 fos2 p21 第 3.3① 条的完整实现。原文在同阶重合加法里
--   还要求比较“B 的剩余部分的次序列”与“完整 B 的次序列”，只有前者更大
--   才承接剩余部分，否则承接完整 B。本模块只做最大重合，缺少这一步比较，
--   因此仅作为组件保留，未注册 id，也不得当作 3.3 的验收依据。
--
--   已实现的部分：找最大的 x 使 @drop (len A - x) A == take x B@；
--   结果 = A ++ drop x B；A 为空时结果为 B。
module OmegaY.Fam.FOS.Coincide
  ( coincideAdd
  , coincideAddWith
  , coincideAdd812L1
  ) where

import OmegaY.Fam.FOS.BFOS (subsequence1)

import OmegaY.Fam.FOS.Syntax

-- | 返回 (k, 结果)。k 是 A 中保留的前缀长度。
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

-- | fos2 p15 的 3.3① 同阶重合加法，限一阶序列。
--
--   @B@ 的剩余部分取次序列后与完整 @B@ 的次序列比较；只有前者更大才承接
--   剩余部分，否则承接完整 @B@。次序列用 'subsequence1'（仅一阶）。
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

-- | 最大的 x，使 A 的后 x 项等于 B 的前 x 项。
maxOverlap :: [Term] -> [Term] -> Int
maxOverlap xs ys = maximum (0 : [x | x <- [1 .. min (length xs) (length ys)], drop (length xs - x) xs == take x ys])

asItems :: Term -> [Term]
asItems (S xs) = xs
asItems t = [t]
