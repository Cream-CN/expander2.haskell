module OmegaY.Fam.Gms.Common
  ( FMat
  , Col
  , GmsM
  , throwGms
  , val
  , rowCount
  , cloneCol
  , clone
  , zeroCol
  , isZeroCol
  , addCols
  , addMat
  , scaleMat
  , colCompare
  , matCompare
  , suffixCompare
  , compareI
  , highestNonzeroRow
  , maxEntry
  , trimZeroRows
  , fmatToString
  , fromMatrix
  , parseBmExpr
  , kParseError
  , BmExpr (..)
  ) where

import Data.IntSet (IntSet)
import qualified Data.IntSet as IS
import Data.List (dropWhileEnd, foldl')
import OmegaY.Matrix
import OmegaY.Fam.Bmlike.Share (BmExpr (..), kParseError, parseBm)

type Col = [Int]
type FMat = [Col]

type GmsM = Maybe

throwGms :: GmsM a
throwGms = Nothing

-- The same column view as repeated `val` lookups, built with a single traversal.
padCol :: Int -> Col -> Col
padCol rows = go rows
 where
  go 0 _ = []
  go n (x : xs) = x : go (n - 1) xs
  go n [] = 0 : go (n - 1) []

val :: Col -> Int -> Int
val col r
  | r < 0 = 0
  | otherwise = case drop r col of
      (x : _) -> x
      [] -> 0

rowCount :: FMat -> Int
rowCount = foldl' (\m col -> max m (length col)) 1

cloneCol :: Col -> Int -> Col
cloneCol col rows = padCol rows col

clone :: FMat -> Int -> FMat
clone a rows = map (padCol rows) a

zeroCol :: Int -> Col
zeroCol n = replicate n 0

isZeroCol :: Col -> Int -> Bool
isZeroCol col rows = go rows col
 where
  go 0 _ = True
  go _ [] = True
  go n (x : xs) = x == 0 && go (n - 1) xs

addCols :: Col -> Col -> Int -> Col
addCols a b rows = go rows a b
 where
  go 0 _ _ = []
  go n (x : xs) (y : ys) = (x + y) : go (n - 1) xs ys
  go n (x : xs) [] = x : go (n - 1) xs []
  go n [] (y : ys) = y : go (n - 1) [] ys
  go n [] [] = 0 : go (n - 1) [] []

addMat :: FMat -> FMat -> Int -> GmsM FMat
addMat a b rows
  | length a /= length b = throwGms
  | otherwise = Just (zipWith (\x y -> addCols x y rows) a b)

scaleCol :: Int -> Int -> Col -> Col
scaleCol s rows = go rows
 where
  go 0 _ = []
  go n (x : xs) = (x * s) : go (n - 1) xs
  go n [] = 0 : go (n - 1) []

scaleMat :: FMat -> Int -> Int -> FMat
scaleMat a s rows = map (scaleCol s rows) a

compareI :: Int -> Int -> Int
compareI x y = if x == y then 0 else if x < y then (-1) else 1

compareFrom :: Int -> Col -> Col -> Int -> Int
compareFrom start a b rows = go r0 (drop r0 a) (drop r0 b)
 where
  r0 = max 0 start
  go r xs ys
    | r >= rows = 0
    | av /= bv = compareI av bv
    | otherwise = go (r + 1) (tl xs) (tl ys)
   where
    av = hd xs
    bv = hd ys
  hd (x : _) = x
  hd [] = 0
  tl (_ : t) = t
  tl [] = []

colCompare :: Col -> Col -> Int -> Int
colCompare a b rows = compareFrom 0 a b rows

matCompare :: FMat -> FMat -> Int
matCompare a b = go a b
 where
  rows = max (rowCount a) (rowCount b)
  go (x : xs) (y : ys) =
    let cmp = colCompare x y rows
     in if cmp /= 0 then cmp else go xs ys
  go xs ys = compareI (length xs) (length ys)

suffixCompare :: Col -> Col -> Int -> Int -> Int
suffixCompare a b start rows = compareFrom start a b rows

highestNonzeroRow :: Col -> Int -> Int
highestNonzeroRow col rows = go 1 0 col
 where
  go r best xs
    | r > rows = best
    | otherwise = case xs of
        [] -> best
        (v : vs) -> go (r + 1) (if v /= 0 then r else best) vs

maxEntry :: FMat -> Int -> Int
maxEntry a rows = maximum (0 : [ v | col <- a, v <- take rows col ])

trimZeroRows :: FMat -> FMat
trimZeroRows a
  | null a = []
  | otherwise =
      let rows = rowCount a
          keptSet :: IntSet
          keptSet = nonzeroRowSet rows a
       in if IS.null keptSet
            then
              if rows == 1 && all singleEntry a
                then a
                else [ selectRows (IS.singleton 0) rows col | col <- a ]
            else
              if IS.size keptSet == rows && all (\col -> length col == rows) a
                then a
                else [ selectRows keptSet rows col | col <- a ]
 where
  singleEntry [_] = True
  singleEntry _ = False
  nonzeroRowSet rows0 = goCols IS.empty
   where
    goCols s [] = s
    goCols s (col : cs) = goCols (scan s 0 col) cs
    scan s _ [] = s
    scan s r (v : vs)
      | r >= rows0 = s
      | v /= 0 = scan (IS.insert r s) (r + 1) vs
      | otherwise = scan s (r + 1) vs
  selectRows kept rows0 col = go 0 col
   where
    go r xs
      | r >= rows0 = []
      | otherwise = case xs of
          (v : vs) ->
            if IS.member r kept then v : go (r + 1) vs else go (r + 1) vs
          [] ->
            if IS.member r kept then 0 : go (r + 1) [] else go (r + 1) []

fmatToString :: FMat -> String
fmatToString a = concatMap fmt a
 where
  fmt col =
    let trimmed = dropWhileEnd (== 0) col
     in '('
          : (if null trimmed then "0" else joinVals (map show trimmed))
              ++ ")"
  joinVals [] = []
  joinVals [x] = x
  joinVals (x : xs) = x ++ "," ++ joinVals xs

fromMatrix :: Matrix -> FMat
fromMatrix m =
  [ [ matAt m r c | r <- [0 .. matRows m - 1] ]
  | c <- [0 .. matCols m - 1]
  ]

parseBmExpr :: String -> Maybe BmExpr
parseBmExpr = parseBm