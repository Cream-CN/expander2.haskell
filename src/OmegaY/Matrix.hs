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

-- 列主序：matData 的第 c 项就是第 c 列（对应 C++ 的 data[row + col * nr]）。
-- 行数由 matRows 统一给出，短列在构造时已补 0，所以 matAt 还要防一手越界。
data Matrix = Matrix
  { matRows :: !Int
  , matCols :: !Int
  , matData :: [[Int]]
  } deriving (Eq, Show)

emptyMatrix :: Matrix
emptyMatrix = Matrix 0 0 []

buildMatrix :: Int -> Int -> (Int -> Int -> Int) -> Matrix
buildMatrix rows cols f
  | rows <= 0 || cols <= 0 = Matrix (max 0 rows) 0 []
  | otherwise =
      Matrix rows cols [ [ f r c | r <- [0 .. rows - 1] ] | c <- [0 .. cols - 1] ]

fromColumns :: [[Int]] -> Matrix
fromColumns cols0 =
  let rows = maximum (0 : map length cols0)
      cols = [ take rows (c ++ repeat 0) | c <- cols0 ]
   in Matrix rows (length cols) cols

toColumns :: Matrix -> [[Int]]
toColumns = matData

matAt :: Matrix -> Int -> Int -> Int
matAt m r c
  | r < 0 || c < 0 || r >= matRows m || c >= matCols m = 0
  | otherwise =
      let col = matData m !! c
          len = length col
       in if r < len then col !! r else 0

matSet :: Matrix -> Int -> Int -> Int -> Matrix
matSet m r c v
  | r < 0 || c < 0 || r >= matRows m || c >= matCols m = m
  | otherwise =
      let before = take c (matData m)
          col = matData m !! c
          after = drop (c + 1) (matData m)
          col' = take r col ++ [v] ++ drop (r + 1) col
       in m { matData = before ++ [col'] ++ after }

matResizeCols :: Int -> Matrix -> Matrix
matResizeCols newCols m
  | newCols < 0 = m
  | newCols == matCols m = m
  | otherwise =
      let rows = matRows m
          keep = min newCols (matCols m)
          kept = take keep (matData m)
          pad = replicate (newCols - keep) (replicate rows 0)
       in Matrix rows newCols (kept ++ pad)

matPushCol :: [Int] -> Matrix -> Matrix
matPushCol values m =
  let rows = matRows m
      col = take rows (values ++ repeat 0)
   in Matrix rows (matCols m + 1) (matData m ++ [col])

matEmpty :: Matrix -> Bool
matEmpty m = matRows m == 0 || matCols m == 0
