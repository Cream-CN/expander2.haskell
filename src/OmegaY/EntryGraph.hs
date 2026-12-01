-- 对应 C++ core/entry.hpp：用槽位数组 + 整数 id 代替 Entry* 互指。
module OmegaY.EntryGraph
  ( EntryG (..)
  , Graph
  , newGraph
  , newNode
  , gGet
  , gGetDef
  , gPut
  , gMod
  , pushUpL
  , upLsOf
  , gSize
  , verticalCompare
  , verticalIncrease
  , dimensionDifference
  ) where

import Control.Monad (when)
import Control.Monad.ST (ST)
import Data.Array.MArray (newArray, readArray, writeArray)
import Data.Array.ST (STArray)
import Data.STRef (STRef, newSTRef, readSTRef, writeSTRef)

data EntryG = EntryG
  { egValue :: Int
  , egX :: Int
  , egY :: [Int]
  , egUpL :: [Int]      -- 逆序存放（pushUpL 前插），对外一律走 upLsOf
  , egUpR :: Maybe Int
  , egDownR :: Maybe Int
  , egDownL :: Maybe Int
  } deriving (Eq, Show)

data Graph s = Graph
  { gArr :: STRef s (STArray s Int EntryG)
  , gCap :: STRef s Int
  , gNext :: STRef s Int
  }

dummyEntry :: EntryG
dummyEntry = EntryG 0 0 [] [] Nothing Nothing Nothing

newGraph :: ST s (Graph s)
newGraph = do
  arr0 <- newArray (0, 63) dummyEntry
  arr <- newSTRef arr0
  cap <- newSTRef 64
  nxt <- newSTRef 0
  pure (Graph arr cap nxt)

ensureCap :: Graph s -> Int -> ST s ()
ensureCap g need = do
  cap <- readSTRef (gCap g)
  when (need >= cap) $ do
    let cap' = max (need + 1) (cap * 2)
    old <- readSTRef (gArr g)
    arr' <- newArray (0, cap' - 1) dummyEntry
    let copy i
          | i >= cap = pure ()
          | otherwise = readArray old i >>= writeArray arr' i >> copy (i + 1)
    copy (0 :: Int)
    writeSTRef (gArr g) arr'
    writeSTRef (gCap g) cap'

newNode :: Graph s -> Int -> Int -> [Int] -> ST s Int
newNode g v x y = do
  nid <- readSTRef (gNext g)
  ensureCap g nid
  arr <- readSTRef (gArr g)
  writeArray arr nid (EntryG v x y [] Nothing Nothing Nothing)
  writeSTRef (gNext g) (nid + 1)
  pure nid

gGet :: Graph s -> Int -> ST s (Maybe EntryG)
gGet g i = do
  nxt <- readSTRef (gNext g)
  if i < 0 || i >= nxt
    then pure Nothing
    else do
      arr <- readSTRef (gArr g)
      Just <$> readArray arr i

-- 调用点保证 id 有效；缺失时返回零值节点，避免 Maybe 扩散到所有表达式。
gGetDef :: Graph s -> Int -> ST s EntryG
gGetDef g i = do
  m <- gGet g i
  pure (maybe dummyEntry id m)

gPut :: Graph s -> Int -> EntryG -> ST s ()
gPut g i e = do
  ensureCap g i
  arr <- readSTRef (gArr g)
  writeArray arr i e
  nxt <- readSTRef (gNext g)
  when (i >= nxt) (writeSTRef (gNext g) (i + 1))

gMod :: Graph s -> Int -> (EntryG -> EntryG) -> ST s ()
gMod g i f = do
  m <- gGet g i
  case m of
    Nothing -> pure ()
    Just e -> gPut g i (f e)

pushUpL :: Graph s -> Int -> Int -> ST s ()
pushUpL g i child = gMod g i (\e -> e { egUpL = child : egUpL e })

upLsOf :: EntryG -> [Int]
upLsOf = reverse . egUpL

gSize :: Graph s -> ST s Int
gSize g = readSTRef (gNext g)

-- y 向量的序

-- 序按 (长度, 从高维到低维的字典序) 定义，与 C++ 的 vertical 比较一致。
verticalCompare :: [Int] -> [Int] -> Int
verticalCompare a b
  | length a > length b = 1
  | length a < length b = -1
  | otherwise = cmpRev (reverse a) (reverse b)
 where
  cmpRev [] [] = 0
  cmpRev (x : xs) (y : ys)
    | x > y = 1
    | x < y = -1
    | otherwise = cmpRev xs ys

-- 第 d 维自增，低于 d 的维清零；d 之后的维保持不变，不截断。
verticalIncrease :: [Int] -> Int -> [Int]
verticalIncrease y d0
  | d0 < 0 = y
  | otherwise =
      let d = d0
          c0 = if d < length y then y else y ++ replicate (d + 1 - length y) 0
          cur = c0 !! d
          newV = if cur == 0 then 1 else cur + 1
          c1 = replaceAt d newV c0
       in [ if i < d then 0 else c1 !! i | i <- [0 .. length c1 - 1] ]
  where
    replaceAt i v xs = take i xs ++ [v] ++ drop (i + 1) xs

-- 返回最高的不同维号；长度不同视为在较短一侧已出现差异。完全相同返回 -1。
dimensionDifference :: [Int] -> [Int] -> Int
dimensionDifference c1 c2 = go (max (length c1) (length c2) - 1)
 where
  v c d = if d < length c then c !! d else 0
  has c d = d < length c
  go d
    | d < 0 = -1
    | has c1 d /= has c2 d = d
    | has c1 d && has c2 d && v c1 d /= v c2 d = d
    | otherwise = go (d - 1)
