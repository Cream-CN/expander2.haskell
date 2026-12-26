-- | FBSS · Zω 序数序列 13 —— HCO / 有限级 Veblen 标准形
--
-- 署名：满世界的百花香
--
-- 这一层是纯序数层：主项 @φ_k(x)@、和、比较，以及序数列与 Veblen 项之间的
-- 互逆映射 @enc@ / @dec@。它不依赖列内核，也不依赖证明准入；渲染与解析里需要
-- 列内核的部分（@raw@ / @stage@ / @read@）留在 Zomega 模块。
module OmegaY.Fam.Fbss.Hco
  ( P (..)
  , Ord'
  , zeroP
  , oneP
  , unitP
  , cmpP
  , cmpOrd
  , phiP
  , principalP
  , sumOrd
  , plusOrd
  , headBase
  , pairsOf
  , fromPairs
  , EncVal (..)
  , encO
  , decO
  , valOf
  , fmtOrd
  , atomP
  , exprO
  , normalizeAliases
  , shortTower
  , staircaseName
  , milestones
  , wCol
  , eCol
  , sCol
  , jCol
  , ucols
  , cutoffCols
  ) where

import Data.Char (isDigit, isSpace, toLower)
import Data.List (intercalate)
import Data.Maybe (fromMaybe, isNothing)

import OmegaY.Fam.Fbss.Col

-- | 一个主项：@φ_k(x)@，其中 @x@ 是序数（主项表）。
data P = P
  { pK :: !Integer
  , pX :: ![P]
  }
  deriving (Eq, Show)

-- | 序数 = 主项的非增序列。
type Ord' = [P]

zeroP :: Ord'
zeroP = []

oneP :: P
oneP = P 0 []

unitP :: Ord'
unitP = [oneP]

maxOrdLen :: Int
maxOrdLen = 10000

-- | cp：两个主项的比较。
cmpP :: P -> P -> Ordering
cmpP a b
  | pK a == pK b = cmpOrd (pX a) (pX b)
  | pK a < pK b = cmpOrd (pX a) [b]
  | otherwise = cmpOrd [a] (pX b)

-- | 序数的字典序比较。
cmpOrd :: Ord' -> Ord' -> Ordering
cmpOrd = listCmp cmpP

-- | φ_k(x)：若 x 是单个更高层的主项，它就是该不动点。
phiP :: Integer -> Ord' -> P
phiP k x = case x of
  [q] | pK q > k -> q
  _ -> P k x

principalP :: Integer -> Ord' -> Ord'
principalP d x = [phiP d x]

-- | 把一个主项按标准形插入和。
sumOrd :: Ord' -> P -> Ord'
sumOrd a p = take j a ++ [p]
 where
  j = seek (length a)
  seek i
    | i > 0 && cmpP (a !! (i - 1)) p == LT = seek (i - 1)
    | otherwise = i

plusOrd :: Ord' -> Ord' -> Ord'
plusOrd = foldl sumOrd

-- | 沿首参数脊柱找第一个层号大于 d 的主项。
headBase :: Ord' -> Integer -> Maybe P
headBase x d = go x
 where
  go a
    | null a = Nothing
    | pK (head a) > d = Just (head a)
    | otherwise = go (pX (head a))

-- | pairs：序数 → (层, 位) 的康德式展开。
pairsOf :: Ord' -> [(Int, Int)]
pairsOf x = emit x 0
 where
  emit a h = concatMap (\p -> add p h) a
  add p h = pre ++ post
   where
    d = pK p
    a = pX p
    b = headBase a d
    rest = case b of
      Just bb | not (null a) && cmpP (head a) bb /= EQ -> tail a
      _ -> a
    pre = case b of
      Just bb -> add bb h
      Nothing -> [(h, 0)]
    post
      | d == 0 = emit rest (h + 1)
      | otherwise =
          (if isNothing b && (null a || cmpP (head a) oneP == EQ) then block [] else [])
            ++ concatMap (\u -> block (if pK u /= 0 then [u] else pX u)) rest
    block t = (h + 1, 1) : [(h + 2, 1) | _ <- [1 .. d - 1]] ++ emit t (h + 2)

-- | 单字 @word(u,v)@：@u@ 决定开头的 0,1 交替，@v@ 是尾部零的长度。
wordOf :: Integer -> Integer -> [Integer]
wordOf u v = [if i < 2 * u then i `mod` 2 else 0 | i <- [0 .. 2 * u + v - 1]]

-- | enc 的结果：要么是退化数字 0，要么是一列高度向量。
data EncVal = EncNum !Integer | EncCols [Col]
  deriving (Eq, Show)

