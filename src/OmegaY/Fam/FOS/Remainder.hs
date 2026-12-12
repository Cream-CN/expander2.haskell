-- Remainders for FOS 812/910 (preview); approximations A1-A4 are listed in docs/FOS/OPEN.md 1.7.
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

data RKind = RChain | RGrand | RRoot
  deriving (Eq, Show)

data Rem = Rem
  { rk :: RKind
  , rItem :: Int
  , rInner :: Int
  , rTerm :: Term
  }
  deriving (Eq, Show)

data RemPolicy = RemPolicy
  { rpMapIdx :: Bool    -- Z-4: mapped index counts from 1, shifting the whole row right
  , rpDropZero :: Bool  -- Z-7: dropping the last inner item leaves 0 instead of removing it
  , rpDropOne :: Bool   -- Z-8: dropping part of the last term removes one item, not as many as possible
  }
  deriving (Eq, Show)

baseRemPolicy :: RemPolicy
baseRemPolicy = RemPolicy False False False

asItems :: Term -> [Term]
asItems (S ys) = ys
asItems t = [t]

innerList :: Term -> [Term]
innerList = asItems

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
        ok3 =
          all
            (\ci -> minRootLen (row !! ci) >= length ys)
            [ci | ci <- li : chain, parentIndexOf row ci == Just ai]
        cands = [i | i <- [0 .. length ys - 1], i < mrl, missing i]
     in if ok3 then [Rem RChain ai i (ys !! i) | i <- cands] else []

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

detectRoot :: [Term] -> Int -> [Rem]
detectRoot row p
  | null row = []
  | p < 0 || p >= length row - 1 = []
  | otherwise =
      let li = length row - 1
          ys = innerList (row !! li)
          preLen = length (innerList (row !! p))
       in [Rem RRoot li i (ys !! i) | i <- [preLen .. length ys - 1]]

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

coincideAddDrop :: RemPolicy -> Term -> Term -> Term
coincideAddDrop rp a b
  | null xs = S ys
  | otherwise = S (take (n - k) xs ++ ys)
 where
  xs = asItems a
  ys = asItems b
  n = length xs
  feasible j = j >= 1 && j <= n && j < length ys && take j ys == drop (n - j) xs
  k
    | rpDropOne rp = case [j | j <- [1 .. n], feasible j] of
        (j : _) -> j
        [] -> 0
    | otherwise = case [j | j <- reverse [1 .. n], feasible j] of
        (j : _) -> j
        [] -> 0
