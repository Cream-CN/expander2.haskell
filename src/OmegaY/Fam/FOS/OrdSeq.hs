-- | 序数序列（ordinal sequence）内核：fos1.pdf 第 3 页“一个简单的序数序列的定义”。
--
--   四条展开规则（原文逐条对应）：
--
--   1. @(0)[x] = 0@；
--   2. @(a1,...,an,0)[x] = (a1,...,an)@；
--   3. @a = (a1,...,an,b)@，@b = (b1,...,bm,0)@，取使 @a_r < b@ 的最大 @r@，
--      @b' = (b1,...,bm)@，则
--      @a[x] = (a1,...,a_{r-1})@ 后接 @(a_r,...,a_{n-1},b')@ 共 @1+x@ 遍；
--   4. @a = (a1,...,an,b)@，@b@ 的末元素非 0，则 @a[x] = (a1,...,an,b[x])@。
--
--   本模块只处理序列项；自然数项按原子处理（原样返回）。
module OmegaY.Fam.FOS.OrdSeq
  ( expandOrdSeq
  , ordSeqNotation
  ) where

import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation, textNotation)

-- | 单步展开；@x@ 为基本列序号（从 0 起算，对应原文的 @[x]@）。
expandOrdSeq :: Term -> Int -> Term
expandOrdSeq t x
  | x < 0 = t
  | otherwise =
      case t of
        N _ -> t
        S [] -> S []
        S [N 0] -> S []
        S xs
          | endsWithZero xs -> S (init xs) -- 规则 2
          | otherwise ->
              let b = last xs
               in case b of
                    S ys
                      | not (null ys) && endsWithZero ys ->
                          -- 规则 3
                          case lastIndexLt (init xs) b of
                            Nothing -> S xs
                            Just r ->
                              let b' = S (init ys)
                                  prefix = take r xs
                                  mid = drop r (init xs)
                               in S (prefix ++ concat (replicate (x + 1) (mid ++ [b'])))
                    _ ->
                      -- 规则 4：b 是极限项
                      S (init xs ++ [expandOrdSeq b x])
 where
  endsWithZero ys = not (null ys) && last ys == N 0

-- | 最大的 @r@ 使 @xs[r] < b@；没有则 Nothing。
lastIndexLt :: [Term] -> Term -> Maybe Int
lastIndexLt xs b =
  case [i | (i, a) <- zip [0 ..] xs, cmpTerm a b == LT] of
    [] -> Nothing
    is -> Just (last is)

ordSeqNotation :: Notation
ordSeqNotation =
  textNotation
    "fos-ordseq"
    "FOS 序数序列内核"
    ["FOS", "序数序列", "内核"]
    (\txt n -> either id (renderTop . (`expandOrdSeq` max 1 n)) (parseExpr txt))
    ""