-- | enc：序数 → 列。
encO :: Ord' -> EncVal
encO x = case ws of
  [] -> EncNum 0
  _ | all isZeroWord ws -> EncNum (fromIntegral (length ws))
  _ -> EncCols ws
 where
  ws = map mkWord (go (pairsOf x) [])
  isZeroWord (CNat 0) = True
  isZeroWord _ = False
  mkWord (a, b) =
    let u = fromIntegral a
        v = fromIntegral b
     in if u == 0 then CNat v else CArr (map CNat (wordOf u v))
  go [] _ = []
  go ((a, b) : rest) stack
    | a > length stack = error "序数低项不规范"
    | otherwise =
        let stack' = take a stack
            z = case stack' of
              [] -> (0, 0)
              _ -> let (r, t) = last stack' in if b /= 0 then (r + 1, 0) else (r, t + 1)
         in z : go rest (stack' ++ [z])

-- | val：一列 → (层数, 尾长)。
valOf :: Col -> (Integer, Integer)
valOf (CNat z) = (0, z)
valOf (CArr zs) =
  if ok
    then (fromIntegral (i `div` 2), fromIntegral (length zs - i))
    else error "序数低项不规范"
 where
  n = length zs
  i = seek 0
  seek k
    | k + 1 < n && zs !! k == CNat 0 && zs !! (k + 1) == CNat 1 = seek (k + 2)
    | otherwise = k
  ok = all isZero (drop i zs)
  isZero (CNat 0) = True
  isZero _ = False

-- | dec：列 → 序数（含逆映射校验）。
decO :: EncVal -> Ord'
decO (EncNum t)
  | t >= 0 && t <= fromIntegral maxOrdLen = replicate (fromIntegral t) oneP
  | otherwise = error "序数低项不规范"
decO (EncCols t)
  | length t > maxOrdLen = error "序数低项不规范"
  | otherwise = fromPairs (go t [])
 where
  go [] _ = []
  go (y : ys) stack =
    let z = valOf y
        stack' = reverse (dropWhile (\p -> pairCmp p z /= LT) (reverse stack))
        h = length stack'
        hd = if h == 0 then Nothing else Just (last stack')
        cell = (fromIntegral h :: Int, if fst z /= 0 && snd z == 0 then 1 else 0)
     in case hd of
          Nothing ->
            if fst z == 0 && snd z == 0
              then cell : go ys [z]
              else error "序数低项不规范"
          Just (u, v) ->
            if (if snd z /= 0 then fst z == u && snd z == v + 1 else fst z == u + 1)
              then cell : go ys (stack' ++ [z])
              else error "序数低项不规范"
  pairCmp (a, b) (c, d) = if a == c then compare b d else compare a c

-- | fromPairs：逆映射，并校验 pairs 自洽。
fromPairs :: [(Int, Int)] -> Ord'
fromPairs ps
  | i0 /= n = error "序数低项不规范"
  | otherwise = v0
 where
  n = length ps
  (v0, i0) = readI 0 n 0
  at k = ps !! k
  readI :: Int -> Int -> Int -> (Ord', Int)
  readI lo hi h = go lo []
   where
    go i acc
      | i >= hi = (acc, i)
      | otherwise =
          case at i of
            (a0, b0)
              | a0 /= h || b0 /= 0 -> error "序数低项不规范"
              | otherwise ->
                  let (p, firstp, i1) = prod (P 0 []) True (i + 1)
                      t = i1
                      i2 = skipGt i1
                      (p2, i3) =
                        if t < i2
                          then
                            let (vv, i4) = readI t i2 (h + 1)
                             in (phiP 0 (if firstp then vv else plusOrd [p] vv), i4)
                          else (p, i2)
                   in if not (null acc) && cmpP (last acc) p2 == LT
                        then error "序数低项不规范"
                        else go i3 (acc ++ [p2])
     where
      prod p firstp i
        | i >= hi = (p, firstp, i)
        | otherwise =
            case at i of
              (a1, b1)
                | a1 == h + 1 && b1 /= 0 ->
                    let lvls = levelsFrom (i + 1)
                        d = fromIntegral (1 + lvls :: Int)
                        t0 = i + 1 + lvls
                        j1 = skipGe t0 (h + 2)
                        (e, j2) = readI t0 j1 (h + 2)
                        p' =
                          if firstp
                            then phiP d (if null e then [] else [phiP 0 e])
                            else
                              if pK p < d
                                then error "序数低项不规范"
                                else
                                  let base = if pK p > d then [p] else pX p
                                   in phiP d (sumOrd base (phiP 0 e))
                     in prod p' False j2
                | otherwise -> (p, firstp, i)
      levelsFrom j
        | j < hi && fst (at j) == h + 2 && snd (at j) /= 0 = 1 + levelsFrom (j + 1)
        | otherwise = 0
      skipGe j lim
        | j < hi && fst (at j) >= lim = skipGe (j + 1) lim
        | otherwise = j
      skipGt j
        | j < hi && fst (at j) > h = skipGt (j + 1)
        | otherwise = j

-- | 打印：和的标准形。
fmtOrd :: Ord' -> String
fmtOrd a
  | null a = "0"
  | otherwise = intercalate "+" (chunks a)
 where
  chunks [] = []
  chunks (p : rest) =
    let (same', rest') = span (\q -> cmpP p q == EQ) rest
        c = 1 + length same'
     in (if pK p == 0 && null (pX p) then show c else atomP p ++ (if c == 1 then "" else "·" ++ show c))
          : chunks rest'

baseName :: Integer -> String
baseName 1 = "ε"
baseName 2 = "ζ"
baseName 3 = "η"
baseName _ = ""

-- | 打印：单个主项。
atomP :: P -> String
atomP p
  | k > 0 && k < 4 = baseName k ++ (if finite x then digitsSub (length x) else "(" ++ fmtOrd x ++ ")")
  | k > 0 = "φ" ++ digitsSub (fromIntegral k) ++ "(" ++ fmtOrd x ++ ")"
  | null x = "1"
  | finite x = if length x == 1 then "ω" else "ω" ++ digitsSup (length x)
  | pK (head x) /= 0 =
      let j = 1 + length (takeWhile (\r -> cmpP (head x) r == EQ) (drop 1 x))
          b = atomP (head x)
       in (if j == 1 then b else b ++ digitsSup j)
            ++ (if j < length x then "·" ++ atomP (phiP 0 (drop j x)) else "")
  | otherwise =
      let y = fmtOrd x
          simple = length x == 1 && not (any (`elem` "+·^") y)
       in "ω^" ++ (if simple then y else "(" ++ y ++ ")")
 where
  k = pK p
  x = pX p
  finite a = null a || (pK (head a) == 0 && null (pX (head a)))

digitsSup, digitsSub :: Int -> String
digitsSup n = map (\c -> sup !! (fromEnum c - fromEnum '0')) (show n)
digitsSub n = map (\c -> sub !! (fromEnum c - fromEnum '0')) (show n)
sup, sub :: String
sup = "⁰¹²³⁴⁵⁶⁷⁸⁹"
sub = "₀₁₂₃₄₅₆₇₈₉"

maxShort :: Integer
maxShort = 10000

-- | 希腊字母的 ASCII 输入别名（仅影响输入，显示仍用希腊字母）。
--
-- 别名：
--
-- * @w@、@omega@ / @ω@；
-- * @e@、@eps@、@epsilon@ / @ε@；
-- * @z@、@zeta@ / @ζ@（@z<数字>@ 已被 Z_k 阶梯名优先拦截，不代表 ζ）；
-- * @h@、@eta@ / @η@；
-- * @f@、@phi@ / @φ@（@ϕ@ 仍直接接受）。
normalizeAliases :: String -> String
normalizeAliases = go
 where
  go [] = []
  go s@(c : _)
    | Just (g, n) <- prefix s = g : go (drop n s)
    | otherwise = c : go (drop 1 s)
  prefix s@(c : _) =
    case [ (g, n) | (p, g, n) <- longAliases, take n (map toLower s) == p ] of
      ((g, n) : _) -> Just (g, n)
      [] -> case toLower c of
        'w' -> Just ('ω', 1)
        'e' -> Just ('ε', 1)
        'z' -> Just ('ζ', 1)
        'h' -> Just ('η', 1)
        'f' -> Just ('φ', 1)
        _ -> Nothing
  longAliases =
    [ ("epsilon", 'ε', 7)
    , ("omega", 'ω', 5)
    , ("zeta", 'ζ', 4)
    , ("phi", 'φ', 3)
    , ("eps", 'ε', 3)
    , ("eta", 'η', 3)
    ]

-- | 序数简写解析。
exprO :: String -> Ord'
exprO source
  | i /= n = error "序数简写有多余字符"
  | otherwise = a
 where
  s = normalizeAliases (map decodeSub (filter (not . isSpace) source))
  n = length s
  (a, i) = addP 0
  decodeSub c = fromMaybe c (lookup c (zip sub ['0' .. '9']))
  ch k = if k < n then Just (s !! k) else Nothing

  natAt k = case span isDigit (drop k s) of
    ([], _) -> error "需要自然数"
    (ds, _) ->
      let v = (read ds :: Integer)
       in if v > maxShort then error "资源：简写中的有限重复过大" else (v, k + length ds)

  takeSup k = case span (`elem` sup) (drop k s) of
    ([], _) -> (Nothing, k)
    (ds, _) ->
      let v = read (map (\c -> fromMaybe '0' (lookup c (zip sup "0123456789"))) ds) :: Integer
       in (Just v, k + length ds)

  group k = case ch k of
    Just '(' ->
      let (a1, k1) = addP (k + 1)
       in case ch k1 of
            Just ')' -> (a1, k1 + 1)
            _ -> error "需要右括号"
    _ -> error "需要左括号"

  addP k = go (prodP k)
   where
    go (a1, k1) = case ch k1 of
      Just '+' ->
        let (b, k2) = prodP (k1 + 1)
         in if null b || null a1 || cmpP (last a1) (head b) == LT
              then error "请按序数标准形排列加项"
              else go (a1 ++ b, k2)
      _ -> (a1, k1)

  prodP k = go (part k)
   where
    go (a1, k1) = case ch k1 of
      Just c
        | c == '·' || c == '*' ->
            case ch (k1 + 1) of
              Just d | isDigit d ->
                let (cnt, k2) = natAt (k1 + 1)
                 in if cnt <= 0 || length a1 /= 1
                      then error "系数需要正数"
                      else (replicate (fromIntegral cnt) (head a1), k2)
              _ ->
                let (b, k2) = factor (k1 + 1)
                    u = if pK (head a1) /= 0 then a1 else pX (head a1)
                    v = if pK b /= 0 then [b] else pX b
                 in go ([phiP 0 (plusOrd u v)], k2)
      _ -> (a1, k1)

  part k = case ch k of
    Just c | isDigit c ->
      let (cnt, k1) = natAt k
       in (replicate (fromIntegral cnt) oneP, k1)
    _ -> let (p, k1) = factor k in ([p], k1)

  factor k = case ch k of
    Just c
      | c == 'ω' || c == 'w' -> omega (k + 1)
      | c == 'ε' -> eps 1 (k + 1)
      | c == 'ζ' -> eps 2 (k + 1)
      | c == 'η' -> eps 3 (k + 1)
      | c == 'φ' || c == 'ϕ' -> phiB (k + 1)
    _ -> error "无法读取序数简写"
   where
    omega j
      | ch j == Just '^' =
          let (y, j1) = if ch (j + 1) == Just '(' then group (j + 1) else part (j + 1)
           in afterPow (phiP 0 y) j1
      | otherwise = afterPow (phiP 0 unitP) j
    eps d j =
      let (arg, j1) = case ch j of
            Just '(' -> group j
            _ -> let (c, j2) = natAt j in (replicate (fromIntegral c) oneP, j2)
       in afterPow (phiP d arg) j1
    phiB j =
      let (kk, j1) = natAt j
          (arg, j2) = group j1
       in afterPow (phiP kk arg) j2
    afterPow p j = case takeSup j of
      (Nothing, _) -> (p, j)
      (Just m, j1) ->
        if m < 1
          then error "指数至少为 1"
          else
            let e = if pK p /= 0 then [p] else pX p
             in if fromIntegral (length e) * m > maxShort
                  then error "资源：序数简写的幂展开过长"
                  else
                    let acc = if length e == 1 then replicate (fromIntegral m) (head e) else times (fromIntegral m, e)
                       in (phiP 0 acc, j1)
    times (0, _) = []
    times (c, e) = plusOrd e (times (c - 1, e))

-- | 幂塔简写。
shortTower :: [Integer] -> String
shortTower a
  | length a >= 9 && and (zipWith (==) a [0 ..]) = "ω↑↑" ++ show (length a - 1)
  | otherwise = ""

-- | 阶梯名。
milestones :: [String]
milestones = ["", "", "BO", "TSSO", "QSSO", "QiSSO"]

staircaseName :: [Col] -> String
staircaseName t
  | length t < 3 || length t > 6 = ""
  | head t /= CNat 0 = ""
  | and [t !! i == CArr (map CNat (tower (fromIntegral i))) | i <- [1 .. length t - 1]] =
      milestones !! (length t - 1)
  | otherwise = ""

wCol, eCol, sCol :: Col
wCol = CArr [CNat 0, CNat 1]
eCol = CArr [CNat 0, wCol]
sCol = CArr [CNat 0, wCol, eCol]

jCol :: Col
jCol = CArr [CNat 0, CNat 1, CNat 0, CNat 1]

ucols :: [Col]
ucols = [CNat 0, wCol, jCol, CArr [CNat 0, CNat 1, CNat 0, CNat 1, CNat 0]]

cutoffCols :: [Col]
cutoffCols = [CArr [], wCol, jCol, CArr [CNat 0, CNat 1, CNat 0, CNat 1, CNat 0]]




