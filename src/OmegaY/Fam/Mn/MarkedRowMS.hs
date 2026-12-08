{-# LANGUAGE BangPatterns #-}
{-# LANGUAGE LambdaCase #-}

-- | Omega Marked-row Matrix System (OMS), candidate v0.5.
--
-- Rows are count codes of matrices of this same system; local grids are
-- rebuilt from the actual left environment instead of an external engine.
-- This is a port of the reference JavaScript definition: grids, insertion
-- paths, count inverse, down, transport and FS all run on the same
-- recursive core. CNF is display-only and never participates in expansion.
module OmegaY.Fam.Mn.MarkedRowMS (markedRowMSNotation) where

import Control.Monad (foldM, forM, unless, when)
import Data.Char (isDigit, isSpace, toLower)
import Data.List (intercalate, isPrefixOf, sortBy)
import Data.Maybe (catMaybes, isJust, isNothing)
import qualified Data.Map.Strict as M
import qualified Data.Set as S
import OmegaY.Notation.Types (Notation, textAlterNotation)

-- ---------------------------------------------------------------- basic types

-- | Count code: positive counts, the first one always 1.
type Code = [Integer]

-- | Marked row: parent column (1-based) plus a row code.
type Cell = (Int, Code)

type Col = [Cell]
type Mat = [Col]

-- | Grid seeds: row code plus the parent column that introduced it.
type Seeds = [(Code, Int)]

codeKey :: Code -> String
codeKey = intercalate "," . map show

lastMay :: [a] -> Maybe a
lastMay [] = Nothing
lastMay xs = Just (last xs)

dropLast :: [a] -> [a]
dropLast [] = []
dropLast xs = init xs

setAt :: Int -> a -> [a] -> [a]
setAt i v xs = take i xs ++ [v] ++ drop (i + 1) xs

trim :: String -> String
trim = dropWhile isSpace . foldr (\x xs -> if isSpace x then xs else x : xs) []

splitOn :: Char -> String -> [String]
splitOn c s = case break (== c) s of
  (a, []) -> [a]
  (a, _ : rest) -> a : splitOn c rest

digitsOnly :: String -> Bool
digitsOnly s = not (null s) && all isDigit s

-- | @digits (',' digits)*@
commaListBody :: String -> Bool
commaListBody s = case break (== ',') s of
  (a, []) -> digitsOnly a
  (a, _ : rest) -> digitsOnly a && commaListBody rest

stripPrefixCI :: String -> String -> Maybe String
stripPrefixCI lit s
  | map toLower lit `isPrefixOf` map toLower (take (length lit) s) = Just (drop (length lit) s)
  | otherwise = Nothing

-- ---------------------------------------------------------------- CNF ordinals

data CNF = CNF [(CNF, Integer)] deriving (Show)

cnfZero :: CNF
cnfZero = CNF []

cnfFinite :: Integer -> CNF
cnfFinite n = if n == 0 then cnfZero else CNF [(cnfZero, n)]

cmpCNF :: CNF -> CNF -> Ordering
cmpCNF (CNF a) (CNF b) = go a b
  where
    go [] [] = EQ
    go [] _ = LT
    go _ [] = GT
    go ((p1, k1) : r1) ((p2, k2) : r2) =
      case cmpCNF p1 p2 of
        EQ -> case compare k1 k2 of
                EQ -> go r1 r2
                o -> o
        o -> o

isZeroCNF :: CNF -> Bool
isZeroCNF (CNF []) = True
isZeroCNF _ = False

isOneOrd :: CNF -> Bool
isOneOrd (CNF [(p, k)]) = isZeroCNF p && k == 1
isOneOrd _ = False

ordinalText :: CNF -> String
ordinalText (CNF []) = "0"
ordinalText (CNF ts) = intercalate "+" (map term ts)
  where
    term (p, k)
      | isZeroCNF p = show k
      | otherwise =
          "ω"
            ++ (if isOneOrd p then "" else "^{" ++ ordinalText p ++ "}")
            ++ (if k /= 1 then show k else "")

data FNode = FNode [FNode]

-- | Forest reading of a count code; 'Nothing' when the code is not a forest.
cnfOfCode :: Code -> Maybe CNF
cnfOfCode code = do
  (kids, roots) <- buildForest code
  walk (map (assemble kids) roots)
  where
    assemble kids i = FNode (map (assemble kids) (M.findWithDefault [] i kids))

    buildForest code0 = go 0 M.empty [] [] code0
      where
        go _ kids roots stack [] = Just (kids, roots)
        go nid kids roots stack (v : vs)
          | v < 1 || v > toInteger (length stack + 1) = Nothing
          | otherwise =
              let d = fromInteger v :: Int
                  par = if d == 1 then Nothing else Just (stack !! (d - 2))
                  stack' = if d == 1 then [nid] else take (d - 1) stack ++ [nid]
                  kids' = case par of
                    Nothing -> kids
                    Just p -> M.insertWith (flip (++)) p [nid] kids
                  roots' = if d == 1 then roots ++ [nid] else roots
               in go (nid + 1) kids' roots' stack' vs

    walk [] = Just cnfZero
    walk nodes = go [] nodes
      where
        go acc [] = Just (CNF (reverse acc))
        go acc (FNode cs : rest) = do
          p <- walk cs
          case acc of
            (pe, pk) : more ->
              case cmpCNF pe p of
                LT -> Nothing
                EQ -> go ((pe, pk + 1) : more) rest
                GT -> go ((p, 1) : acc) rest
            [] -> go [(p, 1)] rest

-- | Flatten a CNF back to a count code. Coefficients and exponent order are
-- checked here, exactly like the reference implementation.
codeOfCNF :: CNF -> Code
codeOfCNF (CNF ts0) = go 1 Nothing ts0
  where
    go _ _ [] = []
    go d prev ((e, k) : rest)
      | k <= 0 = omsErr "BAD_CNF: positive coefficient required"
      | Just pe <- prev, cmpCNF pe e /= GT = omsErr "BAD_CNF: exponents must decrease"
      | otherwise =
          concat [toInteger d : go (d + 1) Nothing (terms e) | _ <- [1 .. k]]
            ++ go d (Just e) rest
    terms (CNF xs) = xs

-- ---------------------------------------------------------------- engine monad

omsErr :: String -> a
omsErr = error . ("omega-marked-row-ms: " ++)

newtype M a = M {unM :: St -> (a, St)}

instance Functor M where
  fmap f (M g) = M $ \s -> case g s of (a, s') -> (f a, s')

instance Applicative M where
  pure a = M $ \s -> (a, s)
  M f <*> M g = M $ \s -> case f s of (h, s1) -> case g s1 of (a, s2) -> (h a, s2)

instance Monad M where
  M f >>= k = M $ \s -> case f s of (a, s1) -> unM (k a) s1

getSt :: M St
getSt = M $ \s -> (s, s)

putSt :: St -> M ()
putSt s = M $ \_ -> ((), s)

modifySt :: (St -> St) -> M ()
modifySt f = M $ \s -> ((), f s)

gets :: (St -> a) -> M a
gets f = M $ \s -> (f s, s)

die :: String -> M a
die = omsErr

runEngine :: M a -> a
runEngine m = case unM m emptySt of (a, _) -> a

-- | Parser monad: 'Nothing' means the text is not a legal surface form.
newtype PM a = PM {unPM :: St -> (Maybe a, St)}

instance Functor PM where
  fmap f (PM g) = PM $ \s -> case g s of (a, s') -> (fmap f a, s')

instance Applicative PM where
  pure a = PM $ \s -> (Just a, s)
  PM f <*> PM g = PM $ \s -> case f s of
    (Nothing, s1) -> (Nothing, s1)
    (Just h, s1) -> case g s1 of
      (Nothing, s2) -> (Nothing, s2)
      (Just a, s2) -> (Just (h a), s2)

instance Monad PM where
  PM f >>= k = PM $ \s -> case f s of
    (Nothing, s1) -> (Nothing, s1)
    (Just a, s1) -> unPM (k a) s1

failPM :: PM a
failPM = PM $ \s -> (Nothing, s)

liftPM :: M a -> PM a
liftPM m = PM $ \s -> case unM m s of (a, s') -> (Just a, s')

runPM :: PM a -> Maybe a
runPM p = case unPM p emptySt of (r, _) -> r

-- ---------------------------------------------------------------- engine state

data Grid = Grid
  { grId :: !Int
  , grCol :: Col
  , grDeps :: [Int]
  }

-- | Expanded cell: parent, row code, inherited value (layer).
data EC = EC !Int !Code !Integer

data DS = DS
  { dsMat :: Mat
  , dsGrids :: [Int]
  , dsCells :: [[EC]]
  , dsRows :: [[Code]]
  , dsValues :: [[Integer]]
  , dsCounts :: [Integer]
  }

data Origin
  = OZero
  | OSpine
  | OSeed !Int
  | OPath Code !Integer !Int !Int

data Node = Node
  { nH :: Code
  , nV :: Integer
  , nP :: Maybe (Int, Int)
  }

data St = St
  { stPathC :: M.Map (Code, Integer) Code
  , stPathAct :: S.Set (Code, Integer)
  , stCeilC :: M.Map Code Integer
  , stCeilAct :: S.Set Code
  , stDecC :: M.Map Code Mat
  , stDataC :: M.Map Mat DS
  , stGridC :: M.Map String Int
  , stGrids :: M.Map Int Grid
  , stGridNext :: !Int
  , stSeedsC :: M.Map Int Seeds
  , stAboveC :: M.Map (Int, Code) Code
  , stBelowC :: M.Map (Int, Code) Code
  , stOriginC :: M.Map (Int, Code) (Maybe Origin)
  , stOps :: !Int
  }

emptySt :: St
emptySt =
  St
    { stPathC = M.empty
    , stPathAct = S.empty
    , stCeilC = M.empty
    , stCeilAct = S.empty
    , stDecC = M.empty
    , stDataC = M.empty
    , stGridC = M.empty
    , stGrids = M.empty
    , stGridNext = 1
    , stSeedsC = M.empty
    , stAboveC = M.empty
    , stBelowC = M.empty
    , stOriginC = M.empty
    , stOps = 0
    }

maxOps :: Int
maxOps = 3000000

tick :: M ()
tick = M $ \s ->
  let n = stOps s + 1
   in if n > maxOps
        then omsErr "RESOURCE_LIMIT: maxOps reached"
        else ((), s {stOps = n})

emptyDS :: DS
emptyDS = DS [] [] [] [] [] []

getGrid :: Int -> M Grid
getGrid gid =
  gets (M.lookup gid . stGrids) >>= \case
    Just g -> pure g
    Nothing -> die ("missing grid " ++ show gid)

-- ---------------------------------------------------------------- code checks

checkCode :: Bool -> Code -> M ()
checkCode allowZero r = do
  when (not allowZero && null r) (die "BAD_COUNT: positive count code must start with 1")
  case r of
    (x : _) | x /= 1 -> die "BAD_COUNT: positive count code must start with 1"
    _ -> pure ()
  when (any (< 1) r) (die "BAD_COUNT: positive bigint required")

-- ---------------------------------------------------------------- grid shapes

spine :: Code -> Bool
spine h =
  case h of
    [x] -> x == 1
    [x, y] -> x == 1 && y >= 2
    _ -> False

spineAbove :: Code -> Code
spineAbove h =
  case h of
    [] -> [1]
    [_] -> [1, 2]
    _ -> [1, max 2 (h !! 1 + 1)]

spineBelow :: Code -> Code
spineBelow h =
  case h of
    [] -> []
    [_] -> []
    [_x, y]
      | y <= 1 -> [1]
      | y == 2 -> [1]
      | otherwise -> [1, y - 1]
    _ -> [1, h !! 1]

-- ---------------------------------------------------------------- grid queries

gridSeeds :: Int -> M Seeds
gridSeeds gid = do
  cached <- gets (M.lookup gid . stSeedsC)
  case cached of
    Just s -> pure s
    Nothing -> do
      g <- getGrid gid
      s <- computeSeeds (grDeps g) (grCol g)
      modifySt $ \st -> st {stSeedsC = M.insert gid s (stSeedsC st)}
      pure s
  where
    computeSeeds deps col = do
      m0 <- foldM step M.empty col
      pure (sortBy (\(a, _) (b, _) -> compare a b) (M.toList m0))
      where
        step m (a, upper) = loop m a [1] upper
        loop m a h upper
          | compare h upper == GT = pure m
          | otherwise = do
              let m' = if M.member h m then m else M.insert h a m
              if h == upper
                then pure m'
                else do
                  h' <- gridAbove (deps !! (a - 1)) h
                  loop m' a h' upper

gridAbove :: Int -> Code -> M Code
gridAbove gid h
  | null h = pure [1]
  | otherwise = do
      cached <- gets (M.lookup (gid, h) . stAboveC)
      case cached of
        Just r -> pure r
        Nothing -> do
          seeds <- gridSeeds gid
          r <- go seeds (spineAbove h)
          modifySt $ \st -> st {stAboveC = M.insert (gid, h) r (stAboveC st)}
          pure r
  where
    offer best q = if compare q h == GT && compare q best == LT then q else best

    go [] best = pure best
    go ((p, _) : ps) best
      | compare p h == GT = pure (offer best p)
      | not (isPrefixOf p h) = go ps best
      | p == h = do
          k <- nextK p 1
          case k of
            Nothing -> go ps best
            Just kv -> go ps (offer best (p ++ [kv]))
      | otherwise = do
          let k = h !! length p
          ad <- admissible p k
          best1 <-
            if ad
              then do
                mx <- path p k
                case mx of
                  Nothing -> pure best
                  Just x ->
                    let cand
                          | isPrefixOf h x && length x > length h = Just (take (length h + 1) x)
                          | compare x h == GT =
                              let j0 = length p + 1
                                  j = advanceJ x h j0
                               in if j <= length x then Just (take j x) else Nothing
                          | otherwise = Nothing
                     in pure (maybe best (offer best) cand)
              else pure best
          n <- nextK p (k + 1)
          case n of
            Nothing -> go ps best1
            Just kv -> go ps (offer best1 (p ++ [kv]))
      where
        advanceJ x hh j
          | j <= length x && compare (take j x) hh /= GT = advanceJ x hh (j + 1)
          | otherwise = j

gridBelow :: Int -> Code -> M (Maybe Code)
gridBelow gid h
  | null h = pure Nothing
  | otherwise = do
      cached <- gets (M.lookup (gid, h) . stBelowC)
      case cached of
        Just r -> pure (Just r)
        Nothing -> do
          seeds <- gridSeeds gid
          r <- go seeds (spineBelow h)
          modifySt $ \st -> st {stBelowC = M.insert (gid, h) r (stBelowC st)}
          pure (Just r)
  where
    offer best q = if compare q h == LT && compare q best == GT then q else best

    go [] best = pure best
    go ((p, _) : ps) best
      | compare p h /= LT = pure best
      | otherwise = do
          let best1 = offer best p
          if not (isPrefixOf p h)
            then do
              b <- bound p
              case prevClamp b b of
                Nothing -> go ps best1
                Just kv -> do
                  mx <- path p kv
                  case mx of
                    Nothing -> go ps best1
                    Just x ->
                      let stem = p ++ [kv]
                       in if compare stem best1 == GT || isPrefixOf stem best1
                            then go ps (offer best1 x)
                            else go ps best1
            else do
              let k = h !! length p
              ad <- admissible p k
              best2 <-
                if ad
                  then do
                    let stem = p ++ [k]
                    if compare stem h == LT
                      then do
                        mx <- path p k
                        case mx of
                          Nothing -> pure best1
                          Just x ->
                            let j = trimBelow x h (length p) (length x)
                             in if j > length p then pure (offer best1 (take j x)) else pure best1
                      else pure best1
                  else pure best1
              b <- bound p
              let pv = min (k - 1) b
              if pv < 1
                then go ps best2
                else do
                  let stem = p ++ [pv]
                  if compare stem best2 == GT || isPrefixOf stem best2
                    then do
                      mx <- path p pv
                      case mx of
                        Nothing -> go ps best2
                        Just x -> go ps (offer best2 x)
                    else go ps best2
      where
        trimBelow x hh start j
          | j > start && compare (take j x) hh /= LT = trimBelow x hh start (j - 1)
          | otherwise = j

gridOrigin :: Int -> Code -> M (Maybe Origin)
gridOrigin gid h = do
  cached <- gets (M.lookup (gid, h) . stOriginC)
  case cached of
    Just o -> pure o
    Nothing -> do
      o <- compute
      modifySt $ \st -> st {stOriginC = M.insert (gid, h) o (stOriginC st)}
      pure o
  where
    compute
      | null h = pure (Just OZero)
      | otherwise = do
          seeds <- gridSeeds gid
          let seedMap = M.fromList seeds
          case M.lookup h seedMap of
            Just a -> pure (Just (OSeed a))
            Nothing
              | spine h -> pure (Just OSpine)
              | otherwise -> loop seedMap (length h - 1)
    loop seedMap i
      | i < 1 = pure Nothing
      | otherwise = do
          let p = take i h
          case M.lookup p seedMap of
            Nothing -> loop seedMap (i - 1)
            Just par -> do
              let k = h !! i
              ad <- admissible p k
              if not ad
                then loop seedMap (i - 1)
                else
                  if length h == i + 1
                    then pure (Just (OPath p k par (length h - i)))
                    else do
                      mx <- path p k
                      case mx of
                        Just x | isPrefixOf h x -> pure (Just (OPath p k par (length h - i)))
                        _ -> loop seedMap (i - 1)

gridMember :: Int -> Code -> M Bool
gridMember gid h = isJust <$> gridOrigin gid h

gridLayer :: Int -> Code -> M Integer
gridLayer gid h = do
  o <- gridOrigin gid h
  case o of
    Nothing -> die ("NONMEMBER: layer outside grid: " ++ codeKey h)
    Just (OSeed a) -> do
      g <- getGrid gid
      let dep = grDeps g !! (a - 1)
      l <- gridLayer dep h
      pure (1 + l)
    _ -> pure 1

gridPrev :: Int -> Code -> M Code
gridPrev gid h = do
  o <- gridOrigin gid h
  when (isNothing o) (die ("NONMEMBER: not in local grid: " ++ codeKey h))
  b <- gridBelow gid h
  case b of
    Just x -> pure x
    Nothing -> die ("NONMEMBER: no predecessor of " ++ codeKey h)

makeGrid :: Col -> [Int] -> M Int
makeGrid col deps = do
  let keyStr =
        intercalate ";"
          [show a ++ "@" ++ show (deps !! (a - 1)) ++ ":" ++ codeKey h | (a, h) <- col]
  cached <- gets (M.lookup keyStr . stGridC)
  case cached of
    Just i -> pure i
    Nothing -> do
      i <- gets stGridNext
      modifySt $ \st ->
        st
          { stGridNext = i + 1
          , stGrids = M.insert i (Grid i col deps) (stGrids st)
          , stGridC = M.insert keyStr i (stGridC st)
          }
      pure i

-- ---------------------------------------------------------------- bounds/paths

admissible :: Code -> Integer -> M Bool
admissible p k = do
  b <- bound p
  pure (k > 0 && k <= b)

nextK :: Code -> Integer -> M (Maybe Integer)
nextK p k = do
  b <- bound p
  let v = max k 1
  pure (if v <= b then Just v else Nothing)

previousK :: Code -> Integer -> M (Maybe Integer)
previousK p k = do
  b <- bound p
  pure (prevClamp b k)

prevClamp :: Integer -> Integer -> Maybe Integer
prevClamp b k =
  let v = min k b
   in if v >= 1 then Just v else Nothing

bound :: Code -> M Integer
bound p
  | length p == 1 = pure 2
  | otherwise = do
      cached <- gets (M.lookup p . stCeilC)
      case cached of
        Just b -> pure b
        Nothing -> do
          active <- gets (S.member p . stCeilAct)
          when active (die ("SELF_GRID_CYCLE: recursive append-ceiling cycle: " ++ codeKey p))
          modifySt $ \st -> st {stCeilAct = S.insert p (stCeilAct st)}
          b <- compute p
          modifySt $ \st ->
            st
              { stCeilC = M.insert p b (stCeilC st)
              , stCeilAct = S.delete p (stCeilAct st)
              }
          pure b
  where
    compute p0 = do
      let target = p0 ++ [1]
          cur0 = [1, p0 !! 1 + 1]
      loop target S.empty cur0
      where
        loop target seen current
          | S.member current seen = die ("CEILING_CYCLE: cyclic standard path " ++ codeKey p0)
          | compare current target == LT =
              die ("NO_PATH_CEILING: no admissible prefix cylinder for " ++ codeKey p0)
          | otherwise = do
              tick
              let seen' = S.insert current seen
              if isPrefixOf p0 current && length current > length p0
                then pure (current !! length p0)
                else do
                  let j = commonPrefix current target
                      cur1 = if j < length current - 1 then take (j + 1) current else current
                  m <- decode cur1
                  nxt <- searchNext m cur1 target 0
                  case nxt of
                    Nothing -> die ("NO_PATH_CEILING: cannot reach admissible prefix " ++ codeKey p0)
                    Just w -> loop target seen' w

        searchNext m current target n
          | n > length target + 1 = pure Nothing
          | otherwise = do
              tick
              w <- dsCounts <$> (expandInternal m n False >>= \r -> dataM r)
              if compare w current /= LT
                then die "CEILING_DESCENT: nondecreasing standard path"
                else
                  if compare w target /= LT
                    then pure (Just w)
                    else
                      if not (isPrefixOf w target)
                        then pure Nothing
                        else searchNext m current target (n + 1)

commonPrefix :: Code -> Code -> Int
commonPrefix a b = go 0
  where
    go i
      | i < length a && i < length b && (a !! i) == (b !! i) = go (i + 1)
      | otherwise = i

path :: Code -> Integer -> M (Maybe Code)
path p k = do
  tick
  cached <- gets (M.lookup (p, k) . stPathC)
  case cached of
    Just r -> pure (Just r)
    Nothing -> do
      active <- gets (S.member (p, k) . stPathAct)
      when active (die ("SELF_GRID_CYCLE: recursive insertion cycle: " ++ codeKey p ++ ";" ++ show k))
      ad <- admissible p k
      if not ad
        then pure Nothing
        else do
          modifySt $ \st -> st {stPathAct = S.insert (p, k) (stPathAct st)}
          let stem = p ++ [k]
              q = p ++ [k + 1]
          m <- decode q
          r <- expandInternal m 1 True
          result <- dsCounts <$> dataM r
          unless (isPrefixOf stem result) $
            die
              ( "INSERTION_SEAM: short reflection does not start at "
                  ++ codeKey stem
                  ++ "; got "
                  ++ codeKey result
              )
          modifySt $ \st ->
            st
              { stPathC = M.insert (p, k) result (stPathC st)
              , stPathAct = S.delete (p, k) (stPathAct st)
              }
          pure (Just result)

-- ---------------------------------------------------------------- matrix data

dataM :: Mat -> M DS
dataM m = do
  cached <- gets (M.lookup m . stDataC)
  case cached of
    Just d -> pure d
    Nothing -> do
      d <- foldM appendCol emptyDS m
      modifySt $ \st -> st {stDataC = M.insert m d (stDataC st)}
      pure d

appendCol :: DS -> Col -> M DS
appendCol ds col = go (length (dsMat ds) + 1) [] [] col
  where
    go parent lo acc [] = finish acc
    go parent lo acc ((a, upper) : rest) = do
      tick
      when (a < 1) (die "SHAPE: parent must be >= 1")
      checkCode False upper
      when (a >= parent || compare lo upper /= LT)
        (die "SHAPE: parents decrease and rows increase")
      let gid = dsGrids ds !! (a - 1)
      mem <- gridMember gid upper
      unless mem (die ("NONMEMBER: row " ++ codeKey upper ++ " not in local grid " ++ show a))
      seg <- descend a gid upper lo []
      go a upper (acc ++ seg) rest

    descend a gid h lo seg
      | compare h lo /= GT = pure seg
      | otherwise = do
          tick
          v <- gridLayer gid h
          h' <- gridPrev gid h
          descend a gid h' lo ((a, h, v) : seg)

    finish out = do
      let rows = [r | (_, r, _) <- out]
          values = buildValues out [1]
          cells = [EC a r v | (a, r, v) <- out]
      gid <- makeGrid col (dsGrids ds)
      pure
        ds
          { dsMat = dsMat ds ++ [col]
          , dsGrids = dsGrids ds ++ [gid]
          , dsCells = dsCells ds ++ [cells]
          , dsRows = dsRows ds ++ [rows]
          , dsValues = dsValues ds ++ [values]
          , dsCounts = dsCounts ds ++ [head values]
          }

    buildValues out acc = goV (length out - 1) acc
      where
        goV j accv
          | j < 0 = accv
          | otherwise =
              let (a, row, _) = out !! j
                  idx = lowerBound (dsRows ds !! (a - 1)) row
                  pv = (dsValues ds !! (a - 1)) !! idx
                  v = head accv + pv
               in goV (j - 1) (v : accv)

lowerBound :: [Code] -> Code -> Int
lowerBound xs x = go 0 (length xs)
  where
    go l r
      | l >= r = l
      | otherwise =
          let m = (l + r) `div` 2
           in case compare (xs !! m) x of
                LT -> go (m + 1) r
                _ -> go l m

idxLastLE :: [Code] -> Code -> Int
idxLastLE xs x = lowerBoundIncl xs x - 1
  where
    lowerBoundIncl ys y = go 0 (length ys)
      where
        go l r
          | l >= r = l
          | otherwise =
              let m = (l + r) `div` 2
               in case compare (ys !! m) y of
                    GT -> go l m
                    _ -> go (m + 1) r

-- ---------------------------------------------------------------- count inverse

decode :: Code -> M Mat
decode s = do
  checkCode True s
  cached <- gets (M.lookup s . stDecC)
  case cached of
    Just m -> pure m
    Nothing -> do
      (d, _) <- buildCols emptyDS [] 0
      let m = dsMat d
      modifySt $ \st ->
        st
          { stDecC = M.insert s m (stDecC st)
          , stDataC = M.insert m d (stDataC st)
          }
      pure m
  where
    n = length s

    buildCols d mountain i
      | i >= n = pure (d, mountain)
      | otherwise = do
          tick
          (d1, nodes, col) <- oneColumn d mountain i (s !! i)
          d2 <- appendCol d1 col
          when (dsCounts d2 !! i /= s !! i)
            (die ("COUNT_INVERSE: roundtrip mismatch at column " ++ show (i + 1)))
          buildCols d2 (mountain ++ [nodes]) (i + 1)

    oneColumn d mountain i sval = go d [Node [] sval Nothing] []
      where
        go d nodes col =
          case lastMay nodes of
            Just u
              | nV u > 1 -> do
                  tick
                  let cand0 = case nP u of
                        Just (a, j) -> (a, idxLastLE (map nH (mountain !! a)) (nH u))
                        Nothing -> (i - 1, 0)
                  (a, j) <- walkCand mountain cand0 (nV u)
                  h <- gridAbove (dsGrids d !! a) (nH u)
                  let v' = nV u - nV ((mountain !! a) !! j)
                      node = Node h v' (Just (a, j))
                  go d (nodes ++ [node]) (addCell a h col)
            _ -> pure (d, nodes, col)

        walkCand mountain (a, j) v
          | a < 0 = die "COUNT_INVERSE: no smaller parent"
          | j < 0 || j >= length (mountain !! a) =
              die "COUNT_INVERSE: candidate index out of range"
          | nV ((mountain !! a) !! j) >= v = walkCand mountain (nextCand mountain (a, j)) v
          | otherwise = pure (a, j)

        nextCand mountain (a, j)
          | j == 0 = (a - 1, 0)
          | otherwise =
              let node = (mountain !! a) !! j
                  p = case nP node of
                    Just (pa, _) -> pa
                    Nothing -> 0
               in (p, idxLastLE (map nH (mountain !! p)) (nH node))

        addCell a h col =
          case reverse col of
            (p, _) : _ | p == a + 1 -> dropLast col ++ [(a + 1, h)]
            _ -> col ++ [(a + 1, h)]

validateMat :: Mat -> M DS
validateMat m = do
  d <- dataM m
  m2 <- decode (dsCounts d)
  when (m2 /= m) (die "NONCANONICAL: not fixed by count inverse")
  pure d

validateSoft :: Mat -> M (Maybe DS)
validateSoft m = do
  d <- dataM m
  m2 <- decode (dsCounts d)
  pure (if m2 == m then Just d else Nothing)

-- ---------------------------------------------------------------- down / transport

mergeCol :: Col -> Col -> Col
mergeCol col other =
  let h = maybe [] snd (lastMay col)
   in col ++ [c | c@(_, r) <- other, compare r h == GT]

down :: Mat -> M Mat
down m
  | null m || null (last m) = pure (dropLast m)
  | otherwise = do
      d <- dataM m
      let col = last m
          (a, h) = last col
      p <- gridPrev (dsGrids d !! (a - 1)) h
      let newCol0 = dropLast col
          lastRow = maybe [] snd (lastMay newCol0)
          newCol = if compare p lastRow == GT then newCol0 ++ [(a, p)] else newCol0
      pure (dropLast m ++ [mergeCol newCol (m !! (a - 1))])

transport :: Code -> Int -> DS -> DS -> Int -> Int -> M Code
transport h a source dest root offset
  | null h || a < root || offset == 0 = pure h
  | otherwise = do
      tick
      let sg = dsGrids source
          dg = dsGrids dest
      when (a - 1 < 0 || a - 1 >= length sg || a + offset - 1 >= length dg)
        (die "COPY: target grid not yet built")
      let sgid = sg !! (a - 1)
          dgid = dg !! (a + offset - 1)
      o <- gridOrigin sgid h
      case o of
        Nothing -> die ("COPY: no source row address " ++ codeKey h)
        Just OZero -> pure []
        Just (OSeed p) -> transport h p source dest root offset
        _ -> do
          seedsS <- gridSeeds sgid
          seedsD <- gridSeeds dgid
          let srcMax = maybe [] fst (lastMay seedsS)
              dstMax = maybe [] fst (lastMay seedsD)
          aboveMax <- gridAbove sgid srcMax
          if h == aboveMax
            then do
              r <- gridAbove dgid dstMax
              checkMember dgid r
              pure r
            else do
              cap <- gridAbove sgid h
              z <- gridOrigin sgid cap
              targetCap <- case z of
                Just (OSeed p) -> transport cap p source dest root offset
                Just OSpine -> pure cap
                Just (OPath op ok oPar odepth) -> do
                  p' <- transport op oPar source dest root offset
                  bp <- bound op
                  k' <- if ok == bp then bound p' else pure ok
                  ad <- admissible p' k'
                  unless ad (die "COPY_PATH: transported insertion coordinate outside grid")
                  mx <- path p' k'
                  case mx of
                    Nothing -> die "COPY_PATH: transported insertion path missing"
                    Just q -> do
                      when (length q < length p' + odepth)
                        (die "COPY_PATH: transported insertion path is too short")
                      pure (take (length p' + odepth) q)
                _ -> die "COPY_PATH: missing open cap"
              r <- gridBelow dgid targetCap
              case r of
                Nothing -> die "COPY_PATH: transported row missing in target grid"
                Just x -> do
                  checkMember dgid x
                  pure x
  where
    checkMember gid r = do
      mem <- gridMember gid r
      unless mem (die ("COPY_PATH: transported row " ++ codeKey r ++ " missing in target grid"))

-- ---------------------------------------------------------------- expansion

infinityFs :: Int -> Mat
infinityFs idx = [[], [(1, if idx == 0 then [1] else [1, toInteger idx + 1])]]

rawExpand :: Mat -> Int -> Bool -> M Mat
rawExpand m n shorter
  | n > 1000 = die "RESOURCE_LIMIT: maxFSIndex reached"
  | null m || null (last m) = pure (dropLast m)
  | otherwise = do
      let (a, _) = last (last m)
          width = length m - a
      base <- down m
      source <- dataM base
      out1 <- foldM appendCol emptyDS base
      let loopW w out
            | w > n = pure out
            | otherwise = loopI w a out
          loopI w i out
            | i > length m - 1 = loopW (w + 1) out
            | shorter && w == n && i == length m - 1 = loopW (w + 1) out
            | otherwise = do
                let offset = width * w
                col <- forM (base !! i) $ \(p, h) -> do
                  h' <- transport h p source out a offset
                  pure (if p < a then p else p + offset, h')
                out' <- appendCol out col
                loopI w (i + 1) out'
      out2 <- loopW 1 out1
      if shorter && n == 0
        then pure (dropLast base)
        else do
          modifySt $ \st -> st {stDataC = M.insert (dsMat out2) out2 (stDataC st)}
          pure (dsMat out2)

expandInternal :: Mat -> Int -> Bool -> M Mat
expandInternal m n shorter = do
  validateMat m
  r <- rawExpand m n shorter
  validateMat r
  when (not (null m)) $ do
    c1 <- dsCounts <$> dataM m
    c2 <- dsCounts <$> dataM r
    when (compare c2 c1 /= LT) (die "NONDECREASING_FS: reflection did not decrease")
  pure r

-- ---------------------------------------------------------------- display

displayMat :: Mat -> String
displayMat m = runEngine $ do
  validateMat m
  d <- dataM m
  pure (concatMap colText (dsCells d))
  where
    colText cells =
      "(" ++ intercalate "," [show v ++ "^" ++ rowText r | EC _ r v <- cells] ++ ")"

rowText :: Code -> String
rowText h =
  case cnfOfCode h of
    Just o -> ordinalText o
    Nothing -> codeKey h

-- ---------------------------------------------------------------- surface parser

data Expr = ELimit | EMat Mat

errText :: String
errText = "parse failed; check parentheses, carets and commas"

isParenCount :: String -> Bool
isParenCount s =
  case s of
    '(' : rest | not (null rest) && last rest == ')' -> commaListBody (init rest)
    _ -> False

isBareMulti :: String -> Bool
isBareMulti s = commaListBody s && ',' `elem` s

parseCount :: String -> Maybe Code
parseCount s0 =
  let s = trim s0
   in if s == "0" || s == ""
        then Just []
        else
          let s1 =
                if not (null s) && head s == '(' && last s == ')'
                  then init (tail s)
                  else s
           in if commaListBody s1
                then Just (map read (splitOn ',' s1))
                else Nothing

isCountSeq :: String -> Bool
isCountSeq s =
  let s1 = case s of ('(' : rest) -> rest; _ -> s
      s2 = case reverse s1 of (')' : rest) -> reverse rest; _ -> s1
   in commaListBody s2

limitIndex :: String -> Maybe Int
limitIndex s =
  case stripPrefixCI "limit[" s of
    Just rest
      | not (null rest) && last rest == ']' && digitsOnly (init rest) ->
          Just (read (init rest))
    _ -> Nothing

parseText :: String -> Maybe Expr
parseText raw
  | null s = Just (EMat [])
  | map toLower s == "limit" = Just ELimit
  | Just k <- limitIndex s = Just (EMat (infinityFs k))
  | isCountSeq s =
      case parseCount s of
        Nothing -> Nothing
        Just c -> runPM (EMat <$> liftPM (decode c))
  | otherwise = runPM (EMat <$> parseMatrix s)
  where
    s = filter (not . isSpace) raw

parseMatrix :: String -> PM Mat
parseMatrix raw
  | raw == "0" || raw == "" = pure []
  | otherwise = go [] 0
  where
    n = length raw

    go result i
      | i >= n = do
          liftPM (validateMat result)
          pure result
      | raw !! i /= '(' = failPM
      | otherwise = do
          (body, i') <- scanColumn raw (i + 1)
          case splitParts body of
            Left _ -> failPM
            Right parts -> do
              cells <- mapM parseCell parts
              checkIncreasing cells
              prev <- liftPM (dataM result)
              choices <- forM [0 .. length cells - 1] $ \j -> do
                let (v, h) = cells !! j
                    lo = if j == 0 then [] else snd (cells !! (j - 1))
                catMaybes
                  <$> forM
                    [length result, length result - 1 .. 1]
                    ( \a -> do
                        let gid = dsGrids prev !! (a - 1)
                        mem <- liftPM (gridMember gid h)
                        if not mem
                          then pure Nothing
                          else do
                            lay <- liftPM (gridLayer gid h)
                            if lay /= v
                              then pure Nothing
                              else do
                                ab <- liftPM (gridAbove gid lo)
                                pure (if ab == h then Just a else Nothing)
                    )
              sol <-
                dfs result choices cells 0 (replicate (length cells) 0) (replicate (length cells) 0) []
              when (null sol) $
                liftPM
                  ( die
                      ( "LAYER_INVERSE: no canonical parent assignment at column "
                          ++ show (length result + 1)
                      )
                  )
              when (length sol > 1) $
                liftPM
                  ( die
                      ( "AMBIGUOUS_LAYER: multiple canonical parent assignments at column "
                          ++ show (length result + 1)
                      )
                  )
              go (result ++ [head sol]) i'

    checkIncreasing [] = pure ()
    checkIncreasing cells = goChk 1
      where
        goChk j
          | j >= length cells = pure ()
          | compare (snd (cells !! (j - 1))) (snd (cells !! j)) /= LT = failPM
          | otherwise = goChk (j + 1)

    dfs result choices cells j positions selected sol
      | length sol >= 2 = pure sol
      | j < 0 = pure sol
      | j == length cells = do
          let col = buildCol cells selected
          ok <- liftPM (validateSoft (result ++ [col]))
          dfs result choices cells (j - 1) positions selected
            (if isJust ok then sol ++ [col] else sol)
      | otherwise = do
          let lst = choices !! j
              maxParent = if j == 0 then length result else selected !! (j - 1)
          if positions !! j >= length lst
            then dfs result choices cells (j - 1) (setAt j 0 positions) selected sol
            else do
              let a = lst !! (positions !! j)
                  pos' = setAt j (positions !! j + 1) positions
              if a > maxParent
                then dfs result choices cells j pos' selected sol
                else
                  let pos2 = if j + 1 < length cells then setAt (j + 1) 0 pos' else pos'
                   in dfs result choices cells (j + 1) pos2 (setAt j a selected) sol

    buildCol cells sel = goB [] (zip sel cells)
      where
        goB acc [] = acc
        goB [] ((a, (_, h)) : rest) = goB [(a, h)] rest
        goB acc ((a, (_, h)) : rest)
          | fst (last acc) == a = goB (dropLast acc ++ [(a, h)]) rest
          | otherwise = goB (acc ++ [(a, h)]) rest

scanColumn :: String -> Int -> PM (String, Int)
scanColumn raw i0 = go i0 1 0 i0
  where
    n = length raw
    go i p b start
      | i >= n = failPM
      | otherwise =
          case raw !! i of
            '{' -> go (i + 1) p (b + 1) start
            '}' -> go (i + 1) p (b - 1) start
            '(' -> go (i + 1) (p + 1) b start
            ')' ->
              if p == 1 && b == 0
                then pure (take (i - start) (drop start raw), i + 1)
                else go (i + 1) (p - 1) b start
            _ -> go (i + 1) p b start

splitParts :: String -> Either String [String]
splitParts body = go 0 0 0 0 []
  where
    n = length body
    go i p b start acc
      | i >= n =
          if p /= 0 || b /= 0
            then Left "unbalanced row delimiters"
            else Right (if null body then acc else acc ++ [drop start body])
      | otherwise =
          case body !! i of
            '(' -> go (i + 1) (p + 1) b start acc
            ')' ->
              if p - 1 < 0
                then Left "unbalanced row delimiters"
                else go (i + 1) (p - 1) b start acc
            '{' -> go (i + 1) p (b + 1) start acc
            '}' ->
              if b - 1 < 0
                then Left "unbalanced row delimiters"
                else go (i + 1) p (b - 1) start acc
            ',' ->
              if p == 0 && b == 0 && startsCell (drop (i + 1) body)
                then go (i + 1) p b (i + 1) (acc ++ [take (i - start) (drop start body)])
                else go (i + 1) p b start acc
            _ -> go (i + 1) p b start acc
    startsCell rest =
      let (ds, r) = span isDigit rest
       in not (null ds) && not (null r) && head r == '^'

parseCell :: String -> PM (Integer, Code)
parseCell part =
  let (ds, rest) = span isDigit part
   in if null ds || null rest || head rest /= '^'
        then failPM
        else do
          let v = read ds :: Integer
              rowText0 = tail rest
          when (v < 1) (liftPM (die "DOMAIN: mark must be an integer >= 1"))
          when (null rowText0) failPM
          h <- parseRow rowText0
          liftPM (checkCode False h)
          pure (v, h)

parseRow :: String -> PM Code
parseRow t0 =
  let t =
        if not (null t0) && head t0 == '{' && last t0 == '}'
          then init (tail t0)
          else t0
   in if isParenCount t || isBareMulti t
        then case parseCount t of
          Just c -> pure c
          Nothing -> failPM
        else
          if not (null t) && head t == '('
            then do
              m <- parseMatrix t
              d <- liftPM (validateMat m)
              pure (dsCounts d)
            else case readCNF t of
              Left _ -> failPM
              Right o -> do
                let h = codeOfCNF o
                case cnfOfCode h of
                  Nothing ->
                    liftPM (die "BAD_CNF: row code is not structurally CNF-representable")
                  Just _ -> pure h

readCNF :: String -> Either String CNF
readCNF s0 = do
  let s = normalizeCNF s0
  (o, i) <- unP (exprP 0) s 0
  if i == length s then Right o else Left ("SYNTAX: unparsed CNF at " ++ show i)

normalizeCNF :: String -> String
normalizeCNF [] = []
normalizeCNF s
  | Just rest <- stripPrefixCI "omega" s = 'ω' : normalizeCNF rest
  | (c : rest) <- s, c == 'w' || c == 'W' = 'ω' : normalizeCNF rest
  | (c : rest) <- s, c == '·' || c == '×' = '*' : normalizeCNF rest
  | (c : rest) <- s = c : normalizeCNF rest

newtype P a = P {unP :: String -> Int -> Either String (a, Int)}

instance Functor P where
  fmap f (P g) = P $ \s i -> case g s i of Left e -> Left e; Right (a, i') -> Right (f a, i')

instance Applicative P where
  pure a = P $ \_ i -> Right (a, i)
  P f <*> P g = P $ \s i -> case f s i of
    Left e -> Left e
    Right (h, i1) -> case g s i1 of
      Left e -> Left e
      Right (a, i2) -> Right (h a, i2)

instance Monad P where
  P f >>= k = P $ \s i -> case f s i of
    Left e -> Left e
    Right (a, i1) -> unP (k a) s i1

failP :: String -> P a
failP e = P $ \_ _ -> Left e

peekC :: P (Maybe Char)
peekC = P $ \s i -> Right (if i < length s then Just (s !! i) else Nothing, i)

peekDigit :: P Bool
peekDigit = P $ \s i -> Right (i < length s && isDigit (s !! i), i)

takeLit :: String -> P Bool
takeLit lit = P $ \s i ->
  let rest = drop i s
   in if lit `isPrefixOf` rest
        then Right (True, i + length lit)
        else Right (False, i)

numP :: P Integer
numP = P $ \s i ->
  let (ds, _) = span isDigit (drop i s)
   in if null ds
        then Left "SYNTAX: integer expected in CNF"
        else Right (read ds, i + length ds)

termP :: Int -> Bool -> P CNF
termP d coeff = do
  dig <- peekDigit
  if dig
    then cnfFinite <$> numP
    else do
      om <- takeLit "ω"
      unless om (failP "SYNTAX: omega or integer expected in CNF")
      p <- do
        caret <- takeLit "^"
        if not caret
          then pure (cnfFinite 1)
          else do
            brace <- takeLit "{"
            if brace
              then do
                e <- exprP (d + 1)
                closed <- takeLit "}"
                unless closed (failP "SYNTAX: missing }")
                pure e
              else do
                paren <- takeLit "("
                if paren
                  then do
                    e <- exprP (d + 1)
                    closed <- takeLit ")"
                    unless closed (failP "SYNTAX: missing )")
                    pure e
                  else termP (d + 1) False
      k <-
        if coeff
          then do
            star <- takeLit "*"
            dig2 <- peekDigit
            if star || dig2 then numP else pure 1
          else pure 1
      pure (if k == 0 then cnfZero else CNF [(p, k)])

exprP :: Int -> P CNF
exprP d = do
  o <- termP d True
  loop o
  where
    loop (CNF acc) = do
      plus <- takeLit "+"
      if not plus
        then pure (CNF acc)
        else do
          q <- termP d True
          case q of
            CNF [] -> failP "BAD_CNF: empty term"
            CNF [(qe, qk)] ->
              case acc of
                [] -> failP "BAD_CNF: empty term"
                _ ->
                  let pe = fst (last acc)
                   in if cmpCNF pe qe /= GT
                        then failP "BAD_CNF: exponents must decrease"
                        else loop (CNF (acc ++ [(qe, qk)]))
            CNF _ -> failP "BAD_CNF: term must be a single monomial"

-- ---------------------------------------------------------------- notation

expandImpl :: String -> Int -> String
expandImpl text term0 =
  case parseText text of
    Nothing -> errText
    Just ELimit -> displayMat (infinityFs (max 1 term0))
    Just (EMat m) -> displayMat (runEngine (expandInternal m (max 1 term0) False))

markedRowMSNotation :: Notation
markedRowMSNotation =
  textAlterNotation
    "omega-marked-row-ms"
    "ΩMS"
    ["marked-row", "matrix", "text"]
    expandImpl
    expandImpl
    ""
