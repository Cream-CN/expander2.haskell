-- FOS 7xx-9xx 共用的行引擎（[Preview] 假设版）。
-- 把 812 / 729 / 729rev / 910 / 911 的差异收进 'Variant'，逐条对应 SPEC_FOS2.md 的步骤号；
-- 歧义读法也收在同一记录里（字段名带 rd 前缀），便于成对翻转。
-- 这不是规范实现：余项（2.2/2.3/3.1）只在 rdUseRem 打开时启用（Remainder.hs），
-- 2.4.3 的“(v-1) 阶后继”用值 +1 近似，
-- 3.2 用一阶推广，3.3 返回按读法在两种重合加之间选。全部近似见 docs/FOS/OPEN.md 1.7 / 1.8。
module OmegaY.Fam.FOS.RowEngine
  ( Variant (..)
  , variant812
  , variant729
  , variant729Rev
  , variant910
  , variant911
  , expandRow
  , expandRowRem
  , remainderStep
  , remainderReport
  , previewBody
  , seqLevelAt
  , previewNotation
  ) where

import OmegaY.Fam.FOS.Coincide (coincideAdd, coincideAdd812L1)
import OmegaY.Fam.FOS.FOS812 (expandFOS812L1)
import OmegaY.Fam.FOS.Nested
import OmegaY.Fam.FOS.Remainder
import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation, textNotation)

-- | 记号变体 + 歧义读法。
data Variant = Variant
  { vTag :: String -- 记号短名，用于错误信息
  , vLevelItem :: Int -- 1.1 判阶数看第几项：812/910/911=2，729=3
  , vFindable :: Bool -- 729 §5.5 的可找元素分支（729rev/812/910/911 无）
  , vLastSelected :: Bool -- 729 §5.4：末 k 阶项被选中则该阶不可取
  , vPsCoord :: Bool -- 910/911 §2.1：PS_k ≠ A_d(L&v-k+2,0&k-2) 的坐标式判定
  , vSkipOnNoRoot :: Bool -- 911 §2.4.1：找不到 p 值跳 2.5；910/812 判不合法
  , vNsLeftLeg :: Bool -- 911 §3.3①：nₛ=2 时展开后左腿改指展开前左腿的父项
  , -- 歧义读法（成对翻转）
    rdPsStrict :: Bool -- 1.5.3① True=按 2.1①“PS 是末内项则不可做”
  , rdOneValue :: Bool -- 1.5.3③ True=“末内项是 1”指值 1；False=结构自然数 1
  , rdRootProj :: Bool -- 1.5.3② True=父项按映射项投影进根集；False=同层直接判
  , rdPadNats :: Bool -- 1.5.3④ True=按 1.2 把自然数补齐到 v 阶
  , rdMinBasis :: Bool -- Z-3b True=“最小内项”按 cmpTermStrict（形状）；False=按 cmpF（值）
  , rdFindFirst :: Bool -- Z-6 True=首位的 2 次内项也算可找元素；False=算不可找
  , rdRetSub :: Bool -- Z-8/B-4 True=返回用带次序列比较的重合加；False=用纯最大重合
  , -- 余项模块开关（Z-4 / Z-7 / Z-8，见 Remainder.hs）
    rdUseRem :: Bool -- True=启用 2.2/2.3/3.1 余项链路与 3.3③ 舍弃
  , rdRemDump :: Bool -- True=输出余项诊断（s/余项集/3.1 分支/提前后的行）
  , rdMapIdx :: Bool -- Z-4 映射项序号 1 起算
  , rdDropZero :: Bool -- Z-7 “去掉末内项”置 0
  , rdDropOne :: Bool -- Z-8 “去掉部分末项”只删 1 项
  }
  deriving (Eq, Show)

