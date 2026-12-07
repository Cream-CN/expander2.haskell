-- bFOS 一阶片段：坏根复制。只接受一阶自然数序列，嵌套项直接报错。
-- 二阶以上的次序列 / 重合加法未实现，边界见 docs/FOS/OPEN.md 第 5 节。
module OmegaY.Fam.FOS.BFOS
  ( expandBFOSL1
  , subsequence1
  , bfosL1Notation
  ) where

import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation, textNotation)

expandBFOSL1 :: Term -> Int -> Either String Term
expandBFOSL1 t n0 =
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
                1 : _ -> Right (S (init xs)) -- 后继：去末尾 1
                lastV : _ ->
                  case lastIndexLtNat vals lastV of
                    Nothing -> Right (S xs)
                    Just r ->
                      let badPart = take (length xs - 1 - r) (drop r xs)
                       in Right (S (take r xs ++ concat (replicate n badPart)))
 where
  errNested = "ERR:FOS bFOS implements only the first-order fragment (input contains nested terms)"

lastIndexLtNat :: [Int] -> Int -> Maybe Int
lastIndexLtNat vals lastV =
  case [i | (i, v) <- zip [0 ..] (init vals), v < lastV] of
    [] -> Nothing
    is -> Just (last is)

-- 一阶次序列：(m, A, m+1, B) 取成 (m+1, B)，要求 B 中没有 <= m+1 的数。
-- 取不到就整项丢弃；非自然数项原样保留。
subsequence1 :: Term -> Term
subsequence1 (S xs0) = S (concatMap subOne xs)
 where
  xs = case xs0 of
    (N 0 : rest) -> rest
    _ -> xs0
  subOne (S ys)
    | all isNat ys && not (null ys) =
        case [j | (j, N v) <- zip [0 ..] ys, j > 0, v == m + 1, all (> m + 1) (drop (j + 1) natVals)] of
          [] -> []
          js ->
            let j = last js
             in [S (N (m + 1) : drop (j + 1) ys)]
    | otherwise = [S ys]
   where
    natVals = [v | N v <- ys]
    m = case natVals of
      (v : _) -> v
      [] -> 0
  subOne t = [t]
subsequence1 t = t

bfosL1Notation :: Notation
bfosL1Notation =  textNotation
    "bfos-l1"
    "bFOS first-order fragment"
    ["FOS", "bFOS", " first order"]
    (\txt n ->
       case parseExpr txt of
         Left e -> e
         Right t ->
           case expandBFOSL1 t (max 1 n) of
             Left e -> e
             Right r -> renderTop r)
    ""
