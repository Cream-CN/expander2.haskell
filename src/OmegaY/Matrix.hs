module OmegaY.Matrix
  ( Matrix (..)
  , emptyMatrix
  , buildMatrix
  , fromColumns
  , toColumns
  , matAt
  , matSet
  , matResizeCols
  , matPushCol
  , matEmpty
  ) where

import Prelude
import Data.Foldable (toList)
import Data.IntMap.Strict (IntMap)
import qualified Data.IntMap.Strict as IM
import Data.Sequence (Seq)
import qualified Data.Sequence as Seq

-- Column-major: key c is column c, keys are [0..matCols-1]. IntMap keeps a single
-- column write O(log n); the old list splice was quadratic (bms-v4 term=4000: 30KB
-- output, 2s, 1.6GB allocated).
-- Each column is a Data.Sequence so a cell read is O(log rows) instead of O(rows)
-- (list !!) and a cell write is O(log rows) instead of rebuilding the column
-- (take ++ [v] ++ drop).
data Matrix = Matrix
  { matRows :: !Int
  , matCols :: !Int
  , matData :: !(IntMap (Seq Int))
  } deriving (Eq)

-- Keep the original derived-Show rendering (the old representation was IntMap [Int]).
instance Show Matrix where
  showsPrec d (Matrix r c dat) =
    showParen (d > 10) $
      showString "Matrix {matRows = " . shows r
        . showString ", matCols = " . shows c
        . showString ", matData = " . shows (IM.map toList dat)
        . showString "}"

emptyMatrix :: Matrix
emptyMatrix = Matrix 0 0 IM.empty

buildMatrix :: Int -> Int -> (Int -> Int -> Int) -> Matrix
buildMatrix rows cols f
  | rows <= 0 || cols <= 0 = Matrix (max 0 rows) 0 IM.empty
  | otherwise =
      Matrix rows cols
        (IM.fromDistinctAscList
           [ (c, Seq.fromList [ f r c | r <- [0 .. rows - 1] ]) | c <- [0 .. cols - 1] ])

fromColumns :: [[Int]] -> Matrix
fromColumns cols0 =
  let rows = maximum (0 : map length cols0)
      cols = [ Seq.fromList (take rows (c ++ repeat 0)) | c <- cols0 ]
   in Matrix rows (length cols) (IM.fromList (zip [0 ..] cols))

toColumns :: Matrix -> [[Int]]
toColumns = map toList . IM.elems . matData

matAt :: Matrix -> Int -> Int -> Int
matAt m r c
  | r < 0 || c < 0 || r >= matRows m || c >= matCols m = 0
  | otherwise =
      case IM.lookup c (matData m) of
        Nothing -> 0
        Just col ->
          let len = Seq.length col
           in if r < len then Seq.index col r else 0

matSet :: Matrix -> Int -> Int -> Int -> Matrix
matSet m r c v
  | r < 0 || c < 0 || r >= matRows m || c >= matCols m = m
  | otherwise =
      let col = case IM.lookup c (matData m) of
            Just x -> x
            Nothing -> Seq.replicate (matRows m) 0
          col'
            | r < Seq.length col = Seq.update r v col
            | otherwise = col Seq.|> v
       in m { matData = IM.insert c col' (matData m) }

matResizeCols :: Int -> Matrix -> Matrix
matResizeCols newCols m
  | newCols < 0 = m
  | newCols == matCols m = m
  | otherwise =
      let rows = matRows m
          keep = min newCols (matCols m)
          kept = IM.filterWithKey (\k _ -> k < keep) (matData m)
          pad = IM.fromDistinctAscList
                  [ (k, Seq.replicate rows 0) | k <- [keep .. newCols - 1] ]
       in Matrix rows newCols (IM.union kept pad)

matPushCol :: [Int] -> Matrix -> Matrix
matPushCol values m =
  let rows = matRows m
      col = Seq.fromList (take rows (values ++ repeat 0))
   in Matrix rows (matCols m + 1) (IM.insert (matCols m) col (matData m))

matEmpty :: Matrix -> Bool
matEmpty m = matRows m == 0 || matCols m == 0
