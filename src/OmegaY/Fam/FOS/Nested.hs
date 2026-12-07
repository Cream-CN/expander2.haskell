-- FOS 2.0（SPEC_FOS2.md）里 7xx-9xx 共用的嵌套项模型。
-- 只实现原文有明确公式的部分：阶、值、自然数按阶展开、项形式固定、
-- 父项/祖先、k 阶项枚举、k 阶预次项 PS_k、k 阶次序列、根始元、a 阶根集。
-- 源语言的 BNF 与“最小内项”的比较基准原文仍未给全，见 OPEN G-1、Z-3。
module OmegaY.Fam.FOS.Nested
  ( order
  , value
  , natAt
  , toLevel
  , normalizeSeq
  , seqLevel
  , lastInner
  , lastInnerValue
  , dropLastInner
  , cmpF
  , parentIndex
  , parentIndexOf
  , ancestorsOf
  , kOrderItems
  , preSubsequence
  , canSubsequence
  , subsequenceK
  , rootStart
  , rootSet
  ) where

import Data.List (maximumBy)
import OmegaY.Fam.FOS.Syntax (Term (..))

-- | 项的阶：自然数（1 阶项）为 1；空项为 0；k+1 阶项是以阶数 <= k 的项为内项的项。
-- 这是 FOS 2.0 §7.1/§8.1 的名词定义，不含“自然数简写 n=(1,...,1)”的补齐。
order :: Term -> Int
order (N _) = 1
order (S []) = 0
order (S xs) = 1 + maximum (map order xs)

-- | 项的值：最深层的最后一个自然数。对应 A_d(列标) 的“值”。
value :: Term -> Int
value (N n) = n
value (S []) = 0
value (S xs) = value (last xs)

-- | 自然数 n 在 v 阶下的项形式：v=1 时是原子；v>=2 时是 n 个 v-1 阶的 1。
-- 对应 FOS 2.0 §7.2 的“项形式的固定”与 §1.2① 的 n=(1,1,...,1)。
natAt :: Int -> Int -> Term
natAt v n
  | v <= 1 = N n
  | n <= 0 = S []
  | otherwise = S (replicate n (natAt (v - 1) 1))

-- | 把一个项提升/压到 v 阶；阶数高于 v 时返回 Nothing（原文没有说这种输入合法）。
toLevel :: Int -> Term -> Maybe Term
toLevel v t
  | v <= 0 = Nothing
  | otherwise =
      case t of
        N n
          | v == 1 -> Just t
          | otherwise -> Just (natAt v n)
        _ ->
          if order t == v
            then Just (liftInner (v - 1) t)
            else
              if order t < v
                then Just (wrap (v - order t) t)
                else Nothing
 where
  -- 已经是 v 阶：只把内项统一到 v-1 阶。
  liftInner k (S xs) = S (map (mustLevel k) xs)
  liftInner _ t' = t'
  mustLevel k x = case toLevel k x of
    Just y -> y
    Nothing -> x
  -- 低于 v 阶：外层补 (v - order) 层。
  wrap 0 x = x
  wrap k x = S [wrap (k - 1) x]

-- | 把一行（顶层序列）按 v 阶做项形式固定。返回 Left 表示有项的阶高于 v。
normalizeSeq :: Int -> [Term] -> Either String [Term]
normalizeSeq v xs = mapM liftOne xs
 where
  liftOne t = case toLevel v t of
    Just y -> Right y
    Nothing -> Left "ERR:FOS term order exceeds the sequence order"

-- | 序列阶数 v（FOS 2.0 §7.2 1.1）的可执行近似：
-- 0、1（空序列与单一项）为 0 阶；首项是 0 的序列按 1 阶处理；
-- 否则取 1 + 第二项的阶。
-- 这样 (0,1,2) 得 1、(1,2) 得 2、(1,(1,2)) 得 3，与 §15.3 的三种读法讨论一致；
-- 但 1.1 的“末内项直到 1”仍有 OPEN G-2 / 1.5.3 ③④ 的歧义，不能当规范结论。
seqLevel :: Term -> Int
seqLevel (S []) = 0
seqLevel (S [_]) = 0
seqLevel (S (N 0 : _ : _)) = 1
seqLevel (S (_ : t : _)) = 1 + order t
seqLevel _ = 0

lastInner :: Term -> Term
lastInner (N n) = N n
lastInner (S []) = S []
lastInner (S xs) = last xs

lastInnerValue :: Term -> Int
lastInnerValue = value . lastInner

dropLastInner :: Term -> Term
dropLastInner (N _) = S []
dropLastInner (S []) = S []
dropLastInner (S xs) = S (init xs)

-- | FOS 的项比较：自然数 n 按 n 个 1 展开后逐项字典序比较。
cmpF :: Term -> Term -> Ordering
cmpF a b
  | a == b = EQ
  | otherwise = cmpList (asItems a) (asItems b)
 where
  asItems (N n) = replicate (max 0 n) (N 1)
  asItems (S xs) = xs

  cmpList [] [] = EQ
  cmpList [] _ = LT
  cmpList _ [] = GT
  cmpList (x : xs) (y : ys) =
    case cmpF x y of
      EQ -> cmpList xs ys
      o -> o

