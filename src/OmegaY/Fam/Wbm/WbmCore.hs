-- | WBM (wired Bashicu matrices) core expansion.
--
-- Port of WBM.ne-rewritten.js. A column is [d,P,q,b,a,M]: d is the layer count,
-- P the parent columns from the bottom up, q the usable rows, b/a the
-- inherited position and the call position (b == a means the column is marked),
-- and M a list of triples [k,u,v] wiring level k of column u to level k of
-- column v.
--
-- Ported: seed / spine / table / towers / read (as countsOf) / returns / widen /
-- reduce / recover, plus the "list" printer, which the list input needs for its
-- round-trip check. Not ported: the TOP = "Limit of WBM" branch, the "0" / "∅"
-- empty-set branch of parse, the web budget (budget() and its tick()), and the
-- HTML/TeX display (compare / matrix / matrixTeX / diagram). With no budget the
-- JS behaviour at budget = ∞ is what is reproduced here.
--
-- Illegal input raises ErrorCall, which OmegaY.Guard reports as an illegal
-- expression.
module OmegaY.Fam.Wbm.WbmCore
  ( Col (..)
  , Triple
  , emptyCol
  , maxD
  , maxWidth
  , seed
  , countsOf
  , widen
  , recover
  ) where

import Control.Monad (forM_, unless, when)
import Control.Monad.ST (ST, runST)
import Data.Array (Array, (!), bounds, listArray)
import Data.Array.MArray (getElems)
import Data.Array.ST (STArray, newArray, readArray, writeArray)
import qualified Data.IntMap as IMLazy
import Data.IntMap (IntMap)
import qualified Data.IntMap.Strict as IM
import qualified Data.IntSet as IS
import qualified Data.Map.Strict as M
import Data.List (foldl', sortBy)
import Data.Maybe (fromMaybe)
import Data.STRef (modifySTRef', newSTRef, readSTRef, writeSTRef)

type Triple = (Int, Int, Int)

data Col = Col
  { colD :: !Int
  , colP :: ![Int]
  , colQ :: !Int
  , colB :: !Int
  , colA :: !Int
  , colM :: ![Triple]
  }
  deriving (Eq, Show)

-- | MAX_WIDTH / MAX_D in the JS source. MAX_UNITS is used in "widen".
maxWidth :: Int
maxWidth = 4096

maxD :: Int
maxD = 1000000000

maxUnits :: Int
maxUnits = 350000

emptyCol :: Col
emptyCol = Col 0 [] 0 0 0 []

isMarked :: Col -> Bool
isMarked c = colB c == colA c

-- | seed(n): layer 1 is the empty column, layer k > 1 a chain of [k,0;1;0].
seed :: Int -> [Col]
seed n
  | n < 0 = error "wbm: term must be a non-negative integer"
  | n > maxD + 2 = error "wbm: layer count above the limit"
  | n < 2 = if n > 0 then [emptyCol] else []
  | otherwise = [emptyCol, Col (n - 1) [0] 1 0 0 []]

-- | f[i][j] counts the row-j suffix on column i, exactly as "towers" does.
towersOf :: Array Int Col -> Array Int [Integer]
towersOf arr = listArray (lo, hi) (map (rows IM.!) [lo .. hi])
  where
    (lo, hi) = bounds arr
    rows = foldl' step IM.empty [lo .. hi]
    step m i = IM.insert i (rowAt m i) m
    rowAt m i =
      let p = colP (arr ! i)
          d = colD (arr ! i)
          len = length p
          stepRow (acc, out) (j, u) =
            let w
                  | colD (arr ! u) == d =
                      case IM.lookup u m >>= \r -> atMay r j of
                        Just v -> v
                        Nothing -> 1
                  | otherwise = 1
                acc' = acc + w
            in (acc', acc' : out)
          (_, outRev) =
            foldl' stepRow (1, []) (zip [len - 1, len - 2 ..] (reverse p))
      in
        if any (>= i) p
          then error "wbm: parent column out of range"
          else outRev ++ [1]
    atMay xs j = if j < length xs then Just (xs !! j) else Nothing

digitOf :: Col -> [Integer] -> Integer
digitOf c row =
  case row of
    h : _ -> toInteger (max 1 (colD c)) + h - 1
    [] -> error "wbm: empty row"

-- | read(A): the count sequence.
countsOf :: [Col] -> [Integer]
countsOf a
  | null a = []
  | otherwise =
      let arr = listArray (0, length a - 1) a
          rows = towersOf arr
      in [digitOf (arr ! i) (rows ! i) | i <- [0 .. length a - 1]]

spineOf :: Array Int Col -> Int -> [Int]
spineOf arr i0 = reverse (go i0)
  where
    go 0 = []
    go k = k : go (colB (arr ! k))

codeOf :: Int -> Int -> Int -> Int -> Int -> Int
codeOf w p v f g = ((p * w + v) * w + f) * w + g

-- | returns(A): (target, inverse wires, carry column) triples.
returnsOf :: Array Int Col -> [(Int, [Triple], Int)]
returnsOf arr = runST (returnsST arr)

returnsST :: Array Int Col -> ST s [(Int, [Triple], Int)]
returnsST arr = do
  let (_, x) = bounds arr
      Col d _ q _ _ _ = arr ! x
      findLo i
        | i < x && (colD (arr ! i) /= d || colQ (arr ! i) < q) = findLo (i + 1)
        | otherwise = i
      lo = findLo 1
  if x < 1 || d < 2 || q < 2 || lo >= x
    then pure []
    else do
      let w = x + 1
          vs = spineOf arr x
          -- table(i): a marked column generates every [k,u,u] pair on its spine.
          tables =
            IMLazy.fromList
              [(i, [(k, u, u) | k <- [1 .. d], u <- spineOf arr (colB (arr ! i))])
              | i <- [0 .. x], isMarked (arr ! i)
              ]
          tableAt i =
            case IMLazy.lookup i tables of
              Just mm -> mm
              Nothing -> colM (arr ! i)
      famRef <- newSTRef (IM.empty :: IntMap (M.Map [Triple] Int))
      let addFam t mm p = do
            when (colQ (arr ! t) >= q) $ do
              fam <- readSTRef famRef
              let inner = IM.findWithDefault M.empty t fam
              case M.lookup mm inner of
                Just p0 | p0 <= p -> pure ()
                _ -> writeSTRef famRef (IM.insert t (M.insert mm p inner) fam)
      -- p = 0 is an original wire; a derived wire keeps its earliest mark.
      forM_ vs $ \p -> do
        let tg = colA (arr ! p)
        when (colQ (arr ! tg) >= q) $ addFam tg (tableAt p) 0
      forM_ [1 .. d] $ \k -> do
        todoRef <- newSTRef (IM.empty :: IntMap IS.IntSet)
        let seedTodo key = do
              td <- readSTRef todoRef
              writeSTRef todoRef (IM.insertWith IS.union x (IS.singleton key) td)
        forM_ vs $ \p -> when (isMarked (arr ! p)) $
          if k == 1
            then seedTodo (codeOf w p 0 p 0)
            else forM_ vs $ \v -> seedTodo (codeOf w p v p v)
        let runI i = do
              td <- readSTRef todoRef
              case IM.lookup i td of
                Nothing -> pure ()
                Just ks0 -> do
                  writeSTRef todoRef (IM.delete i td)
                  let Col _ _ _ b t _ = arr ! i
                      (pre, arg) =
                        if t >= lo
                          then
                            let mm = tableAt i
                                addPre m (h, u, v)
                                  | h == k = IM.insertWith (++) v [u] m
                                  | otherwise = m
                                addArg m (h, u, v)
                                  | h == k - 1 = IM.insertWith (++) v [u] m
                                  | otherwise = m
                            in ( foldl' addPre IM.empty mm
                               , foldl' addArg (IM.singleton 0 [0]) mm
                               )
                          else (IM.empty, IM.singleton 0 [0])
                  queueRef <- newSTRef (IS.toList ks0)
                  seenRef <- newSTRef ks0
                  let put tgt key
                        | tgt <= lo = pure ()
                        | tgt > i = pure ()
                        | tgt == i = do
                            s <- readSTRef seenRef
                            unless (IS.member key s) $ do
                              writeSTRef seenRef (IS.insert key s)
                              modifySTRef' queueRef (key :)
                        | otherwise = do
                            td2 <- readSTRef todoRef
                            writeSTRef
                              todoRef
                              (IM.insertWith IS.union tgt (IS.singleton key) td2)
                      drain = do
                        qq <- readSTRef queueRef
                        case qq of
                          [] -> pure ()
                          (key : rest) -> do
                            writeSTRef queueRef rest
                            let g = key `mod` w
                                f = (key `div` w) `mod` w
                                v = (key `div` (w * w)) `mod` w
                                p = key `div` (w * w * w)
                            when (i /= f && i /= g) $ put b key
                            case (IM.lookup f pre, IM.lookup g arg) of
                              (Just es, Just us) ->
                                forM_ es $ \e -> forM_ us $ \u -> do
                                  put t (codeOf w p v e u)
                                  when (e == p && colQ (arr ! t) >= q) $ do
                                    let mm =
                                          if k > 1 && not (u == v && u < p)
                                            then sortTriples (tableAt p ++ [(k - 1, u, v)])
                                            else tableAt p
                                    addFam t mm p
                              _ -> pure ()
                            drain
                  drain
        forM_ [x, x - 1 .. lo + 1] runI
      fam <- readSTRef famRef
      let choicesFor inner = sortBy lexChoice (M.toList inner)
          emit t choices (mm, p)
            | p /= 0 && any (strictSubset mm . fst) choices = []
            | otherwise =
                let carry
                      | p /= 0 = [p]
                      | otherwise =
                          let image = IS.fromList [h * w + v | (h, _, v) <- mm]
                              cs =
                                [ z
                                | z <- vs
                                , any (\kk -> not (IS.member (kk * w + z) image)) [1 .. d]
                                ]
                          in if null cs then [x] else cs
                    inv = [(h, v, u) | (h, u, v) <- mm]
                in [(t, inv, z) | z <- carry]
      pure
        ( concat
            [ concat [emit t choices c | c <- choices]
            | (t, ch) <- IM.toAscList fam
            , let choices = choicesFor ch
            ]
        )

lexChoice :: ([Triple], Int) -> ([Triple], Int) -> Ordering
lexChoice (m1, _) (m2, _) = lexTriples m1 m2

lexTriples :: [Triple] -> [Triple] -> Ordering
lexTriples [] [] = EQ
lexTriples [] _ = LT
lexTriples _ [] = GT
lexTriples (x : xs) (y : ys) =
  case compareTriple x y of
    EQ -> lexTriples xs ys
    o -> o

compareTriple :: Triple -> Triple -> Ordering
compareTriple (a1, b1, c1) (a2, b2, c2) =
  case compare a1 a2 of
    EQ -> case compare b1 b2 of
      EQ -> compare c1 c2
      o -> o
    o -> o

sortTriples :: [Triple] -> [Triple]
sortTriples = sortBy compareTriple

-- | strictSubset(M,N): M is a proper subsequence of N.
strictSubset :: [Triple] -> [Triple] -> Bool
strictSubset m n
  | length m >= length n = False
  | otherwise = go m n
  where
    go [] _ = True
    go _ [] = False
    go xxs@(x : xs) (y : ys)
      | compareTriple x y == EQ = go xs ys
      | otherwise = go xxs ys

-- | widen(A,n,stop): n blocks of the last column's widening, at most stop
-- columns. stop = Nothing is the JS Infinity.
widen :: [Col] -> Int -> Maybe Int -> [Col]
widen a n stop
  | n < 0 = error "wbm: term must be a non-negative integer"
  | null a = []
  | n == 0 = initSafe a
  | colD (last a) == 0 = initSafe a
  | null (colP (last a)) = error "wbm: last column has no parent"
  | otherwise = runST (widenST a n stop)

initSafe :: [a] -> [a]
initSafe [] = []
initSafe xs = init xs

widenST :: [Col] -> Int -> Maybe Int -> ST s [Col]
widenST a n stop = do
  let x = length a - 1
      Col d p q b aa m = last a
      pLast = last p
      r = length p - 1
      base = x - pLast
      arr = listArray (0, x) a
      full0 = toInteger x + toInteger n * toInteger base
      capOf full = case stop of
        Just s -> min full (toInteger s)
        Nothing -> full
  when (capOf full0 > toInteger maxWidth) $ error "wbm: result above the column limit"
  let extra = case stop of
        Just s | s <= x + base -> []
        _ -> returnsOf arr
      width = base + length extra
      full = toInteger x + toInteger n * toInteger width
      allocI = case stop of
        Just s | s > x -> min (toInteger s) full
        _ -> full
  when (capOf full > toInteger maxWidth) $ error "wbm: result above the column limit"
  when (allocI > toInteger maxWidth) $ error "wbm: result above the column limit"
  let alloc = fromInteger allocI
  out <- newArray (0, alloc - 1) emptyCol :: ST s (STArray s Int Col)
  forM_ [0 .. x - 1] $ \i -> writeArray out i (arr ! i)
  let atStop k = maybe False (== k) stop
      unitOf c = length (colP c) + 3 * length (colM c) + 1
  unitsRef <- newSTRef (sum [unitOf (arr ! i) | i <- [0 .. x - 1]])
  lenRef <- newSTRef x
  lastRef <- newSTRef 0
  let pushAt c = do
        u0 <- readSTRef unitsRef
        let u1 = u0 + unitOf c
        when (u1 > maxUnits) $ error "wbm: table above the size limit"
        k <- readSTRef lenRef
        writeArray out k c
        writeSTRef unitsRef u1
        writeSTRef lenRef (k + 1)
      shift i j = if j == 0 || i < pLast then i else x + (j - 1) * width + i - pLast
      parentsAt i = if colD (arr ! i) == d then colP (arr ! i) else []
      oneCol j i = do
        k <- readSTRef lenRef
        let ys =
              if i == pLast
                then map (\u -> shift u (j - 1)) (take r p) ++ drop r (parentsAt pLast)
                else map (\u -> shift u j) (parentsAt i)
        if null ys
          then do
            let tt = if j == 1 then 0 else shift i (j - 1)
            pushAt (if d == 1 then emptyCol else Col (d - 1) (replicate j tt) j tt tt [])
          else do
            let h = min (length ys) (max 0 (q - 1))
            if k == x
              then pushAt (Col d ys h b aa m)
              else do
                l0 <- readSTRef lastRef
                pushAt (Col d ys h l0 l0 [])
            writeSTRef lastRef k
        k2 <- readSTRef lenRef
        pure (atStop k2)
      oneExtra j ((t, inv, z) : rest) = do
        k <- readSTRef lenRef
        let mm = sortTriples (inv ++ [(kk, z, k) | kk <- [1 .. d]])
        pushAt (Col d (colP (arr ! t)) (colQ (arr ! t)) t x mm)
        k2 <- readSTRef lenRef
        if atStop k2 then pure True else oneExtra j rest
      oneExtra _ [] = pure False
      colsInBlock j i
        | i > x - 1 = pure False
        | otherwise = do
            stopped <- oneCol j i
            if stopped then pure True else colsInBlock j (i + 1)
      blocks j
        | j > n = pure ()
        | otherwise = do
            stopped <- colsInBlock j pLast
            if stopped
              then pure ()
              else do
                stopped2 <- oneExtra j extra
                if stopped2 then pure () else blocks (j + 1)
  blocks 1
  k <- readSTRef lenRef
  xs <- getElems out
  pure (take k xs)

-- | reduce(A,rows,target): jump to a smaller digit at fixed width.
reduceCol :: Array Int Col -> Array Int [Integer] -> Integer -> Col
reduceCol arr rows target
  | target == 1 = emptyCol
  | otherwise =
      let (_, hi) = bounds arr
          Col d p q b aa m = arr ! hi
       in if target <= toInteger d
            then case seed (fromInteger target) of
              (_ : c : _) -> c
              _ -> error "wbm: bad reduce target"
            else
              let rem0 = digitOf (arr ! hi) (rows ! hi) - target
                  alive = if rem0 >= toInteger q then 0 else q - fromInteger rem0
                  shrink rem stack
                    | rem == 0 = stack
                    | otherwise = case unsnoc stack of
                        Nothing -> error "wbm: count below the matrix"
                        Just (stack', t) ->
                          let j = length stack'
                              sz =
                                if colD (arr ! t) == d
                                  then fromMaybe 1 (atMay (rows ! t) j)
                                  else 1
                           in if rem >= sz
                                then shrink (rem - sz) stack'
                                else shrink (rem - 1) (stack' ++ drop j (colP (arr ! t)))
               in Col d (shrink rem0 p) alive b aa m
  where
    atMay xs j = if j < length xs then Just (xs !! j) else Nothing
    unsnoc [] = Nothing
    unsnoc xs = Just (init xs, last xs)

-- | recover(word): the standard matrix with the given count sequence.
recover :: [Integer] -> [Col]
recover word
  | null word = []
  | w > maxWidth = error "wbm: input above the column limit"
  | first /= 1 || any (< 1) word =
      error "wbm: counts must start at 1 and be positive"
  | w == 1 = [emptyCol]
  | otherwise = go 1 a0
  where
    w = length word
    first = case word of
      v : _ -> v
      [] -> 1
    k1 = word !! 1
    a0
      | k1 > toInteger (maxD + 1) = error "wbm: layer count above the limit"
      | otherwise = seed (1 + fromInteger k1)
    go i a
      | i >= w = a
      | otherwise =
          let b = take (i + 1) a
              arr = listArray (0, i) b
              rows = towersOf arr
              xv = digitOf (arr ! i) (rows ! i)
              target = word !! i
           in if xv < target
                then error ("wbm: column " ++ show i ++ " is not standard")
                else
                  if xv > target
                    then
                      let b' = init b ++ [reduceCol arr rows (target + 1)]
                          a' = widen b' (w - i) (Just w)
                       in length a' `seq` go (i + 1) a'
                    else go (i + 1) a
