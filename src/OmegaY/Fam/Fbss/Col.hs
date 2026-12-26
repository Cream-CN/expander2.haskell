-- | FBSS · Zω 序数序列 13 —— 列层（原 JS 的数组/列内核）
--
-- 署名：满世界的百花香
--
-- 列有两种写法：数字是“高度”简写，数组是显式的嵌套列。这一层只做列与列序列的
-- 组合、比较、剪切与回填，不涉及证明准入，也不涉及序数语义。函数名与
-- FBSS-Zomega-v13.js 中的同名函数一一对应。
module OmegaY.Fam.Fbss.Col
  ( Col (..)
  , encodeCol
  , cmpN
  , listCmp
  , wordCmp
  , colsCmp
  , tower
  , stair
  , starter
  , addPow
  , parentRows
  , rebuild
  , Cut (..)
  , cutColumns
  , copyColumns
  , omegaCell
  , projectHead
  , NatTable (..)
  , nativeTable
  , nativeColumns
  , expandedSlots
  , lowcol
  ) where

import Data.List (intercalate)

-- | 一列：数字（高度简写）或嵌套列。
--
-- 外部记法里 @()@ 是零、@(0)@ 是一；raw 之后的列表元素既可以是被压平成数字的
-- 高度，也可以是真正的嵌套列（如 @(0,1)@ 表示 ω）。
data Col
  = CNat !Integer
  | CArr ![Col]
  deriving (Eq)

instance Show Col where
  show = encodeCol

-- | encode：数字按十进制，数组按括号、逗号。
encodeCol :: Col -> String
encodeCol (CNat n) = show n
encodeCol (CArr xs) = "(" ++ intercalate "," (map encodeCol xs) ++ ")"

cmpN :: Integer -> Integer -> Ordering
cmpN = compare

-- | 先逐项比较，再按长度比较（对应 JS 的 listCmp / cmpN）。
listCmp :: (a -> a -> Ordering) -> [a] -> [a] -> Ordering
listCmp f = go
 where
  go [] [] = EQ
  go [] (_ : _) = LT
  go (_ : _) [] = GT
  go (x : xs) (y : ys) = case f x y of
    EQ -> go xs ys
    o -> o

-- | 高度向量（word）的字典序比较。
wordCmp :: [Integer] -> [Integer] -> Ordering
wordCmp = listCmp compare

-- | 列序列（cols）的字典序比较。
colsCmp :: [[Integer]] -> [[Integer]] -> Ordering
colsCmp = listCmp wordCmp

-- | tower j = [0,1,…,j]，长度 j+1。
tower :: Integer -> [Integer]
tower j = [0 .. j]

-- | stair j = [] : [tower 1, …, tower j]。
stair :: Integer -> [[Integer]]
stair j = [] : [tower i | i <- [1 .. j]]

-- | 真实阶梯前缀的长度（返回 d，JS 里是 j-1）。
starter :: [[Integer]] -> Int
starter v = go 1
 where
  n = length v
  go j
    | j < n && v !! j == tower (fromIntegral j) = go (j + 1)
    | otherwise = j - 1

-- | addPow a b：在 a 的段落边界插入 0 与 b+1。
addPow :: [Integer] -> [Integer] -> [Integer]
addPow a b = go 0
 where
  ex = map (+ 1) b
  n = length a
  seg j = if j < n && a !! j /= 0 then seg (j + 1) else j
  go i
    | i >= n = a ++ [0] ++ ex
    | otherwise =
        let j = seg (i + 1)
            mid = [a !! k | k <- [i + 1 .. j - 1]]
         in if wordCmp mid ex == LT then take i a ++ [0] ++ ex else go j

-- | 父行。返回值是每一行每一列的父列下标（-1 表示没有）。
parentRows :: [[Integer]] -> [[Int]]
parentRows v0 = go v0 [] []
 where
  go row prev acc
    | not (any (not . null) row) = reverse acc
    | length acc >= 256 = error "父行超过计算保护"
    | otherwise = go (map descend row) p (p : acc)
   where
    p = [parentOf i x | (i, x) <- zip [0 ..] row]
    parentOf i x
      | i >= length row = -1
      | otherwise = seek (if null prev then i - 1 else prev !! i)
     where
      seek j
        | j < 0 = if null x then -1 else error "非零列没有严格较小的父"
        | wordCmp (row !! j) x /= LT = seek (if null prev then j - 1 else prev !! j)
        | otherwise = j
  descend w
    | null w = []
    | otherwise = map (subtract 1) (drop (lastZeroIndex w + 1) w)
  lastZeroIndex w = case [i | (i, x) <- zip [0 ..] w, x == 0] of
    [] -> -1
    xs -> last xs

