-- | FOS 族共享语法层：嵌套序列的解析、打印与基础度量。
--
--   语法（纯 ASCII）：
--
--   > term  = number | "(" [ term { "," term } ] ")"
--   > expr  = term
--
--   语义上 @term@ 是文章里的“项/序列”：@N n@ 是自然数项，@S xs@ 是序列项。
--   本模块只做语法与结构度量，不实现任何记号的展开。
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

-- | 项：自然数或序列。
data Term
  = N !Int
  | S [Term]
  deriving (Eq, Show)

errParse, errEmpty, errBudget :: String
errParse = "ERR:FOS 解析失败，请使用 ASCII 括号与逗号"
errEmpty = "ERR:FOS 表达式为空"
errBudget = "ERR:FOS 表达式超出预算"

-- | 解析顶层表达式。允许省略最外层括号（此时按单项处理）。
parseExpr :: String -> Either String Term
parseExpr s0
  | null (dropWhile isSpace s0) = Left errEmpty
  | otherwise = do
      (t, rest) <- parseTerm 0 (dropWhile isSpace s0)
      case dropWhile isSpace rest of
        [] -> Right t
        _ -> Left errParse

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

-- | 打印项。
renderTerm :: Term -> String
renderTerm (N n) = show n
renderTerm (S xs) = "(" ++ intercalateComma (map renderTerm xs) ++ ")"

-- | 顶层打印统一带外层括号（空序列打印为 @()@）。
renderTop :: Term -> String
renderTop t@(S _) = renderTerm t
renderTop t = renderTerm (S [t])

intercalateComma :: [String] -> String
intercalateComma [] = ""
intercalateComma [x] = x
intercalateComma (x : xs) = x ++ "," ++ intercalateComma xs

-- | 最靠右的自然数及其相对深度（直接子项为 1，向内一层加 1）。
lastNatural :: Term -> Maybe (Int, Int)
lastNatural (N v) = Just (v, 0)
lastNatural (S []) = Nothing
lastNatural (S xs) = do
  (v, d) <- lastNatural (last xs)
  pure (v, d + 1)

-- | 序列阶数：按 fos1 p3 的“末数”规则。
--
--   末数是 k 阶元素时，末数为 1 则阶数为 k-1，否则为 k。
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

-- | 自然数项的标准写法 @n = (0,1,...,n-1)@（FOSnn 的简写约定）。
natTerm :: Int -> Term
natTerm n = S [N i | i <- [0 .. n - 1]]

isNat :: Term -> Bool
isNat (N _) = True
isNat _ = False

asSeq :: Term -> Maybe [Term]
asSeq (S xs) = Just xs
asSeq _ = Nothing

-- | bFOS 的结构比较：先按元素逐个字典序；双方都是自然数时按数值；
--   自然数与序列比较时，把自然数按 @(0,1,...,n-1)@ 展开后再比。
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

-- | 严格比较：自然数与序列不互相展开，形状不同直接按“自然数 < 序列”定序。
--   仅用于需要稳定全序的容器；语义比较请用 'cmpTerm'。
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
