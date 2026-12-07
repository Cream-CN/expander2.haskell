module OmegaY.Fam.FOS.Syntax
  ( Term (..)
  , parseExpr
  , renderTerm
  , renderTop
  , lastNatural
  , termLevel
  , termSize
  , termDepth
  , cmpTerm
  , cmpTermStrict
  , natTerm
  , isNat
  , asSeq
  , errParse
  , errEmpty
  , errBudget
  ) where

import Data.Char (isDigit, isSpace)

data Term
  = N !Int
  | S [Term]
  deriving (Eq, Show)

errParse, errEmpty, errBudget :: String
errParse = "ERR:FOS parse failed; use ASCII parentheses and commas"
errEmpty = "ERR:FOS empty expression"
errBudget = "ERR:FOS expression budget exceeded"

parseExpr :: String -> Either String Term
parseExpr s0
  | null (dropWhile isSpace s0) = Left errEmpty
  | otherwise = do
      (t, rest) <- parseTerm 0 (dropWhile isSpace s0)
      case dropWhile isSpace rest of
        [] -> Right t
        _ -> Left errParse

-- 预算：嵌套深度 128、数字 10 位、int32 上限，超出按 errBudget 报错。
parseTerm :: Int -> String -> Either String (Term, String)
parseTerm d s
  | d > 128 = Left errBudget
  | otherwise =
      case s of
        [] -> Left errParse
        (c : cs)
          | c == '(' -> parseList (d + 1) cs
          | isDigit c ->
              let (ds, rest) = span isDigit s
               in if length ds > 10
                    then Left errBudget
                    else
                      let v = foldl (\a x -> a * 10 + fromEnum x - fromEnum '0') 0 ds
                       in if v > 2147483647 then Left errBudget else Right (N v, rest)
          | isSpace c -> parseTerm d cs
          | otherwise -> Left errParse

parseList :: Int -> String -> Either String (Term, String)
parseList d s =
  case dropWhile isSpace s of
    (')' : rest) -> Right (S [], rest)
    xs -> go [] xs
 where
  go acc ys =
    case dropWhile isSpace ys of
      [] -> Left errParse
      (')' : rest) -> Right (S (reverse acc), rest)
      zs -> do
        (t, rest1) <- parseTerm d zs
        case dropWhile isSpace rest1 of
          (',' : rest2) -> go (t : acc) rest2
          (')' : rest2) -> Right (S (reverse (t : acc)), rest2)
          _ -> Left errParse

renderTerm :: Term -> String
renderTerm (N n) = show n
renderTerm (S xs) = "(" ++ intercalateComma (map renderTerm xs) ++ ")"

renderTop :: Term -> String
renderTop t@(S _) = renderTerm t
renderTop t = renderTerm (S [t])

intercalateComma :: [String] -> String
intercalateComma [] = ""
intercalateComma [x] = x
intercalateComma (x : xs) = x ++ "," ++ intercalateComma xs

lastNatural :: Term -> Maybe (Int, Int)
lastNatural (N v) = Just (v, 0)
lastNatural (S []) = Nothing
lastNatural (S xs) = do
  (v, d) <- lastNatural (last xs)
  pure (v, d + 1)

-- 阶数按末数规则：末数为 1 时节数 = 深度 - 1，否则 = 末数深度。
termLevel :: Term -> Int
termLevel (N _) = 0
termLevel (S []) = 0
termLevel t@(S _) =
  case lastNatural t of
    Nothing -> 0
    Just (v, d) -> if v == 1 then max 0 (d - 1) else d

termSize :: Term -> Int
termSize (N _) = 1
termSize (S xs) = 1 + sum (map termSize xs)

termDepth :: Term -> Int
termDepth (N _) = 0
termDepth (S xs) = 1 + maximum (0 : map termDepth xs)

natTerm :: Int -> Term
natTerm n = S [N i | i <- [0 .. n - 1]]

isNat :: Term -> Bool
isNat (N _) = True
isNat _ = False

asSeq :: Term -> Maybe [Term]
asSeq (S xs) = Just xs
asSeq _ = Nothing

-- 自然数与序列比较时先把自然数展开成 (0,1,...,n-1) 再逐项字典序比较。
cmpTerm :: Term -> Term -> Ordering
cmpTerm = go
 where
  go (N a) (N b) = compare a b
  go a@(N _) b@(S _) = go (natTerm (fromN a)) b
  go a@(S _) b@(N _) = go a (natTerm (fromN b))
  go (S xs) (S ys) = lexGo xs ys

  lexGo [] [] = EQ
  lexGo [] _ = LT
  lexGo _ [] = GT
  lexGo (x : xs) (y : ys) =
    case go x y of
      EQ -> lexGo xs ys
      o -> o

  fromN (N v) = v
  fromN _ = 0

-- 只按形状：自然数一律 < 序列，两个方向都不展开。给需要稳定全序的容器用，
-- 语义比较用 cmpTerm。
cmpTermStrict :: Term -> Term -> Ordering
cmpTermStrict (N a) (N b) = compare a b
cmpTermStrict (N _) (S _) = LT
cmpTermStrict (S _) (N _) = GT
cmpTermStrict (S xs) (S ys) = lexGo xs ys
 where
  lexGo [] [] = EQ
  lexGo [] _ = LT
  lexGo _ [] = GT
  lexGo (x : xs) (y : ys) =
    case cmpTermStrict x y of
      EQ -> lexGo xs ys
      o -> o
