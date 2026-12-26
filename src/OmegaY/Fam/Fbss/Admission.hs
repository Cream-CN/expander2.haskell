-- | FBSS · Zω 序数序列 13 —— 有限证明准入
--
-- 署名：满世界的百花香
--
-- 对应 FBSS-Zomega-v13.js 的 @finiteProofAdmission@。这是一台“证书自动机”：
-- 证书文本只由 @[]@、逗号与十进制数字组成，按字母表逐字读入，凑够宽度后
-- 交给有限证明检查器；超过 2^53 的数按 @\"#…\"@ 无损转写。
--
-- 与 JS 的差别只有表示本身：JS 用数组 @[tag,…]@ 配合 BigInt，这里用代数数据
-- 类型与 Integer。非法证书一律判为“不是证明”，不向外抛异常。
module OmegaY.Fam.Fbss.Admission
  ( E (..)
  , AdmState (..)
  , startState
  , activeState
  , advance
  , certificate
  , checkProof
  , satisfies
  , pairCant
  , tupleN
  , lessT
  , alphabet
  ) where

import Control.Exception (SomeException, evaluate, try)
import Data.Char (isDigit)
import qualified Data.Set as S
import System.IO.Unsafe (unsafePerformIO)

-- | 证明/公式的统一语法树：数字是变量（自然数），数组按首元素作标签。
data E = EN !Integer | EA ![E]
  deriving (Eq, Show)

bad :: a
bad = error "proof invalid"

safeMax :: Integer
safeMax = 9007199254740991

-- | 字母表：@[ ] , 0 1 … 9@。
alphabet :: String
alphabet = "[],0123456789"

-- | 证书自动机的状态。
data AdmState
  = AdmRoot
  | AdmProof String
  | AdmVerified E (Maybe Integer)
  | AdmTuple (Maybe [Integer])
  deriving (Show)

startState :: AdmState
startState = AdmRoot

activeState :: Maybe AdmState -> Bool
activeState = maybe False (const True)

-- 数值按规范十进制序列化；超过 2^53 加引号（与 ord 一致）。
showAtom :: Integer -> String
showAtom v
  | v <= safeMax = show v
  | otherwise = "\"#" ++ show v ++ "\""

-- ---------------------------------------------------------------------------
-- 理论

intOf :: E -> Integer
intOf (EN v)
  | v >= 0 = v
intOf _ = bad

typeOf :: Integer -> E -> Integer
typeOf k v = intOf v `mod` k

-- | term：项只能是变量，复合项一律零层。
termOf :: Integer -> E -> Integer
termOf k t = case t of
  EN v -> typeOf k (EN v)
  EA [] -> 0
  EA [EN 0, x] -> if termOf k x == 0 then 0 else bad
  EA [EN 1, x, y] -> if termOf k x == 0 && termOf k y == 0 then 0 else bad
  EA [EN 2, x, y] -> if termOf k x == 0 && termOf k y == 0 then 0 else bad
  _ -> bad

inTermT :: E -> E -> Bool
inTermT x t = case t of
  EN _ -> t == x
  EA (_ : args) -> any (inTermT x) args
  EA [] -> False

-- | wf：公式良构。
wf :: Integer -> E -> ()
wf k a = case a of
  EA [EN 0] -> ()
  EA [EN 1, b, c] -> if termOf k b == termOf k c then () else bad
  EA [EN 2, b, c] -> if termOf k b + 1 == termOf k c then () else bad
  EA [EN 3, b, c] -> wf k b `seq` wf k c
  EA [EN 4, v, c] -> typeOf k v `seq` wf k c
  _ -> bad

freeF :: E -> E -> Bool
freeF a x = case a of
  EA [EN 0] -> False
  EA [EN 4, b, c] -> b /= x && freeF c x
  EA [EN 3, b, c] -> freeF b x || freeF c x
  EA [EN 1, b, c] -> inTermT x b || inTermT x c
  EA [EN 2, b, c] -> inTermT x b || inTermT x c
  _ -> bad

replaceT :: E -> E -> E -> E
replaceT t x u = case t of
  EN _ -> if t == x then u else t
  EA [] -> t
  EA (h : args) -> EA (h : map (\y -> replaceT y x u) args)

