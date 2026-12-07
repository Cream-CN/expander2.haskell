-- [Preview] pPMPN（0209/0312）坐标模型假设版。
-- 输入用三层嵌套语法：((a,b,c,v),...)，外层=列，中层=项，内层=(坐标a,坐标b,阶c,值v)，
-- 要求 a²+b²>0、c≥1。输出同语法。
-- 实现范围：坐标/序型、父项、右腿项、同阶右腿项、左腿项四分支、根项、末列展开（单步，--term 为重复步数）。
-- 不实现：非末项展开（λ/U/ō 与提升项；U 定义中的 s 未定义，见 OPEN Q-1）、
-- 文本层 ,/* 分隔符歧义（0209 与 0312 的 b 坐标定义差异在本输入语法下不体现，两 id 引擎相同）。
-- Q-1 双读法：rdCol0（第 r 列/位不存在：回退隐藏第 0 行 vs 报错）、
-- rdLegMax（同阶右腿项不唯一：取序型最大 vs 报错）。
module OmegaY.Fam.FOS.PreviewPPMPN
  ( PVariant (..)
  , baseP
  , expandP
  , ppmpnNotations
  ) where

import Data.List (sortOn)
import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation, textNotation)

-- | 项：坐标 (a,b)、阶 c、值 v。列标由所在列给出。
data Item = Item {ia :: Int, ib :: Int, ic :: Int, iv :: Int}
  deriving (Eq, Show)

type Col = [Item]

-- | (列标, 项)。
type LItem = (Int, Item)

data PVariant = PVariant
  { pTag :: String
  , rdCol0 :: Bool -- Q-1a True=第 r 列/位不存在时回退隐藏第 0 行；False=报错
  , rdLegMax :: Bool -- Q-1b True=同阶右腿项不唯一取序型最大；False=报错
  }
  deriving (Eq, Show)

baseP :: PVariant
baseP = PVariant "ppmpn" False False

-- | 序型 ω²·b + ω·a + c，记作 (b,a,c)。
type O = (Int, Int, Int)

ordOf :: Item -> O
ordOf (Item a b c _) = (b, a, c)

posOf :: O -> (Int, Int, Int)
posOf (b, a, c) = (a, b, c)

addO :: O -> O -> O
addO (p0, q0, z0) (p1, q1, z1)
  | p1 > 0 = (p0 + p1, q1, z1)
  | q1 > 0 = (p0, q0 + q1, z1)
  | otherwise = (p0, q0, z0 + z1)

-- | 序数差：仅当 ord = base + α 有解时返回 α。
subO :: O -> O -> Maybe O
subO (p, q, z) (p0, q0, z0)
  | p == p0 && q == q0 && z >= z0 = Just (0, 0, z - z0)
  | p == p0 && q > q0 = Just (0, q - q0, z)
  | p > p0 = Just (p - p0, q, z)
  | otherwise = Nothing

-- 解析 / 渲染 ----------------------------------------------------------

parseItem :: Term -> Either String Item
parseItem (S [N a, N b, N c, N v])
  | a > 0 || b > 0, c >= 1, v >= 0 = Right (Item a b c v)
parseItem _ = Left "ERR:[Preview] pPMPN input format: (((a,b,c,v),...),...), requiring a^2+b^2>0 and c>=1"

parseState :: Term -> Either String [Col]
parseState (S cols) = mapM parseCol cols
parseState _ = Left "ERR:[Preview] pPMPN input must be a sequence of columns"

parseCol :: Term -> Either String Col
parseCol (S its) = mapM parseItem its
parseCol _ = Left "ERR:[Preview] pPMPN column must be a sequence of terms"

stateTerm :: [Col] -> Term
stateTerm = S . map (S . map (\(Item a b c v) -> S [N a, N b, N c, N v]))

-- 查询 ---------------------------------------------------------------

colAt :: [Col] -> Int -> Either String Col
colAt cols x
  | x >= 1 && x <= length cols = Right (cols !! (x - 1))
  | otherwise = Left (" ERR:[Preview] Q-1 item " ++ show x ++ "  column does not exist")

-- | 查列内的位。列不存在或位缺失按 Q-1a 读法处理。
lookupItem :: PVariant -> [Col] -> Int -> (Int, Int, Int) -> Either String (Maybe LItem)
lookupItem v cols x pos
  | x >= 1 && x <= length cols = Right ((,) x <$> lookupPos (cols !! (x - 1)) pos)
  | rdCol0 v = Right Nothing -- 隐藏第 0 行：缺失视为空
  | otherwise = Left (" ERR:[Preview] Q-1 item " ++ show x ++ "  column does not exist")

lookupPos :: Col -> (Int, Int, Int) -> Maybe Item
lookupPos col (a, b, c) =
  case [q | q <- col, (ia q, ib q, ic q) == (a, b, c)] of
    (q : _) -> Just q
    [] -> Nothing

-- | 父项：项 x(#)=n 的父项坐标为 n(#)。
parentOf :: PVariant -> [Col] -> LItem -> Either String (Maybe LItem)
parentOf v cols (_, it) = lookupItem v cols (iv it) (ia it, ib it, ic it)

ancestorsOf :: PVariant -> [Col] -> LItem -> [LItem]
ancestorsOf v cols = go (64 :: Int)
 where
  go 0 _ = []
  go n li =
    case parentOf v cols li of
      Right (Just p) | p /= li -> p : go (n - 1) p
      _ -> []

-- | 右腿项：同列中序型小于该项、且以“列标 = 该项的值”的项为祖先的最大项。
rightLegOf :: PVariant -> [Col] -> LItem -> Either String (Maybe LItem)
rightLegOf v cols (x, it) = do
  col <- colAt cols x
  let cands =
        [ q
        | q <- col
        , ordOf q < ordOf it
        , any (\anc -> fst anc == iv it) (ancestorsOf v cols (x, q))
        ]
  pure $ case cands of
    [] -> Nothing
    _ -> Just (x, maximumOn ordOf cands)

rightLegChain :: PVariant -> [Col] -> LItem -> Either String [LItem]
rightLegChain v cols = go (64 :: Int)
 where
  go 0 li = Right [li]
  go n li = do
    mr <- rightLegOf v cols li
    case mr of
      Nothing -> Right [li]
      Just r -> (li :) <$> go (n - 1) r

-- | 同阶右腿项：右腿链上序型最大的同阶项（不含自己）；不唯一按 Q-1b 读法。
sameOrderRightLeg :: PVariant -> [Col] -> LItem -> Either String (Maybe LItem)
sameOrderRightLeg v cols li = do
  chain <- rightLegChain v cols li
  let cands = [q | q <- drop 1 chain, ic (snd q) == ic (snd li)]
  case cands of
    [] -> Right Nothing
    _ ->
      let m = maximumOn (ordOf . snd) cands
          ties = [q | q <- cands, ordOf (snd q) == ordOf (snd m)]
       in if length ties > 1 && not (rdLegMax v)
            then Left "ERR:[Preview] Q-1 right-leg term of the same order is not unique"
            else Right (Just m)

-- | 左腿项（pPMPN §11.1 四分支）。
leftLegOf :: PVariant -> [Col] -> LItem -> Either String (Maybe LItem)
leftLegOf v cols li@(x, it)
  | (ia it, ib it, ic it) == (1, 0, 1) = lookupItem v cols (x - 1) (0, 0, 1)
  | (ia it, ib it, ic it) == (1, 0, 2) = lookupItem v cols (iv it) (1, 0, 1)
  | ia it == 1 && ib it >= 1 = do
      col <- colAt cols (iv it)
      let ls = [ib q | q <- col, ic q == ic it]
      if null ls
        then lookupItem v cols (iv it) (1, ib it, ic it)
        else do
          let y = min (maximum ls) (ic it)
          lookupItem v cols (iv it) (1, y, ic it)
  | otherwise = do
      mrl <- sameOrderRightLeg v cols li
      col <- colAt cols (iv it)
      let smaller = [ordOf q | q <- col, ordOf q < ordOf it]
          cands =
            [ordOf (snd rl) | Just rl <- [mrl]]
              ++ [o | not (null smaller), let o = maximum smaller]
      case cands of
        [] -> Left "ERR:[Preview] pPMPN no candidate for the left-leg term"
        _ -> do
          let target = minimum cands
          case [q | q <- col, ordOf q == target] of
            (q : _) -> Right (Just (iv it, q))
            [] -> lookupItem v cols (iv it) (posOf target)

-- | 根项：末项位于 x(1,b+1)2（a=1、阶 2、b≥1）则取左腿项，否则取父项。
rootOf :: PVariant -> [Col] -> LItem -> Either String (Maybe LItem)
rootOf v cols li@(_, it)
  | ia it == 1 && ic it == 2 && ib it >= 1 = leftLegOf v cols li
  | otherwise = parentOf v cols li

-- 展开 ---------------------------------------------------------------

-- | 末列展开（单步）：删末项，把根项所在列里序型 C(根项)+α 的项复制到 C(原末项)+α 的位置。
-- 仅实现 11.2 的“末列展开”；非末项展开不实现（见模块头）。
stepExpand :: PVariant -> [Col] -> Either String [Col]
stepExpand v cols = do
  let x = length cols
  lastCol <- colAt cols x
  case reverse lastCol of
    [] -> Left "ERR:[Preview] pPMPN last column is empty"
    (it : _) -> do
      mroot <- rootOf v cols (x, it)
      case mroot of
        Nothing -> Left "ERR:[Preview] pPMPN root term not found"
        Just (rx, rt) -> do
          rcol <- colAt cols rx
          let pat =
                [ (addO (ordOf it) alpha, q)
                | q <- rcol
                , Just alpha <- [subO (ordOf q) (ordOf rt)]
                ]
              moved =
                [ let (a', b', c') = posOf o
                   in Item a' b' c' (iv q)
                | (o, q) <- pat
                ]
              newLast = sortOn ordOf (init lastCol ++ moved)
          Right (take (x - 1) cols ++ [newLast])

expandP :: PVariant -> Term -> Int -> Either String Term
expandP v t n0 = do
  st <- parseState t
  st' <- loop st (min 8 (max 1 n0))
  pure (stateTerm st')
 where
  loop st 0 = Right st
  loop st k = do
    st' <- stepExpand v st
    loop st' (k - 1)

maximumOn :: Ord b => (a -> b) -> [a] -> a
maximumOn f = foldr1 (\a b -> if f a >= f b then a else b)

-- 记号 ---------------------------------------------------------------

ppmpnNotations :: [Notation]
ppmpnNotations =
  [ pv "pv-ppmpn-0209" " [Preview]pPMPN 0209 baseline" baseP
  , pv "pv-ppmpn-0312" " [Preview]pPMPN 0312 baseline" baseP
  , pv "pv-ppmpn-col0" " [Preview]pPMPN row-0 fallback" baseP{rdCol0 = True}
  , pv "pv-ppmpn-leg-max" " [Preview]pPMPN same-order right leg takes max" baseP{rdLegMax = True}
  ]
 where
  pv ident name vr =
    textNotation
      ident
      name
      ["FOS", "PMPN", "Preview", " hypothetical"]
      ( \txt n ->
          case parseExpr txt of
            Left e -> e
            Right t ->
              case expandP vr t n of
                Left e -> e
                Right r -> renderTop r
      )
      ""