variant812, variant729, variant729Rev, variant910, variant911 :: Variant
variant812 = Variant "812" 2 False False False False False True False False False False False True False False False False False
variant729 = Variant "729" 3 True True False False False True False False False False False True False False False False False
variant729Rev = Variant "729rev" 3 False True False False False True False False False False False True False False False False False
variant910 = Variant "910" 2 False False True False False True False False False False False True False False False False False
variant911 = Variant "911" 2 False False True True True True False False False False False True False False False False False

errIllegal, errStuck, errRows :: String
errIllegal = "ERR:[Preview] illegal expression: s does not exist and no pre-root was found"
errStuck = "ERR:[Preview] secondary sequence makes no progress (engine approximation boundary, see OPEN 1.7)"
errRows = "ERR:[Preview] row count exceeds the limit"

atRow :: String -> Int -> String
atRow e d = e ++ " (line " ++ show d ++ ")"

type Cmp = Term -> Term -> Ordering

-- | 1.1 判阶数：看第 k 项（729 看第三项，其余看第二项）。
-- 0、1 为 0 阶；首项是 0 的序列按 1 阶处理；否则取 1 + 第 k 项的阶。
seqLevelAt :: Int -> Term -> Int
seqLevelAt k t =
  case t of
    S [] -> 0
    S [_] -> 0
    S (N 0 : _) -> 1
    S xs
      | k >= 2 && k <= length xs -> 1 + order (xs !! (k - 1))
      | otherwise -> 1 + order (last xs)
    _ -> 0

