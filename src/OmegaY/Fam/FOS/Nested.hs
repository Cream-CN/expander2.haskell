-- Nested-term model shared by FOS 7xx-9xx; open points in docs/FOS/OPEN.md G-1, Z-3.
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

-- | Order: atoms 1, empty 0, an order-k+1 term has terms of order <= k.
order :: Term -> Int
order (N _) = 1
order (S []) = 0
order (S xs) = 1 + maximum (map order xs)

-- | Value: the deepest last natural.
value :: Term -> Int
value (N n) = n
value (S []) = 0
value (S xs) = value (last xs)

-- | Term form of n at order v: an atom at v=1, else n copies of 1 at order v-1.
natAt :: Int -> Int -> Term
natAt v n
  | v <= 1 = N n
  | n <= 0 = S []
  | otherwise = S (replicate n (natAt (v - 1) 1))

-- | Raise/coerce a term to order v; Nothing when its order exceeds v.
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
  liftInner k (S xs) = S (map (mustLevel k) xs)
  liftInner _ t' = t'
  mustLevel k x = case toLevel k x of
    Just y -> y
    Nothing -> x
  wrap 0 x = x
  wrap k x = S [wrap (k - 1) x]

-- | Fix a row to order v; Left when some term has order > v.
normalizeSeq :: Int -> [Term] -> Either String [Term]
normalizeSeq v xs = mapM liftOne xs
 where
  liftOne t = case toLevel v t of
    Just y -> Right y
    Nothing -> Left "ERR:FOS term order exceeds the sequence order"

-- | Approximate row order per §7.2 1.1; the OPEN G-2 ambiguity remains.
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

-- | Compare terms: natural n expands to n ones, then lexicographic.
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

-- | Parent index: the rightmost earlier term smaller than xs!!i.
parentIndexOf :: [Term] -> Int -> Maybe Int
parentIndexOf xs i
  | i <= 0 || i >= length xs = Nothing
  | otherwise =
      case [j | j <- [0 .. i - 1], cmpF (xs !! j) (xs !! i) == LT] of
        [] -> Nothing
        js -> Just (last js)

parentIndex :: [Term] -> Int -> Maybe Int
parentIndex = parentIndexOf

-- | Ancestor chain from the parent upward, excluding the term itself.
ancestorsOf :: [Term] -> Int -> [Int]
ancestorsOf xs i =
  case parentIndexOf xs i of
    Nothing -> []
    Just p -> p : ancestorsOf xs p

-- | Split a row into k-th order terms, recursing into higher-order ones.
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

-- | k-th order pre-secondary term PS_k (7.3 2.1(2)): smallest after dropping each term's first inner item.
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
  negCmp x y = case cmpF x y of
    LT -> GT
    GT -> LT
    EQ -> EQ

-- | 2.1(1): PS_k exists and is not the last inner item of its outer term.
canSubsequence :: [Term] -> Int -> Bool
canSubsequence row k =
  case preSubsequence row k of
    Nothing -> False
    Just (_, j, n) -> j < n - 1

-- | k-th order secondary sequence (7.3 2.5(1)); the 911 left-leg branch is not implemented.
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

-- | Root start b (§8.1): index one before the inner item whose parent is the bad root.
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

-- | a-th order root set: inner items from b to the end of row!!i.
rootSet :: [Term] -> Int -> Int -> Maybe [Term]
rootSet row i _a = do
  b <- rootStart row i
  case row !! i of
    S ys
      | b >= 0 && b <= length ys -> Just (drop b ys)
      | otherwise -> Nothing
    _ -> Nothing

