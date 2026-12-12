-- | FDS (fan-descendant sequence) core expansion.
--
-- Port of FDS.ne-rewritten.js, keeping only the expansion kernel: the JS
-- expand(a, n) / FS(a, n) pair. Not ported: the TOP = "Limit" branch and the
-- empty-set parsing in read(), the display helpers plain / heights / counts /
-- restore / graph, and the registry metadata compare / is_limit / init. The cap
-- argument of the JS expand only served restore(), so it is dropped as well;
-- with cap = Infinity the JS behaviour is exactly what is reproduced here.
--
-- Input is an address sequence: entry i (0-based) is the 1-based position of
-- the parent of position i + 1, and 0 is the root, hence 0 <= a[i] <= i. The
-- JS source enforces this in read(); expandFds enforces it itself, because the
-- CLI parser (OmegaY.Parse.parseSequence) does not, and the JS kernel would
-- otherwise index out of range. Illegal input raises ErrorCall, which
-- OmegaY.Guard reports as an illegal expression.
module OmegaY.Fam.Fds.Fds
  ( expandFds
  , fdsNotation
  ) where

import Control.Monad (forM_, when)
import Control.Monad.ST (ST, runST)
import Data.Array (Array, listArray, (!))
import Data.Array.MArray (getElems)
import Data.Array.ST (STArray, newArray, readArray, writeArray)
import Data.STRef (newSTRef, readSTRef, writeSTRef)

import OmegaY.Notation.Types (Notation, seqNotation)

-- | MAX in the JS source; bounds both the input length and the result length.
maxSize :: Int
maxSize = 60000

-- | FS(a, n) in the JS source: one expansion step applied to the last entry, n
-- times. Returns the address sequence after n steps.
expandFds :: [Int] -> Int -> [Int]
expandFds a n
  | n < 0 = error "fds: term must be a non-negative integer"
  | length a > maxSize = error "fds: input too long"
  | not (isAddress a) = error "fds: input is not a legal address sequence"
  | len == 0 || lastV == 0 || n == 0 = take (len - 1) a
  | size > toInteger maxSize = error "fds: result too long"
  | otherwise = runST (expandST arr len p q d fan n (fromInteger size))
  where
    len = length a
    arr = listArray (0, len - 1) a :: Array Int Int
    lastV = if len == 0 then 0 else arr ! (len - 1)
    -- p is the last entry, q its parent, d the width of the expanded tail.
    p = lastV
    q = arr ! (p - 1)
    d = len - p
    -- fan: the first p entries are exactly 0,1,...,p-1.
    fan = all (\i -> arr ! i == i) [0 .. p - 1]
    size =
      toInteger (len - 1)
        + toInteger d * (if fan then toInteger n * toInteger (n + 1) `div` 2 else toInteger n)

isAddress :: [Int] -> Bool
isAddress a = all (\(i, x) -> 0 <= x && x <= i) (zip [0 ..] a)

-- | The body of the JS expand, minus its guards. out is allocated once at its
-- final length; out[0 .. len-2] is the input without its last entry and the
-- blocks of step b follow.
expandST :: Array Int Int -> Int -> Int -> Int -> Int -> Bool -> Int -> Int -> ST s [Int]
expandST arr len p q d fan n total = do
  -- right[x] is the rightmost descendant of position x; only needed when a
  -- parent can sit strictly between q and p, which the fan case rules out.
  right <- newIntArray (0, len - 1) 0
  when (q + 1 < p) $
    forM_ [len - 1, len - 2 .. q + 1] $ \i -> do
      let x = arr ! (i - 1)
      cur <- readArray right x
      ri <- readArray right i
      writeArray right x (max cur (max ri i))
  out <- newIntArray (0, total - 1) 0
  forM_ [0 .. len - 2] $ \i -> writeArray out i (arr ! i)
  kRef <- newSTRef (len - 1)
  forM_ [1 .. n] $ \b -> do
    k0 <- readSTRef kRef
    let width = if fan then b else 1
        start = k0 + 1
    forM_ [p - 1 .. len - 2] $ \j -> do
      let x = arr ! j
      forM_ [0 .. width - 1] $ \r -> do
        k <- readSTRef kRef
        v <-
          if x <= q
            then pure x
            else
              if x < p
                then do
                  rx <- readArray right x
                  pure (rx + (b - 1) * d)
                else pure (start + (x - p) * width + r)
        writeArray out k v
        writeSTRef kRef (k + 1)
  getElems out

newIntArray :: (Int, Int) -> Int -> ST s (STArray s Int Int)
newIntArray = newArray

fdsNotation :: Notation
fdsNotation =
  seqNotation
    "fds-fan-descendant-20261212"
    "FDS"
    ["FDS", "fan descendant", "sequence"]
    expandFds
    ""
