-- FOS 2.0 §7.3/§7.4（812）与 §8.3/§8.4（910）的余项模块（[Preview] 假设版）。
-- 覆盖 OPEN 的 Z-4（映射项序号）、Z-7（去掉末内项是删除还是置 0）、Z-8（去掉部分末项删几项）。
--
-- 余项三种（812 §2.2.1、§2.2.2、§2.3、§2.4.2）：
--   链节余项 RChain、祖父余项 RGrand、根集余项 RRoot。
--
-- 明示近似（与 RowEngine 的近似同源，裁定前不得当规范）：
--   A1 §2.2.1③“链上以该项为父项的项的最小根项内项数不小于该项的内项数”
--      用 minRootLen（根集最小元素的内项数）在行内直接比较，不跨行。
--   A2 §2.3 的“左腿元素”在 812 只有直观描述（OPEN Z-5），这里按
--      “预次项在上一行的同列项”取，属结构性近似。
--   A3 “第 d-1 行的首内项为父项的祖先”按行内下标 0 判定，没有列标追踪的精确对应。
--   A4 “余项在末根集的所有映射项”按内项序号恒等映射（结构性映射退化为自身）。
module OmegaY.Fam.FOS.Remainder
  ( RKind (..)
  , Rem (..)
  , RemPolicy (..)
  , baseRemPolicy
  , minRootLen
  , detectChain
  , detectGrand
  , detectRoot
  , advance
  , coincideAddDrop
  ) where

import OmegaY.Fam.FOS.Nested (ancestorsOf, parentIndexOf)
import OmegaY.Fam.FOS.Syntax (Term (..))

-- | 余项种类。
data RKind = RChain | RGrand | RRoot
  deriving (Eq, Show)

-- | 一条余项：所在行内项下标 rItem、所在项的内项下标 rInner、该项本身。
data Rem = Rem
  { rk :: RKind
  , rItem :: Int
  , rInner :: Int
  , rTerm :: Term
  }
  deriving (Eq, Show)

-- | 三个歧义开关，分别对应 OPEN Z-4 / Z-7 / Z-8。
data RemPolicy = RemPolicy
  { rpMapIdx :: Bool -- Z-4 True = 映射项序号按 1 起算（整体右移一位）；False = 0 起算
  , rpDropZero :: Bool -- Z-7 True = “去掉末内项”置 0；False = 删除
  , rpDropOne :: Bool -- Z-8 True = “去掉部分末项”只删 1 项；False = 删尽可能多
  }
  deriving (Eq, Show)

baseRemPolicy :: RemPolicy
baseRemPolicy = RemPolicy False False False

asItems :: Term -> [Term]
asItems (S ys) = ys
asItems t = [t]

innerList :: Term -> [Term]
innerList = asItems

-- | 最小根项的内项数（§8.1 根集的最小元素）：末内项的父项 r，
-- 末内项祖先链中以 r 为父项的内项下标 c，则最小根项保留 c-1 个内项。
minRootLen :: Term -> Int
minRootLen t =
  case t of
    S ys | not (null ys) ->
      let lastIdx = length ys - 1
          chain = lastIdx : go lastIdx
          go j = maybe [] (\p -> p : go p) (parentIndexOf ys j)
       in case parentIndexOf ys lastIdx of
            Nothing -> 1
            Just r ->
              case [c | c <- chain, parentIndexOf ys c == Just r, c >= 1] of
                (c : _) -> max 1 (c - 1)
                [] -> 1
    _ -> 0

mapIdx :: RemPolicy -> Int -> Int
mapIdx rp i = if rpMapIdx rp then i - 1 else i

-- | §2.2.1 + §2.2.2：链节余项。row 是当前行，末项是最后一个。
detectChain :: RemPolicy -> [Term] -> [Rem]
detectChain rp row
  | null row = []
  | otherwise = raw ++ prop
 where
  li = length row - 1
  chain = ancestorsOf row li

  raw = concatMap one chain

  one ai =
    let a = row !! ai
        ys = innerList a
        mrl = minRootLen a
        mp = parentIndexOf row ai
        missing i =
          case mp of
            Nothing -> True
            Just p ->
              let m = mapIdx rp i
                  qs = innerList (row !! p)
               in m < 0 || m >= length qs
        -- ③ 链上以 A 为父项的项的最小根项内项数 >= A 的内项数
        ok3 =
          all
            (\ci -> minRootLen (row !! ci) >= length ys)
            [ci | ci <- li : chain, parentIndexOf row ci == Just ai]
        cands = [i | i <- [0 .. length ys - 1], i < mrl, missing i]
     in if ok3 then [Rem RChain ai i (ys !! i) | i <- cands] else []

  -- §2.2.2：内项在父项中的映射项是链节余项，则该内项也是链节余项。
  prop =
    [ Rem RChain xi i (innerList (row !! xi) !! i)
    | xi <- [0 .. li - 1]
    , Just q <- [parentIndexOf row xi]
    , i <- [0 .. length (innerList (row !! xi)) - 1]
    , let m = mapIdx rp i
    , m >= 0
    , m < length (innerList (row !! q))
    , any (\rr -> rk rr == RChain && rItem rr == q && rInner rr == m) raw
    ]

