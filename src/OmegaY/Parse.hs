module OmegaY.Parse
  ( parseSequence
  , parseIntStrict
  , seqToString
  , parseMatrix
  , matrixToString
  , parseBMCols
  ) where

import Control.Monad (foldM)
import Data.Char (isDigit, isSpace)
import Data.Int (Int64)
import Data.List (dropWhileEnd)
import OmegaY.Matrix

parseSequence :: String -> [Int]
parseSequence s =
  [ v
  | part <- splitOn ',' s
  , let tok = filter (not . isSpace) part
  , not (null tok)
  , Just v <- [parseIntStrict tok]
  ]

-- std::stoi accepts a signed decimal prefix and throws on int32 overflow.
-- Bound each step before narrowing, including on 32-bit GHC.
parseIntStrict :: String -> Maybe Int
parseIntStrict text =
  let (negative, rest) = case dropWhile isSpace text of
        '-' : xs -> (True, xs)
        '+' : xs -> (False, xs)
        xs -> (False, xs)
      lim = if negative then 2147483648 else 2147483647
   in do
     n <- decimalUpTo lim (takeWhile isDigit rest)
     pure (fromIntegral (if negative then negate n else n))

decimalUpTo :: Int64 -> String -> Maybe Int64
decimalUpTo _ [] = Nothing
decimalUpTo lim ds = foldM (addDigit lim) 0 ds

addDigit :: Int64 -> Int64 -> Char -> Maybe Int64
addDigit lim n c
  | not (isDigit c) = Nothing
  | n > (lim - digit) `quot` 10 = Nothing
  | otherwise = Just (10 * n + digit)
  where digit = fromIntegral (fromEnum c - fromEnum '0')

splitOn :: Char -> String -> [String]
splitOn sep s = go s
 where
  go xs =
    let (a, b) = break (== sep) xs
     in case b of
          [] -> [a]
          (_ : rest) -> a : go rest

seqToString :: [Int] -> String
seqToString [] = "[]"
seqToString xs = intercalate' "," (map show xs)
 where
  intercalate' _ [] = []
  intercalate' _ [x] = x
  intercalate' sep (x : xs) = x ++ sep ++ intercalate' sep xs

parseMatrix :: String -> (Matrix, Maybe Int)
parseMatrix s =
  let nr = maxRowCount s
   in if nr <= 0
        then (emptyMatrix, Nothing)
        else
          case secondPass nr s of
            Nothing -> (emptyMatrix, Nothing)
            Just (cols, mterm) -> (fromColumns cols, mterm)

maxRowCount :: String -> Int
maxRowCount = go 0 0 False
 where
  go :: Int -> Int -> Bool -> String -> Int
  go nr rowCnt inParen [] = nr
  go nr rowCnt inParen (c : cs)
    | c == '[' = nr
    | c == '(' = go nr 1 True cs
    | c == ',' = go nr (if inParen then rowCnt + 1 else rowCnt) inParen cs
    | c == ')' = go (if inParen && rowCnt > nr then rowCnt else nr) rowCnt False cs
    | otherwise = go nr rowCnt inParen cs

secondPass :: Int -> String -> Maybe ([[Int]], Maybe Int)
secondPass nr s0 = go 0 [] Nothing (replicate nr 0) False s0
 where
  go :: Int -> [[Int]] -> Maybe Int -> [Int] -> Bool -> String -> Maybe ([[Int]], Maybe Int)
  go _ cols mterm _ _ [] = Just (reverse cols, mterm)
  go row cols mterm cur hasDigit (c : rest) =
    case c of
      '(' -> go 0 cols mterm (replicate nr 0) False rest
      ',' -> go (row + 1) cols mterm cur False rest
      ')' ->
        let col = take nr (cur ++ repeat 0)
         in go 0 (col : cols) mterm (replicate nr 0) False rest
      '[' ->
        let ds = takeWhile isDigit rest
         in do
           term <- if null ds then Just 0 else decimalUpTo 2147483647 ds
           pure (reverse cols, Just (fromIntegral term))
      _ | isDigit c ->
            -- C++ keeps a fixed 128-row column buffer: past the limit characters are still eaten, values are not
            if row >= 128
              then go row cols mterm cur hasDigit rest
              else do
                let prev = if not hasDigit || row >= nr then 0 else cur !! row
                v <- addDigit 2147483647 (fromIntegral prev) c
                let cur' = if row < nr then replaceAt row (fromIntegral v) cur else cur
                go row cols mterm cur' True rest
        | c == '-' -> go row cols mterm cur True rest
        | c `elem` " \t\n\r" -> go row cols mterm cur hasDigit rest
        | otherwise -> go row cols mterm cur False rest

replaceAt :: Int -> a -> [a] -> [a]
replaceAt i v xs = take i xs ++ [v] ++ drop (i + 1) xs

matrixToString :: Matrix -> Int -> String
matrixToString m term =
  concat
    [ "(" ++ intercalate' ","
        ([show v | v <- take (matRows m) (col ++ repeat 0)]) ++ ")"
    | col <- toColumns m
    ]
    ++ if term > 0 then "[" ++ show term ++ "]" else ""
 where
  intercalate' _ [] = []
  intercalate' _ [x] = x
  intercalate' sep (x : xs) = x ++ sep ++ intercalate' sep xs

parseBMCols :: String -> [[Int]]
parseBMCols s =
  let body = takeWhile (/= '[') s
   in maybe [] id (traverse (traverse (fmap fromIntegral . decimalUpTo 2147483647) . numberGroups) (parens body))
 where
  parens :: String -> [String]
  parens [] = []
  parens xs =
    case break (== '(') xs of
      (_, []) -> []
      (_, _ : rest) ->
        let (inside, after) = break (== ')') rest
         in inside : parens (drop 1 after)

  numberGroups :: String -> [String]
  numberGroups str = filter (not . null) (splitOn ',' str)
