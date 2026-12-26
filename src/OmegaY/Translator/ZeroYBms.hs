-- Port of translator_0y_bms.hpp.
module OmegaY.Translator.ZeroYBms
  ( zeroYToBms
  , bmsToZeroY
  ) where

import Control.Monad (guard)
import Data.Char (digitToInt, isDigit)
import Data.List (foldl', intercalate)
import qualified Data.IntMap.Strict as Map

import OmegaY.Translator.Types (kNotSupported, kParseError, kRangeError)


(!!?) :: [a] -> Int -> Maybe a
xs !!? i
  | i < 0 = Nothing
  | otherwise = go i xs
  where
    go _ [] = Nothing
    go 0 (x : _) = Just x
    go k (_ : rest) = go (k - 1) rest

atDef :: a -> [a] -> Int -> a
atDef d xs i = maybe d id (xs !!? i)


asciiSpace :: Char -> Bool
asciiSpace c =
  c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\v' || c == '\f'

splitComma :: String -> [String]
splitComma s =
  case break (== ',') s of
    (a, _ : b) -> a : splitComma b
    (a, []) -> [a]

-- Matrix coordinates and parent indices are Ints, but sequence values can
-- grow as binomial coefficients even for shallow matrices. Keep the numeric
-- prefix grammar and use Integer in both directions, including while parsing.
integerPrefix :: String -> Maybe Integer
integerPrefix tok = do
  (sign, rest0) <- case tok of
    ('-' : r) -> Just (-1, r)
    ('+' : r) -> Just (1, r)
    _ -> Just (1, tok)
  let ds = takeWhile isDigit rest0
  guard (not (null ds))
  Just (sign * foldl' (\a d -> a * 10 + toInteger (digitToInt d)) 0 ds)

parseSequence :: String -> [Integer]
parseSequence str =
  [ v
  | part <- splitComma str
  , let tok = filter (not . asciiSpace) part
  , not (null tok)
  , Just v <- [integerPrefix tok]
  ]

findChar :: Char -> String -> Maybe Int
findChar c = go 0
  where
    go _ [] = Nothing
    go i (x : xs)
      | x == c = Just i
      | otherwise = go (i + 1) xs

findLastChar :: Char -> String -> Maybe Int
findLastChar c = go Nothing 0
  where
    go acc _ [] = acc
    go acc i (x : xs) = go (if x == c then Just i else acc) (i + 1) xs

extractSequence :: String -> [Integer]
extractSequence inp =
  case (findChar '(' inp, findLastChar ')' inp) of
    (Just lp, Just rp)
      | rp > lp -> parseSequence (take (rp - lp - 1) (drop (lp + 1) inp))
    _ -> parseSequence inp


data Level = Level
  { lvVal :: [Integer]
  , lvPar :: [Maybe Int]
  }

computeParents :: [Level] -> [Maybe Int]
computeParents levels = map (uncurry parent) indexed
  where
    lv = length levels - 1
    cur = last levels
    vals = lvVal cur
    indexed = zip [(0 :: Int) ..] vals
    below = case levels !!? (lv - 1) of
      Just b -> lvPar b
      Nothing -> []
    parent i vi =
      case [ j
           | j <- [i - 1, i - 2 .. 0]
           , Just vj <- [vals !!? j]
           , vj < vi
           , lv == 0 || ancestor i j
           ] of
        (j : _) -> Just j
        [] -> Nothing
    ancestor i j = walk i
      where
        walk c
          | c == j = True
          | otherwise = case below !!? c of
              Just (Just c') -> walk c'
              _ -> False

renumber :: [Level] -> [[Int]]
renumber levels = map renumOne (zip [(0 :: Int) ..] levels)
  where
    h = length levels
    renumOne (l, lvl)
      | l == h - 1 = replicate (length (lvVal lvl)) 0
      | otherwise =
          let par = lvPar lvl
              vals =
                [ case par !!? i of
                    Just (Just p) -> maybe 0 (+ 1) (vals !!? p)
                    _ -> 0
                | i <- [0 .. length par - 1]
                ]
           in vals

render :: [Level] -> String
render levels =
  if rows <= 0
    then ""
    else concatMap renderCol [0 .. cols - 1]
  where
    h = length levels
    rows = h - 1
    cols = case levels of (l0 : _) -> length (lvVal l0); [] -> 0
    rs = renumber levels
    renderCol c =
      "(" ++ intercalate "," [show (atDef 0 (atDef [] rs l) c) | l <- [h - 2, h - 3 .. 0]] ++ ")"

forward :: [Integer] -> Either String String
forward seq = go [Level seq par0] 0
  where
    n = length seq
    par0 = computeParents [Level seq (replicate n Nothing)]
    go levels guard
      | all (== 1) topVal = Right (render levels)
      | guard + 1 > 64 = Left kNotSupported
      | otherwise = go nextLevels (guard + 1)
      where
        cur = last levels
        topVal = lvVal cur
        nxtVal =
          [ case lvPar cur !!? i of
              Just (Just p) -> v - atDef v (lvVal cur) p
              _ -> v
          | (i, v) <- zip [0 ..] topVal
          ]
        nextRaw = Level nxtVal (replicate (length topVal) Nothing)
        nextLevel = nextRaw {lvPar = computeParents (levels ++ [nextRaw])}
        nextLevels = levels ++ [nextLevel]

zeroYToBms :: String -> Either String String
zeroYToBms input =
  let seq = extractSequence input
   in if null seq || any (<= 0) seq
        then Left kParseError
        else forward seq


firstScan :: String -> Int
firstScan = go False 0 0
  where
    go _ _ nr [] = nr
    go inPar rowCnt nr (ch : rest)
      | ch == '[' = nr
      | ch == '(' = go True 1 nr rest
      | ch == ',' = go inPar (if inPar then rowCnt + 1 else rowCnt) nr rest
      | ch == ')' =
          go False 0 (if inPar && rowCnt > nr then rowCnt else nr) rest
      | otherwise = go inPar rowCnt nr rest

-- 128/64 row caps follow the C++ fixed buffers; writes past them land in a Map.
secondScan :: String -> Int -> [[Integer]]
secondScan s nr = reverse colsRev
  where
    initState = (0, False, False, Map.empty, [], False)
    (_, _, _, _, colsRev, _) = foldl' step initState s
    step (row, hd, neg, cur, cols, stopped) ch
      | stopped = (row, hd, neg, cur, cols, True)
      | otherwise = case ch of
          '(' -> (0, False, False, cur, cols, False)
          ',' -> (row + 1, False, False, cur, cols, False)
          ')' ->
            let row' = row + 1
                vals =
                  [ if r < row' then Map.findWithDefault 0 r cur else 0
                  | r <- [0 .. nr - 1]
                  ]
             in (0, False, False, cur, vals : cols, False)
          '[' -> (row, hd, neg, cur, cols, True)
          d
            | isDigit d ->
                if row >= 128
                  then (row, hd, neg, cur, cols, False)
                  else
                    let cur' = if not hd then Map.insert row 0 cur else cur
                        prev = Map.findWithDefault 0 row cur'
                        cur'' = Map.insert row (prev * 10 + toInteger (digitToInt d)) cur'
                     in (row, True, False, cur'', cols, False)
          '-' ->
            if row < 64 && not hd
              then (row, True, True, Map.insert row 0 cur, cols, False)
              else (row, hd, neg, cur, cols, False)
          c
            | asciiSpace c -> (row, hd, neg, cur, cols, False)
          _ -> (row, False, neg, cur, cols, False)

parseBmsMatrix :: String -> (Int, Int, [[Integer]])
parseBmsMatrix s =
  let nr = firstScan s
   in if nr <= 0
        then (0, 0, [])
        else
          let cols = secondScan s nr
              ncols = length cols
           in (nr, ncols, cols)

buildParents :: Int -> Int -> [[Integer]] -> Either String [[Maybe Int]]
buildParents rows cols mat = mapM level [0 .. rows - 1]
  where
    level l =
      let mrow = rows - 1 - l
       in mapM (colParent mrow) [0 .. cols - 1]
    colParent mrow i =
      let d = matVal (i, mrow)
       in if d <= 0
            then Right Nothing
            else case [ j | j <- [i - 1, i - 2 .. 0], matVal (j, mrow) == d - 1 ] of
              (j : _) -> Right (Just j)
              [] -> Left kRangeError
    matVal (c, r) = maybe 0 id (mat !!? c >>= (!!? r))

descend :: Int -> Int -> [Integer] -> [[Maybe Int]] -> [[Integer]]
descend rows cols top parents = go 0
  where
    go l
      | l == rows = [top]
      | otherwise =
          let next@(above : _) = go (l + 1)
              parL = atDef [] parents l
              cur =
                [ atDef 0 above i + maybe 0 (atDef 0 cur) parI
                | i <- [0 .. cols - 1]
                , let parI = atDef Nothing parL i
                ]
           in cur : next

reverseBms :: Int -> Int -> [[Integer]] -> Either String String
reverseBms rows cols mat = do
  parents <- buildParents rows cols mat
  let d0 = atDef [] (descend rows cols (replicate cols 1) parents) 0
  Right (intercalate "," (map show d0))

bmsToZeroY :: String -> Either String String
bmsToZeroY input =
  let (rows, cols, mat) = parseBmsMatrix input
   in  -- empty matrix first, then the detail: C++ returns a parse error when m.empty()
-- kRangeError survives only when depth d>0 and no depth d-1 column exists.
      if rows == 0 || cols == 0
        then Left kParseError
        else if rows > 128
          then Left kRangeError
          else reverseBms rows cols mat