-- | §2.3：祖父余项。prev 是上一行，prevMap 是“下一行列 → 上一行列”的对应表。
detectGrand :: [Term] -> [Int] -> [Term] -> Int -> [Rem]
detectGrand prev prevMap cur s
  | null prev || null cur = []
  | otherwise =
      case preSubPos cur s of
        Nothing -> []
        Just j ->
          case drop j prevMap of
            (pc : _)
              | pc >= 0 && pc < length prev ->
                  let anc =
                        [a | a <- pc : ancestorsOf prev pc, parentIndexOf prev a == Just 0]
                   in case anc of
                        (a : _) ->
                          let li = length cur - 1
                              ys = innerList (cur !! li)
                           in [Rem RGrand li i (ys !! i) | i <- [a .. j - 1], i >= 0, i < length ys]
                        [] -> []
            _ -> []

-- | §2.1② 预次项在末 k 阶项里的下标（结构版，与 RowEngine 的 preSub 同源）。
preSubPos :: [Term] -> Int -> Maybe Int
preSubPos row k =
  case kOrder row k of
    [] -> Nothing
    items ->
      let inners = map innerList items
          cands = concatMap (drop 1) inners
       in case cands of
            [] -> Nothing
            _ ->
              let m = foldr1 (\a b -> if cmp a b == GT then b else a) cands
                  lastIn = last inners
               in case [j | (j, x) <- zip [0 :: Int ..] lastIn, cmp x m == EQ] of
                    [] -> Nothing
                    js -> Just (last js)

kOrder :: [Term] -> Int -> [Term]
kOrder xs k = concatMap go xs
 where
  go t
    | orderOf t == k = [t]
    | orderOf t > k = case t of
        S ys -> concatMap go ys
        _ -> []
    | otherwise = []

orderOf :: Term -> Int
orderOf (N _) = 1
orderOf (S []) = 0
orderOf (S ys) = 1 + maximum (map orderOf ys)

cmp :: Term -> Term -> Ordering
cmp a b
  | a == b = EQ
  | otherwise = go (asItems a) (asItems b)
 where
  go [] [] = EQ
  go [] _ = LT
  go _ [] = GT
  go (x : xs) (y : ys) =
    case cmp x y of
      EQ -> go xs ys
      o -> o

-- | §2.4.2：根集余项。p 是预根的行内下标；根集最大元素（末项本身）
-- 比预根多出的内项，在末项中的映射项即根集余项。
detectRoot :: [Term] -> Int -> [Rem]
detectRoot row p
  | null row = []
  | p < 0 || p >= length row - 1 = []
  | otherwise =
      let li = length row - 1
          ys = innerList (row !! li)
          preLen = length (innerList (row !! p))
       in [Rem RRoot li i (ys !! i) | i <- [preLen .. length ys - 1]]

-- | §3.1 余项提前。返回新末项所在的行与所走分支（分支名进错误/诊断信息）。
advance :: RemPolicy -> [Term] -> [Rem] -> ([Term], String)
advance rp row rems
  | null row = (row, " 3.1 empty row")
  | otherwise = (init row ++ [newLast], tag)
 where
  li = length row - 1
  ys = innerList (row !! li)
  rootR = filter ((== RRoot) . rk) rems
  grandR = filter ((== RGrand) . rk) rems
  rootIdx = map rInner rootR
  grandIdx = map rInner grandR

  others excl = [y | (i, y) <- zip [0 :: Int ..] ys, i `notElem` excl]

  -- 3.1②：根集余项去掉末内项后与祖父余项做重合加，仍等于祖父余项。
  a = S (init (map rTerm rootR))
  b = S (map rTerm grandR)
  branch2 = not (null rootR) && not (null grandR) && coincideAddDrop rp a b == b

  (newLast, tag)
    | null rootR && null grandR = (S ys, " 3.1 no remainder")
    | null grandR = (S (map rTerm rootR ++ others rootIdx), " 3.1(i) root-set-only remainder")
    | null rootR = (S (map rTerm grandR ++ others grandIdx), " 3.1(i) grandparent-only remainder")
    | branch2 =
        let rest =
              if rpDropZero rp
                then [if i `elem` rootIdx then N 0 else y | (i, y) <- zip [0 :: Int ..] ys, i `notElem` grandIdx]
                else others (rootIdx ++ grandIdx)
         in (S (map rTerm grandR ++ rest), " 3.1(ii) delete root-set remainder")
    | otherwise =
        ( S (map rTerm grandR ++ [y | (i, y) <- zip [0 :: Int ..] ys, i `notElem` grandIdx])
        , " 3.1(iii) advance only grandparent remainder"
        )

-- | §3.3①/③ 的重合加：只做“去掉部分末项”的舍弃策略（Z-8），
-- 不做次序列比较（RowEngine 另有 coincideAdd812L1 处理那一层）。
coincideAddDrop :: RemPolicy -> Term -> Term -> Term
coincideAddDrop rp a b
  | null xs = S ys
  | otherwise = S (take (n - k) xs ++ ys)
 where
  xs = asItems a
  ys = asItems b
  n = length xs
  -- 被删的 k 项必须能被 b 的开头还原，且 b 还有多余项（§3.3③）。
  feasible j = j >= 1 && j <= n && j < length ys && take j ys == drop (n - j) xs
  k
    | rpDropOne rp = case [j | j <- [1 .. n], feasible j] of
        (j : _) -> j
        [] -> 0
    | otherwise = case [j | j <- reverse [1 .. n], feasible j] of
        (j : _) -> j
        [] -> 0
