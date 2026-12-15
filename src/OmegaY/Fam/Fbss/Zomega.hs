-- | FBSS · Zω 序数序列 13 —— 主层（列词项内核、显示、解析）
--
-- 署名：满世界的百花香
--
-- 逐函数对应 FBSS-Zomega-v13.js 的 @makeBridge@（低段）与 @makeOrdinalGloss@。
-- 高段（Z_k 阶梯）与依赖回填留在同一模块的后续小节，函数签名已按原样留好。
{-# LANGUAGE ScopedTypeVariables #-}

module OmegaY.Fam.Fbss.Zomega
  ( Term (..)
  , Block (..)
  , Sig (..)
  , Raw (..)
  , Kind (..)
  , tZero
  , tOne
  , tW
  , tE
  , tS
  , tQ
  , tLimit
  , mkLow
  , mkNat
  , mkPack
  , cmpTerm
  , bodyCmp
  , smallT
  , kindT
  , wordOfT
  , sumT
  , rawT
  , rawCol
  , encodeRaw
  , nativeCol
  , labelT
  , glossT
  , valueT
  , lineT
  , decodeRaw
  , parseText
  , cutRowB
  , firstOverT
  , directCalcT
  , calcT
  , stepT
  , stageT
  , wholeT
  , milestoneRaw
  , parseGlossRaw
  , scalarRaw
  , fieldsOf
  , cleanText
  , annotatedT
  , ingestText
  , isLimitT
  , arityT
  , compareT
  , expandT
  , regularT
  , peakT
  , rankT
  , recoverT
  , nextSigT
  , sigCmpT
  , lightT
  , actualT
  , convertedT
  , wideT
  , mixedT
  , isGeneratedW
  , deriveDep
  ) where

import Control.Exception (SomeException, evaluate, try)
import Data.Char (isDigit, isSpace, toLower)
import Data.List (intercalate)
import Data.Maybe (isJust, isNothing, mapMaybe)
import System.IO.Unsafe (unsafePerformIO)

import OmegaY.Fam.Fbss.Admission (AdmState, activeState, advance, startState)
import OmegaY.Fam.Fbss.Col
import OmegaY.Fam.Fbss.Hco
  ( EncVal (..)
  , Ord'
  , P (..)
  , cmpOrd
  , decO
  , eCol
  , encO
  , exprO
  , fmtOrd
  , jCol
  , milestones
  , normalizeAliases
  , phiP
  , shortTower
  , staircaseName
  , ucols
  , unitP
  , wCol
  , zeroP
  )

-- ---------------------------------------------------------------------------
-- 词项
-- ---------------------------------------------------------------------------

-- | 一个块：列项序列；@bProduced@ 对应 JS 的 @produced@ 标记（内部展开生成的块）。
data Block = Block
  { bTerms :: ![Term]
  , bProduced :: !Bool
  }

-- | 惰性签名（JS 的 @sig@）。@sgLazy@ 为 True 时表示“宽”代理尚未落实。
data Sig = Sig
  { sgK :: !Integer
  , sgP :: ![Integer]
  , sgPaired :: !Bool
  , sgHalf :: !Bool
  , sgLazy :: !Bool
  }

-- | 词项：块序列 + 尾部高度向量列。
data Term = Term
  { tTerms :: ![Block]
  , tTail :: ![[Integer]]
  , tTop :: !Bool
  }

instance Eq Term where
  x == y = tTop x == tTop y && tTail x == tTail y && blocksEq (tTerms x) (tTerms y)
   where
    blocksEq [] [] = True
    blocksEq (a : as) (b : bs) = bTerms a == bTerms b && blocksEq as bs
    blocksEq _ _ = False

instance Show Term where
  show = labelT

-- | 原始列记法的三种形态。
data Raw = RNum !Integer | RArr [Col] | RTop
  deriving (Eq, Show)

-- | 零、后继、极限（顶并入极限）。
data Kind = KZero | KSucc | KLimit deriving (Eq, Show)

mkBlk :: [Term] -> Block
mkBlk ts = Block ts False

mkLow :: [[Integer]] -> Term
mkLow tail' = Term [] tail' False

mkNat :: Integer -> Term
mkNat n = mkLow (replicate (fromIntegral n) [])

mkPack :: [Term] -> Term
mkPack b = Term [mkBlk b] [] False

tZero :: Term
tZero = mkLow []

tOne :: Term
tOne = mkNat 1

tW :: Term
tW = mkLow [[], [0]]

tE :: Term
tE = mkLow [[], [0, 1]]

tS :: Term
tS = mkPack [tZero, tW, tE]

tQ :: Term
tQ = mkPack [tZero, tW, tE, tS]

tLimit :: Term
tLimit = Term [] [] True

-- ---------------------------------------------------------------------------
-- 比较与聚合
-- ---------------------------------------------------------------------------

bodyCmp :: Block -> Block -> Ordering
bodyCmp a b = if bTerms a == bTerms b then EQ else listCmp cmpTerm (bTerms a) (bTerms b)

cmpTerm :: Term -> Term -> Ordering
cmpTerm x y
  | x == y = EQ
  | tTop x || tTop y = compare (tTop x) (tTop y)
  | otherwise =
      case listCmp bodyCmp (tTerms x) (tTerms y) of
        EQ -> colsCmp (tTail x) (tTail y)
        o -> o

-- | small：无块且尾列全空时返回列数，否则 Nothing（JS 的 -1）。
smallT :: Term -> Maybe Int
smallT x
  | tTop x || not (null (tTerms x)) = Nothing
  | all null (tTail x) = Just (length (tTail x))
  | otherwise = Nothing

kindT :: Term -> Kind
kindT x
  | tTop x = KLimit
  | null (tTerms x) && null (tTail x) = KZero
  | not (null (tTail x)) && null (last (tTail x)) = KSucc
  | otherwise = KLimit

-- | word：块内元素摊平，尾列压成低项。
wordOfT :: Term -> [Term]
wordOfT x = concatMap bTerms (tTerms x) ++ map lowVal (tTail x)
 where
  lowVal w = mkLow (map (\c -> replicate (fromIntegral c) 0) w)

-- | 和（JS 的 @sum@）。
sumT :: Term -> Term -> Term
sumT x y
  | tTop x || tTop y = error "顶元不作加法"
  | not (null (tTerms y)) =
      Term (take i (tTerms x) ++ tTerms y) (tTail y) False
  | null (tTail y) = x
  | otherwise = Term (tTerms x) (take i (tTail x) ++ tTail y) False
 where
  i
    | not (null (tTerms y)) = seekB (length (tTerms x))
    | otherwise = seekT (length (tTail x))
  seekB k
    | k > 0 && bodyCmp (tTerms x !! (k - 1)) (head (tTerms y)) == LT = seekB (k - 1)
    | otherwise = k
  seekT k
    | k <= 0 = 0
    | otherwise =
        let t = back (k - 1)
         in if colsCmp [tTail x !! q | q <- [t .. k - 1]] r /= LT then k else seekT t
  back t
    | t > 0 && not (null (tTail x !! t)) = back (t - 1)
    | otherwise = t
  j = seekJ 1
  seekJ k
    | k < length (tTail y) && not (null (tTail y !! k)) = seekJ (k + 1)
    | otherwise = k
  r = take j (tTail y)

-- ---------------------------------------------------------------------------
-- raw：词项 -> 原始列
-- ---------------------------------------------------------------------------

lowColOf :: [Integer] -> Col
lowColOf w = if all (== 0) w then CNat (fromIntegral (length w)) else CArr (map CNat w)

rawCol :: Term -> Col
rawCol t = case rawT t of
  RNum n -> CNat n
  RArr cs -> CArr cs
  RTop -> error "顶元没有原始列"

rawT :: Term -> Raw
rawT x
  | tTop x = RTop
  | Just z <- smallT x = RNum (fromIntegral z)
  | otherwise =
      let cs = concatMap (map rawCol . bTerms) (tTerms x) ++ map lowColOf (tTail x)
       in if null cs || head cs /= CNat 0
            then error "非空标准序列必须以 0 开始"
            else RArr cs

-- | decode：原始列 -> 词项。
decodeRaw :: Raw -> Term
decodeRaw RTop = tLimit
decodeRaw (RNum n) = mkNat n
decodeRaw (RArr as0)
  | null as0 = tZero
  | all isZeroCol as0 = mkNat (fromIntegral (length as0))
  | v !! 0 /= CNat 0 = error "非空标准序列必须以 0 开始；()=0、(0)=1"
  | otherwise = Term ts (decodeK (drop i1 v)) False
 where
  n = length as0
  v = map collapse as0
  isZeroCol (CNat 0) = True
  isZeroCol (CArr xs) = all isZeroCol xs
  isZeroCol _ = False
  collapse c@(CArr xs) | all isZeroCol xs = CNat (fromIntegral (length xs))
  collapse c = c
  start i =
    i + 2 < n
      && v !! (i + 1) == CArr [CNat 0, CNat 1]
      && v !! (i + 2) == CArr [CNat 0, CArr [CNat 0, CNat 1]]
  (ts, i1) = go 0 []
  go i acc
    | i < n && v !! i == CNat 0 && start i =
        let j = bump (i + 3)
            b = [decodeRaw (colRaw (v !! h)) | h <- [i .. j - 1]]
            blk = mkBlk b
         in if not (decideB b)
              then error "主块不在指定的生成域内"
              else case acc of
                [] -> go j (acc ++ [blk])
                _ | bodyCmp (last acc) blk == LT -> error "高主块须按非增次序"
                  | otherwise -> go j (acc ++ [blk])
    | otherwise = (acc, i)
  bump j = if j < n && v !! j /= CNat 0 then bump (j + 1) else j
  colRaw (CNat k) = RNum k
  colRaw (CArr xs) = RArr xs

decideB :: [Term] -> Bool
decideB b
  | length b < 3 = False
  | smallT (head b) /= Just 0 = False
  | cmpTerm (b !! 1) tW /= EQ = False
  | cmpTerm (b !! 2) tE /= EQ = False
  | any (\x -> tTop x || smallT x == Just 0) (drop 1 b) = False
  | length b == 3 = True
  | otherwise = isJust (classifyBlk False b)

decodeK :: [Col] -> [[Integer]]
decodeK v
  | null v = []
  | head v /= CNat 0 = error "低段第一列应为 0"
  | not (isGeneratedW w) = error "不在真实低阶梯的生成域内"
  | otherwise = w
 where
  w = map colToWord v
  colToWord (CNat c) = replicate (fromIntegral c) 0
  colToWord (CArr xs)
    | all isNat xs && not (null ns) && head ns == 0 && and (zipWith (\a b -> b <= a + 1) ns (drop 1 ns)) = ns
    | otherwise = error "低阶列必须是以 0 开始、每步至多加 1 的自然数序列；不会自动增删前导列。"
   where
    ns = map natOf xs
  natOf (CNat k) = k
  natOf _ = 0
  isNat (CNat _) = True
  isNat _ = False

-- | isGenerated：低段生成域判定。
isGeneratedW :: [[Integer]] -> Bool
isGeneratedW v
  | null v = True
  | not (null (head v)) = False
  | and (zipWith (\w i -> length w == i && all (== 0) w) v [0 ..]) = True
  | otherwise = if tryBool (maybe False id roundTrip) then True else search
 where
  cutoffW = [[], [0, 1], [0, 1, 0, 1], [0, 1, 0, 1, 0]]
  roundTrip
    | colsCmp v cutoffW == LT =
        let z = map (\w -> if all (== 0) w then Left (length w) else Right w) v
            mz :: Either Integer [[Integer]]
            mz = if all (== Left 0) z then Left 0 else Right [either (\k -> replicate k 0) id e | e <- z]
         in Just $ case mz of
              Left k -> encOf (decNum k) == RNum k
              Right ws -> encOf (decCols (map toColOf ws)) == RArr (map toColOf ws)
    | otherwise = Nothing
  toColOf w = if all (== 0) w then CNat (fromIntegral (length w)) else CArr (map CNat w)
  search =
    let d0 = starter v
        j = d0 + 1
     in j == length v || searchGen v d0 j

tryPure :: forall a. a -> Maybe a
tryPure x = unsafePerformIO $ do
  r <- try (evaluate x) :: IO (Either SomeException a)
  pure (either (const Nothing) Just r)

-- | 把可能抛异常的布尔判定安全地算成 False。
tryBool :: Bool -> Bool
tryBool x = unsafePerformIO $ do
  r <- try (evaluate x) :: IO (Either SomeException Bool)
  pure (either (const False) id r)

-- | 生成域搜索（JS isGenerated 的 search 循环）。
searchGen :: [[Integer]] -> Int -> Int -> Bool
searchGen v d j0 = loop u0 j0 fuelMax
 where
  n = length v
  u0 = tower (fromIntegral j0)
  ps = parentRows v
  levels = take (max 1 (length ps)) (iterate (map upper) v)
  upper w = case [i | (i, x) <- zip [0 ..] w, x == 0] of
    [] -> []
    is -> map (subtract 1) (drop (last is + 1) w)
  addr r c
    | r >= 0 && r < length ps && c >= 0 && c < length (ps !! r) = ps !! r !! c
    | otherwise = -1
  at r c
    | r >= 0 && r < length levels && c >= 0 && c < length (levels !! r) = levels !! r !! c
    | otherwise = []
  fuelMax = 400000 :: Int
  outOfFuel = error "资源：本次计算超出运算预算，未把该项判为叶或非法"
  loop u j f
    | f <= 0 = outOfFuel
    | otherwise = case wordCmp u (v !! j) of
    EQ -> j + 1 == n
    LT -> False
    GT ->
      let (pp, b) = parents u (j - 1) []
       in if null pp
            then False
            else
              let h = length pp - 1
                  w = j - b
                  rows = max h (length ps)
                  build dd k =
                    let aSel r =
                          let a0 = if dd /= 0 then addr r (b + dd) else if r < h then pp !! r else addr r b
                           in if a0 >= b then a0 + (k + if dd /= 0 then 1 else 0) * w else a0
                     in foldl
                          (\acc r ->
                             let a1 = aSel r
                              in if a1 < 0
                                   then []
                                   else let x = addPow (at r a1) acc
                                         in if length x > 1000000 then error "资源：判定时列词过长" else x)
                          []
                          [rows - 1, rows - 2 .. 0]
                  step i f
                    | f <= 0 = outOfFuel
                    | i >= n = True
                    | otherwise =
                        let dd = (i - j) `mod` w
                            k = (i - j - dd) `div` w
                            x = build dd k
                         in case wordCmp x (v !! i) of
                              LT -> False
                              GT -> loop x i (f - 1)
                              EQ -> step (i + 1) (f - 1)
               in w > 0 && step j fuelMax
  parents z b acc
    | null z = (reverse acc, b)
    | otherwise =
        let r = length acc
            _ = if r < 256 then () else error "资源：判定父行超过保护"
            (b', ok) = desc z r b
         in if not ok then ([], b) else parents (upper z) b' (b' : acc)
  desc z r b1
    | b1 < 0 = (b1, False)
    | wordCmp (at r b1) z /= LT = desc z r (if r > 0 then addr (r - 1) b1 else b1 - 1)
    | otherwise = (b1, True)

-- ---------------------------------------------------------------------------
-- 显示
-- ---------------------------------------------------------------------------

-- | native：插入结构列 1（递归到每一列）。
nativeCol :: Col -> Col
nativeCol (CNat n) = CNat n
nativeCol (CArr xs) = CArr (go Nothing xs)
 where
  go _ [] = []
  go prev (c : cs) = case (prev, c) of
    (Just (CNat 0), c') | omegaCell c' -> CNat 1 : nativeCol c' : go (Just c') cs
    _ -> nativeCol c : go (Just c) cs

nativeRaw :: Raw -> Raw
nativeRaw (RNum n) = RNum n
nativeRaw RTop = RTop
nativeRaw (RArr cs) = RArr (map nativeCol (slotsOf cs))

encodeRaw :: Raw -> String
encodeRaw (RNum n) = show n
encodeRaw RTop = "limit"
encodeRaw (RArr cs) = encodeCol (CArr cs)

labelT :: Term -> String
labelT x = case rawT x of
  RNum 0 -> "()"
  RNum 1 -> "(0)"
  r -> encodeRaw (nativeRaw r)

-- | 一列的原生槽（浅层）：插入结构列 1。
slotsOf :: [Col] -> [Col]
slotsOf = go Nothing
 where
  go _ [] = []
  go prev (c : cs) = case (prev, c) of
    (Just (CNat 0), c') | omegaCell c' -> CNat 1 : c' : go (Just c') cs
    _ -> c : go (Just c) cs

decCols :: [Col] -> Ord'
decCols cs = decO (EncCols cs)

encOf :: Ord' -> Raw
encOf o = case encO o of
  EncNum n -> RNum n
  EncCols cs -> RArr cs

decNum :: Integer -> Ord'
decNum k = decO (EncNum k)

cutoffW :: [[Integer]]
cutoffW = [[], [0, 1], [0, 1, 0, 1], [0, 1, 0, 1, 0]]

-- | column：一列的名字。
columnOf :: Col -> String
columnOf (CNat n) = show n
columnOf c@(CArr xs)
  | xs == [CNat 0, CNat 1] = "ω"
  | xs == [CNat 0, CArr [CNat 0, CNat 1]] = "ε₀"
  | xs == [CNat 0, wCol, eCol] = "SHO"
  | Just ns <- allNat xs =
      let tw = shortTower ns
       in if not (null tw) then tw else fmtOrd (decCols xs)
  | not (null (staircaseName xs)) = staircaseName xs
  | length xs > 1 && head xs == CNat 0 && all simple (drop 1 xs) =
      let words' = [if i == 0 then [] else toWord (xs !! i) | i <- [0 .. length xs - 1]]
       in if colsCmp words' cutoffW == LT
            then fmtOrd (decCols xs)
            else "(" ++ intercalate "," (map columnOf (slotsOf xs)) ++ ")"
  | otherwise = "(" ++ intercalate "," (map columnOf (slotsOf xs)) ++ ")"
 where
  allNat ys = if all isNat ys then Just [k | CNat k <- ys] else Nothing
  isNat (CNat _) = True
  isNat _ = False
  simple (CNat _) = True
  simple (CArr ys) = all isNat ys
  toWord (CNat k) = replicate (fromIntegral k) 0
  toWord (CArr ys) = [k | CNat k <- ys]

-- | hco.show：@[列,列,…]@。
hcoShow :: Term -> String
hcoShow x = case rawT x of
  RNum n -> "[" ++ show n ++ "]"
  RTop -> "[limit]"
  RArr cs -> "[" ++ intercalate "," (map columnOf (slotsOf cs)) ++ "]"

glossT :: Term -> String
glossT x = case rawT x of
  RNum 0 -> "[0]"
  RNum 1 -> "[1]"
  RNum n -> show n
  _ -> hcoShow x

wholeT :: Term -> String
wholeT x = case rawT x of
  RNum n -> show n
  RTop -> "[limit]"
  RArr cs
    | cs == [CNat 0, wCol, eCol] -> "[SHO]"
    | null (tTerms x) && colsCmp (tTail x) cutoffW == LT -> "[" ++ lowName cs ++ "]"
    | null (tTerms x) && not (null (staircaseName cs)) -> "[" ++ staircaseName cs ++ "]"
    | otherwise -> "[" ++ intercalate "," (map columnOf (slotsOf cs)) ++ "]"
 where
  lowName ys = case [k | CNat k <- ys] of
    ns | length ns == length ys && not (null (shortTower ns)) -> shortTower ns
    _ -> fmtOrd (decCols ys)

valueT :: Term -> String
valueT x = case rawT x of
  RTop -> "HCO"
  r
    | r == RArr ucols -> "HCO"
    | otherwise ->
        let w = wholeT x
         in if not (null w) && head w == '[' && ',' `notElem` w then init (tail w) else labelT x

lineT :: Term -> String
lineT x =
  let r = labelT x
      s = glossT x
   in if not (null s) && head s == '[' && s /= r then r ++ " " ++ s else r

-- ---------------------------------------------------------------------------
-- 展开内核（低段）
-- ---------------------------------------------------------------------------

cutRowB :: Block -> (Int, Term, Term, [Term])
cutRowB b0 = (r, bs !! r, y, take (len - 1 - r) (drop (r + 1) bs))
 where
  bs = bTerms b0
  len = length bs
  y = last bs
  r = seek (len - 2)
  seek i
    | i >= 0 && cmpTerm (bs !! i) y /= LT = seek (i - 1)
    | otherwise = i

firstOverT :: Term -> Term -> (Int, Term, Bool)
firstOverT y x
  | cmpTerm x y /= LT || kindT y /= KLimit = error "非极限列或目标越出"
  | otherwise = go 0 (stepT y 0)
 where
  go i t =
    if cmpTerm t x /= GT
      then go (i + 1) (stepT y (i + 1))
      else (i, t, cmpTerm t x == EQ)

-- | 直接展开（对应 @directCalc@）。返回（结果，规则名）。
directCalcT :: Block -> Int -> (Term, String)
directCalcT b n
  | n == 0 = (mkPack a, "剪末列")
  | Just d <- deriveDep b n Nothing = (d, "依赖回填")
  | length a + n * (length vs + 1) > 100000 = error "资源：单次复制列数"
  | otherwise = case kindT y of
      KSucc
        | smallT z == Just 0 ->
            if r /= 0
              then error "复制整块的父列必须为首零"
              else (Term (replicate (n + 1) (mkBlk a)) [] False, "末 1 回到当前块的 0：整块重复")
        | otherwise -> (mkPack (a ++ concat [z : vs | _ <- [1 .. n]]), "后继列降一，原样复制坏部")
      _ ->
        let (i, t, hit) = firstOverT y x
         in ( mkPack (a ++ [t] ++ vs ++ concat [stepT y (i + j) : vs | j <- [1 .. n - 1]])
            , if hit then "父在末列基本列中命中，沿后段逐次复制" else "取首次严格越过父的项，沿后段逐次复制"
            )
 where
  (r, x, y, vs) = cutRowB b
  a = init (bTerms b)
  z = stepT y 0

-- | calc：展开一步。返回（结果，是否内部生成，规则名）。
calcT :: Term -> Int -> (Term, Bool, String)
calcT x n
  | n < 0 = error "下标需为自然数"
  | tTop x =
      ( case n of
          0 -> tZero
          1 -> tOne
          2 -> tW
          3 -> tE
          _ -> stageT (fromIntegral (n - 2))
      , False
      , "顶层共尾带"
      )
  | not (null (tTail x)) =
      if null (last (tTail x))
        then (Term (tTerms x) (init (tTail x)) False, False, "末 0 无更小父，删去一列")
        else
          let g = cutColumns (tTail x)
           in (Term (tTerms x) (copyColumns g n) False, False, "低阶父行剪切、复制、回填")
  | null (tTerms x) = (x, False, "零")
  | length (bTerms b) == 3 =
      if n * n > 300000
        then error "资源：展开 SHO 的阶梯长度"
        else ( if n /= 0 then mkLow (stair (fromIntegral n)) else tW
             , False
             , "完整低阶梯"
             )
  | otherwise = calcHighB b n
 where
  b = last (tTerms x)

stepT :: Term -> Int -> Term
stepT x n =
  let y = fst3 (calcT x n)
   in if kindT x == KZero || cmpTerm y x == LT
        then y
        else error "基本列未严格下降"

fst3 :: (a, b, c) -> a
fst3 (a, _, _) = a

stageT :: Integer -> Term
stageT k
  | k == 2 = tS
  | k <= 1612 = stageK k
  | otherwise = error "资源：本次要展开的所有嵌套级数超过显示预算"

-- ---------------------------------------------------------------------------
-- 解析
-- ---------------------------------------------------------------------------

-- | 预处理：去首尾空白，把“数字 . 数字”读成逗号。
cleanText :: String -> String
cleanText s = trim (fixDots s)
 where
  trim = dropWhile isSpace . reverse . dropWhile isSpace . reverse
  fixDots str = go str []
   where
    go [] acc = reverse acc
    go ('.' : rest) acc
      | Just _ <- lastDigit acc
      , Just _ <- nextDigit rest = go (dropWhile isSpace rest) (',' : dropSpaces acc)
    go (c : rest) acc = go rest (c : acc)
    lastDigit ac = case dropWhile isSpace (reverse ac) of
      (c : _) | isDigit c -> Just c
      _ -> Nothing
    dropSpaces ac = dropWhile isSpace (reverse (dropWhile isSpace (reverse ac)))
    nextDigit rs = case dropWhile isSpace rs of
      (c : _) | isDigit c -> Just c
      _ -> Nothing

-- | parse：显式记法 -> 词项。
parseText :: String -> Term
parseText s0 = decodeRaw (suffix a i1)
 where
  src = cleanText s0
  n = length src
  (a, i1) = readP 0
  ws i = if i < n && isSpace (src !! i) then ws (i + 1) else i
  ch i = if i < n then Just (src !! i) else Nothing
  ciPref p i = map toLower (take (length p) (drop i src)) == map toLower p && i + length p <= n

  readP i0 = go (ws i0)
   where
    go i
      | ch i == Just '(' =
          let (items, i1') = itemsAt (i + 1)
           in if all (== RNum 0) items
                then (RNum (fromIntegral (length items)), i1')
                else (RArr (projectHead (map toCol items)), i1')
      | otherwise = case tokAt i of
          Just (a', i1') -> (a', i1')
          Nothing -> error "预期序数列"

  itemsAt i0 = case ws i0 of
    i | ch i == Just ')' -> ([], i + 1)
    i -> go i []
     where
      go j acc =
        let (a', j1) = readP j
            j2 = ws j1
         in case ch j2 of
              Just ',' -> go (j2 + 1) (acc ++ [a'])
              Just ')' -> (acc ++ [a'], j2 + 1)
              _ -> error "缺少右括号"

  tokAt i
    | ciPref "limit" i = Just (RTop, i + 5)
    | ciPref "zω" i = Just (RTop, i + 2)
    | ciPref "zw" i = Just (RTop, i + 2)
    | Just (k, i1') <- zDigits i = Just (rawT (stageT k), i1')
    | ciPref "sho" i = Just (rawT tS, i + 3)
    | ciPref "ε0" i = Just (rawT tE, i + 2)
    | ciPref "e0" i = Just (rawT tE, i + 2)
    | take 2 (drop i src) == "ε₀" = Just (rawT tE, i + 2)
    | ciPref "ω" i || ciPref "w" i = Just (rawT tW, i + 1)
    | ciPref "q" i = Just (rawT tQ, i + 1)
    | ch i == Just '0' = Just (RNum 0, i + 1)
    | Just (k, i1') <- digitsAt i = Just (RNum k, i1')
    | otherwise = Nothing

  zDigits i
    | Just c <- ch i, c == 'z' || c == 'Z' =
        let ds = takeWhile isDigit (drop (i + 1) src)
         in if null ds then Nothing else Just (read ds, i + 1 + length ds)
    | otherwise = Nothing

  digitsAt i
    | Just c <- ch i, c >= '1' && c <= '9' =
        let ds = takeWhile isDigit (drop i src)
         in Just (read ds, i + length ds)
    | otherwise = Nothing

  suffix a0 i
    | i < n && src !! i == '[' = case bracketAt (i + 1) of
        Just (k, i1') -> suffix (rawT (stepT (decodeRaw a0) (fromIntegral k))) (ws i1')
        Nothing -> a0
    | otherwise = a0

  bracketAt j =
    let ds = takeWhile isDigit (drop j src)
        j1 = j + length ds
     in if not (null ds) && ch j1 == Just ']' then Just (read ds, j1 + 1) else Nothing

  toCol (RNum k) = CNat k
  toCol (RArr cs) = CArr cs
  toCol RTop = error "顶元不能作列"

-- ---------------------------------------------------------------------------
-- 注读
-- ---------------------------------------------------------------------------

-- | 幂塔简写 / 里程碑 -> raw。
milestoneRaw :: String -> Maybe Raw
milestoneRaw s = case lookup (map toLower s) (zip (map (map toLower) milestones) [0 :: Int ..]) of
  Just k | k >= 2 -> Just (rawT (mkLow (stair (fromIntegral k))))
  _ -> Nothing

-- | scalar：单个注读字。
scalarRaw :: String -> Raw
scalarRaw s
  | Just k <- arrowTower s = rawT (mkLow (stair (fromIntegral k)))
  | map toLower s == "hco" = RArr ucols
  | Just r <- milestoneRaw s = r
  | map toLower s == "sho" = RArr [CNat 0, wCol, eCol]
  | otherwise = case zStage s of
      Just t -> rawT t
      Nothing -> encOf (exprO s)
 where
  arrowTower str = case str of
    ('ω' : '↑' : '↑' : ds) | not (null ds) && all isDigit ds -> Just (read ds)
    ('w' : '↑' : '↑' : ds) | not (null ds) && all isDigit ds -> Just (read ds)
    _ -> Nothing
  zStage str = case str of
    ('z' : ds) | not (null ds) && all isDigit ds -> Just (stageT (read ds))
    ('Z' : ds) | not (null ds) && all isDigit ds -> Just (stageT (read ds))
    _ -> Nothing

-- | fields：按顶层逗号切分（总是保留最后一段）。
fieldsOf :: String -> [String]
fieldsOf source = go 0 0 0 []
 where
  n = length source
  go i start d acc
    | i >= n =
        if d /= 0
          then error "序数简写括号未配对"
          else reverse (take (n - start) (drop start source) : acc)
    | otherwise = case source !! i of
        '(' -> go (i + 1) start (d + 1) acc
        '[' -> go (i + 1) start (d + 1) acc
        ')' -> if d <= 0 then error "序数简写括号未配对" else go (i + 1) start (d - 1) acc
        ']' -> if d <= 0 then error "序数简写括号未配对" else go (i + 1) start (d - 1) acc
        ',' | d == 0 -> go (i + 1) (i + 1) d (take (i - start) (drop start source) : acc)
        _ -> go (i + 1) start d acc

-- | projectHead（列层）提升到 Raw 层：缺结构列 1 时报错。
projectHeadRaw :: [Raw] -> Raw
projectHeadRaw ts = RArr (projectHead (map colOf ts))
 where
  colOf (RNum k) = CNat k
  colOf (RArr cs) = CArr cs
  colOf RTop = error "顶元不能作列"

-- | parseGloss：注读 -> 原始列。
parseGlossRaw :: String -> Raw
parseGlossRaw = go (0 :: Int)
 where
  go lvl s0
    | lvl >= 480 = error "资源：注读过深"
    | null s = error "注读不能为空"
    | s == "()" = RNum 0
    | length fs > 1 = projectHeadRaw (map (go (lvl + 1)) fs)
    | head s == '(' && last s == ')' =
        let items = map (go (lvl + 1)) (fieldsOf (init (tail s)))
         in if all (== RNum 0) items
              then RNum (fromIntegral (length items))
              else projectHeadRaw items
    | otherwise = scalarRaw s
   where
    s = trim s0
    fs = fieldsOf s
    trim = dropWhile isSpace . reverse . dropWhile isSpace . reverse

-- ---------------------------------------------------------------------------
-- 顶层 API
-- ---------------------------------------------------------------------------

compareT :: Term -> Term -> Ordering
compareT = cmpTerm

isLimitT :: Term -> Bool
isLimitT x = kindT x == KLimit

arityT :: Term -> Maybe Int
arityT x = case rawT x of
  RArr cs -> Just (length (nativeColumns cs))
  _ -> Nothing

expandT :: Term -> Int -> Term
expandT x n
  | kindT x == KZero = x
  | otherwise =
      let y = fst3 (regularT x n)
       in if cmpTerm y x == LT then y else error "展开结果不严格下降"

regularT :: Term -> Int -> (Term, Bool, String)
regularT x n
  | tTop x && n >= 5 = (peakT (n - 2), False, "顶层共尾带")
  | otherwise = calcT x n

-- ---------------------------------------------------------------------------
-- 高段：Z_k 阶梯、成对归生与生成域判定
-- ---------------------------------------------------------------------------

-- | 判定结论。
data Klass = Klass
  { clsKind :: String
  , clsK :: Integer
  , clsD :: Int
  , clsStart :: Int
  , clsDepth :: Int
  , clsState :: Maybe AdmState
  }

-- | z[k]，惰性阶梯列表。
stages :: [Term]
stages = tS : tQ : zipWith up (drop 1 stages) stages
 where
  up cur _ = mkPack (wordOfT cur ++ [cur])

stageK :: Integer -> Term
stageK k
  | k < 2 = error "高段级别从 2 开始"
  | otherwise = stages !! fromIntegral (k - 2)

floorK :: Integer -> Term
floorK k
  | k < 3 = error "本层从 3 开始"
  | otherwise = stageK (k - 1)

-- | lam(k,d)：上一层的第 d 个字母。
lamK :: Integer -> Int -> Term
lamK k d
  | d == 0 = last (wordOfT (floorK k))
  | k == 3 = stepT tS (d + 1)
  | otherwise = ribbonK (k - 1) d

ribbonK :: Integer -> Int -> Term
ribbonK k d
  | d == 0 = floorK k
  | otherwise = mkPack (wordOfT (floorK k) ++ [lamK k i | i <- [1 .. d]])

sourceK :: Integer -> Int -> Term
sourceK k d
  | k == 3 = stepT (stepT (lamK 3 (d + 1)) 1) 1
  | otherwise = gateK (k - 1) d

-- | pair(k,d,i) 的第 i 行（a,b）。
pairK :: Integer -> Int -> Int -> (Term, Term)
pairK k d i
  | k < 3 = error "本层从 3 开始"
  | k == 3 =
      let b = stepT (sourceK k d) (i + 1)
       in (stepT b 0, b)
  | otherwise =
      let u = pairK (k - 1) d i
          prev = if i == 0 then ribbonK (k - 1) d else snd (pairK k d (i - 1))
          bs = wordOfT prev
       in (mkPack (bs ++ [fst u]), mkPack (bs ++ [fst u, snd u]))

shoulderK :: Integer -> Int -> Term
shoulderK k d = mkPack (wordOfT (ribbonK k d) ++ [fst (pairK k d 0)])

gateK :: Integer -> Int -> Term
gateK k d = mkPack (wordOfT (ribbonK k d) ++ [snd (pairK k d 0)])

-- | 高段 cut：末列的父与逐项基本列。
data CutH = CutH
  { chP :: Int
  , chB :: Int
  , chV :: [Term]
  , chZ :: Int -> Term
  }

cutHighB :: [Term] -> CutH
cutHighB b = CutH p bv v zf
 where
  p = length b - 1
  y = b !! p
  bv0 = seek (p - 1)
  seek i
    | i >= 0 && cmpTerm (b !! i) y /= LT = seek (i - 1)
    | otherwise = i
  bv = if bv0 < 0 then error "非零末列无较小父" else bv0
  x = b !! bv
  v = take (p - bv - 1) (drop (bv + 1) b)
  zf
    | kindT y == KSucc = const (stepT y 0)
    | otherwise =
        let (i, t, _) = firstOverT y x
         in \q -> if q == 0 then t else stepT y (i + q)

-- | 未修饰序数中的精确可达判定。
oldReachB :: [Term] -> [Term] -> Bool
oldReachB b a0 = loop a0
 where
  loop a =
    let j = pref a
     in if j == length b
          then True
          else
            if j >= length a || cmpTerm (a !! j) (b !! j) == LT
              then False
              else
                let a' = if j + 1 < length a then take (j + 1) a else a
                 in if cmpTerm (a' !! j) tOne == EQ
                      then False
                      else
                        let c = cutHighB a'
                            goT t jj =
                              let blk = chZ c t : chV c
                               in scan t jj blk
                            scan t jj [] = goT (t + 1) jj
                            scan t jj (v : vs) = case cmpTerm v (b !! jj) of
                              LT -> Left False
                              GT -> Right (take jj b ++ [v])
                              EQ ->
                                if jj + 1 == length b
                                  then Left True
                                  else scan t (jj + 1) vs
                         in case goT 0 j of
                              Left r -> r
                              Right a2 -> loop a2
   where
    pref a = go 0
     where
      go k
        | k < length a && k < length b && cmpTerm (a !! k) (b !! k) == EQ = go (k + 1)
        | otherwise = k

-- | checkDirect：低段直接展开的二分检索（依赖回填暂缺）。
checkDirectB :: [Term] -> Bool
checkDirectB b = go (bTerms (head (tTerms tQ)))
 where
  n = length b
  go a =
    let j = pref a
     in if j == n
          then True
          else
            if j >= length a || cmpTerm (a !! j) (b !! j) == LT || j < 3
              then False
              else
                if j + 1 < length a
                  then go (take (j + 1) a)
                  else
                    let cr = cutRowB (mkBlk a)
                     in if smallT (last a) == Just 1
                          then False
                          else case deriveDep (mkBlk a) 1 (Just b) of
                            Just sk -> go (bTerms (last (tTerms sk)))
                            Nothing ->
                              let maxI = ceiling (fromIntegral (n - j) / fromIntegral (j - cr0) :: Double)
                                  cr0 = fst4 cr
                                  getAt i =
                                    let r = fst (directCalcT (mkBlk a) i)
                                     in bTerms (head (tTerms r))
                                  (lo, hi) = growHi maxI 1 1
                                  hiB = bodyCmp (mkBlk (getAt hi)) (mkBlk b)
                               in if hiB == LT
                                    then False
                                    else
                                      let (l, _) = shrink lo hi
                                       in go (getAt l)
   where
    pref a = goP 0
     where
      goP k
        | k < length a && k < n && cmpTerm (a !! k) (b !! k) == EQ = goP (k + 1)
        | otherwise = k
    growHi maxI lo hi
      | hi < maxI && bodyCmp (mkBlk (getAt' hi)) (mkBlk b) == LT = growHi maxI (hi + 1) (min (hi * 2) maxI)
      | otherwise = (lo, hi)
    getAt' i = bTerms (head (tTerms (fst (directCalcT (mkBlk a) i))))
    shrink lo hi
      | lo >= hi = (lo, hi)
      | otherwise =
          let m = (lo + hi) `div` 2
           in if bodyCmp (mkBlk (getAt' m)) (mkBlk b) == LT then shrink (m + 1) hi else shrink lo m

fst4 :: (a, b, c, d) -> a
fst4 (a, _, _, _) = a

-- | classify：单主块是否在当前高段生成域内。
classifyBlk :: Bool -> [Term] -> Maybe Klass
classifyBlk produced b
  | null b = Nothing
  | length b < length q = Nothing
  | not (and [cmpTerm (b !! j) (q !! j) == EQ | j <- [0 .. length q - 1]]) = Nothing
  | otherwise = walkF (length q) 3 tS
 where
  q = wordOfT tS
  walkF i k f
    | i >= length b = Just (Klass "top" (k - 1) 0 0 0 Nothing)
    | otherwise = case cmpTerm (b !! i) f of
        GT -> Nothing
        LT -> lamPhase i k f
        EQ -> walkF (i + 1) (k + 1) (stageK k)
  lamPhase i0 k f = goD i0 0
   where
    goD i d
      | i >= length b = Just (Klass "ordinary" k d 0 0 Nothing)
      | otherwise = case cmpTerm (b !! i) (lamK k (d + 1)) of
          GT -> Nothing
          LT -> tailPhase i k d f
          EQ -> goD (i + 1) (d + 1)
  tailPhase i k d f
    | not (and [cmpTerm (b !! t) tZero /= GT && cmpTerm (b !! t) f == LT | t <- [i .. length b - 1]]) = Nothing
    | k == 3 && d == 0 =
        if (not produced && not (checkDirectB b))
          then Nothing
          else Just (Klass (unitName b) k d 0 0 Nothing)
    | otherwise =
        let b0 = snd (pairK k d 0)
            c = cmpTerm (b !! i) b0
         in if c == EQ && length b == i + 1
              then Just (Klass "root" k d 0 0 (Just startState))
              else
                if c /= LT
                  then ordinaryAt k d i (lamK k (d + 1))
                  else capsLoop i k d
  unitName bb = if cmpTerm (last bb) tOne == EQ then "unit" else "ordinary"
  ordinaryAt k d i top =
    if not produced && not (oldReachB b (take i b ++ [top]))
      then Nothing
      else Just (Klass (unitName b) k d 0 0 Nothing)
  capsLoop i0 k d = go i0 0 0 0
   where
    go i start j depth =
      let (a, b') = pairK k d (start + j)
          h = cmpTerm (b !! i) a
       in if h == GT
            then Nothing
            else
              if h == LT
                then
                  if j > 0
                    then
                      let u = cmpTerm (b !! i) (b !! (i - 1))
                       in if u == LT || (u == EQ && i + 1 == length b)
                            then
                              let nxt = advance k (fromIntegral d) (Just startState) (fromIntegral (j - 1))
                               in if activeState nxt
                                    then
                                      if u == EQ
                                        then Just (Klass "cap" k d (start + j - 1) (depth + 1) nxt)
                                        else go i (start + j - 1) 0 (depth + 1)
                                    else
                                      if u == EQ
                                        then Just (Klass "ordinary" k d 0 0 Nothing)
                                        else ordinaryAt k d i (b !! (i - 1))
                            else ordinaryAt k d i a
                    else ordinaryAt k d i a
                else
                  if i + 1 == length b
                    then Just (Klass "ordinary" k d 0 0 Nothing)
                    else
                      let v = cmpTerm (b !! (i + 1)) b'
                       in if v == GT
                            then Nothing
                            else
                              if v == LT
                                then ordinaryAt k d (i + 1) b'
                                else
                                  if i + 2 == length b
                                    then Just (Klass "ordinary" k d 0 0 Nothing)
                                    else go (i + 2) start (j + 1) depth

-- | 高段 calc。
calcHighB :: Block -> Int -> (Term, Bool, String)
calcHighB b0 n = case classifyBlk (bProduced b0) (bTerms b0) of
  Nothing -> error "不是当前高段生成的单主块"
  Just cl -> case clsKind cl of
    "top" ->
      if clsK cl == 2
        then calcT tS n
        else (ribbonK (clsK cl) n, True, "真实父命中；从下一项起保留完整阶梯")
    kind
      | kind /= "root" && kind /= "cap" ->
          let (t, r) = directCalcT b0 n
           in (t, singleBlock t, r)
      | otherwise ->
          let u0 = init (bTerms b0)
              start = clsStart cl
              ext = [pr | j <- [0 .. n - 1], let (a, c) = pairK (clsK cl) (clsD cl) (start + j), pr <- [a, c]]
              u = u0 ++ ext
           in (mkPack u, True, "双列归生：同一母列的真实各项及其删末前缀")

singleBlock :: Term -> Bool
singleBlock t = length (tTerms t) == 1 && null (tTail t)

-- | peak：高段第 k 个极限（k>=10 时是宽项，这里先按阶梯取）。
peakT :: Int -> Term
peakT k = stageK (fromIntegral k)


rankT :: Term -> Maybe Sig
rankT _ = Nothing

recoverT :: Term -> Maybe Sig
recoverT _ = Nothing

nextSigT :: Maybe Sig -> Int -> Maybe Sig
nextSigT _ _ = Nothing

sigCmpT :: Sig -> Sig -> Ordering
sigCmpT _ _ = EQ

lightT :: Sig -> Bool
lightT _ = True

actualT :: Sig -> Term
actualT _ = error "高模块未移植"

convertedT :: Sig -> Term
convertedT _ = error "高模块未移植"

wideT :: Sig -> Term
wideT _ = error "高模块未移植"

mixedT :: Term -> Term -> Ordering
mixedT _ _ = EQ

-- | annotated：注读与主式一致。
annotatedT :: Term -> String -> Bool
annotatedT x a = squash (glossT x) == squash a || squash (wholeT x) == squash a
 where
  squash = filter (not . isSpace)

-- | ingest：统一入口。
ingestText :: String -> Term
ingestText s0
  | null s = error "需要序数表达式"
  | head s == '[' && closeAt '[' ']' s == length s - 1 = decodeRaw (parseGlossRaw (init (tail s)))
  | Just (pre, ks) <- suffixChain s =
      if null pre then error "预期序数列" else foldl (\x k -> stepT x k) (ingestText pre) ks
  | Just t <- zName s = if read (drop 1 s) == (2 :: Integer) then tS else peakT (read (drop 1 s))
  | map toLower s == "hco" = decodeRaw (RArr ucols)
  | Just r <- milestoneRaw s = decodeRaw r
  | head s == '(' =
      let r = closeAt '(' ')' s
       in if r < 0
            then error "序数简写括号未配对"
            else
              if r < length s - 1
                then
                  let x = ingestText (take (r + 1) s)
                      sfx = drop (r + 1) s
                   in if head sfx == '['
                        then if annotatedT x sfx then x else error "注读与主式不一致"
                        else x
                else finalChain s
  | ',' `elem` s = ingestText ("(" ++ s ++ ")")
  | otherwise = finalChain s
 where
  s = cleanText s0
  finalChain str
    | let nstr = normalizeAliases str
    , (head str == '(' && '+' `elem` str)
        || any (`elem` nstr) "ωεζηφϕ↑·^⁰¹²³⁴⁵⁶⁷⁸⁹+*" =
        decodeRaw (parseGlossRaw str)
    | otherwise = parseText str
  closeAt op cl str = go 0 0 (-1)
   where
    go i d r
      | i >= length str = r
      | str !! i == op = go (i + 1) (d + 1) r
      | str !! i == cl = go (i + 1) (d - 1) (if d - 1 == 0 then i else r)
      | otherwise = go (i + 1) d r
  zName str = case str of
    ('z' : ds) | not (null ds) && all isDigit ds -> Just tZero
    ('Z' : ds) | not (null ds) && all isDigit ds -> Just tZero
    _ -> Nothing
  suffixChain :: String -> Maybe (String, [Int])
  suffixChain str =
    case [ (k, groups (drop k str)) | k <- [0 .. length str], isJust' (groups (drop k str)) ] of
      ((k, Just ks) : _) -> Just (take k str, ks)
      _ -> Nothing
   where
    isJust' (Just _) = True
    isJust' _ = False
  groups :: String -> Maybe [Int]
  groups str = goG str []
   where
    goG ('[' : rest) acc =
      let (ds, rest1) = span isDigit rest
       in case rest1 of
            (']' : rest2) | not (null ds) -> goG rest2 (read ds : acc)
            _ -> Nothing
    goG [] [] = Nothing
    goG [] acc = Just (reverse acc)
    goG _ _ = Nothing


-- ---------------------------------------------------------------------------
-- 依赖回填（makeDependencyRules）
-- ---------------------------------------------------------------------------

-- | 依赖回填的判定边界：解码 @hco.U@ 得到的列。
boundaryT :: Term
boundaryT = decodeRaw (RArr ucols)

-- | 列内形：@dec(raw c)@，把一列解析成 Veblen 序数。
insideC :: Term -> Ord'
insideC c = case rawT c of
  RNum k -> decO (EncNum k)
  RArr cs -> decO (EncCols cs)
  RTop -> error "顶元没有序数形"

-- | 列外形：@decode(enc v)@，把 Veblen 序数写回标准列。
outsideO :: Ord' -> Term
outsideO v = case encO v of
  EncNum k -> decodeRaw (RNum k)
  EncCols cs -> decodeRaw (RArr cs)

-- | @phi(k,x)@。
phiO :: Integer -> Ord' -> Ord'
phiO k x
  | length x == 1 && pK (head x) > k = x
  | otherwise = [phiP k x]

-- | @add(x,y)@：末尾严格小于 @y@ 首项的尾段被截去。
addO :: Ord' -> Ord' -> Ord'
addO x y
  | null y = x
  | otherwise = take (shrink (length x)) x ++ y
 where
  shrink n
    | n > 0 && cmpOrd [x !! (n - 1)] [head y] == LT = shrink (n - 1)
    | otherwise = n

isSuccO :: Ord' -> Bool
isSuccO x = not (null x) && cmpOrd (drop (length x - 1) x) unitP == EQ

singleO :: Ord' -> Maybe P
singleO x = if length x == 1 then Just (head x) else Nothing

headK :: Ord' -> Integer
headK z = if null z then 0 else pK (head z)

-- | @closure(i,r)@：@r@ 上方以 @i@ 为主项指标的最小 @phi_{i+1}@ 闭包。
closureO :: Integer -> Ord' -> Ord'
closureO i = go
 where
  go q
    | not (null q) && pK (head q) <= i = go (pX (head q))
    | null q = phiO (i + 1) zeroP
    | otherwise =
        let b = if pK (head q) == i + 1 then pX (head q) else take 1 q
         in phiO (i + 1) (addO b unitP)

-- | 后向父：最近的严格较小列下标。
parentO :: [Ord'] -> Int -> Int
parentO v j = seek (j - 1)
 where
  seek h
    | h >= 0 && cmpOrd (v !! h) (v !! j) /= LT = seek (h - 1)
    | otherwise = h

-- | 依赖程序：@env@ 是当前各列（Veblen 形）的列表，返回该列的新值。
type DepProgram = [Ord'] -> Ord'

-- | 构造某列的依赖程序，返回（程序，它引用到的列下标）。
recipeO :: [Ord'] -> Int -> Int -> (DepProgram, [Int])
recipeO v j start = build (v !! j) False
 where
  spine = [h | h <- iter (parentO v j), h >= start, not (null (v !! h))]
  iter h
    | h < 0 = []
    | otherwise = h : iter (parentO v h)
  build t bind
    | null t = (\_ -> zeroP, [])
    | otherwise = case bestOf t bind of
        Just (h, len) ->
          let (rest, refsR) = build (drop len t) True
           in (\env -> addO (env !! h) (rest env), h : refsR)
        Nothing ->
          let a = head t
              (ins, refs1) = build (pX a) True
              (aft, refs2) = build (tail t) True
           in (\env -> addO (phiO (pK a) (ins env)) (aft env), refs1 ++ refs2)
  bestOf t bind
    | not bind = Nothing
    | otherwise = foldl pick Nothing spine
   where
    pick acc h =
      let c = v !! h
          len = length c
       in case acc of
            Just (_, bestLen) | len <= bestLen -> acc
            _ ->
              if len > 0 && len <= length t && cmpOrd c (take len t) == EQ
                then Just (h, len)
                else acc

-- | @project(lambda,j)@：主残差 @omega^lambda@ 的真实指数。
projectO :: Ord' -> Int -> Ord'
projectO lambda j
  | isSuccO lambda = phiO 0 (init lambda)
  | otherwise = phiO 0 (insideC (stepT (outsideO lambda) j))



-- | 依赖回填：返回展开结果；@jumpTarget@ 非空时只做跳跃候选。
deriveDep :: Block -> Int -> Maybe [Term] -> Maybe Term
deriveDep b0 n mJump
  | n <= 0 = Nothing
  | length bs < 3 = Nothing
  | any badCol bs = Nothing
  | kindT cutY /= KLimit || p < 0 = Nothing
  | otherwise = case mJump of
      Just jt -> jumpCase jt
      Nothing -> if baseMode == DepNone then Nothing else normal
 where
  bs = bTerms b0
  badCol c = tTop c || not (null (tTerms c)) || cmpTerm c boundaryT /= LT
  (r, cutX, cutY, cutV) = cutRowB b0
  t = length bs - 1
  p = r
  v = map insideC bs
  x = v !! p
  mx = singleO x
  my = singleO y
  y = v !! t
  open = headK x > 0 && all (\a -> headK a < headK x) (take p v)
  (baseMode, rank, root0, seed0, lambda, bandAt, hit0) = baseTuple
  baseTuple =
    case (open, mx, my) of
      (True, Just xx, Just yy) | pK xx >= 2 ->
        let i = pK xx - 1
            rr = parentO v p
         in if rr >= 0 && cmpOrd (closureO i (v !! rr)) x == EQ
              then
                let a = take 1 (v !! rr)
                 in if null cutV && not (null a) && cmpOrd a unitP == GT
                      && pK yy == pK xx && cmpOrd (pX yy) (addO (pX xx) unitP) == EQ
                      then (DepEntry, i, p, a, zeroP, Nothing, (0, tZero, False))
                      else
                        if pK yy == i && length (pX yy) == 2 && cmpOrd (take 1 (pX yy)) x == EQ
                          then
                            let xi = drop 1 (pX yy)
                             in if cmpOrd xi unitP == GT && cmpOrd xi x == LT
                                  then (DepFeedback, i, p, xi, (if pK (head xi) /= 0 then xi else pX (head xi)), Nothing, (0, tZero, False))
                                  else plain
                          else plain
              else plain
      _ -> plain
  plain
    | not open = (DepNone, -1, p, zeroP, zeroP, Nothing, (0, tZero, False))
    | not (null cutV) = (DepBound, -1, p, zeroP, zeroP, Nothing, firstOverT cutY cutX)
    | otherwise =
        case (mx, my) of
          (Just xx, Just yy) | pK xx == pK yy && cmpOrd (pX yy) x == EQ ->
            let o = firstOverT cutY cutX in (DepPaired, pK xx, p, insideC (tOf o), zeroP, Nothing, o)
          _ ->
            case my of
              Just yy | pK yy >= 2 && (null (pX yy) || isSuccO (pX yy)) ->
                let o = firstOverT cutY cutX
                 in if iOf o > 0 && not (hitOf o)
                      then
                        let lo = insideC (stepT cutY (iOf o - 1))
                         in (DepBand, pK yy - 1, shrinkRoot p lo, zeroP, zeroP, Just (iOf o - 1), o)
                      else (DepBound, -1, p, zeroP, zeroP, Nothing, o)
              _ -> (DepBound, -1, p, zeroP, zeroP, Nothing, firstOverT cutY cutX)
  iOf (i0, _, _) = i0
  tOf (_, t0, _) = t0
  hitOf (_, _, h0) = h0
  shrinkRoot rt lo
    | rt > 0 && cmpOrd (v !! (rt - 1)) lo /= LT && cmpOrd (v !! (rt - 1)) (v !! rt) == LT = shrinkRoot (rt - 1) lo
    | otherwise = rt
  jumpCase jt
    | baseMode /= DepFeedback = Nothing
    | otherwise =
        let u = insideC (stepT (outsideO lambda) 0)
            z = outsideO (phiO rank (addO x (phiO 0 u)))
            candB = mkBlk (take t bs ++ [z])
            upB k2 = mkBlk (take t bs ++ [k2])
            upper =
              if isSuccO lambda
                then Nothing
                else
                  let k2 = outsideO (phiO rank (addO x (phiO 0 (addO u unitP))))
                   in if bodyCmp (upB k2) (mkBlk jt) /= LT && bodyCmp (upB k2) b0 == LT then Just k2 else Nothing
         in if bodyCmp candB (mkBlk jt) /= LT
              then Just (mkPack (bTerms candB))
              else fmap (\k2 -> mkPack (bTerms (upB k2))) upper
  normal =
    let width0 = case baseMode of
          DepPaired -> 2
          DepFeedback -> 2 + length cutV
          _ -> t - root0
        count0 = t + n * width0
        programs = if null cutV then [] else map (\j -> recipeO v j p) [p + 1 .. t - 1]
        mobiles = if null cutV then [] else goMobile [p] (p + 1)
        goMobile mob j
          | j >= t = mob
          | otherwise =
              let f = recipeO v j p
               in goMobile (if any (`elem` mob) (snd f) then j : mob else mob) (j + 1)
     in if count0 > 10000
          then error "资源：依赖回填列数超出本次显式预算"
          else
            if baseMode == DepBound && not (null cutV) && length mobiles == 1
              then Nothing
              else loop baseMode count0 1 (take t bs) (take t v) seed0 y
  progAt h = fst (recipeO v h p)
  loop mode count jj result env sd rt
    | jj > n =
        let res = mkPack result
            rr = bTerms (last (tTerms res))
         in if length rr /= count
              then error "依赖回填的结构不变量不成立"
              else
                if cmpTerm (rr !! t) cutX == LT || cmpTerm (rr !! t) cutY /= LT
                  then error "依赖回填的结构不变量不成立"
                  else Just res
    | otherwise = case mode of
        DepPaired ->
          let left = if jj == 1 then sd else phiO rank sd
              next = if jj == 1 then rt else phiO rank rt
              c1 = if jj == 1 then tOf hit0 else outsideO left
              c2 = if jj == 1 then cutY else outsideO next
           in loop mode count (jj + 1) (result ++ [c1, c2]) env left next
        DepEntry ->
          let a = phiO rank (if jj == 1 then addO x sd else env !! p)
              env1 = replaceAt p a env
              (env2, outs2) = fill [] mode env1 (p + 1) []
           in loop mode count (jj + 1) (result ++ (outsideO a : outs2)) env2 sd rt
        DepBand ->
          let (env1, outs) = bandStep root0 p env []
           in loop mode count (jj + 1) (result ++ outs) env1 sd rt
        DepFeedback ->
          let d = projectO lambda jj
              base = env !! p
              next = phiO rank (addO base d)
              fixed = closureO rank next
              env1 = replaceAt p fixed env
              (env2, outs2) = fill [] mode env1 (p + 1) []
           in loop mode count (jj + 1) (result ++ [outsideO next, outsideO fixed] ++ outs2) env2 sd rt
        _ ->
          let (i0, _, _) = hit0
              col = if jj == 1 then tOf hit0 else stepT cutY (i0 + jj - 1)
              env1 = replaceAt p (insideC col) env
              (env2, outs2) = fill [] mode env1 (p + 1) []
           in loop mode count (jj + 1) (result ++ [col] ++ outs2) env2 sd rt
  bandStep h pp env acc
    | h > pp = (env, reverse acc)
    | otherwise =
        let a = phiO rank (env !! h)
         in bandStep (h + 1) pp (replaceAt h a env) (outsideO a : acc)
  fill _ mode env h acc
    | h >= t = (env, reverse acc)
    | otherwise =
        let val = progAt h env
            out = if cmpOrd val (v !! h) == EQ then bs !! h else outsideO val
         in fill [] mode (replaceAt h val env) (h + 1) (out : acc)

replaceAt :: Int -> a -> [a] -> [a]
replaceAt i x xs = take i xs ++ [x] ++ drop (i + 1) xs

data DepMode = DepNone | DepEntry | DepFeedback | DepPaired | DepBand | DepBound
  deriving (Eq)