-- | 在 xs 内找 i 的父项下标：i 左边最右的、比 xs!!i 小的项。
parentIndexOf :: [Term] -> Int -> Maybe Int
parentIndexOf xs i
  | i <= 0 || i >= length xs = Nothing
  | otherwise =
      case [j | j <- [0 .. i - 1], cmpF (xs !! j) (xs !! i) == LT] of
        [] -> Nothing
        js -> Just (last js)

-- | 行内第 i 项的父项下标。
parentIndex :: [Term] -> Int -> Maybe Int
parentIndex = parentIndexOf

-- | 行内第 i 项的祖先链（下标），从父项开始，不含自己。
ancestorsOf :: [Term] -> Int -> [Int]
ancestorsOf xs i =
  case parentIndexOf xs i of
    Nothing -> []
    Just p -> p : ancestorsOf xs p

-- | 把一个序列拆成一个个 k 阶项（按原顺序）。阶数高于 k 的项向内递归收集，
-- 阶数低于 k 的项跳过；阶数等于 k 的项整体取出。对应 §2.5① 的“拆分”。
kOrderItems :: [Term] -> Int -> [Term]
kOrderItems xs k = concatMap go xs
 where
  go t
    | order t == k = [t]
    | order t > k =
        case t of
          S ys -> concatMap go ys
          _ -> []
    | otherwise = []

-- | k 阶预次项 PS_k（FOS 2.0 §7.3 2.1② / §8.3 2.1①）：
-- 在所有 k 阶项的内项里，去掉每个项的首内项，取最小者；
-- 再在末 k 阶项的内项里取最右边的等于该最小者的内项。
-- 返回 (PS_k, 它在末 k 阶项内的下标, 末 k 阶项的内项数)。
preSubsequence :: [Term] -> Int -> Maybe (Term, Int, Int)
preSubsequence row k =
  case kOrderItems row k of
    [] -> Nothing
    items ->
      let inners = map innerOf items
          candidates = concatMap (drop 1) inners
       in case candidates of
            [] -> Nothing
            _ ->
              let m = maximumBy negCmp candidates
                  lastInnerList = last inners
               in case [j | (j, x) <- zip [0 :: Int ..] lastInnerList, cmpF x m == EQ] of
                    [] -> Nothing
                    js -> Just (m, last js, length lastInnerList)
 where
  innerOf (S ys) = ys
  innerOf t = [t]
  -- maximumBy 取“最小”的项：把比较方向反过来。
  negCmp x y = case cmpF x y of
    LT -> GT
    GT -> LT
    EQ -> EQ

-- | 2.1① 的“可做 k 阶次序列”：PS_k 存在且不是其外项的末内项。
canSubsequence :: [Term] -> Int -> Bool
canSubsequence row k =
  case preSubsequence row k of
    Nothing -> False
    Just (_, j, n) -> j < n - 1

-- | k 阶次序列（FOS 2.0 §7.3 2.5①）：
-- 对每个 k 阶项，若含 PS_k，保留最右 PS_k 及以右的内项；
-- 否则保留最右边的等于该项首内项的内项及以右的内项。
-- 911 §3.3 的“左腿项”分支是另一个函数，尚未实现。
subsequenceK :: [Term] -> Int -> Maybe [Term]
subsequenceK row k = do
  (ps, _, _) <- preSubsequence row k
  pure (concatMap (keep ps) (kOrderItems row k))
 where
  keep ps (S ys) =
    case ys of
      [] -> []
      (first : _) ->
        case rightmost (cmpF ps) ys of
          Just j -> drop j ys
          Nothing -> case rightmost (cmpF first) ys of
            Just j -> drop j ys
            Nothing -> ys
  keep _ t = [t]

  rightmost f ys =
    case [j | (j, x) <- zip [0 :: Int ..] ys, f x == EQ] of
      [] -> Nothing
      js -> Just (last js)

-- | 根始元 b（FOS 2.0 §8.1）：展开 row!!i，找到它的坏根 r（末内项的父项），
-- 末内项祖先链中以 r 为父项的内项，其项序号减一即 b。
-- 返回 0 起的下标 b。
rootStart :: [Term] -> Int -> Maybe Int
rootStart row i
  | i < 0 || i >= length row = Nothing
  | otherwise =
      case row !! i of
        S [] -> Nothing
        S ys ->
          let lastIdx = length ys - 1
           in case parentIndexOf ys lastIdx of
                Nothing -> Nothing
                Just r ->
                  let chain = lastIdx : go lastIdx
                      go j = case parentIndexOf ys j of
                        Nothing -> []
                        Just p -> p : go p
                      child = [c | c <- chain, parentIndexOf ys c == Just r]
                   in case child of
                        (c : _) | c >= 1 -> Just (c - 1)
                        _ -> Nothing
        N _ -> Nothing

-- | a 阶根集（FOS 2.0 §8.1）：
-- { A_0(L&x,1~k,0&a-2) | b <= k < A_0(L&a,0,O) 的总内项数 }。
-- 实现为 row!!i 的内项列表中从下标 b 到末尾的那些内项。
rootSet :: [Term] -> Int -> Int -> Maybe [Term]
rootSet row i _a = do
  b <- rootStart row i
  case row !! i of
    S ys
      | b >= 0 && b <= length ys -> Just (drop b ys)
      | otherwise -> Nothing
    _ -> Nothing