substF :: Integer -> E -> E -> E -> E
substF k a x u
  | typeOf k x /= termOf k u = bad
  | not (freeF a x) = a
  | otherwise = case a of
      EA [EN 4, b, c] -> if inTermT u b then bad else allQ b (substF k c x u)
      EA [EN 3, b, c] -> impF (substF k b x u) (substF k c x u)
      EA [EN 1, b, c] -> EA [EN 1, replaceT b x u, replaceT c x u]
      EA [EN 2, b, c] -> EA [EN 2, replaceT b x u, replaceT c x u]
      _ -> bad

ff :: E
ff = EA [EN 0]

zE :: E
zE = EA []

succT :: E -> E
succT x = EA [EN 0, x]

plusT :: E -> E -> E
plusT x y = EA [EN 1, x, y]

mulT :: E -> E -> E
mulT x y = EA [EN 2, x, y]

eqF :: E -> E -> E
eqF x y = EA [EN 1, x, y]

memF :: E -> E -> E
memF x y = EA [EN 2, x, y]

impF :: E -> E -> E
impF a b = EA [EN 3, a, b]

allQ :: E -> E -> E
allQ v a = EA [EN 4, v, a]

noF :: E -> E
noF a = impF a ff

existsQ :: E -> E -> E
existsQ v a = noF (allQ v (noF a))

bothF :: E -> E -> E
bothF a b = noF (impF a (noF b))

iffF :: E -> E -> E
iffF a b = bothF (impF a b) (impF b a)