maxColLen :: Int
maxColLen = 10000

-- | 由父行 p 与宽度 n 回填列。
rebuild :: [[Int]] -> Int -> [[Integer]]
rebuild p n = go (reverse p) (replicate n [])
 where
  go [] upper = upper
  go (r : rs) upper = go rs (buildRow r upper)
  buildRow r upper = fill 0 [] 0
   where
    fill i row used
      | i >= n = row
      | otherwise =
          let j = if i < length r then r !! i else -1
           in if j >= length row
                then error "父行索引越界"
                else
                  let w = if j < 0 then [] else addPow (row !! j) (upper !! i)
                      used' = used + length w
                   in if used' > maxColLen * 10
                        then error "回填字长超过计算保护"
                        else fill (i + 1) (row ++ [w]) used'

-- | cut 的结果。
data Cut = Cut
  { cutCols :: [[Integer]]
  , cutEnd :: Int
  , cutP :: [[Int]]
  , cutH :: Int
  , cutB :: Int
  }
  deriving (Show)

-- | 剪切：找末列的严格父，并给出坏部（JS 的 cut）。
cutColumns :: [[Integer]] -> Cut
cutColumns v = Cut v end p h b
 where
  end = length v - 1
  p = parentRows v
  h = seek (length p - 1)
  seek i
    | i >= 0 && i < length p && (p !! i !! end) < 0 = seek (i - 1)
    | otherwise = i
  b = if h < 0 then end else p !! h !! end

-- | 复制：按 cut 的父行把末列复制 n 份并回填（JS 的 copy）。
copyColumns :: Cut -> Int -> [[Integer]]
copyColumns (Cut v end p h b) n
  | h < 0 || n <= 0 = take (max 0 end) v
  | otherwise =
      if len > maxColLen
        then error "复制结果超过列数保护"
        else rebuild q len
 where
  w = end - b
  len = end + n * w
  q =
    [ take end a ++ concat [blockOf r a k | k <- [0 .. n - 1]]
    | (r, a) <- zip [0 ..] p
    ]
  blockOf r a k =
    (if lastv >= b then lastv + k * w else lastv)
      : [ if a !! j >= b then a !! j + (k + 1) * w else a !! j
        | j <- [b + 1 .. end - 1]
        ]
   where
    lastv = if r < h then a !! end else a !! b

-- | 以 ω 起步的加数格子：[0,1]。
omegaCell :: Col -> Bool
omegaCell (CArr [CNat 0, CNat 1]) = True
omegaCell _ = False

-- | 头部投影：删去结构列 1；缺结构列时报错。
projectHead :: [Col] -> [Col]
projectHead t = go 0 []
 where
  n = length t
  go i acc
    | i >= n = reverse acc
    | t !! i == CNat 0 && i + 1 < n && omegaCell (t !! (i + 1)) =
        error "以 ω 起步的加数须写 0,1,ω；缺少结构列 1"
    | i > 0 && t !! (i - 1) == CNat 0 && t !! i == CNat 1
        && i + 1 < n && omegaCell (t !! (i + 1)) = go (i + 1) acc
    | otherwise = go (i + 1) (t !! i : acc)

-- | nativeTable：物理列 → 内核列，插入结构列 1。
data NatTable = NatTable
  { ntColumns :: [Col]
  , ntSlots :: [Col]
  , ntProtectedAt :: [Int]
  , ntIndices :: [Int]
  }
  deriving (Show)

nativeTable :: [Col] -> NatTable
nativeTable a = go 0 [] [] []
 where
  n = length a
  go i slots prot idx
    | i >= n =
        NatTable
          { ntColumns = map deep slots
          , ntSlots = slots
          , ntProtectedAt = prot
          , ntIndices = idx
          }
    | i > 0 && a !! (i - 1) == CNat 0 && omegaCell (a !! i) =
        go (i + 1) (slots ++ [CNat 1, a !! i]) (prot ++ [length slots]) (idx ++ [length slots])
    | otherwise = go (i + 1) (slots ++ [a !! i]) prot (idx ++ [length slots])
  deep c@(CArr xs) = CArr (map step xs)
   where
    step e@(CArr _) = deep e
    step e = e
  deep c = c

-- | 外部列（native 之后的 columns）。
nativeColumns :: [Col] -> [Col]
nativeColumns = ntColumns . nativeTable

-- | 物理列与内核列的对应（nativeTable.slots）。
expandedSlots :: [Col] -> [Col]
expandedSlots = ntSlots . nativeTable

-- | 全零的列压成高度，否则保留数字。
lowcol :: [Integer] -> Col
lowcol w = if all (== 0) w then CNat (fromIntegral (length w)) else CArr (map CNat w)
