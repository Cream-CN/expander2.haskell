-- FOS812 一阶片段：按 FOS 2.0 §7 的 1.1 -> 1.3 -> 2.1 -> 2.4.3 -> 3.2 走。
-- “一阶片段”取结构定义：所有项都是 1 阶项（自然数），与 bfos-l1 的域相同；
-- 序列阶数 v 的 1.1 判定在 2.0 里仍有歧义（OPEN 1.5.3 ③④），这里不拿它当门禁。
-- 完整 812 还缺 2.2/2.3 余项、2.5 次序列、3.3 重合加法，见 docs/FOS/OPEN.md 1.5。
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
                1 : _ -> Right (S (init xs)) -- 2.4.3：末项是 1，后继
                _ ->
                  -- 2.4.3：末项的末内项是 1 -> 坏根是末项的父项；
                  -- 3.2 的一阶退化：删末项，复制坏部（坏根到倒数第二项）n 次。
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
