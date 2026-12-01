-- | bFOS 一阶片段：fos2.pdf 第 6–7 页与 fos1.pdf 第 3–5 页的“坏根 → 复制坏部”规则。
--
--   适用范围（明确边界）：
--
--   * 只接受一阶序列：顶层是序列，元素全是自然数；
--   * 自然数 1 表示后继，展开为其前驱；
--   * 其余情形按“父项 = 左边最右的小于末项的元素”取坏根，复制坏部 @n@ 次。
--
--   这不是完整 bFOS：二阶及以上的“次序列/顶序列/重合加法”未实现，
--   遇到嵌套项返回明确的未实现错误，不猜测语义。完整 bFOS 的规则见
--   @docs/FOS/SPEC_BFOS.md@ 与 @docs/FOS/OPEN.md@。
module OmegaY.Fam.FOS.BFOS
  ( expandBFOSL1
  , subsequence1
  , bfosL1Notation
  ) where

import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation, textNotation)

-- | 一阶片段的单步展开。@n@ 为复制轮次（至少 1）。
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
  errNested = "ERR:FOS bFOS 仅实现一阶片段（输入含嵌套项）"

-- | 最大的 @r@（0 起）使 @vals[r] < lastV@；末项之前寻找。
lastIndexLtNat :: [Int] -> Int -> Maybe Int
lastIndexLtNat vals lastV =
  case [i | (i, v) <- zip [0 ..] (init vals), v < lastV] of
    [] -> Nothing
    is -> Just (last is)

-- | 一阶次序列：按 fos2 p6 的 1 阶次元素规则
--   @(m,A,m+1,B) -> (m+1,B)@（B 内没有 <= m+1 的数）逐项取次元素。
--
--   前置条件：每个项都是自然数序列；非自然数项原样保留。
--   例（fos1 p5）：
--
--   > (0,(0,1),(0,1,2),(0,1,2,2),(0,1,2,2,1),(0,1,2,2,1,2),(0,1,2,2,1,2,2))
--   > -> ((1),(1,2),(1,2,2),(1),(1,2),(1,2,2))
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
    "bFOS 一阶片段"
    ["FOS", "bFOS", "一阶"]
    (\txt n ->
       case parseExpr txt of
         Left e -> e
         Right t ->
           case expandBFOSL1 t (max 1 n) of
             Left e -> e
             Right r -> renderTop r)
    ""