-- | 共享展开链。Nothing = 不启用余项模块（原 expandRow 行为）；
-- Just p = 按 812 §2.2/§2.3/§2.4.2 检余项、§3.1 提前、§3.3③ 舍弃（[Preview] 假设版）。
-- 近似：见 'expandRow' 与 Remainder.hs 的 A1–A5；提前后不再复检 2.4.3（明示近似 A5）。
expandRowWith :: Maybe RemPolicy -> Variant -> Term -> Int -> Either String Term
expandRowWith mrp vr t n0 =
  case t of
    N _ -> Right t
    S [] -> Right t
    S xs
      | all isNat xs && seqLevelAt (vLevelItem vr) t <= 1 -> expandFOS812L1 t n
      | otherwise -> do
          row0 <-
            if rdPadNats vr
              then normalizeSeq v xs
              else Right xs
          walk row0 [] (0 :: Int)
 where
  n = max 1 n0
  v = max 2 (seqLevelAt (vLevelItem vr) t)
  tag = " [" ++ vTag vr ++ "]"
  rp = maybe baseRemPolicy id mrp

  walk row hist d
    | d > 32 = Left errRows
    | null row = Right (S [])
    | last row == N 1 = Right (climb hist (S (init row)))
    | isOne (last row) =
        case parentIndex row (length row - 1) of
          Just r -> Right (climb hist (expandAt row r))
          Nothing -> Left (atRow (errIllegal ++ tag) d)
    | otherwise =
        let s = firstS row
            pr = preRootOf vr v row
            -- §2.2 + §2.3 + §2.4.2：只有 v>s 才可能有前两类余项
            early =
              case (mrp, s) of
                (Just _, Just k)
                  | v > k ->
                      detectChain rp row
                        ++ grandOf hist row k
                        ++ maybe [] (detectRoot row) pr
                _ -> []
         in case pr of
              Just r
                | expandableAt vr row r ->
                    let row2 = if null early then row else fst (advance rp row early)
                     in Right (climb hist (expandAt row2 r))
              _ ->
                case s of
                  Just k ->
                    case subseqStep row k of
                      Just nr | not (null nr) && nr /= row -> walk nr ((row, k, mpOf row k nr) : hist) (d + 1)
                      _ -> Left (atRow (errStuck ++ tag) d)
                  Nothing
                    | vSkipOnNoRoot vr -> Left (atRow (errStuck ++ tag) d)
                    | otherwise -> Left (atRow (errIllegal ++ tag) d)

  -- 只有启用余项策略时才需要真实映射；否则给恒等映射，行为与原实现一致。
  mpOf row k nr = case mrp of
    Nothing -> [0 .. length nr - 1]
    Just _ -> maybe [0 .. length nr - 1] snd (subseqKMapOf vr row k)

  subseqStep row k = case mrp of
    Nothing -> subseqKOf vr row k
    Just _ -> fmap fst (subseqKMapOf vr row k)

  grandOf ((prev, _, mp) : _) cur k = detectGrand prev mp cur k
  grandOf [] _ _ = []

  isOne x
    | rdOneValue vr = lastInnerValue x == 1
    | otherwise = lastInner x == N 1

  firstS row =
    case [k | k <- [2 .. v], canDo vr row k] of
      (k : _) -> Just k
      [] -> Nothing

  expandAt row r =
    let row' = init row ++ [row !! r]
        unit = drop (r + 1) row'
        grown = take (r + 1) row' ++ concat (replicate n unit)
     in S (if null grown then [] else init grown)

  climb hist cur = foldl addOne cur hist
  addOne cur (oldRow, k, _) =
    let leg = leftLegOf vr oldRow k
        leg' = if vNsLeftLeg vr && v <= 2 then initSafe leg else leg
        add = case mrp of
          Just p -> coincideAddDrop p
          Nothing -> if rdRetSub vr then coincideAdd812L1 else coincideAdd
     in add (S leg') cur
  initSafe [] = []
  initSafe xs = init xs

expandRow :: Variant -> Term -> Int -> Either String Term
expandRow = expandRowWith Nothing

step :: Variant -> Term -> Int -> Either String Term
step vr t n
  | rdRemDump vr = remainderStep vr t
  | rdUseRem vr = expandRowRem vr t n
  | otherwise = expandRow vr t n

-- | 只做一次 §3.1 余项提前（不展开、不返回），用来暴露 Z-4/Z-7/Z-8 三种读法的差异。
expandRowRem :: Variant -> Term -> Int -> Either String Term
expandRowRem vr = expandRowWith (Just (remPolicyOf vr)) vr

remPolicyOf :: Variant -> RemPolicy
remPolicyOf vr = RemPolicy (rdMapIdx vr) (rdDropZero vr) (rdDropOne vr)

-- | 单步余项提前：按 §2.1 求 s，按 §2.2/§2.3/§2.4.2 求余项，按 §3.1 得到提前后的行。
-- 输出仍是项（行的序列），便于与整链结果对照。
remainderStep :: Variant -> Term -> Either String Term
remainderStep vr t =
  case t of
    N _ -> Right t
    S [] -> Right t
    S _
      | null row -> Right (S [])
      | otherwise ->
          case [k | k <- [2 .. v], canDo vr row k] of
            [] -> Left ("[Preview] remainder single step: s does not exist or cannot be performed" ++ " [" ++ vTag vr ++ "]")
            (k : _)
              | v <= k -> Right (S row)
              | otherwise ->
                  let pr = preRootOf vr v row
                      rems =
                        detectChain rp row
                          ++ maybe [] (detectRoot row) pr
                   in if null rems
                        then Right (S row)
                        else Right (S (fst (advance rp row rems)))
 where
  row = case t of
    S ys -> ys
    _ -> []
  v = max 2 (seqLevelAt (vLevelItem vr) t)
  rp = remPolicyOf vr

-- | 余项诊断：v、s、余项集、3.1 分支、提前后的行。供 Z-4/Z-7/Z-8 的两种读法对照。
remainderReport :: Variant -> Term -> String
remainderReport vr t =
  case t of
    N n -> "v=0 s=- | 0 rem | not a sequence | row=" ++ show n
    S [] -> "v=0 s=- | 0 rem | empty sequence"
    S xs0 ->
      let v = max 2 (seqLevelAt (vLevelItem vr) t)
          xs =
            if rdPadNats vr
              then case normalizeSeq v xs0 of
                Right r -> r
                Left _ -> xs0
              else xs0
          padded = rdPadNats vr
          rp = remPolicyOf vr
          ks = [k | k <- [2 .. v], canDo vr xs k]
          sTxt = case ks of
            (k : _) -> show k
            [] -> "-"
          useRem = case ks of
            (k : _) -> v > k
            [] -> False
          rems =
            if useRem
              then detectChain rp xs ++ maybe [] (detectRoot xs) (preRootOf vr v xs)
              else []
          (row', tag) = advance rp xs rems
       in "v=" ++ show v
            ++ " s=" ++ sTxt
            ++ (if padded then " padded=yes" else "")
            ++ " | " ++ show (length rems) ++ " rem"
            ++ (if null rems then "" else " " ++ show (map renderRem rems))
            ++ " | " ++ tag
            ++ " | row=" ++ renderTop (S row')
 where
  renderRem r =
    show (rk r) ++ "@" ++ show (rItem r) ++ "." ++ show (rInner r)
      ++ "=" ++ renderTop (rTerm r)

-- 下列函数原为 expandRow 的 where 局部定义，提取出来供整链与单步共用。

basisOf :: Variant -> Cmp
basisOf vr = if rdMinBasis vr then cmpTermStrict else cmpF

-- 2.1② k 阶预次项：所有 k 阶项的内项里去掉首内项后取最小者，
-- 再在末 k 阶项的内项里取最右的等于它的内项。
preSubOf :: Variant -> [Term] -> Int -> Maybe (Term, Int, Int)
preSubOf vr row k =
  case kOrderItems row k of
    [] -> Nothing
    items ->
      let inners = map innerList items
          candidates = concatMap (drop 1) inners
       in case candidates of
            [] -> Nothing
            _ ->
              let m = minimumBy (basisOf vr) candidates
                  lastIn = last inners
               in case [j | (j, x) <- zip [0 :: Int ..] lastIn, basisOf vr x m == EQ] of
                    [] -> Nothing
                    js -> Just (m, last js, length lastIn)

-- 2.1：k 是否可做（含 910/911 的 PS_k 坐标限制）。
canDo :: Variant -> [Term] -> Int -> Bool
canDo vr row k
  | vPsCoord vr = psCoordOkOf vr row k
  | rdPsStrict vr = maybe False (\(_, j, cnt) -> j < cnt - 1) (preSubOf vr row k)
  | otherwise = maybe False (const True) (preSubOf vr row k)

-- 910/911 §2.1：PS_k ≠ A_d(L&v-k+2,0&k-2)。
psCoordOkOf :: Variant -> [Term] -> Int -> Bool
psCoordOkOf vr row k =
  case preSubOf vr row k of
    Nothing -> False
    Just (ps, j, cnt) -> j < cnt - 1 && not (order ps == k && null (innerList ps))

-- 2.4.1 预根：末项的父项“属于”末根集，两种读法。
preRootOf :: Variant -> Int -> [Term] -> Maybe Int
preRootOf vr v row = do
  let li = length row - 1
  p <- parentIndex row li
  rs <- rootSet row li v
  let ok =
        if rdRootProj vr
          then case innerList (row !! li) of
            ys | p < length ys -> any (\e -> basisOf vr (ys !! p) e == EQ) rs
            _ -> False
          else any (\e -> basisOf vr (row !! p) e == EQ) rs
  if ok then Just p else Nothing

-- 2.4.3 / 729 §5.5 的近似。
expandableAt :: Variant -> [Term] -> Int -> Bool
expandableAt vr row r =
  let pre = innerList (row !! r)
      cur = innerList (last row)
   in case (pre, reverse cur) of
        (p0 : _, extra : rest) ->
          length cur == length pre + 1
            && and (zipWith (\a b -> basisOf vr a b == EQ) (reverse rest) pre)
            && value extra == value p0 + 1
            && (not (vFindable vr) || findableOkAt vr row r)
        _ -> False

-- 729 §5.5 可找元素（Z-6 近似）。
findableOkAt :: Variant -> [Term] -> Int -> Bool
findableOkAt vr row r =
  let pre = innerList (row !! r)
      cur = innerList (last row)
      twoDeep = [i | (i, x) <- zip [0 :: Int ..] pre, not (null (innerList x))]
      findable = [i | i <- twoDeep, rdFindFirst vr || i > 0]
   in case parentIndexOf cur (length cur - 1) of
        Nothing -> False
        Just ep -> ep `elem` findable

-- 2.5① k 阶次序列。
subseqKOf :: Variant -> [Term] -> Int -> Maybe [Term]
subseqKOf vr row k = do
  (ps, _, _) <- preSubOf vr row k
  pure (concatMap (keep ps) (kOrderItems row k))
 where
  keep ps (S ys) =
    case ys of
      [] -> []
      (first : _) ->
        case rightmost (basisOf vr ps) ys of
          Just j -> drop j ys
          Nothing -> case rightmost (basisOf vr first) ys of
            Just j -> drop j ys
            Nothing -> ys
  keep _ x = [x]

-- 2.5① 带映射：返回新行与“新行元素 -> 原行下标”。
subseqKMapOf :: Variant -> [Term] -> Int -> Maybe ([Term], [Int])
subseqKMapOf vr row k = do
  (ps, _, _) <- preSubOf vr row k
  let kept = concatMap (keepOne ps) (kItemsWithPos row k)
  pure (map snd kept, map fst kept)
 where
  keepOne ps (i, S ys) =
    case ys of
      [] -> []
      (first : _) ->
        case rightmost (basisOf vr ps) ys of
          Just j -> [(i, y) | y <- drop j ys]
          Nothing -> case rightmost (basisOf vr first) ys of
            Just j -> [(i, y) | y <- drop j ys]
            Nothing -> [(i, y) | y <- ys]
  keepOne _ (i, x) = [(i, x)]

kItemsWithPos :: [Term] -> Int -> [(Int, Term)]
kItemsWithPos xs k = concatMap (uncurry go) (zip [0 ..] xs)
 where
  go i x
    | order x == k = [(i, x)]
    | order x > k = case x of
        S ys -> concatMap (go i) ys
        _ -> []
    | otherwise = []

-- 3.3 左腿：该次序列各 k 阶项丢掉的前缀。
leftLegOf :: Variant -> [Term] -> Int -> [Term]
leftLegOf vr row k =
  case preSubOf vr row k of
    Nothing -> []
    Just (ps, _, _) -> concatMap (dropped ps) (kOrderItems row k)
 where
  dropped ps (S ys) =
    case ys of
      [] -> []
      (first : _) ->
        case rightmost (basisOf vr ps) ys of
          Just j -> take j ys
          Nothing -> case rightmost (basisOf vr first) ys of
            Just j -> take j ys
            Nothing -> []
  dropped _ x = [x]

rightmost :: (Term -> Ordering) -> [Term] -> Maybe Int
rightmost f ys =
  case [j | (j, x) <- zip [0 :: Int ..] ys, f x == EQ] of
    [] -> Nothing
    js -> Just (last js)


innerList :: Term -> [Term]
innerList (S ys) = ys
innerList t = [t]

minimumBy :: Cmp -> [Term] -> Term
minimumBy f = foldr1 (\a b -> if f a b == GT then b else a)

-- | 用 Variant 造一个 [Preview] 记号。
previewNotation :: Variant -> String -> String -> [String] -> Notation
previewNotation vr ident name tags =
  textNotation
    ident
    name
    tags
    ( \txt n ->
        case parseExpr txt of
          Left e -> e
          Right t -> previewBodyN vr t n
    )
    ""

-- | 记号的输出正文（与 'previewNotation' 同一实现，供单元测试直接比较）。
previewBody :: Variant -> Term -> String
previewBody vr t = previewBodyN vr t 1

previewBodyN :: Variant -> Term -> Int -> String
previewBodyN vr t n
  | rdRemDump vr = remainderReport vr t
  | otherwise = case step vr t (max 1 n) of
      Left e -> e
      Right r -> renderTop r
