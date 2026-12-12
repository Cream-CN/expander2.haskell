-- Preview pPMPN (0209/0312) coordinate model; input ((a,b,c,v),...); see docs/FOS/OPEN.md Q-1.
module OmegaY.Fam.FOS.PreviewPPMPN
  ( PVariant (..)
  , baseP
  , expandP
  , ppmpnNotations
  ) where

import Data.List (sortOn)
import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation, textNotation)

data Item = Item {ia :: Int, ib :: Int, ic :: Int, iv :: Int}
  deriving (Eq, Show)

type Col = [Item]

type LItem = (Int, Item)

data PVariant = PVariant
  { pTag :: String
  , rdCol0 :: Bool     -- Q-1a: fall back to hiding row 0 when the column/position is missing
  , rdLegMax :: Bool   -- Q-1b: take the largest right-leg term of the order instead of failing
  }
  deriving (Eq, Show)

baseP :: PVariant
baseP = PVariant "ppmpn" False False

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

subO :: O -> O -> Maybe O
subO (p, q, z) (p0, q0, z0)
  | p == p0 && q == q0 && z >= z0 = Just (0, 0, z - z0)
  | p == p0 && q > q0 = Just (0, q - q0, z)
  | p > p0 = Just (p - p0, q, z)
  | otherwise = Nothing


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


colAt :: [Col] -> Int -> Either String Col
colAt cols x
  | x >= 1 && x <= length cols = Right (cols !! (x - 1))
  | otherwise = Left (" ERR:[Preview] Q-1 item " ++ show x ++ "  column does not exist")

lookupItem :: PVariant -> [Col] -> Int -> (Int, Int, Int) -> Either String (Maybe LItem)
lookupItem v cols x pos
  | x >= 1 && x <= length cols = Right ((,) x <$> lookupPos (cols !! (x - 1)) pos)
  | rdCol0 v = Right Nothing  -- row 0 hidden: a missing value counts as empty
  | otherwise = Left (" ERR:[Preview] Q-1 item " ++ show x ++ "  column does not exist")

lookupPos :: Col -> (Int, Int, Int) -> Maybe Item
lookupPos col (a, b, c) =
  case [q | q <- col, (ia q, ib q, ic q) == (a, b, c)] of
    (q : _) -> Just q
    [] -> Nothing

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

rootOf :: PVariant -> [Col] -> LItem -> Either String (Maybe LItem)
rootOf v cols li@(_, it)
  | ia it == 1 && ic it == 2 && ib it >= 1 = leftLegOf v cols li
  | otherwise = parentOf v cols li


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
