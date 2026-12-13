{-# LANGUAGE BangPatterns #-}
{-# LANGUAGE LambdaCase #-}
-- Port of the self-indexed Omega-Y expander (1.1.01 prototype).
-- Only the expansion core is ported: parsing, the 1-Y base expansion,
-- self-indexed row steps, block copying and the final sequence.
module OmegaY.Fam.Yseq.SelfY1101 (selfYNotation, expandSelfY) where

import Control.Monad (forM, forM_, unless, when, zipWithM)
import Data.Char (isDigit, isSpace)
import Data.List (foldl', intercalate, sortBy)
import Data.Maybe (catMaybes, fromJust, fromMaybe, isJust, isNothing, listToMaybe, mapMaybe)
import qualified Data.IntMap.Strict as IM
import qualified Data.Map.Strict as M
import qualified Data.Set as S
import Data.Word (Word64)
import GHC.Clock (getMonotonicTimeNSec)
import System.IO.Unsafe (unsafePerformIO)
import OmegaY.Notation.Types (Notation, seqNotation)

-- ---------------------------------------------------------------- errors

data YErr = YErr
  { yeCode :: String
  , yeMsg :: String
  }
  deriving (Show)

-- ---------------------------------------------------------------- engine state

-- A state-and-error monad: unlike StateT over Either, the state reached at a
-- failure is visible to the handler, which the block planner relies on.
newtype M a = M {unM :: St -> (St, Either YErr a)}

instance Functor M where
  fmap f (M g) = M $ \s -> case g s of
    (s', Left e) -> (s', Left e)
    (s', Right a) -> (s', Right (f a))

instance Applicative M where
  pure a = M $ \s -> (s, Right a)
  M f <*> M g = M $ \s -> case f s of
    (s1, Left e) -> (s1, Left e)
    (s1, Right h) -> case g s1 of
      (s2, Left e) -> (s2, Left e)
      (s2, Right a) -> (s2, Right (h a))

instance Monad M where
  M g >>= k = M $ \s -> case g s of
    (s1, Left e) -> (s1, Left e)
    (s1, Right a) -> unM (k a) s1

{-# NOINLINE elapsedNs #-}
elapsedNs :: Int -> Word64
elapsedNs _ = unsafePerformIO getMonotonicTimeNSec

throwY :: String -> String -> M a
throwY c m = M $ \s -> (s, Left (YErr c m))

-- Run an action and keep its post-state, success or failure.
tryM :: M a -> M (Either YErr a)
tryM act = M $ \s -> case unM act s of
  (s', r) -> (s', Right r)

liftEither :: Either YErr a -> M a
liftEither (Left e) = M $ \s -> (s, Left e)
liftEither (Right a) = pure a

-- ---------------------------------------------------------------- node store

data Node = Node
  { nId :: !Int
  , nCol :: !Int
  , nRow :: Row
  , nVal :: Maybe Integer
  , nLeft :: Maybe Int
  , nBelow :: Maybe Int
  , nAbove :: Maybe Int
  , nKind :: String
  }

data Edge = Edge
  { edRow :: Row
  , edParent :: !Int
  , edKind :: String
  , edSourceParentRow :: Row
  , edSteps :: !Int
  , edUpperIsParentTop :: Bool
  , edWeakBeforeTop :: Bool
  , edParentIsTop :: Bool
  , edWeakTop :: Bool
  }

type NodeId = Int

data RowEntry = RowEntry
  { reCopies :: !Int
  , reWidth :: !Int
  , reResult :: Row
  }

data ExpEntry = ExpEntry
  { eeCopies :: !Int
  , eeWidth :: !Int
  , eeResult :: Row
  }

data StepEntry = StepEntry
  { seHigh :: Row
  , sePoint :: Row
  , seCount :: Maybe Int
  , seComplete :: Bool
  }

data Factory = Factory
  { fCap :: Row
  , fInclusive :: Bool
  , fExpCache :: !(M.Map String ExpEntry)
  , fCandCache :: !(M.Map String [Row])
  , fStepCache :: !(M.Map String StepEntry)
  , fActive :: !(S.Set String)
  , fWork :: !Int
  }

data Conflict = Conflict
  { cfKind :: String
  , cfCanRaise :: Bool
  , cfColumn :: !Int
  , cfRow :: Row
  , cfHave :: Integer
  , cfNeed :: Integer
  , cfProtected :: !Int
  }

data St = St
  { stWork :: !Int
  , stNodesMade :: !Int
  , stActive :: !(S.Set String)
  , stDepth :: !Int
  , stMaxDepth :: !Int
  , stRowCache :: !(M.Map String RowEntry)
  , stFactories :: !(M.Map String Factory)
  , stY1Ops :: !Int
  , stY1Cells :: !Int
  , stRaise :: Maybe Conflict
  , stRet :: !(IM.IntMap [Edge])
  , stLive :: !(IM.IntMap [NodeId])
  , stStore :: !(IM.IntMap Node)
  , stNextId :: !Int
  , stRejected :: !Int
  , stLatestErr :: Maybe YErr
  , stStartNs :: !Word64
  , stFStartNs :: !Word64
  , stClockSeed :: !Int
  }

emptySt :: St
emptySt =
  St
    { stWork = 0
    , stNodesMade = 0
    , stActive = S.empty
    , stDepth = 0
    , stMaxDepth = 0
    , stRowCache = M.empty
    , stFactories = M.empty
    , stY1Ops = 0
    , stY1Cells = 0
    , stRaise = Nothing
    , stRet = IM.empty
    , stLive = IM.empty
    , stStore = IM.empty
    , stNextId = 0
    , stRejected = 0
    , stLatestErr = Nothing
    , stStartNs = 0
    , stFStartNs = 0
    , stClockSeed = 0
    }

getSt :: M St
getSt = M $ \s -> (s, Right s)

modifySt :: (St -> St) -> M ()
modifySt f = M $ \s -> (f s, Right ())

-- Global Omega-Y work/node counters.
globalTick :: M ()
globalTick = do
  s <- getSt
  let w = stWork s + 1
  when (w > 20000000) (throwY "OMEGA_RESOURCE" "Omega-Y total work limit reached")
  when (w `mod` 512 == 0 && stStartNs s /= 0) $ do
    let spent = elapsedNs w - stStartNs s
    when (spent > 20000000000) $
      throwY "OMEGA_RESOURCE" "Omega-Y total time limit reached"
  modifySt $ \x -> x {stWork = w}

factoryClock :: M ()
factoryClock = do
  modifySt $ \x ->
    x { stFStartNs = elapsedNs (stClockSeed x)
      , stClockSeed = stClockSeed x + 1
      }

withFactoryClock :: M a -> M a
withFactoryClock act = do
  saved <- stFStartNs <$> getSt
  factoryClock
  r <- act
  modifySt $ \x -> x {stFStartNs = saved}
  pure r

globalNode :: M ()
globalNode = do
  globalTick
  s <- getSt
  let n = stNodesMade s + 1
  when (n > 350000) (throwY "OMEGA_RESOURCE" "mountain node limit reached")
  modifySt $ \x -> x {stNodesMade = n}

-- ---------------------------------------------------------------- rows

type Row = [Integer]

rowCompare :: Row -> Row -> Ordering
rowCompare = go
  where
    go (x : xs) (y : ys) = case compare x y of
      EQ -> go xs ys
      o -> o
    go [] [] = EQ
    go [] _ = LT
    go _ [] = GT

rowKey :: Row -> String
rowKey a = "[" ++ intercalate "," (map show a) ++ "]"

maxRowLength :: Int
maxRowLength = 30000

checkLength :: Row -> M Row
checkLength a =
  if length a > maxRowLength
    then throwY "Y_ROW_RESOURCE" "Y row length limit reached"
    else pure a

rowNormalize :: Row -> M Row
rowNormalize a = do
  unless (all (\x -> x >= 1 && x <= 9007199254740991) a) $
    throwY "Y_ROW_SYNTAX" "Y rows must consist of exact positive integers"
  when (not (null a) && head a /= 1) $
    throwY "Y_ROW_SYNTAX" "a non-empty Y row must start with 1"
  pure a

rowBlocks :: Row -> [Row]
rowBlocks = go
  where
    go [] = []
    go xs =
      let (b, rest) = breakAfter xs
       in b : go rest
    breakAfter (x : xs) = case break (== 1) xs of
      (mid, rest@(_ : _)) -> (x : mid, rest)
      (mid, []) -> (x : mid, [])
    breakAfter [] = ([], [])

rowIsFinite :: Row -> Bool
rowIsFinite = all (== 1)

rowFinite :: Int -> M Row
rowFinite n = do
  unless (n >= 0 && n <= maxRowLength) $
    throwY "Y_ROW_SYNTAX" "a finite row must be a bounded non-negative integer"
  pure (replicate n 1)

additiveParts :: Row -> M [Row]
additiveParts a = do
  _ <- rowNormalize a
  let out = rowBlocks a
  forM_ (zip out (drop 1 out)) $ \(x, y) ->
    when (rowCompare x y == LT) $
      throwY "Y_ROW_ADDITION_UNSUPPORTED" "top-level blocks of a Y row are not in decreasing order"
  pure out

rowAdd :: Row -> Row -> M Row
rowAdd a b = do
  ap <- additiveParts a
  bp <- additiveParts b
  if null bp
    then checkLength (concat ap)
    else do
      let popEm q
            | null q = []
            | rowCompare (last q) (head bp) == LT = popEm (init q)
            | otherwise = q
          kept = popEm ap
      checkLength (concat kept ++ concat bp)

rowGap :: Row -> Row -> M Row
rowGap a b = do
  ap <- additiveParts a
  bp <- additiveParts b
  when (rowCompare (concat ap) (concat bp) == GT) $
    throwY "Y_ROW_GAP_DIRECTION" "Y row difference has the wrong direction"
  let dropEq [] ys = ys
      dropEq _ [] = []
      dropEq (x : xs) (y : ys)
        | rowCompare x y == EQ = dropEq xs ys
        | otherwise = y : ys
  checkLength (concat (dropEq ap bp))

isFiniteRow :: Row -> Bool
isFiniteRow a = all (== 1) a

-- ---------------------------------------------------------------- 1-Y base engine

y1MaxColumns, y1MaxCells, y1MaxLayers, y1MaxRows, y1MaxOps :: Int
y1MaxColumns = 3000
y1MaxCells = 250000
y1MaxLayers = 256
y1MaxRows = 3000
y1MaxOps = 8000000

y1Work :: Int -> M ()
y1Work n = do
  s <- getSt
  let w = stY1Ops s + n
  when (w > y1MaxOps) $
    throwY "Y1_RESOURCE" "calculation exceeds the current limit; shorten the sequence or reduce copies"
  modifySt $ \x -> x {stY1Ops = w}

y1RowCells :: Int -> M ()
y1RowCells n = do
  s <- getSt
  let w = stY1Cells s + n
  when (w > y1MaxCells) $
    throwY "Y1_RESOURCE" "the mountain is too large; shorten the sequence or reduce copies"
  modifySt $ \x -> x {stY1Cells = w}

data Layer = Layer
  { lRows :: [[Maybe Integer]]
  , lParents :: [[Int]]
  , lKinds :: [[String]]
  , lHeights :: [Int]
  , lPseudo :: [Int]
  }

data Root = Root
  { rColumn :: !Int
  , rRow :: !Int
  , rLayer :: !Int
  }

data Column = Column
  { cParents :: [Int]
  , cKinds :: [String]
  , cTop :: Maybe Integer
  }

-- Parse "1,4 2" style input into exact positive integers.
parseSelfSequence :: String -> Either YErr [Integer]
parseSelfSequence text
  | all isSpace text = Right []
  | trim text == "\8960" = Right []
  | otherwise =
      let toks = filter (not . null) (splitTokens (trim text))
       in if length toks > y1MaxColumns
            then Left (YErr "Y_SYNTAX" "sequence supports at most 3000 entries")
            else mapM tok toks
  where
    trim = dropWhile isSpace . reverse . dropWhile isSpace . reverse
    splitTokens s = case dropWhile (`elem` ",，") s of
      "" -> []
      s' -> case break (`elem` ",，") s' of
        (tok, rest) -> tok : splitTokens (drop 1 rest)
    tok t
      | not (all isDigit t) || null t = Left (YErr "Y_SYNTAX" "each entry must be a positive integer")
      | length t > 1000 = Left (YErr "Y_SYNTAX" "single entry is too long (max 1000 digits)")
      | otherwise =
          let v = read t :: Integer
           in if v < 1 then Left (YErr "Y_SYNTAX" "each entry must be a positive integer") else Right v

normalParents :: [Integer] -> [Int]
normalParents seq = go 0 [] []
  where
    n = length seq
    go c stack acc
      | c >= n = reverse acc
      | otherwise =
          let stack' = dropWhile (\i -> seq !! i >= seq !! c) stack
              p = case stack' of
                [] -> -1
                (i : _) -> i
           in go (c + 1) (c : stack') (p : acc)

restrictedParents :: [Maybe Integer] -> [Int] -> M [Int]
restrictedParents row prev = forM [0 .. length row - 1] $ \c ->
  case row !! c of
    Nothing -> pure (-1)
    Just v -> walk (prev !! c) c v
  where
    walk p c v
      | p == -1 = pure (-1)
      | otherwise = do
          y1Work 1
          case row !! p of
            Just w | w < v -> pure p
            _ -> walk (prev !! p) c v

finishLayer :: Layer -> Layer
finishLayer l =
  let n = length (head (lRows l))
      heights = foldl' step (replicate n 0) (zip [0 ..] (lRows l))
      step h (r, row) = zipWith (\x mv -> case mv of Just _ -> r; Nothing -> x) h row
   in l {lHeights = heights}

buildLayer :: [Integer] -> [Int] -> M Layer
buildLayer seq baseParents = do
  y1RowCells (length seq)
  let loop !r rows parents = do
        y1Work (length seq)
        let row = rows !! r
            pars = parents !! r
            next = zipWith (\mv p -> case mv of
                    Just v | p /= -1 -> Just (v - maybe 0 id (row !! p))
                    _ -> Nothing) row pars
        if all isNothing next
          then pure (rows, parents)
          else do
            when (r + 1 >= y1MaxRows) $
              throwY "Y1_RESOURCE" "finite difference rows exceed the limit; shrink the input"
            y1RowCells (length seq)
            rp <- restrictedParents next pars
            loop (r + 1) (rows ++ [next]) (parents ++ [rp])
  (rows, parents) <- loop 0 [map Just seq] [baseParents]
  let l0 = finishLayer (Layer rows parents [] [] [])
  pseudo <- pseudoParents l0
  pure l0 {lPseudo = pseudo}

pseudoParents :: Layer -> M [Int]
pseudoParents l = forM (zip (lHeights l) [0 ..]) $ \(h, c) ->
  if h == 0
    then pure (-1)
    else walk (lParents l !! (h - 1) !! c) h c
  where
    walk p h c
      | p == -1 = pure (-1)
      | otherwise = do
          y1Work 1
          let hp = lHeights l !! p
          if hp == h - 1 || hp == h
            then pure p
            else walk (lParents l !! (h - 1) !! p) h c

buildLayers :: [Integer] -> M ([Layer], Maybe Root)
buildLayers seq
  | null seq = pure ([], Nothing)
  | otherwise = go 0 (seq, normalParents seq) [] Nothing
  where
    x = length seq - 1
    successor = normalParents seq !! x == -1
    go l (values, parents) acc root
      | l >= y1MaxLayers = throwY "Y1_RESOURCE" "extraction layers exceed the limit; shrink the input"
      | otherwise = do
          layer <- buildLayer values parents
          let acc' = acc ++ [layer]
              root' = if isJust root || successor then root else findRoot l layer x
              tops = map (\c -> lRows layer !! (lHeights layer !! c) !! c) [0 .. length (lHeights layer) - 1]
          if all (== Just 1) tops
            then pure (acc', root')
            else do
              ps <- restrictedParents tops (lPseudo layer)
              if all (== -1) ps
                then
                  if isJust root' || successor
                    then pure (acc', root')
                    else throwY "Y1_ROOT" "the extracted last entry still has no usable ancestor"
                else go (l + 1) (map (\(Just v) -> v) tops, ps) acc' root'
    findRoot !l layer !x' = goR 0
      where
        goR r
          | r >= length (lRows layer) = Nothing
          | otherwise =
              let p = lParents layer !! r !! x'
               in if p /= -1 && lRows layer !! r !! x' /= Nothing
                    && (fromMaybe 0 (lRows layer !! r !! x') - fromMaybe 0 (lRows layer !! r !! p)) == 1
                    then Just (Root p r l)
                    else goR (r + 1)

completeLayers :: [Layer] -> M [Layer]
completeLayers ls
  | null ls = pure ls
  | length ls >= y1MaxLayers = throwY "Y1_RESOURCE" "extraction layers exceed the limit; shrink the input"
  | otherwise = do
      let lastL = last ls
      if null (lRows lastL)
        then pure ls
        else do
          let tops = map (\c -> lRows lastL !! (lHeights lastL !! c) !! c) [0 .. length (lHeights lastL) - 1]
          if all (== Just 1) tops
            then pure ls
            else do
              ps <- restrictedParents tops (lPseudo lastL)
              if all (== -1) ps
                then pure ls
                else do
                  layer <- buildLayer (map (\(Just v) -> v) tops) ps
                  completeLayers (ls ++ [layer])

classify :: Layer -> Int -> M (Layer, [[Bool]], [[Bool]])
classify layer y = do
  let n = length (lHeights layer)
      floor' = lHeights layer !! y
      children =
        [ [ [c | (c, p) <- zip [0 ..] (lParents layer !! r), p == parent]
          | parent <- [0 .. n - 1]
          ]
        | r <- [0 .. length (lParents layer) - 1]
        ]
      vertex0 = replicate n False
      bfs seen queue vertex
        | null queue = pure vertex
        | otherwise = do
            let ((r, c) : rest) = queue
                k = r * n + c
            if S.member k seen
              then bfs seen rest vertex
              else do
                y1Work 1
                let v' = if r == lHeights layer !! c then replaceAt c True vertex else vertex
                    q1 = if r > floor' then (r - 1, c) : rest else rest
                    q2 = [(r + 1, ch) | ch <- children !! r !! c] ++ q1
                bfs (S.insert k seen) q2 v'
  vertex <- bfs S.empty [(floor', y)] vertex0
  let mk = replicate (length (lParents layer)) (replicate n False)
      reach start r marks = goR (S.singleton start) (start + 1) marks
        where
          pars = lParents layer !! r
          goR reachable c m
            | c >= length pars = pure m
            | otherwise = do
                y1Work 1
                if S.member (pars !! c) reachable
                  then goR (S.insert c reachable) (c + 1) (setMark r c m)
                  else goR reachable (c + 1) m
  contour <- foldMList mk [c | c <- [y .. n - 1], vertex !! c] $ \m c ->
    reach c (lHeights layer !! c) m
  reference <- reach y (lHeights layer !! y) mk
  let kinds =
        [ [ if p == -1
              then ""
              else
                if reference !! r !! c
                  then "reference"
                  else
                    if contour !! r !! c
                      then "contour"
                      else if c > y && p < y then "fixed" else "translation"
          | (c, p) <- zip [0 ..] row
          ]
        | (r, row) <- zip [0 ..] (lParents layer)
        ]
  pure (layer {lKinds = kinds}, contour, reference)
  where
    replaceAt i v xs = take i xs ++ [v] ++ drop (i + 1) xs
    setMark r c m = take r m ++ [replaceAt c True (m !! r)] ++ drop (r + 1) m

foldMList :: b -> [a] -> (b -> a -> M b) -> M b
foldMList z [] _ = pure z
foldMList z (x : xs) f = f z x >>= \z' -> foldMList z' xs f

graphFrom :: Layer -> Int -> [Column]
graphFrom layer len =
  [ if c < length (lHeights layer) && c < len
      then
        let h = lHeights layer !! c
         in Column
              { cParents = [lParents layer !! r !! c | r <- [0 .. h - 1]]
              , cKinds = [lKinds layer !! r !! c | r <- [0 .. h - 1]]
              , cTop = lRows layer !! h !! c
              }
      else Column [] [] Nothing
  | c <- [0 .. len - 1]
  ]

reconstruct :: [Column] -> M Layer
reconstruct columns
  | null columns = pure (Layer [] [] [] [] [])
  | otherwise = do
      let maxH = maximum (map (length . cParents) columns)
      when (maxH >= y1MaxRows) $
        throwY "Y1_RESOURCE" "expanded finite difference rows exceed the limit; reduce copies"
      let n = length columns
      y1RowCells (n * (maxH + 1))
      let rows0 = replicate (maxH + 1) (replicate n Nothing)
          pars0 = replicate (maxH + 1) (replicate n (-1))
          kinds0 = replicate (maxH + 1) (replicate n "")
          fill (rows, pars, kinds) c = do
            let col = columns !! c
                h = length (cParents col)
            case cTop col of
              Nothing -> throwY "Y1_COLUMN" ("column " ++ show (c + 1) ++ " has no extracted value")
              Just top -> do
                forM_ [0 .. h - 1] $ \r -> do
                  let p = cParents col !! r
                  unless (p >= 0 && p < c) $
                    throwY "Y1_COLUMN" ("column " ++ show (c + 1) ++ " row " ++ show r ++ " has no filled parent")
                let pars' = foldl' (\m r -> setAt r c (cParents col !! r) m) pars [0 .. h - 1]
                    kinds' = foldl' (\m r -> setAt r c (cKinds col !! r) m) kinds [0 .. h - 1]
                pure (setAt h c (Just top) rows, pars', kinds')
      (rows1, pars1, kinds1) <- foldMList (rows0, pars0, kinds0) [0 .. n - 1] fill
      let compute r rows
            | r < 0 = pure rows
            | otherwise = do
                rows' <- goCols rows 0
                compute (r - 1) rows'
            where
              goCols rows c
                | c >= n = pure rows
                | r >= length (cParents (columns !! c)) = goCols rows (c + 1)
                | otherwise = do
                    y1Work 1
                    let p = pars1 !! r !! c
                    when (p < 0 || p >= n) $
                      throwY "Y1_DEBUG" ("negative parent at column " ++ show c ++ " row " ++ show r ++ " p " ++ show p ++ " h " ++ show (length (cParents (columns !! c))))
                    case rows !! r !! p of
                      Nothing ->
                        throwY "Y1_COLUMN" ("column " ++ show (c + 1) ++ " row " ++ show r ++ " points at an empty entry")
                      Just pv -> case rows !! (r + 1) !! c of
                        Nothing -> throwY "Y1_COLUMN" "empty entry"
                        Just cv -> goCols (setAt r c (Just (cv + pv)) rows) (c + 1)
      rowsF <- compute (maxH - 1) rows1
      let heights = map (length . cParents) columns
          layer0 = Layer rowsF pars1 kinds1 heights []
      pseudo <- pseudoParents layer0
      pure layer0 {lPseudo = pseudo}
  where
    setAt :: Int -> Int -> a -> [[a]] -> [[a]]
    setAt r c v m = take r m ++ [take c (m !! r) ++ [v] ++ drop (c + 1) (m !! r)] ++ drop (r + 1) m

terminalExpand :: Layer -> Root -> Int -> Int -> M Layer
terminalExpand layer root x n = do
  let y = rColumn root
      l = x - y
      len = x + n * l
  let columns0 = IM.fromList (zip [0 ..] (graphFrom layer (max len (x + 1))))
      seam = columns0 IM.! x
      rootCol = columns0 IM.! y
      seam' =
        seam
          { cParents =
              take (rRow root) (cParents seam)
                ++ [ if cParents rootCol !! r < y then cParents rootCol !! r else cParents rootCol !! r + l
                   | r <- [rRow root .. length (cParents rootCol) - 1]
                   ]
          , cKinds =
              take (rRow root) (cKinds seam)
                ++ [ if cParents rootCol !! r < y then "fixed" else cKinds rootCol !! r
                   | r <- [rRow root .. length (cParents rootCol) - 1]
                   ]
          , cTop = cTop rootCol
          }
      copy cols c =
        let block = (c - y - 1) `div` l
            source = c - block * l
            src = cols IM.! source
         in Column
              { cParents = [if p < y then p else p + block * l | p <- cParents src]
              , cKinds = [if p < y then "fixed" else cKinds src !! r | (r, p) <- zip [0 ..] (cParents src)]
              , cTop = cTop src
              }
      columns1 = foldl' (\acc c -> IM.insert c (copy acc c) acc) (IM.insert x seam' columns0) [x + 1 .. len - 1]
  reconstruct [columns1 IM.! c | c <- [0 .. len - 1]]

-- Sparse parent/kind maps, used while copying a contour.
data SparseCol = SparseCol
  { spParents :: !(IM.IntMap Int)
  , spKinds :: !(IM.IntMap String)
  }

sparseToColumn :: SparseCol -> Maybe Integer -> M Column
sparseToColumn sp top
  | IM.null (spParents sp) = pure (Column [] [] top)
  | otherwise = do
      let h = fst (IM.findMax (spParents sp)) + 1
      pars <- forM [0 .. h - 1] $ \r ->
        case IM.lookup r (spParents sp) of
          Nothing -> throwY "Y1_CONTOUR" "contour copy left a hole in the parent map"
          Just p -> pure p
      let kinds = [IM.findWithDefault "" r (spKinds sp) | r <- [0 .. h - 1]]
      pure (Column pars kinds top)

data LCtx = LCtx
  { lcLayer :: Layer
  , lcContour :: [[Bool]]
  , lcReference :: [[Bool]]
  , lcY :: Int
  , lcX :: Int
  , lcL :: Int
  , lcLen :: Int
  }

lowerExpand :: Layer -> Layer -> Int -> Int -> Int -> M Layer
lowerExpand layer upper y x n = do
  let l = x - y
      len = x + n * l
  (layer', contour, reference) <- classify layer y
  let ctx = LCtx layer' contour reference y x l len
      cols0 = IM.fromList (zip [0 ..] (graphFrom layer' (max len (x + 1))))
  cols1 <- copyBlocks ctx cols0 1
  unless (not (null (lRows upper)) && length (head (lRows upper)) >= len) $
    throwY "Y1_CONTOUR" "upper layer is too short for the copy"
  reconstruct [(cols1 IM.! c) {cTop = lRows upper !! 0 !! c} | c <- [0 .. len - 1]]

copyBlocks :: LCtx -> IM.IntMap Column -> Int -> M (IM.IntMap Column)
copyBlocks ctx cols block
  | lcX ctx + (block - 1) * lcL ctx >= lcLen ctx = pure cols
  | otherwise = do
      let seam = lcX ctx + (block - 1) * lcL ctx
          rise = length (cParents (cols IM.! seam)) - (lHeights (lcLayer ctx) !! lcY ctx)
      when (rise < 0) $
        throwY "Y1_CONTOUR" "contour rise is negative; the input does not satisfy the expansion rule"
      cols' <- copyColumns ctx cols block rise (lcY ctx + 1)
      copyBlocks ctx cols' (block + 1)

copyColumns :: LCtx -> IM.IntMap Column -> Int -> Int -> Int -> M (IM.IntMap Column)
copyColumns ctx cols block rise c
  | c > lcX ctx = pure cols
  | otherwise =
      let dest = c + block * lcL ctx
       in if dest >= lcLen ctx
            then pure cols
            else do
              let hs = lHeights (lcLayer ctx) !! c
              sp <- buildSegments ctx c rise block 0 (SparseCol IM.empty IM.empty)
              col <- sparseToColumn sp (cTop (cols IM.! c))
              copyColumns ctx (IM.insert dest col cols) block rise (c + 1)

buildSegments :: LCtx -> Int -> Int -> Int -> Int -> SparseCol -> M SparseCol
buildSegments ctx c rise block r sp
  | r >= lHeights (lcLayer ctx) !! c = pure sp
  | otherwise = do
      y1Work 1
      let p = lParents (lcLayer ctx) !! r !! c
          moving = lcContour ctx !! r !! c
          rr = if moving then r + rise else r
          sp1 =
            sp
              { spParents = IM.insert rr (if not moving && p < lcY ctx then p else p + block * lcL ctx) (spParents sp)
              , spKinds = IM.insert rr (if not moving && p < lcY ctx then "fixed" else lKinds (lcLayer ctx) !! r !! c) (spKinds sp)
              }
      sp2 <-
        if lcReference ctx !! r !! c
          then referenceOffsets ctx rise block c r p 0 sp1
          else pure sp1
      buildSegments ctx c rise block (r + 1) sp2

referenceOffsets :: LCtx -> Int -> Int -> Int -> Int -> Int -> Int -> SparseCol -> M SparseCol
referenceOffsets ctx rise block c r p off sp
  | off >= rise = pure sp
  | otherwise = do
      y1Work 1
      referenceOffsets ctx rise block c r p (off + 1)
        sp
          { spParents = IM.insert (r + off) (p + block * lcL ctx) (spParents sp)
          , spKinds = IM.insert (r + off) "reference" (spKinds sp)
          }

y1Layers :: [Integer] -> Int -> M [Layer]
y1Layers seq n = do
  unless (all (> 0) seq) $ throwY "Y_SYNTAX" "each entry must be a positive integer"
  if null seq
    then pure []
    else do
      (before, mroot) <- buildLayers seq
      let x = length seq - 1
      case mroot of
        Nothing -> do
          _ <- buildLayers (init seq)
          pure []
        Just root -> do
          let y = rColumn root
              l = x - y
              len = x + n * l
          when (len > y1MaxColumns) $
            throwY "Y1_RESOURCE" "expansion exceeds 3000 columns; reduce copies"
          layers0 <- forM before $ \lay -> do
            (lay', _, _) <- classify lay y
            pure lay'
          term <- terminalExpand (layers0 !! rLayer root) root x n
          let blank = Layer [] [] [] [] []
              arr0 = replicate (rLayer root) blank ++ [term]
              loop li arr
                | li < 0 = pure arr
                | otherwise = do
                    low <- lowerExpand (layers0 !! li) (arr !! (li + 1)) y x n
                    loop (li - 1) (take li arr ++ [low] ++ drop (li + 1) arr)
          layersF <- loop (rLayer root - 1) arr0
          completeLayers layersF

y1Expand :: [Integer] -> Int -> M [Integer]
y1Expand seq n = do
  modifySt (\x -> x {stY1Ops = 0, stY1Cells = 0})
  ls <- y1Layers seq n
  case ls of
    [] -> pure (if null seq then [] else init seq)
    (l0 : _) -> case lRows l0 of
      [] -> throwY "Y1_COLUMN" "empty result row"
      (row0 : _) -> forM row0 $ \mv -> case mv of
        Just v -> pure v
        Nothing -> throwY "Y1_COLUMN" "result entry is empty"

-- ------------------------------------------------ self-indexed row steps

selfRowPathSteps, selfRowCandidates, selfRowWork, selfRowLength :: Int
selfRowPathSteps = 12000
selfRowCandidates = 8000
selfRowWork = 120000
selfRowLength = 1400

factoryNew :: Row -> Factory
factoryNew cap = Factory cap True M.empty M.empty M.empty S.empty 0

getFactory :: String -> M Factory
getFactory k = do
  st <- getSt
  case M.lookup k (stFactories st) of
    Nothing -> throwY "SELF_ROW_INTERNAL" "unknown row factory"
    Just f -> pure f

putFactory :: String -> Factory -> M ()
putFactory k f = modifySt $ \s -> s {stFactories = M.insert k f (stFactories s)}

modifyFactory :: String -> (Factory -> Factory) -> M ()
modifyFactory k g = do
  f <- getFactory k
  putFactory k (g f)

fTick :: String -> M ()
fTick k = do
  globalTick
  modifyFactory k (\f -> f {fWork = fWork f + 1})
  f <- getFactory k
  when (fWork f > selfRowWork) $
    throwY "SELF_ROW_RESOURCE" "self-indexed row work limit reached"
  st <- getSt
  let startNs = stFStartNs st
  when (startNs /= 0) $ do
    let spent = elapsedNs (fWork f + length (fCap f)) - startNs
    when (spent > 6000000000) $
      throwY "SELF_ROW_RESOURCE" "self-indexed row step time limit reached"

finallyM :: M a -> M () -> M a
finallyM act fin = M $ \s -> case unM act s of
  (s1, r) -> let (s2, _) = unM fin s1 in (s2, r)

allowedRow :: Factory -> Row -> Bool
allowedRow f r =
  rowCompare r (fCap f) == LT || (fInclusive f && rowCompare r (fCap f) == EQ)

factoryValidate :: String -> Row -> Bool -> M Row
factoryValidate k row allowCap = do
  f <- getFactory k
  out <- rowNormalize row
  when (length out > selfRowLength) $
    throwY "SELF_ROW_RESOURCE" "self-indexed row length limit reached"
  unless (all (\x -> x >= 1 && x <= 9007199254740991) out) $
    throwY "SELF_ROW_SYNTAX" "self-indexed rows must consist of exact positive integers"
  unless (allowedRow f out || (allowCap && rowCompare out (fCap f) == EQ)) $
    throwY "SELF_ROW_DOMAIN" "row leaves the current fixed candidate bound"
  pure out

targetAfterM :: String -> Row -> M (Maybe Row)
targetAfterM k s = do
  when (length s >= selfRowLength) $
    throwY "SELF_ROW_RESOURCE" "self-indexed successor length limit reached"
  f <- getFactory k
  let t = s ++ [1]
  pure (if allowedRow f t then Just t else Nothing)

firstDifference :: Row -> Row -> Int
firstDifference a b = go 0
  where
    go i
      | i >= length a || i >= length b = i
      | a !! i == b !! i = go (i + 1)
      | otherwise = i

trimPrefixAbove :: Row -> Row -> Row
trimPrefixAbove row target =
  let at = firstDifference row target
      len = if at == length target then length target else at + 1
   in if len < length row then take len row else row

expandFactory :: String -> Row -> Int -> M Row
expandFactory k row n = withFactoryClock $ do
  modifyFactory k (\f -> f {fWork = 0})
  fTick k
  when (n < 0 || n > 9007199254740991) $ throwY "SELF_ROW_RESOURCE" "bad copy count"
  when (null row) $ throwY "SELF_ROW_SYNTAX" "zero has no fundamental sequence"
  f0 <- getFactory k
  if n == 0 || last row == 1
    then pure (init row)
    else do
      let rk = intercalate "," (map show row)
          req = rk ++ "|" ++ show n
      case M.lookup rk (fExpCache f0) of
        Just e | eeCopies e >= n ->
          pure (take (length row - 1 + n * eeWidth e) (eeResult e))
        _ -> do
          when (S.member req (fActive f0)) $
            throwY "SELF_ROW_RECURSION" "fundamental sequence callback cycle"
          modifyFactory k (\x -> x {fActive = S.insert req (fActive x)})
          (width, values) <- finallyM
            (omegaExpandRow row n)
            (modifyFactory k (\x -> x {fActive = S.delete req (fActive x)}))
          f1 <- getFactory k
          case M.lookup rk (fExpCache f1) of
            Just e | eeCopies e >= n -> pure (take (length row - 1 + n * eeWidth e) (eeResult e))
            _ -> do
              when (width < 1 || width > 9007199254740991) $
                throwY "SELF_ROW_INVARIANT" "row fundamental sequence has no fixed block length"
              when (length values /= length row - 1 + n * width) $
                throwY "SELF_ROW_INVARIANT" "row fundamental sequence violates fixed copy block length"
              when (rowCompare values row /= LT) $
                throwY "SELF_ROW_INVARIANT" "row fundamental sequence did not strictly decrease"
              when (length values > selfRowLength) $
                throwY "SELF_ROW_RESOURCE" "row fundamental sequence result is too long"
              let deleted = init row
              when (or [v /= values !! i | (i, v) <- zip [0 ..] deleted]) $
                throwY "SELF_ROW_INVARIANT" "row fundamental sequence replaced the deleted prefix"
              let checkOne (Just e) =
                    let (shorter, longer) =
                          if eeCopies e <= n then (eeResult e, values) else (values, eeResult e)
                     in (eeWidth e == width)
                          && not (length shorter > length longer)
                          && and [v == longer !! i | (i, v) <- zip [0 ..] shorter]
                  checkOne Nothing = True
                  completed = M.lookup rk (fExpCache f1)
              unless (checkOne (M.lookup rk (fExpCache f0)) && checkOne completed) $
                throwY "SELF_ROW_INVARIANT" "different copy counts of a row do not form nested prefixes"
              let keep = case completed of
                    Just e -> eeCopies e < n
                    Nothing -> True
              when keep $ putFactory k f1
                {fExpCache = M.insert rk (ExpEntry n width values) (fExpCache f1)}
              pure values

firstChildF :: String -> Row -> Row -> Bool -> M (Maybe (Int, Row))
firstChildF k row target strict = do
  let deleted = init row
      pass' o = if strict then rowCompare o target == GT else rowCompare o target /= LT
  if pass' deleted
    then pure (Just (0, deleted))
    else
      if last row == 1
        then pure Nothing
        else loop 1
  where
    loop n
      | n > length target + 1 =
          throwY "SELF_ROW_INVARIANT" "fixed copy block length gives no finite comparison bound"
      | otherwise = do
          point <- expandFactory k row n
          if (if strict then rowCompare point target == GT else rowCompare point target /= LT)
            then pure (Just (n, point))
            else do
              let first = firstDifference point target
              if first < min (length point) (length target)
                then pure Nothing
                else do
                  when (length point > length target) $
                    throwY "SELF_ROW_INVARIANT" "fundamental sequence prefix comparison disagrees with length"
                  loop (n + 1)

-- Next emitted inverse candidate, starting at [cur]; returns the candidate
-- and the path cursor that generated it.
nextCandidate :: String -> Row -> Row -> Row -> Int -> M (Maybe (Row, Row, Int))
nextCandidate k s target cur steps = do
  when (steps > selfRowPathSteps) $
    throwY "SELF_ROW_RESOURCE" "self-indexed standard path length limit reached"
  fTick k
  let cur' = trimPrefixAbove cur target
  f <- getFactory k
  let emit = allowedRow f cur' && rowCompare (init cur') s /= GT
  if rowCompare cur' target == EQ
    then pure (if emit then Just (cur', cur', steps + 1) else Nothing)
    else do
      mc <- firstChildF k cur' target False
      case mc of
        Just (_, p) -> do
          when (rowCompare p cur' /= LT || rowCompare p target == LT) $
            throwY "SELF_ROW_INVARIANT" "standard path lost strict descent or the target lower bound"
          if emit
            then pure (Just (cur', p, steps + 1))
            else nextCandidate k s target p (steps + 1)
        Nothing -> throwY "SELF_ROW_DOMAIN" "no standard path from this ceiling to the target successor"

collectCandidates :: String -> Row -> M [Row]
collectCandidates k s = do
  mtarget <- targetAfterM k s
  case mtarget of
    Nothing -> pure []
    Just target -> do
      f <- getFactory k
      let go cur acc count = do
            mc <- nextCandidate k s target cur 0
            case mc of
              Nothing -> pure (reverse acc)
              Just (row', cur', _) -> do
                let acc' = row' : acc
                    count' = count + 1
                when (count' > selfRowCandidates) $
                  throwY "SELF_ROW_RESOURCE" "self-indexed inverse candidate limit reached"
                if rowCompare cur' target == EQ
                  then pure (reverse acc')
                  else go cur' acc' count'
      go (fCap f) [] 0

selectFactory :: String -> Row -> Row -> Bool -> M (Row, Row)
selectFactory k s q lazy = withFactoryClock $ do
  modifyFactory k (\f -> f {fWork = 0})
  s' <- factoryValidate k s False
  q' <- factoryValidate k q False
  when (rowCompare q' s' == GT) $ throwY "SELF_ROW_DOMAIN" "parent row is above the current row"
  mtarget <- targetAfterM k s'
  target <- case mtarget of
    Nothing -> throwY "SELF_ROW_DOMAIN" "no strict successor in the current candidate domain"
    Just t -> pure t
  if rowCompare q' s' == EQ
    then pure (target, s')
    else do
      f <- getFactory k
      let skey = intercalate "," (map show s')
          stepKey = skey ++ "|" ++ intercalate "," (map show q')
      case M.lookup stepKey (fStepCache f) of
        Just e | lazy || isJust (seCount e) -> pure (seHigh e, sePoint e)
        _ -> do
          let remember high point complete count = do
                f2 <- getFactory k
                when (not (allowedRow f2 high) || rowCompare high s' /= GT) $
                  throwY "SELF_ROW_INVARIANT" "selected row step leaves the candidate domain"
                putFactory k f2 {fStepCache = M.insert stepKey (StepEntry high point count complete) (fStepCache f2)}
                pure (high, point)
              walk [] _ = throwY "SELF_ROW_DOMAIN" "no legal row step witness in the standard path"
              walk (high : rest) tested = do
                when (tested > selfRowCandidates) $
                  throwY "SELF_ROW_RESOURCE" "row step candidate limit reached"
                witness <- firstChildF k high q' True
                case witness of
                  Just (_, point) | rowCompare point s' /= GT -> remember high point True Nothing
                  _ -> walk rest (tested + 1)
              stepwise cur tested
                | tested > 8000 = throwY "SELF_ROW_RESOURCE" "row step candidate limit reached"
                | otherwise = do
                    mc <- nextCandidate k s' target cur 0
                    case mc of
                      Nothing -> throwY "SELF_ROW_DOMAIN" "no legal row step witness in the standard path"
                      Just (high, cur', _) -> do
                        witness <- firstChildF k high q' True
                        case witness of
                          Just (_, point) | rowCompare point s' /= GT ->
                            remember high point (rowCompare high target == EQ) Nothing
                          _ -> stepwise cur' (tested + 1)
          if lazy
            then case M.lookup skey (fCandCache f) of
              Just rows -> walk rows 0
              Nothing -> stepwise (fCap f) 0
            else do
              mrows <- case M.lookup skey (fCandCache f) of
                Just rows -> pure rows
                Nothing -> do
                  rows <- collectCandidates k s'
                  modifyFactory k (\x -> x {fCandCache = M.insert skey rows (fCandCache x)})
                  pure rows
              walk mrows 0

-- ------------------------------------------------ node store helpers

baseRow :: Row
baseRow = [1]

mkNode :: Int -> Row -> Maybe Integer -> String -> M NodeId
mkNode c row val kind = do
  s <- getSt
  let i = stNextId s
  modifySt $ \x ->
    x
      { stNextId = i + 1
      , stStore = IM.insert i (Node i c row val Nothing Nothing Nothing kind) (stStore x)
      }
  pure i

nodeGet :: NodeId -> M Node
nodeGet i = do
  s <- getSt
  case IM.lookup i (stStore s) of
    Nothing -> throwY "OMEGA_INTERNAL" "dangling mountain node"
    Just n -> pure n

setLeft, setAbove, setBelow :: NodeId -> Maybe NodeId -> M ()
setLeft i v = modifySt $ \x -> x {stStore = IM.adjust (\n -> n {nLeft = v}) i (stStore x)}
setAbove i v = modifySt $ \x -> x {stStore = IM.adjust (\n -> n {nAbove = v}) i (stStore x)}
setBelow i v = modifySt $ \x -> x {stStore = IM.adjust (\n -> n {nBelow = v}) i (stStore x)}

rowDigits :: Integer -> M ()
rowDigits v =
  when (length (show v) > 1000) $
    throwY "OMEGA_RESOURCE" "value exceeds the display digit limit"

lastNodeRow :: [NodeId] -> M Row
lastNodeRow [] = pure baseRow
lastNodeRow ids = nRow <$> nodeGet (last ids)

lastNodeValue :: [NodeId] -> M (Maybe Integer)
lastNodeValue [] = pure Nothing
lastNodeValue ids = nVal <$> nodeGet (last ids)

-- ------------------------------------------------ mountain construction

data Diff = Diff
  { dfRow :: Row
  , dfParent :: Int
  , dfSourceParentRow :: Row
  , dfSteps :: Int
  , dfUpperIsParentTop :: Bool
  , dfWeakBeforeTop :: Bool
  , dfParentIsTop :: Bool
  , dfWeakTop :: Bool
  , dfKind :: String
  }

edgeOfDiff :: Diff -> Edge
edgeOfDiff d =
  Edge (dfRow d) (dfParent d) (dfKind d) (dfSourceParentRow d) (dfSteps d)
    (dfUpperIsParentTop d) (dfWeakBeforeTop d) (dfParentIsTop d) (dfWeakTop d)

buildNodesM :: Row -> M (IM.IntMap [NodeId])
buildNodesM s = build 0 IM.empty
  where
    build c acc
      | c >= length s = pure acc
      | otherwise = do
          phantom <- mkNode c [] Nothing ""
          bottom <- mkNode c baseRow (Just (s !! c)) ""
          setBelow bottom (Just phantom)
          setAbove phantom (Just bottom)
          when (c > 0) $ do
            case IM.lookup (c - 1) acc of
              Nothing -> throwY "OMEGA_INTERNAL" "missing previous column"
              Just prevIds -> do
                prev <- nodeGet (head prevIds)
                case nBelow prev of
                  Nothing -> throwY "OMEGA_INTERNAL" "previous column has no phantom"
                  Just ph -> setLeft bottom (Just ph)
          col <- growCol c [bottom]
          build (c + 1) (IM.insert c col acc)
    growCol c col = do
      child <- nodeGet (last col)
      case nVal child of
        Just v | v > 1 -> do
          p <- findParent (nId child) v
          pn <- nodeGet p
          row <- omegaRowStep (nRow child) (nRow pn)
          when (rowCompare row (nRow child) /= GT) $
            throwY "OMEGA_BUILD" "mountain construction did not strictly rise"
          upper <- mkNode c row (Just (v - fromMaybe 0 (nVal pn))) ""
          setLeft upper (Just p)
          setBelow upper (Just (nId child))
          setAbove (nId child) (Just upper)
          growCol c (col ++ [upper])
        _ -> pure col
    findParent start v = go start
      where
        go p = do
          globalTick
          pn <- nodeGet p
          let ceiling = nRow pn
          p' <- case nLeft pn of
            Nothing -> throwY "OMEGA_BUILD" "ancestor chain has no parent"
            Just q -> pure q
          p'' <- climb p' ceiling
          pn2 <- nodeGet p''
          case nVal pn2 of
            Nothing -> go p''
            Just w | w >= v -> go p''
            _ -> pure p''
        climb p ceiling = do
          pn <- nodeGet p
          case nAbove pn of
            Just q -> do
              qn <- nodeGet q
              if rowCompare (nRow qn) ceiling /= GT
                then globalTick >> climb q ceiling
                else pure p
            Nothing -> pure p

differencesM :: IM.IntMap [NodeId] -> M [[Diff]]
differencesM cols = forM [0 .. IM.size cols - 1] $ \c -> do
  let col = IM.findWithDefault [] c cols
      loop [] _ _ steps acc = pure (reverse acc)
      loop (nid : rest) prevNode prevLeftId steps acc = do
        n <- nodeGet nid
        leftId <- case nLeft n of
          Nothing -> throwY "OMEGA_DIFF" "difference column has no left leg"
          Just q -> pure q
        left <- nodeGet leftId
        aboveLeft <- traverse nodeGet (nAbove left)
        weak <- case nBelow n of
          Nothing -> pure False
          Just b -> (\bn -> rowCompare (nRow bn) (nRow left) == EQ) <$> nodeGet b
        let parentIsTop = isNothing (nAbove left)
            beforeTop = case aboveLeft of
              Just q -> isNothing (nAbove q)
              Nothing -> False
            sameLeft = case prevNode of
              Just pn -> nLeft pn == Just leftId
              Nothing -> False
            steps' =
              if beforeTop || parentIsTop
                then
                  if weak
                    then 1
                    else if sameLeft && steps > 0 then steps + 1 else 0
                else 0
            upperIsTop = beforeTop && maybe False (\q -> rowCompare (nRow n) (nRow q) == EQ) aboveLeft
            d =
              Diff (nRow n) (nCol left) (nRow left) steps' upperIsTop
                (beforeTop && weak) parentIsTop (parentIsTop && weak) "normal"
        loop rest (Just n) (Just leftId) steps' (d : acc)
  loop (drop 1 col) Nothing Nothing 0 []

-- ------------------------------------------------ live columns and ret edges

liveCol :: Int -> M [NodeId]
liveCol c = IM.findWithDefault [] c . stLive <$> getSt

setLive :: Int -> [NodeId] -> M ()
setLive c ids = modifySt $ \x -> x {stLive = IM.insert c ids (stLive x)}

clearLive :: Int -> M ()
clearLive c = modifySt $ \x -> x {stLive = IM.delete c (stLive x)}

retCol :: Int -> M [Edge]
retCol c = IM.findWithDefault [] c . stRet <$> getSt

setRet :: Int -> [Edge] -> M ()
setRet c es = modifySt $ \x -> x {stRet = IM.insert c es (stRet x)}

funion :: Maybe Row -> Maybe Row -> Maybe Row
funion (Just a) _ = Just a
funion Nothing b = b

rowBelowEdges :: [Edge] -> Row -> Bool -> Row
rowBelowEdges d row incl = go 0 (length d)
  where
    go lo hi
      | lo >= hi = if lo == 0 then baseRow else edRow (d !! (lo - 1))
      | otherwise =
          let mid = lo + (hi - lo) `div` 2
              c = rowCompare (edRow (d !! mid)) row
           in if c == LT || (incl && c == EQ) then go (mid + 1) hi else go lo mid

lastEdgeRow :: [Edge] -> Row
lastEdgeRow [] = baseRow
lastEdgeRow es = edRow (last es)

-- ------------------------------------------------ graph from difference columns

graphFromDiffsM :: IM.IntMap [Edge] -> M (IM.IntMap [NodeId])
graphFromDiffsM diffs = foldMList IM.empty [0 .. IM.size diffs - 1] $ \acc c -> do
  let edges = IM.findWithDefault [] c diffs
  bottom <- mkNode c baseRow Nothing "normal"
  let addEdges colRev prevId [] = pure (colRev, prevId)
      addEdges colRev prevId (e : rest) = do
        globalNode
        when (edParent e < 0 || edParent e >= c) $
          throwY "OMEGA_COPY" "copy parent column is not on the left"
        colLast <- nodeGet prevId
        when (rowCompare (edRow e) (nRow colLast) /= GT) $
          throwY "OMEGA_COPY" "copied rows in one column are not strictly increasing"
        let parentCol = IM.findWithDefault [] (edParent e) acc
            search lo hi
              | lo >= hi = pure lo
              | otherwise = do
                  globalTick
                  let mid = lo + (hi - lo) `div` 2
                  pn <- nodeGet (parentCol !! mid)
                  if rowCompare (nRow pn) (edRow e) == LT then search (mid + 1) hi else search lo mid
        i <- search 0 (length parentCol)
        when (i == 0) $ throwY "OMEGA_COPY" "copied parent node does not exist"
        parent <- nodeGet (parentCol !! (i - 1))
        nid <- mkNode c (edRow e) Nothing (edKind e)
        setLeft nid (Just (nId parent))
        setBelow nid (Just (nId colLast))
        setAbove (nId colLast) (Just nid)
        addEdges (nid : colRev) nid rest
  (colRev, lastId) <- addEdges [bottom] bottom edges
  let col = reverse colRev
  setValue lastId (Just 1)
  let fillDown j
        | j < 0 = pure ()
        | otherwise = do
            above <- nodeGet (col !! (j + 1))
            leftId <- case nLeft above of
              Nothing -> throwY "OMEGA_COPY" "copied top has no left leg"
              Just l -> pure l
            leftN <- nodeGet leftId
            let v = fromMaybe 0 (nVal above) + fromMaybe 0 (nVal leftN)
            rowDigits v
            setValue (col !! j) (Just v)
            fillDown (j - 1)
  fillDown (length col - 2)
  pure (IM.insert c col acc)

setValue :: NodeId -> Maybe Integer -> M ()
setValue i v = modifySt $ \x -> x {stStore = IM.adjust (\n -> n {nVal = v}) i (stStore x)}

checkCopyTopHeightsM :: IM.IntMap [NodeId] -> Int -> Int -> Int -> M ()
checkCopyTopHeightsM columns root l n = do
  let go c k
        | c >= root + l = pure ()
        | k > n = go (c + 1) 1
        | otherwise = do
            let prevC = c + (k - 1) * l
                curC = c + k * l
            prevTop <- lastNodeRow (IM.findWithDefault [] prevC columns)
            curTop <- lastNodeRow (IM.findWithDefault [] curC columns)
            when (rowCompare prevTop curTop == GT) $
              throwY "COPY_TOP_HEIGHT_DECREASE" ("copied top row decreases at source column " ++ show (c + 1))
            go c (k + 1)
  go root 1

weakAnchorsM :: IM.IntMap [NodeId] -> NodeId -> M [[Row]]
weakAnchorsM initial rootNode = do
  let n = IM.size initial
  children <- foldMList IM.empty [0 .. n - 1] $ \acc c -> do
    let col = IM.findWithDefault [] c initial
        addEdges a [] = pure a
        addEdges a (u : us) = do
          un <- nodeGet u
          case nLeft un of
            Nothing -> throwY "OMEGA_ANCHOR" "upper node has no left leg"
            Just l -> addEdges (IM.insertWith (++) l [u] a) us
    addEdges acc (drop 1 col)
  let bfs anchors queue seen
        | null queue = pure anchors
        | otherwise = do
            qn <- nodeGet (head queue)
            let qrow = nRow qn
            drain anchors (tail queue) seen (IM.findWithDefault [] (head queue) children) qrow
      drain anchors queue seen [] _ = bfs anchors queue seen
      drain anchors queue seen (u : us) qrow = do
        un <- nodeGet u
        lowerId <- case nBelow un of
          Nothing -> throwY "OMEGA_ANCHOR" "upper node has no right leg"
          Just l -> pure l
        lower <- nodeGet lowerId
        if S.member lowerId seen || rowCompare (nRow lower) qrow /= EQ
          then drain anchors queue seen us qrow
          else drain
            (IM.insertWith (flip (++)) (nCol lower) [nRow lower] anchors)
            (queue ++ [lowerId]) (S.insert lowerId seen) us qrow
      pump root anchors = do
        rn <- nodeGet root
        case nVal rn of
          Just _ -> do
            a1 <- bfs anchors [root] S.empty
            case nBelow rn of
              Just b -> pump b a1
              Nothing -> pure a1
          Nothing -> pure anchors
  a <- pump rootNode (IM.fromList [(c, []) | c <- [0 .. n - 1]])
  pure [sortBy rowCompare (IM.findWithDefault [] c a) | c <- [0 .. n - 1]]

materializeCopiedColumn :: [Edge] -> Int -> M (Maybe [NodeId])
materializeCopiedColumn edges column = do
  phantom <- mkNode column baseRow Nothing ""
  prev <- if column > 0 then liveCol (column - 1) else pure []
  mprevBottom <- if null prev then pure Nothing else Just <$> nodeGet (head prev)
  let prevLeft = mprevBottom >>= nBelow
  bottom <- mkNode column baseRow Nothing ""
  setBelow bottom (Just phantom)
  setAbove phantom (Just bottom)
  case prevLeft of
    Just l -> setLeft bottom (Just l)
    Nothing -> pure ()
  let step col [] = pure (Just col)
      step col (e : rest) = do
        if edParent e < 0 || edParent e >= column
          then pure Nothing
          else do
            parentCol <- liveCol (edParent e)
            if null parentCol
              then pure Nothing
              else do
                let search lo hi
                      | lo >= hi = pure lo
                      | otherwise = do
                          globalTick
                          let mid = lo + (hi - lo) `div` 2
                          pn <- nodeGet (parentCol !! mid)
                          if rowCompare (nRow pn) (edRow e) == LT then search (mid + 1) hi else search lo mid
                i <- search 0 (length parentCol)
                if i == 0
                  then pure Nothing
                  else do
                    parent <- nodeGet (parentCol !! (i - 1))
                    below <- nodeGet (last col)
                    if rowCompare (nRow parent) (nRow below) == GT || rowCompare (edRow e) (nRow below) /= GT
                      then pure Nothing
                      else do
                        stepRow <- omegaRowStep (nRow below) (nRow parent)
                        if rowCompare stepRow (edRow e) /= EQ
                          then pure Nothing
                          else do
                            upper <- mkNode column (edRow e) Nothing (edKind e)
                            setLeft upper (Just (nId parent))
                            setBelow upper (Just (nId below))
                            setAbove (nId below) (Just upper)
                            step (col ++ [upper]) rest
  mcol <- step [bottom] edges
  case mcol of
    Nothing -> pure Nothing
    Just col -> do
      setValue (last col) (Just 1)
      let fillDown j
            | j < 0 = pure ()
            | otherwise = do
                above <- nodeGet (col !! (j + 1))
                leftId <- case nLeft above of
                  Nothing -> throwY "OMEGA_COPY" "copied top has no left leg"
                  Just l -> pure l
                leftN <- nodeGet leftId
                let v = fromMaybe 0 (nVal above) + fromMaybe 0 (nVal leftN)
                rowDigits v
                setValue (col !! j) (Just v)
                fillDown (j - 1)
      fillDown (length col - 2)
      pure (Just col)

canonicalColumnAgrees :: [NodeId] -> M Bool
canonicalColumnAgrees col = go 0
  where
    go j
      | j >= length col - 1 = do
          v <- nVal <$> nodeGet (last col)
          pure (v == Just 1)
      | otherwise = do
          childN <- nodeGet (col !! j)
          upperN <- nodeGet (col !! (j + 1))
          let cv = fromMaybe 0 (nVal childN)
          if cv <= 1
            then pure False
            else do
              mp <- climbFrom (nId childN) (nRow childN) cv
              case mp of
                Nothing -> pure False
                Just pid -> do
                  pn <- nodeGet pid
                  case nVal pn of
                    Nothing -> pure False
                    Just pv -> do
                      leftOk <- case nLeft upperN of
                        Just l -> pure (l == pid)
                        Nothing -> pure False
                      if not leftOk || cv - pv /= fromMaybe 0 (nVal upperN)
                        then pure False
                        else do
                          st <- omegaRowStep (nRow childN) (nRow pn)
                          if rowCompare st (nRow upperN) /= EQ then pure False else go (j + 1)
    climbFrom start ceiling childVal = do
      cn <- nodeGet start
      case nLeft cn of
        Nothing -> pure Nothing
        Just l -> do
          pn <- nodeGet l
          p' <- ascend l ceiling
          pn2 <- nodeGet p'
          case nVal pn2 of
            Nothing -> climbFrom p' ceiling childVal
            Just w | w >= childVal -> climbFrom p' ceiling childVal
            _ -> pure (Just p')
      where
        ascend p ceiling = do
          pn <- nodeGet p
          case nAbove pn of
            Just q -> do
              qn <- nodeGet q
              if rowCompare (nRow qn) ceiling /= GT
                then globalTick >> ascend q ceiling
                else pure p
            Nothing -> pure p
-- ------------------------------------------------ omega row step

-- The block planner of one expansion owns its edge and column tables. A row
-- step may recurse into a complete nested expansion, which builds its own
-- tables; restore the caller's tables once the step returns.
withPlannerScope :: M a -> M a
withPlannerScope act = M $ \s ->
  let (s', r) = unM act s
   in ( s'
          { stRet = stRet s
          , stLive = stLive s
          , stRejected = stRejected s
          , stRaise = stRaise s
          , stLatestErr = stLatestErr s
          }
      , r
      )

omegaRowStep :: Row -> Row -> M Row
omegaRowStep s q = withPlannerScope $ do
  when (null q) $ throwY "OMEGA_EMPTY_PARENT" "empty row cannot be a parent row"
  b <- if isFiniteRow s
    then pure 1
    else case s of
      (_ : x : _) -> pure x
      _ -> throwY "OMEGA_ROW_STEP" "row step needs a valid second entry"
  when (b < 1 || b > 9007199254740990) $ throwY "OMEGA_ROW_STEP" "row height is not representable"
  let cap = [1, b + 1]
  when (length cap > selfRowLength) $ throwY "OMEGA_ROW_LENGTH" "row step cap is too long"
  globalTick
  let key = intercalate "," (map show cap)
  st <- getSt
  case M.lookup key (stFactories st) of
    Just _ -> pure ()
    Nothing -> putFactory key (factoryNew cap)
  fst <$> selectFactory key s q True

-- ------------------------------------------------ segment planning

firstTargetOf :: Maybe Seg -> Maybe Row
firstTargetOf Nothing = Nothing
firstTargetOf (Just s) = Just (sgFirstTarget s)

data Seg = Seg
  { sgParent :: !Int
  , sgTarget :: Row
  , sgFirstTarget :: Row
  , sgSourceRow :: Row
  , sgSourceLastRow :: Row
  , sgParentTop :: Maybe Row
  , sgParentMinimum :: Maybe Row
  , sgExactEndpoint :: Maybe Row
  , sgExactPath :: Maybe [Row]
  , sgFreeTopPath :: Bool
  , sgExactBoundary :: Maybe Row
  , sgAlignmentLimit :: Maybe Row
  , sgKind :: String
  }

data CCtx = CCtx
  { cxX :: !Int
  , cxRoot :: !Int
  , cxL :: !Int
  , cxH :: Row
  , cxOrder :: [Int]
  , cxAnchors :: [[Row]]
  , cxSource :: [[Diff]]
  , cxBadParentRow :: Row
  , cxBadRightRow :: Row
  }

data BCtx = BCtx
  { bxBlock :: !Int
  , bxRef :: !Int
  , bxEnd :: !Int
  }

data GenPath = GenPath
  { gpEdges :: [Edge]
  , gpRow :: Row
  , gpComplete :: Bool
  , gpUpperFirst :: Bool
  , gpCoupled :: Bool
  }

baseBound :: Row
baseBound = [1, 3]

copyHeightViolation :: Seg -> Row -> Row -> Bool
copyHeightViolation seg row badH
  | rowCompare (sgSourceLastRow seg) badH /= LT = False
  | sgFreeTopPath seg, Just ep <- sgExactEndpoint seg = rowCompare row ep == GT
  | otherwise = rowCompare row badH /= LT

sharesBadRight :: CCtx -> Edge -> Bool
sharesBadRight cc e =
  edParent e == cxRoot cc
    && rowCompare (edSourceParentRow e) (cxBadParentRow cc) == EQ
    && rowCompare (edRow e) (cxBadRightRow cc) == EQ

copiedBadRightRowM :: CCtx -> BCtx -> M Row
copiedBadRightRowM cc bc = do
  parentEdges <- retCol (bxRef bc)
  let parentRow = rowBelowEdges parentEdges (cxH cc) False
  let go row = do
        globalTick
        next <- omegaRowStep row parentRow
        when (rowCompare next row /= GT) $
          throwY "OMEGA_COPY" "bad right foot did not strictly rise"
        if rowCompare next (cxH cc) == EQ
          then pure row
          else if rowCompare next (cxH cc) == GT
            then throwY "Y_ENDPOINT_ALIGNMENT" "bad edge has no reachable right foot on its parent path"
            else go next
  go parentRow

exactTailMatchesM :: Seg -> Row -> [Edge] -> Int -> M Bool
exactTailMatchesM seg start edges len =
  case sgExactBoundary seg of
    Just b ->
      pure
        ( len > 0
            && edParent (edges !! (len - 1)) == sgParent seg
            && rowCompare (edRow (edges !! (len - 1))) b == EQ
        )
    Nothing -> case sgExactPath seg of
      Nothing -> pure True
      Just path -> do
        let steps = length path - 1
        if len < steps
          then pure False
          else do
            let initial = len - steps - 1
                startRow = if initial < 0 then start else edRow (edges !! initial)
            if rowCompare startRow (head path) /= EQ
              then pure False
              else go path edges initial 1
  where
    go path edges initial i
      | i >= length path = pure True
      | otherwise = do
          let edge = edges !! (initial + i)
          if edParent edge /= sgParent seg || rowCompare (edRow edge) (path !! i) /= EQ
            then pure False
            else do
              parentEdges <- retCol (sgParent seg)
              let rb = rowBelowEdges parentEdges (edRow edge) False
              case sgParentTop seg of
                Just pt | rowCompare rb pt /= EQ -> pure False
                _ -> go path edges initial (i + 1)

alignCopyEndpointM :: Seg -> Row -> Row -> Row -> Maybe Seg -> Row -> Bool -> Row -> M Row
alignCopyEndpointM seg row next parentRow mfollowing start upperFirst badH = do
  let barrier = firstTargetOf mfollowing
      failWith reason =
        throwY
          "Y_ENDPOINT_ALIGNMENT"
          ("fill endpoint cannot align: " ++ reason ++ " (parent " ++ show (sgParent seg) ++ ")")
      lowerOk =
        not upperFirst
          && isNothing (sgExactEndpoint seg)
          && isJust (sgAlignmentLimit seg)
          && rowCompare row (sgTarget seg) == LT
          && rowCompare row start == GT
          && rowCompare row (sgSourceRow seg) == GT
          && maybe True (\pm -> rowCompare row pm /= LT) (sgParentMinimum seg)
          && maybe True (\b -> rowCompare row b == LT) barrier
          && maybe True (\al -> rowCompare row al /= GT) (sgAlignmentLimit seg)
          && not (copyHeightViolation seg row badH)
  if lowerOk
    then pure row
    else do
      let reason
            | copyHeightViolation seg next badH = Just "source endpoint below bad edge cannot reach the copied bad edge"
            | isJust (sgExactEndpoint seg) = Just "weak top successor endpoint cannot be realigned"
            | isNothing (sgAlignmentLimit seg) = Just "segment endpoint with unchanged height cannot move"
            | maybe False (\al -> rowCompare next al == GT) (sgAlignmentLimit seg) = Just "reachable endpoint exceeds its root interval"
            | maybe False (\b -> rowCompare next b /= LT) barrier = Just "reachable endpoint would swallow the next parent segment first edge"
            | otherwise = Nothing
      parentEdges <- retCol (sgParent seg)
      let rb = rowBelowEdges parentEdges next False
      let changedParent = rowCompare rb parentRow /= EQ
      case reason of
        Nothing
          | changedParent -> failWith "reachable endpoint would change the selected parent node"
          | otherwise -> pure next
        Just why -> do
          let lower2 =
                isNothing (sgExactEndpoint seg)
                  && isJust (sgAlignmentLimit seg)
                  && ((maybe False (\b -> rowCompare next b /= LT) barrier) || copyHeightViolation seg next badH)
                  && maybe True (\b -> rowCompare row b == LT) barrier
                  && maybe True (\pm -> rowCompare row pm /= LT) (sgParentMinimum seg)
                  && rowCompare row start == GT
                  && rowCompare row (sgSourceRow seg) == GT
                  && maybe True (\al -> rowCompare row al /= GT) (sgAlignmentLimit seg)
          if lower2 then pure row else failWith why

-- ------------------------------------------------ segment construction

destOf :: CCtx -> BCtx -> Int -> Int
destOf cc bc c = c + cxL cc * (bxBlock bc + 1)

orElseMaybe :: Maybe a -> Maybe a -> Maybe a
orElseMaybe (Just a) _ = Just a
orElseMaybe Nothing b = b

keyOfRow :: Row -> String
keyOfRow = intercalate "," . map show

fillEdge :: Row -> Int -> String -> Edge
fillEdge row p kind = Edge row p kind [] 0 False False False False

makeSegmentsM :: CCtx -> BCtx -> Int -> M [Seg]
makeSegmentsM cc bc originalColumn = do
  let source = cxSource cc
      srcCol = if originalColumn < length source then source !! originalColumn else []
      rootCol = if cxRoot cc < length source then source !! cxRoot cc else []
      boundaryEdge = listToMaybe [e | e <- srcCol, rowCompare (dfRow e) (cxH cc) == EQ]
      anchorList = cxAnchors cc !! originalColumn
      lastSourceRow = case reverse srcCol of
        (d : _) -> dfRow d
        [] -> baseRow
      topRowOf es = if null es then baseRow else edRow (last es)
      newSeg p target0 parentTop parentMinimum exactEndpoint exactPath freeTop exactBoundary al e =
        Seg p target0 target0 (dfRow e) (dfRow e) parentTop parentMinimum exactEndpoint exactPath freeTop exactBoundary al (if dfParent e < cxRoot cc then "fixed" else "reference")
  let loop [] cur done = pure (reverse (maybe done (: done) cur))
      loop (e : rest) cur done = do
        let at = foldl' (\acc a -> if rowCompare a (dfRow e) /= GT then Just a else acc) Nothing anchorList
        (target0, al0) <- case at of
          Just atRow
            | rowCompare (dfRow e) (cxH cc) == LT && rowCompare atRow (dfRow e) == LT -> do
                let upper = listToMaybe [dfRow a | a <- rootCol, rowCompare (dfRow a) atRow == GT]
                    ceiling = case upper of
                      Just u | rowCompare u (cxH cc) == LT -> u
                      _ -> cxH cc
                refEdges <- retCol (bxRef bc)
                let reference = rowBelowEdges refEdges ceiling False
                gap0 <- rowGap atRow (dfRow e)
                t <- rowAdd reference gap0
                let al = if rowCompare t (dfRow e) == GT
                      then Just (if rowCompare (dfRow e) ceiling == GT then dfRow e else ceiling)
                      else Nothing
                    effective = if rowCompare (dfRow e) ceiling == GT then dfRow e else ceiling
                    t' = if rowCompare t effective == GT then effective else t
                pure (t', al)
          _ -> pure (dfRow e, Nothing)
        let p = dfParent e + (if dfParent e >= cxRoot cc then cxL cc * (bxBlock bc + 1) else 0)
            inherited = if dfParent e > cxRoot cc then dfSteps e else 0
        pEdges <- retCol p
        parentTop <- if dfParentIsTop e
          then pure (Just (topRowOf pEdges))
          else if inherited > 0
            then pure (Just (if length pEdges >= 2 then edRow (pEdges !! (length pEdges - 2)) else baseRow))
            else pure Nothing
        exactPath <- if inherited > 0
          then do
            let anchoredBoundary = case boundaryEdge of
                  Just bd ->
                    dfSteps bd > 0
                      && dfSteps bd <= inherited
                      && dfParent bd == dfParent e
                      && rowCompare (dfSourceParentRow bd) (dfSourceParentRow e) == EQ
                  Nothing -> False
                firstRow = if anchoredBoundary then cxH cc else fromMaybe baseRow parentTop
                tailSteps = inherited - (if anchoredBoundary then maybe 0 dfSteps boundaryEdge else 0)
            grow [firstRow] tailSteps (fromMaybe baseRow parentTop)
          else if dfWeakTop e
            then case parentTop of
              Nothing -> throwY "OMEGA_COPY" "weak top path has no parent top"
              Just pt -> do
                one <- rowAdd pt [1]
                pure (Just [pt, one])
            else pure Nothing
        let freeTopPath = inherited > 0 && dfParentIsTop e && originalColumn /= cxX cc && rowCompare (dfRow e) lastSourceRow == EQ
            rightFoot = originalColumn /= cxX cc && sharesBadRight cc (edgeOfDiff e)
        exactBoundary <- if rightFoot
          then Just <$> copiedBadRightRowM cc bc
          else if dfParent e > cxRoot cc && rowCompare (dfRow e) (cxH cc) == EQ
            then pure (Just (cxH cc))
            else if dfParent e > cxRoot cc && dfUpperIsParentTop e
              then pure (Just (topRowOf pEdges))
              else pure Nothing
        parentMinimum <- case exactBoundary of
          Just b -> pure (Just b)
          Nothing -> case fmap last exactPath of
            Just r -> pure (Just r)
            Nothing -> case parentTop of
              Just pt -> do
                one <- rowAdd pt [1]
                s <- omegaRowStep one pt
                pure (Just s)
              Nothing -> pure Nothing
        let exactEndpoint = exactBoundary `orElseMaybe` fmap last exactPath
            (target1, al1) = case parentMinimum of
              Just pm | rowCompare target0 pm == LT -> (pm, Just pm)
              _ -> case (parentMinimum, al0) of
                (Just pm, Just al) | rowCompare al pm == LT -> (target0, Just pm)
                _ -> (target0, al0)
        case cur of
          Just prev | sgParent prev == p ->
            let prev' =
                  prev
                    { sgSourceLastRow = dfRow e
                    , sgParentMinimum = parentMinimum
                    , sgParentTop = parentTop
                    , sgExactEndpoint = exactEndpoint
                    , sgExactPath = exactPath
                    , sgFreeTopPath = freeTopPath
                    , sgExactBoundary = exactBoundary
                    }
             in if rowCompare target1 (sgTarget prev) == GT
                  then loop rest (Just prev' {sgTarget = target1, sgSourceRow = dfRow e, sgAlignmentLimit = al1}) done
                  else if rowCompare target1 (sgTarget prev) == EQ
                    then case al1 of
                      Nothing -> loop rest (Just prev' {sgAlignmentLimit = Nothing}) done
                      Just x -> case sgAlignmentLimit prev' of
                        Just old | rowCompare x old == LT -> loop rest (Just prev' {sgAlignmentLimit = Just x}) done
                        _ -> loop rest (Just prev') done
                    else loop rest (Just prev') done
          _ -> do
            let seg = newSeg p target1 parentTop parentMinimum exactEndpoint exactPath freeTopPath exactBoundary al1 e
                done' = maybe done (: done) cur
            loop rest (Just seg) done'
      grow acc 0 _ = pure (Just acc)
      grow acc k pt = do
        nxt <- omegaRowStep (last acc) pt
        grow (acc ++ [nxt]) (k - 1) pt
  segs <- loop srcCol Nothing []
  pure
    [ case sgExactEndpoint s of
        Just ep -> s {sgTarget = ep, sgSourceRow = sgSourceLastRow s, sgAlignmentLimit = Just ep}
        Nothing -> s
    | s <- segs
    ]

validEndM :: CCtx -> BCtx -> Seg -> Row -> [Edge] -> Int -> Bool -> Bool -> M Bool
validEndM cc bc seg start edges len alternative coupled
  | len < 1 = pure False
  | otherwise = do
      let row = edRow (edges !! (len - 1))
          previous = if len > 1 then edRow (edges !! (len - 2)) else start
          hardBound = case sgParentMinimum seg of
            Just pm | rowCompare pm (cxH cc) == GT -> pm
            _ -> cxH cc
          bad1 = maybe False (\pm -> rowCompare row pm == LT) (sgParentMinimum seg)
          bad2 = maybe False (\pt -> isNothing (sgExactEndpoint seg) && rowCompare previous pt /= GT) (sgParentTop seg)
          bad3 =
            if sgFreeTopPath seg
              then maybe False (\ep -> rowCompare row ep == GT) (sgExactEndpoint seg)
              else rowCompare (sgSourceLastRow seg) (cxH cc) == LT
                && (if coupled then rowCompare row hardBound == GT else rowCompare row (cxH cc) /= LT)
          bad4 =
            alternative
              && ( isJust (sgExactEndpoint seg)
                    || isNothing (sgAlignmentLimit seg)
                    || rowCompare row (sgSourceRow seg) /= GT
                    || maybe False (\al -> rowCompare row al == GT) (sgAlignmentLimit seg)
                )
      if bad1 || bad2
        then pure False
        else do
          ok <- if isJust (sgExactEndpoint seg) then exactTailMatchesM seg start edges len else pure True
          pure (ok && not bad3 && not bad4)

generatePathM :: CCtx -> BCtx -> Seg -> Maybe Seg -> Row -> Int -> String -> M GenPath
generatePathM cc bc seg mfollowing start column strategy = do
  let coupled = strategy == "coupled"
      upperFirst = strategy == "upper"
      p = sgParent seg
      target = sgTarget seg
      hardBound = case sgParentMinimum seg of
        Just pm | rowCompare pm (cxH cc) == GT -> pm
        _ -> cxH cc
      ceilingCoupled = fromMaybe target (sgExactEndpoint seg `orElseMaybe` sgAlignmentLimit seg)
      doStep edges row = do
        globalNode
        when (p >= column || p < 0) $ throwY "OMEGA_BLOCK" "copy refers to a future parent column"
        parentEdges <- retCol p
        let parentRow = rowBelowEdges parentEdges row True
        next <- omegaRowStep row parentRow
        when (rowCompare next row /= GT) $ throwY "OMEGA_BLOCK" "fill did not strictly rise"
        if coupled
          then do
            when
              ( rowCompare next ceilingCoupled == GT
                  || ( if sgFreeTopPath seg
                        then maybe False (\ep -> rowCompare next ep == GT) (sgExactEndpoint seg)
                        else rowCompare (sgSourceLastRow seg) (cxH cc) == LT && rowCompare next hardBound == GT
                     )
              )
              $ throwY "Y_ENDPOINT_ALIGNMENT" "coupled endpoint exceeds its row interval"
            let rb = rowBelowEdges parentEdges next False
            when (rowCompare rb parentRow /= EQ) $
              throwY "Y_PARENT_IDENTITY" "coupled fill changed the selected parent"
            pure (edges ++ [fillEdge next p (sgKind seg)], next, False)
          else if rowCompare next target == GT || copyHeightViolation seg next (cxH cc)
            then do
              aligned <- alignCopyEndpointM seg row next parentRow mfollowing start upperFirst (cxH cc)
              if rowCompare aligned row == EQ
                then pure (edges, row, True)
                else pure (edges ++ [fillEdge next p (sgKind seg)], next, False)
            else pure (edges ++ [fillEdge next p (sgKind seg)], next, False)
      go edges row
        | rowCompare row target /= LT || (coupled && null edges) = pure (Right (edges, row))
        | otherwise = do
            r <- tryM (doStep edges row)
            case r of
              Left e
                | yeCode e `elem` ["Y_ENDPOINT_ALIGNMENT", "Y_PARENT_IDENTITY"] -> pure (Left e)
                | otherwise -> liftEither (Left e)
              Right (edges', row', brk) -> if brk then pure (Right (edges', row')) else go edges' row'
  res <- go [] start
  case res of
    Left e -> do
      modifySt (\x -> x {stLatestErr = Just e})
      pure (GenPath [] start False upperFirst coupled)
    Right (edges, row) -> do
      pure (GenPath edges row True upperFirst coupled)

chooseSegmentsM :: CCtx -> BCtx -> [Seg] -> Int -> Int -> Int -> Int -> Row -> M Bool
chooseSegmentsM cc bc segs pos colPos originalColumn column start = do
  globalTick
  destEdges0 <- retCol column
  let baseLength = length destEdges0
      setDest es = setRet column (take baseLength destEdges0 ++ es)
  if pos == length segs
    then do
      let destEdges = destEdges0
      top <- pure (lastEdgeRow destEdges)
      prevEdges <- retCol (column - cxL cc)
      previousTop <- pure (lastEdgeRow prevEdges)
      if originalColumn /= cxX cc && rowCompare top previousTop == LT
        then pure False
        else do
          retained <- if originalColumn == cxX cc
            then case reverse destEdges of
              [] -> pure Nothing
              cap : restRev -> do
                graftEdges <- retCol (edParent cap)
                pure (Just (reverse restRev ++ [g | g <- graftEdges, rowCompare (edRow g) (edRow cap) /= LT]))
            else pure (Just destEdges)
          case retained of
            Nothing -> pure False
            Just retainedEdges -> do
              nodesM <- materializeCopiedColumn retainedEdges column
              case nodesM of
                Nothing -> pure False
                Just nodes -> do
                  vals <- mapM (\i -> nVal <$> nodeGet i) nodes
                  nodesTop <- lastNodeRow nodes
                  if originalColumn == cxX cc && rowCompare nodesTop previousTop == LT
                    then pure False
                    else do
                      setLive column nodes
                      conflict <- partialConflictM cc bc column
                      case conflict of
                        Just c -> do
                          modifySt (\x -> x {stRaise = if cfCanRaise c then Just c else Nothing})
                          modifySt (\x -> x {stRejected = stRejected x + 1})
                          clearLive column
                          pure False
                        Nothing -> do
                          modifySt (\x -> x {stRaise = Nothing})
                          ok <- planColumnM cc bc (colPos + 1)
                          unless ok (clearLive column)
                          pure ok
    else do
      let seg = segs !! pos
          mfollowing = if pos + 1 < length segs then Just (segs !! (pos + 1)) else Nothing
          strategies = ["lower", "upper", "coupled"]
          attempt path len tried = do
            let key = intercalate "|" [keyOfRow (edRow e) | e <- take len (gpEdges path)]
            if S.member key tried
              then pure (False, tried)
              else do
                let tried' = S.insert key tried
                setDest (take len (gpEdges path))
                ok <- chooseSegmentsM cc bc segs (pos + 1) colPos originalColumn column (if len > 0 then edRow (gpEdges path !! (len - 1)) else start)
                pure (ok, tried')
          step [] tried paths = afterStrategies tried paths
          step (strategy : rest) tried paths = do
            path <- generatePathM cc bc seg mfollowing start column strategy
            let duplicate = any (\prev -> intercalate "|" [keyOfRow (edRow e) | e <- gpEdges prev] == intercalate "|" [keyOfRow (edRow e) | e <- gpEdges path] && (not (gpCoupled path) || gpCoupled prev)) paths
                paths' = paths ++ [path]
            if duplicate
              then step rest tried paths
              else do
                ok <-
                  if gpComplete path
                    then validEndM cc bc seg start (gpEdges path) (length (gpEdges path)) False (gpCoupled path)
                    else pure False
                if ok
                  then do
                    (done, tried') <- attempt path (length (gpEdges path)) tried
                    if done then pure True else step rest tried' paths'
                  else step rest tried paths'
          afterStrategies tried paths = do
            raiseM <- stRaise <$> getSt
            let raiseContinuation =
                  pos == length segs - 1
                    && isNothing (sgExactEndpoint seg)
                    && isJust (sgAlignmentLimit seg)
                    && isJust raiseM
            (cont, triedAfter) <-
              if raiseContinuation
                then continuationM (fromJust raiseM) paths tried
                else pure (False, tried)
            if cont
              then pure True
              else do
                let backtrack [] = pure False
                    backtrack (path : rest) = do
                      let goLen l
                            | l < 1 = backtrack rest
                            | otherwise = do
                                globalTick
                                ok <- validEndM cc bc seg start (gpEdges path) l True (gpCoupled path)
                                let swallow = not (gpCoupled path) && maybe False (\f -> rowCompare (edRow (gpEdges path !! (l - 1))) (sgFirstTarget f) /= LT) mfollowing
                                if not ok || swallow
                                  then goLen (l - 1)
                                  else do
                                    (done, tried') <- attempt path l triedAfter
                                    if done then pure True else goLen (l - 1)
                      goLen (length (gpEdges path))
                ok <- backtrack paths
                if ok then pure True else do setDest []; pure False
          continuationM request paths tried0 = do
            let available = [p | p <- paths, gpComplete p, not (null (gpEdges p))]
                longest =
                  foldl
                    ( \best p ->
                        case best of
                          Nothing -> Just p
                          Just b -> if rowCompare (gpRow p) (gpRow b) == GT then Just p else best
                    )
                    Nothing
                    available
            case longest of
              Nothing -> pure (False, tried0)
              Just lp -> do
                let p = sgParent seg
                let loop row edges = do
                      globalNode
                      parentEdges <- retCol p
                      let parentRow = rowBelowEdges parentEdges row True
                      next <- omegaRowStep row parentRow
                      when (rowCompare next row /= GT) $
                        throwY "OMEGA_BLOCK" "bound continuation did not strictly rise"
                      let hardBound = case sgParentMinimum seg of
                            Just pm | rowCompare pm (cxH cc) == GT -> pm
                            _ -> cxH cc
                          stop =
                            rowCompare next (fromJust (sgAlignmentLimit seg)) == GT
                              || ( if sgFreeTopPath seg
                                    then maybe False (\ep -> rowCompare next ep == GT) (sgExactEndpoint seg)
                                    else rowCompare (sgSourceLastRow seg) (cxH cc) == LT && rowCompare next hardBound == GT
                                 )
                          basePath = lp {gpEdges = edges ++ [fillEdge next p (sgKind seg)], gpRow = next, gpComplete = True, gpCoupled = True}
                      if stop
                        then pure (False, tried0)
                        else do
                          let rb = rowBelowEdges parentEdges next False
                          if rowCompare rb parentRow /= EQ
                            then pure (False, tried0)
                            else do
                              ok0 <- validEndM cc bc seg start (gpEdges basePath) (length (gpEdges basePath)) False True
                              if not ok0
                                then pure (False, tried0)
                                else do
                                  modifySt (\x -> x {stRaise = Nothing})
                                  (done, tried1) <- attempt basePath (length (gpEdges basePath)) tried0
                                  pure (done, tried1)
                loop (gpRow lp) (gpEdges lp)
      ok <- step strategies S.empty []
      if ok then pure True else do setDest []; pure False

planColumnM :: CCtx -> BCtx -> Int -> M Bool
planColumnM cc bc pos = do
  saved <- stRaise <$> getSt
  modifySt (\x -> x {stRaise = Nothing})
  r <- planColumnBody cc bc pos
  modifySt (\x -> x {stRaise = saved})
  pure r

planColumnBody :: CCtx -> BCtx -> Int -> M Bool
planColumnBody cc bc pos = do
  globalTick
  if pos == length (cxOrder cc)
    then completeBlockM cc bc
    else do
      let originalColumn = cxOrder cc !! pos
          column = destOf cc bc originalColumn
      setRet column []
      segs <- makeSegmentsM cc bc originalColumn
      chooseSegmentsM cc bc segs 0 pos originalColumn column baseRow

completeBlockM :: CCtx -> BCtx -> M Bool
completeBlockM cc bc = do
  let link c
        | c > bxEnd bc = pure ()
        | otherwise = do
            curIds <- liveCol c
            prevIds <- liveCol (c - 1)
            case (curIds, prevIds) of
              (b : _, pb : _) -> do
                mn <- nBelow <$> nodeGet pb
                setLeft b mn
              _ -> pure ()
            link (c + 1)
  link (bxRef bc + 1)
  let check c
        | c > bxEnd bc = pure True
        | otherwise = do
            ids <- liveCol c
            ok <- if null ids then pure True else canonicalColumnAgrees ids
            if ok
              then check (c + 1)
              else do
                modifySt (\x -> x {stRejected = stRejected x + 1})
                pure False
  check (bxRef bc + 1)

partialConflictM :: CCtx -> BCtx -> Int -> M (Maybe Conflict)
partialConflictM cc bc addedColumn = do
  let relink prev c
        | c > bxEnd bc = pure ()
        | otherwise = do
            ids <- liveCol c
            case ids of
              [] -> relink prev (c + 1)
              (b : _) -> do
                case prev of
                  Nothing -> setLeft b Nothing
                  Just pids -> case pids of
                    (pb : _) -> do
                      mn <- nBelow <$> nodeGet pb
                      setLeft b mn
                    [] -> setLeft b Nothing
                relink (Just ids) (c + 1)
  relink Nothing 0
  let check c
        | c > bxEnd bc = pure Nothing
        | otherwise = do
            ids <- liveCol c
            if null ids
              then check (c + 1)
              else do
                r <- pcCheckCol addedColumn ids
                case r of
                  Nothing -> check (c + 1)
                  Just x -> pure (Just x)
  check (bxRef bc + 1)

pcClimb :: NodeId -> Row -> Integer -> M (Either String Int)
pcClimb startV ceiling childVal = do
  cn <- nodeGet startV
  case nLeft cn of
    Nothing -> pure (Left "missing-parent")
    Just l -> do
      pn <- nodeGet l
      p' <- pcAscend l ceiling
      pn2 <- nodeGet p'
      case nVal pn2 of
        Nothing -> pcClimb p' ceiling childVal
        Just w | w >= childVal -> pcClimb p' ceiling childVal
        _ -> pure (Right p')
  where
    pcAscend p ceil = do
      pn <- nodeGet p
      case nAbove pn of
        Just q -> do
          qn <- nodeGet q
          if rowCompare (nRow qn) ceil /= GT
            then globalTick >> pcAscend q ceil
            else pure p
        Nothing -> pure p

pcCheckCol :: Int -> [NodeId] -> M (Maybe Conflict)
pcCheckCol addedColumn col = go 0
  where
    go j
      | j >= length col - 1 = pure Nothing
      | otherwise = do
          child <- nodeGet (col !! j)
          upper <- nodeGet (col !! (j + 1))
          if fromMaybe 0 (nVal child) <= 1
            then pure (Just (Conflict "nonpositive-child" False 0 [] 0 0 0))
            else do
              climbed <- pcClimb (nId child) (nRow child) (fromMaybe 0 (nVal child))
              case climbed of
                Left kind -> pure (Just (Conflict kind False 0 [] 0 0 0))
                Right pid -> do
                  pn <- nodeGet pid
                  leftOk <- case nLeft upper of
                    Just l -> pure (l == pid)
                    Nothing -> pure False
                  if not leftOk
                    then
                      pure
                        ( Just
                            ( Conflict
                                "wrong-parent"
                                (nCol pn == addedColumn && nCol child /= addedColumn)
                                (nCol pn)
                                (nRow pn)
                                (fromMaybe 0 (nVal pn))
                                (fromMaybe 0 (nVal child))
                                (nCol child)
                            )
                        )
                    else do
                      let valueOk = fromMaybe 0 (nVal child) - fromMaybe 0 (nVal pn) == fromMaybe 0 (nVal upper)
                      st <- omegaRowStep (nRow child) (nRow pn)
                      if not valueOk || rowCompare st (nRow upper) /= EQ
                        then pure (Just (Conflict "wrong-step" False 0 [] 0 0 0))
                        else go (j + 1)

-- ------------------------------------------------ block copying

copyDiffsM :: [[Diff]] -> Int -> IM.IntMap [NodeId] -> M (IM.IntMap [Edge], Int, Int, Row)
copyDiffsM source n initial = do
  let x = length source - 1
      badDiff = last (source !! x)
      hRow = dfRow badDiff
      root = dfParent badDiff
      l = x - root
  topNode <- nodeGet (last (IM.findWithDefault [] x initial))
  (badLeftId, badRightId) <- case (nLeft topNode, nBelow topNode) of
    (Just a, Just b) -> pure (a, b)
    _ -> throwY "OMEGA_COPY" "bad edge is missing a foot"
  badLeft <- nodeGet badLeftId
  badRight <- nodeGet badRightId
  anchors <- weakAnchorsM initial badLeftId
  setRetAll [(c, map edgeOfDiff (source !! c)) | c <- [0 .. x]]
  setLiveAll initial
  let visit c (sn, acc)
        | c <= root || S.member c sn = pure (sn, acc)
        | otherwise = do
            let sn' = S.insert c sn
            (sn2, acc2) <- foldMList (sn', acc) (source !! c) (\(s0, a0) e -> visit (dfParent e) (s0, a0))
            pure (sn2, acc2 ++ [c])
  (sn1, ord1) <- visit x (S.empty, [])
  (_, order) <- foldMList (sn1, ord1) [x - 1, x - 2 .. root + 1] (\(s0, a0) c -> visit c (s0, a0))
  let cc =
        CCtx
          { cxX = x
          , cxRoot = root
          , cxL = l
          , cxH = hRow
          , cxOrder = order
          , cxAnchors = anchors
          , cxSource = source
          , cxBadParentRow = nRow badLeft
          , cxBadRightRow = nRow badRight
          }
  let blocks block
        | block >= n = pure ()
        | otherwise = do
            globalTick
            st0 <- getSt
            let lastIdx0 = IM.size (stRet st0) - 1
                retMap = stRet st0
            cutEdges <- pure (IM.findWithDefault [] lastIdx0 retMap)
            case reverse cutEdges of
              [] -> throwY "OMEGA_COPY" "temporary boundary column has no top edge"
              cap : cutRev -> do
                let cut = reverse cutRev
                setRet lastIdx0 cut
                graftEdges <- retCol (edParent cap)
                setRet lastIdx0 (cut ++ [g {edKind = "graft"} | g <- graftEdges, rowCompare (edRow g) (edRow cap) /= LT])
                retEdges0 <- retCol lastIdx0
                graftedM <- materializeCopiedColumn retEdges0 lastIdx0
                case graftedM of
                  Nothing -> throwY "Y_GRAFT_CANONICAL" "temporary boundary column cannot be rebuilt from its ancestors"
                  Just grafted -> do
                    okCanon <- canonicalColumnAgrees grafted
                    unless okCanon $ throwY "Y_GRAFT_CANONICAL" "temporary boundary column cannot be rebuilt from its ancestors"
                    setLive lastIdx0 grafted
                    forM_ [1 .. l] $ \j -> setRet (lastIdx0 + j) []
                    stNow <- getSt
                    unless (IM.size (stRet stNow) <= 1200) $ throwY "OMEGA_RESOURCE" "copy column limit reached"
                    let endColumn = lastIdx0 + l
                        bc = BCtx block lastIdx0 endColumn
                    modifySt (\q -> q {stRejected = 0, stLatestErr = Nothing})
                    planned <- planColumnM cc bc 0
                    unless planned $ do
                      st <- getSt
                      case stLatestErr st of
                        Just e -> liftEither (Left e)
                        Nothing ->
                          throwY
                            "Y_BLOCK_PLAN"
                            ( "no real ancestor-search path through the whole block (block "
                                ++ show (block + 1)
                                ++ ", rejected "
                                ++ show (stRejected st)
                                ++ ")"
                            )
                    blocks (block + 1)
  blocks 0
  st <- getSt
  let finalRet = stRet st
      lastKey = IM.size finalRet - 1
  pure (IM.delete lastKey finalRet, root, l, hRow)

setRetAll :: [(Int, [Edge])] -> M ()
setRetAll kvs = modifySt $ \x -> x {stRet = IM.fromList kvs}

setLiveAll :: IM.IntMap [NodeId] -> M ()
setLiveAll m = modifySt $ \x -> x {stLive = m}

-- ------------------------------------------------ self-row expansion and top level

omegaExpandRow :: Row -> Int -> M (Int, Row)
omegaExpandRow s n = do
  globalTick
  let key = keyOfRow s
  st <- getSt
  let known = M.lookup key (stRowCache st)
  case known of
    Just e
      | reCopies e >= n ->
          pure (reWidth e, take (length s - 1 + n * reWidth e) (reResult e))
    _ -> do
      (width, values) <-
        if rowCompare s baseBound /= GT
          then do
            r <- y1Expand s n
            let w = if n > 0 then (length r - (length s - 1)) `div` n else 0
            pure (w, r)
          else do
            (r, l) <- computeExpansionM s n True
            pure (l, r)
      st1 <- getSt
      let completed = M.lookup key (stRowCache st1)
          checkEntry e =
            let shorter = if reCopies e <= n then reResult e else values
                longer = if reCopies e <= n then values else reResult e
             in reWidth e == width
                  && length shorter <= length longer
                  && and [v == longer !! i | (i, v) <- zip [0 ..] shorter]
      unless (maybe True checkEntry known && maybe True checkEntry completed) $
        throwY "SELF_ROW_INVARIANT" "different copy counts of a row do not form nested prefixes"
      let keep = maybe True (\e -> reCopies e < n) completed
      when keep $ do
        st2 <- getSt
        let cache0 = stRowCache st2
            cache1 = if M.size cache0 >= 2000 && M.notMember key cache0 then M.delete (fst (M.findMin cache0)) cache0 else cache0
        modifySt (\q -> q {stRowCache = M.insert key (RowEntry n width values) cache1})
      pure (width, values)

computeExpansionM :: Row -> Int -> Bool -> M (Row, Int)
computeExpansionM s n internal = do
  globalTick
  let key = show (map show s, n, internal)
  st <- getSt
  when (S.member key (stActive st)) $
    throwY "OMEGA_CYCLE" ("recursive expansion loops: " ++ intercalate "," (map show s))
  when (S.size (stActive st) >= 48) $
    throwY "OMEGA_RESOURCE" "recursive expansion depth limit reached"
  modifySt $ \q ->
    q
      { stActive = S.insert key (stActive q)
      , stDepth = stDepth q + 1
      , stMaxDepth = max (stMaxDepth q) (stDepth q + 1)
      }
  r <- finallyM (expandImplM s n internal) $
    modifySt $ \q -> q {stActive = S.delete key (stActive q), stDepth = stDepth q - 1}
  pure r

inputRow :: Row -> M Row
inputRow s = do
  when (length s > 1200) $ throwY "OMEGA_INPUT" "input exceeds the column limit"
  unless (all (\x -> x >= 1 && length (show x) <= 1000) s) $
    throwY "OMEGA_INPUT" "input must be a positive integer sequence"
  case s of
    (1 : _) -> pure s
    [] -> pure s
    _ -> throwY "OMEGA_INPUT" "input must start with 1"

bottomValues :: IM.IntMap [NodeId] -> M [Integer]
bottomValues columns = forM [0 .. IM.size columns - 1] $ \c -> do
  let ids = IM.findWithDefault [] c columns
  case ids of
    [] -> throwY "OMEGA_COPY" "copied column has no bottom node"
    (b : _) -> do
      bn <- nodeGet b
      pure (fromMaybe 0 (nVal bn))

expandImplM :: Row -> Int -> Bool -> M (Row, Int)
expandImplM original n internal = do
  s <- inputRow original
  when (n < 0 || n > 100) $ throwY "OMEGA_EXPAND" "copy count must be an integer from 0 to 100"
  if (n == 0 || (not (null s) && last s == 1)) && any (> 1000000) s
    then pure (if null s then [] else init s, 0)
    else do
      initial <- buildNodesM s
      source <- differencesM initial
      if null s || last s == 1 || n == 0
        then pure (if null s then [] else init s, 0)
        else do
          (diffs, root, l, _) <- copyDiffsM source n initial
          columns <- graphFromDiffsM diffs
          checkCopyTopHeightsM columns root l n
          when (IM.size columns /= length s - 1 + n * l) $
            throwY "OMEGA_COPY" "copied block length mismatch"
          result <- bottomValues columns
          unless internal $ do
            if rowCompare s baseBound /= GT
              then do
                reference <- y1Expand s n
                when (reference /= result) $
                  throwY "OMEGA_BASE_MISMATCH" "low 1-Y segment consistency check failed"
              else pure ()
          pure (result, l)

expandSelfY :: [Int] -> Int -> [Int]
expandSelfY input n =
  case unM (do modifySt (\x -> x {stStartNs = elapsedNs 11}); expandImplM (map toInteger input) n False) emptySt of
    (_, Left e) -> error ("SelfY " ++ yeCode e ++ ": " ++ yeMsg e)
    (_, Right (r, _)) -> map fromInteger r

selfYNotation :: Notation
selfYNotation =
  seqNotation "omega-self-y-1101" "wSelfY 1.1.01" ["Y sequence", "self-indexed"] expandSelfY ""