-- | 有界全称（tag 5）展开成真正的 FOL 公式。
bounded :: Integer -> E -> E
bounded k delta = fst (rec used0 nextStart delta)
 where
  used0 = S.fromList [0, k, 2 * k]
  nextStart = firstPass (3 * k) delta
  firstPass n t = case t of
    EA xs -> foldl firstPass n xs
    EN v -> if v >= n then k * (v `div` k + 1) else n
    EA [] -> n
  allowed used t = case t of
    EA (_ : args) -> all (allowed used) args
    EA [] -> True
    EN v -> S.member v used
  rec used next a = case a of
    EA [EN 0] -> (a, next)
    EA [EN 1, b, c] ->
      if allowed used b && allowed used c then (a, next) else bad
    EA [EN 3, b, c] ->
      let (b', n1) = rec used next b
          (c', n2) = rec used n1 c
       in (impF b' c', n2)
    EA [EN 5, b, c, d] ->
      if termOf k b /= 0 || S.member (intOf b) used
        then bad
        else
          if not (allowed used c)
            then bad
            else
              let h = next
                  next' = next + k
                  rel = existsQ (EN h) (eqF (plusT b (succT (EN h))) c)
                  (d', n2) = rec (S.insert (intOf b) used) next' d
               in (allQ b (impF rel d'), n2)
    _ -> bad

-- | 序关系的良基性：每个非空集合都有极小元。
wellFounded :: Integer -> E -> E
wellFounded k delta = allQ xv (impF (existsQ yv (memF yv xv)) concl)
 where
  xv = EN 1
  yv = EN k
  wv = EN (2 * k)
  zv = EN 0
  bd = bounded k delta
  minimal = allQ zv (impF (memF zv xv) (noF (existsQ wv bd)))
  concl = existsQ yv (bothF (memF yv xv) minimal)

-- | 数论/集合论公理（7 条）。
axioms :: Integer -> [E]
axioms k = [ax1, ax2, ax3, ax4, ax5, ax6, ax7]
 where
  xv = EN 0
  yv = EN k
  aset = EN 1
  ax1 = noF (eqF (succT xv) zE)
  ax2 = impF (eqF (succT xv) (succT yv)) (eqF xv yv)
  ax3 = eqF (plusT xv zE) xv
  ax4 = eqF (plusT xv (succT yv)) (succT (plusT xv yv))
  ax5 = eqF (mulT xv zE) zE
  ax6 = eqF (mulT xv (succT yv)) (plusT (mulT xv yv) xv)
  ax7 =
    impF
      (memF zE aset)
      ( impF
          (allQ xv (impF (memF xv aset) (memF (succT xv) aset)))
          (allQ xv (memF xv aset))
      )

-- | [12] 的结论：自然数上的“小于”衍生定理。
dtF :: Integer -> E
dtF k = eqF (plusT (EN 0) (succT (EN (2 * k)))) (EN k)

-- | 证明检查：逐行归纳，返回最后一条公式。
proofOf :: Integer -> E -> E
proofOf k linesE = case linesE of
  EA [] -> bad
  EA ls -> go ls []
 where
  axs = axioms k
  go [] got = case got of
    [] -> bad
    _ -> last got
  go (h : hs) got =
    let old i = if i >= 0 && i < fromIntegral (length got) then got !! fromIntegral i else bad
        f = case h of
          EA [EN 0, a, b] -> impF a (impF b a)
          EA [EN 1, a, b, c] -> impF (impF a (impF b c)) (impF (impF a b) (impF a c))
          EA [EN 2, a] -> impF (noF (noF a)) a
          EA [EN 3, a, b, c] -> wf k b `seq` impF (allQ a b) (substF k b a c)
          EA [EN 4, a, b, c] ->
            wf k b `seq` if freeF b a then bad else impF (allQ a (impF b c)) (impF b (allQ a c))
          EA [EN 5, a] -> eqF a a
          EA [EN 6, a, b, c, d] ->
            wf k b `seq` impF (eqF c d) (impF (substF k b a c) (substF k b a d))
          EA [EN 7, i] ->
            let ix = intOf i
             in if ix >= 0 && ix < fromIntegral (length axs) then axs !! fromIntegral ix else bad
          EA [EN 8, a, b, c] ->
            wf k c `seq`
              if typeOf k a + 1 == typeOf k b && not (freeF c b)
                then existsQ b (allQ a (iffF (memF a b) c))
                else bad
          EA [EN 9, a, b] -> allQ a (old (intOf b))
          EA [EN 10, i, j] ->
            case old (intOf i) of
              EA [EN 3, p, q] -> if p == old (intOf j) then q else bad
              _ -> bad
          EA [EN 11, a, b, c] ->
            if a /= b && typeOf k a == typeOf k b && typeOf k c + 1 == typeOf k a
              then impF (allQ c (iffF (memF c a) (memF c b))) (eqF a b)
              else bad
          EA [EN 12] -> wellFounded k (dtF k)
          _ -> bad
     in wf k f `seq` go hs (got ++ [f])

-- | checkProof：证书对象 @[delta, lines]@。非法一律为 False。
checkProof :: Integer -> E -> Bool
checkProof k obj
  | k < 2 = False
  | otherwise = unsafePerformIO $ do
      r <- try (evaluate (checkProofGo k obj)) :: IO (Either SomeException Bool)
      pure (either (const False) id r)
{-# NOINLINE checkProof #-}

checkProofGo :: Integer -> E -> Bool
checkProofGo k obj = case obj of
  EA [delta, lines] ->
    let wfd = wellFounded k delta
     in wf k wfd `seq` (proofOf k lines == wfd)
  _ -> bad

-- ---------------------------------------------------------------------------
-- 证书文本

-- | 只接受 @[0-9,\[\]]+@，数字无前导零；与 JSON.stringify 逐字一致。
certificate :: Integer -> String -> Maybe E
certificate k s
  | null s = Nothing
  | not (all (`elem` "0123456789[],") s) = Nothing
  | otherwise = case pVal 0 of
      Just (e, i) | i == n -> if serializeE e == s then if checkProof k e then Just e else Nothing else Nothing
      _ -> Nothing
 where
  n = length s
  pVal i
    | i >= n = Nothing
    | otherwise = case s !! i of
        '[' -> pArr (i + 1)
        '"' -> pStr (i + 1)
        c | isDigit c -> pNum i
        _ -> Nothing
  pArr i
    | i < n && s !! i == ']' = Just (EA [], i + 1)
    | otherwise = do
        (e, j) <- pVal i
        pTail [e] j
  pTail acc j
    | j < n && s !! j == ',' = do
        (e, j2) <- pVal (j + 1)
        pTail (acc ++ [e]) j2
    | j < n && s !! j == ']' = Just (EA acc, j + 1)
    | otherwise = Nothing
  pStr i = case drop i s of
    ('#' : rest)
      | not (null num) && all isDigit num ->
          case drop (length num) rest of
            ('"' : _) -> Just (EN (read num), i + 1 + length num + 1)
            _ -> Nothing
     where
      num = takeWhile isDigit rest
    _ -> Nothing
  pNum i = let ds = takeWhile isDigit (drop i s)
            in if null ds || (length ds > 1 && head ds == '0')
                 then Nothing
                 else Just (EN (read ds), i + length ds)

serializeE :: E -> String
serializeE (EN v) = showAtom v
serializeE (EA xs) = "[" ++ commaJoin (map serializeE xs) ++ "]"

commaJoin :: [String] -> String
commaJoin [] = ""
commaJoin [x] = x
commaJoin (x : xs) = x ++ "," ++ commaJoin xs

-- ---------------------------------------------------------------------------
-- 满足关系（对有界公式）

satisfies :: Integer -> E -> Integer -> Integer -> Integer -> Bool
satisfies k delta a b w = test env0 delta
 where
  env0 = [(0, a), (k, b), (2 * k, w)]
  lookupV env v = case lookup v env of
    Just x -> x
    Nothing -> error "unexpected bounded formula"
  value env t = case t of
    EN v -> lookupV env v
    EA [] -> 0
    EA [EN 0, x] -> value env x + 1
    EA [EN 1, x, y] -> value env x + value env y
    EA [EN 2, x, y] -> value env x * value env y
    _ -> error "unexpected bounded formula"
  test env t = case t of
    EA [EN 0] -> False
    EA [EN 1, u, v] -> value env u == value env v
    EA [EN 3, u, v] -> not (test env u) || test env v
    EA [EN 5, u, v, body] ->
      let cnt = value env v
          loop i env'
            | i >= cnt = True
            | otherwise = test ((intOf u, i) : env') body && loop (i + 1) env'
       in loop 0 env
    _ -> error "unexpected bounded formula"

-- ---------------------------------------------------------------------------
-- 元组编码

bitLength :: Integer -> Int
bitLength n0 = go n0 0
 where
  go 0 acc = acc
  go n acc = go (n `div` 2) (acc + 1)

-- | 康托配对的逆：@n = t(t+1)/2 + b@，返回 @[t-b, b]@。
pairCant :: Integer -> (Integer, Integer)
pairCant n = (t - b, b)
 where
  m = 8 * n + 1
  bits = bitLength m
  x0 = 2 ^ ((bits + 1) `div` 2 :: Int)
  x = newton x0
  t = (x - 1) `div` 2
  b = n - t * (t + 1) `div` 2
  newton xx =
    let y = (xx + m `div` xx) `div` 2
     in if y < xx then newton y else xx

-- | 把自然数展开成 d 个坐标（尾零隐式）。
tupleN :: Integer -> Integer -> [Integer]
tupleN n0 d = go n0 d []
 where
  go n dd acc
    | n /= 0 && dd > 0 = let (x, rest) = pairCant n in go rest (dd - 1) (acc ++ [x])
    | n /= 0 = acc ++ [n]
    | otherwise = acc

-- | 隐式尾零的字典序：a < b。
lessT :: [Integer] -> [Integer] -> Bool
lessT a b = go 0
 where
  n = max (length a) (length b)
  go i
    | i >= n = False
    | x /= y = x < y
    | otherwise = go (i + 1)
   where
    x = idx a i
    y = idx b i
  idx xs i = if i < length xs then xs !! i else 0

-- ---------------------------------------------------------------------------
-- 自动机

-- | 读入一个字（下标 j，1 起），返回下一个状态；Nothing 表示该枝被拒绝。
advance :: Integer -> Integer -> Maybe AdmState -> Integer -> Maybe AdmState
advance k d st j = case st of
  Nothing -> error "不能在已归还的叶之后分枝"
  Just s -> case s of
    AdmRoot
      | d /= 0 && j == 1 -> step ""
      | otherwise -> tupleBranch Nothing
    AdmProof code -> step code
    AdmVerified delta mv ->
      let (v, w) = pairCant j
       in case mv of
            Just v0 | not (satisfies k delta v v0 w) -> Nothing
            _ -> Just (AdmVerified delta (Just v))
    AdmTuple mv -> tupleBranch mv
 where
  step code0
    | j < 1 || j > fromIntegral (length alphabet) = Just (AdmTuple Nothing)
    | otherwise =
        let code = code0 ++ [alphabet !! fromIntegral (j - 1)]
         in if fromIntegral (length code) < d
              then Just (AdmProof code)
              else case certificate k code of
                Just delta -> Just (AdmVerified delta Nothing)
                Nothing -> Just (AdmTuple Nothing)
  tupleBranch mv =
    let v = tupleN j d
     in case mv of
          Just v0 | not (lessT v v0) -> Nothing
          _ -> Just (AdmTuple (Just v))


