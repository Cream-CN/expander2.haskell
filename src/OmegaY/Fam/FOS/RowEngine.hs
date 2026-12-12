-- Shared row engine for FOS 7xx-9xx; variants and ambiguity switches live in Variant.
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

data Variant = Variant
  { vTag :: String          -- short name, used in error text
  , vLevelItem :: Int       -- item that decides the order: 812/910/911 = 2, 729 = 3
  , vFindable :: Bool       -- 729 5.5 findable-element branch
  , vLastSelected :: Bool   -- 729 5.4: a selected k-th order term blocks that order
  , vPsCoord :: Bool        -- 910/911 2.1 coordinate test for PS_k
  , vSkipOnNoRoot :: Bool   -- 911 2.4.1: skip to 2.5 when p is missing; 910/812 call it illegal
  , vNsLeftLeg :: Bool      -- 911 3.3(1): n_s = 2 moves the left leg to the pre-expansion parent
  , rdPsStrict :: Bool      -- OPEN 1.5.3(1): PS_k as last inner item makes s impossible
  , rdOneValue :: Bool      -- OPEN 1.5.3(3): "last inner item is 1" means the value 1
  , rdRootProj :: Bool      -- OPEN 1.5.3(2): parent enters the root set by projection
  , rdPadNats :: Bool       -- OPEN 1.5.3(4): pad naturals to order v per 1.2
  , rdMinBasis :: Bool      -- Z-3b: min inner item by shape, else by value
  , rdFindFirst :: Bool     -- Z-6: a leading 2nd order inner item is findable
  , rdRetSub :: Bool        -- Z-8/B-4: return compares by subsequence, else plain overlap
  , rdUseRem :: Bool        -- run the 2.2/2.3/3.1 remainder chain and 3.3(3)
  , rdRemDump :: Bool       -- print remainder diagnostics
  , rdMapIdx :: Bool        -- Z-4: 1-based mapped index
  , rdDropZero :: Bool      -- Z-7: dropping the last inner item leaves 0
  , rdDropOne :: Bool       -- Z-8: dropping part of the last term removes one item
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

expandRowRem :: Variant -> Term -> Int -> Either String Term
expandRowRem vr = expandRowWith (Just (remPolicyOf vr)) vr

remPolicyOf :: Variant -> RemPolicy
remPolicyOf vr = RemPolicy (rdMapIdx vr) (rdDropZero vr) (rdDropOne vr)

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


basisOf :: Variant -> Cmp
basisOf vr = if rdMinBasis vr then cmpTermStrict else cmpF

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

canDo :: Variant -> [Term] -> Int -> Bool
canDo vr row k
  | vPsCoord vr = psCoordOkOf vr row k
  | rdPsStrict vr = maybe False (\(_, j, cnt) -> j < cnt - 1) (preSubOf vr row k)
  | otherwise = maybe False (const True) (preSubOf vr row k)

psCoordOkOf :: Variant -> [Term] -> Int -> Bool
psCoordOkOf vr row k =
  case preSubOf vr row k of
    Nothing -> False
    Just (ps, j, cnt) -> j < cnt - 1 && not (order ps == k && null (innerList ps))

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

findableOkAt :: Variant -> [Term] -> Int -> Bool
findableOkAt vr row r =
  let pre = innerList (row !! r)
      cur = innerList (last row)
      twoDeep = [i | (i, x) <- zip [0 :: Int ..] pre, not (null (innerList x))]
      findable = [i | i <- twoDeep, rdFindFirst vr || i > 0]
   in case parentIndexOf cur (length cur - 1) of
        Nothing -> False
        Just ep -> ep `elem` findable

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

previewBody :: Variant -> Term -> String
previewBody vr t = previewBodyN vr t 1

previewBodyN :: Variant -> Term -> Int -> String
previewBodyN vr t n
  | rdRemDump vr = remainderReport vr t
  | otherwise = case step vr t (max 1 n) of
      Left e -> e
      Right r -> renderTop r
