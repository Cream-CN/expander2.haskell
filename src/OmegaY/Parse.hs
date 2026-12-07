module OmegaY.Parse
  ( parseSequence
  , parseIntStrict
  , seqToString
  , parseMatrix
  , matrixToString
  , parseBMCols
  , digitsToInt
  ) where

import Data.Char (isDigit, isSpace)
import Data.List (dropWhileEnd)
import OmegaY.Matrix

parseSequence :: String -> [Int]
parseSequence s =
  [ v
  | part <- splitOn ',' s
  , let tok = filter (not . isSpace) part
  , not (null tok)
  , Just v <- [stoi tok]
  ]

-- 对齐 std::stoi：前导可带正负号；溢出 int32 视为失败（C++ 的 out_of_range 同样
-- 被 catch 掉）。平台 Int 是 64 位，所以这里必须显式夹到 32 位边界。
parseIntStrict :: String -> Maybe Int
parseIntStrict s0 =
  let hs = dropWhile isSpace s0
      (sign, rest0) = case hs of
        ('-' : r) -> (-1, r)
        ('+' : r) -> (1, r)
        _ -> (1, hs)
      (ds, _) = span isDigit rest0
   in if null ds
        then Nothing
        else
          let v = sign * digitsToInt ds
           in if v < -2147483648 || v > 2147483647 then Nothing else Just v

stoi :: String -> Maybe Int
stoi s0 =
  case s0 of
    ('-' : rest) -> negate <$> unsigned rest
    ('+' : rest) -> unsigned rest
    _ -> unsigned s0
 where
  unsigned s =
    let (ds, _) = span isDigit s
     in if null ds then Nothing else Just (digitsToInt ds)

digitsToInt :: String -> Int
digitsToInt = foldl (\a c -> a * 10 + fromEnum c - fromEnum '0') 0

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

-- 两遍扫描：先由 '[' 之前括号内的最大逗号数定行数，再逐字符累积落列。
parseMatrix :: String -> (Matrix, Maybe Int)
parseMatrix s =
  let nr = maxRowCount s
   in if nr <= 0
        then (emptyMatrix, Nothing)
        else
          let (cols, mterm) = secondPass nr s
           in (fromColumns cols, mterm)

-- 第一遍：统计行数。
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

-- 第二遍：逐字符累积数字，遇 ')' 落列。负号照抄 C++ 的处理：只置 sign，从不参与
-- 计算，所以 '-' 只当成「已见到数字」，结果按非负解析。
secondPass :: Int -> String -> ([[Int]], Maybe Int)
secondPass nr s0 = go 0 [] Nothing (replicate nr 0) False s0
 where
  go :: Int -> [[Int]] -> Maybe Int -> [Int] -> Bool -> String -> ([[Int]], Maybe Int)
  go _ cols mterm _ _ [] = (reverse cols, mterm)
  go row cols mterm cur hasDigit (c : rest) =
    case c of
      '(' -> go 0 cols mterm (replicate nr 0) False rest
      ',' -> go (row + 1) cols mterm cur False rest
      ')' ->
        let col = take nr (cur ++ repeat 0)
         in go 0 (col : cols) mterm (replicate nr 0) False rest
      '[' ->
        let ds = takeWhile isDigit rest
         in (reverse cols, Just (if null ds then 0 else digitsToInt ds))
      _ | isDigit c ->
            -- C++ 列缓冲固定 128 行：越界后继续吃字符，但不再写值。
            if row >= 128
              then go row cols mterm cur hasDigit rest
              else
                let prev = if not hasDigit || row >= nr then 0 else cur !! row
                    v = 10 * prev + (fromEnum c - fromEnum '0')
                    cur' = if row < nr then replaceAt row v cur else cur
                 in go row cols mterm cur' True rest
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
   in [ [ digitsToInt ds | ds <- numberGroups col ]
      | col <- parens body
      ]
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
