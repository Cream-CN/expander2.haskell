-- | Text surface for WBM: the JS "parse" and the JS "counts" / "list" printers.
--
-- Accepted input, exactly the branches of the JS "parse" that are kept:
--
--   * a count sequence, "1,3,5,8" (comma or whitespace separated);
--   * a column list starting with "[]", "[] [2:0;1;0] ..." (whitespace
--     ignored), which must round-trip through "recover";
--   * the seed sugar "S4[3][1]", i.e. seed 4 then two widening steps.
--
-- Dropped, as requested: "TOP" / "WBM" / "Limit of WBM" / "∞", and "0" / "∅".
-- Output is the count sequence, the JS primary display ("counts"); an empty
-- matrix prints "0" but is not accepted back as input.
module OmegaY.Fam.Wbm.WbmText
  ( wbmExpandText
  , parseWbm
  , countsText
  , listText
  ) where

import Data.Char (isDigit, isSpace)
import Data.List (foldl', intercalate, isPrefixOf, sortOn)
import qualified Data.Map.Strict as M
import Text.Read (readMaybe)

import OmegaY.Fam.Wbm.WbmCore

kBadList :: String
kBadList = "wbm: column list is not standard"

kParse :: String
kParse = "wbm: expected a count sequence, a column list, or S<n>[...]"

-- | FS(text,n): parse one expression and expand it n times.
wbmExpandText :: String -> Int -> String
wbmExpandText text term
  | term < 1 = error "wbm: term must be a positive integer"
  | otherwise = countsText (widen (parseWbm text) term Nothing)

parseWbm :: String -> [Col]
parseWbm input
  | length input > 2500000 = error "wbm: input too long"
  | "[]" `isPrefixOf` s = parseList s
  | Just (n, steps) <- parseSeedForm s =
      foldl' (\a t -> widen a t Nothing) (seed n) steps
  | Just toks <- countTokensChecked s = recover (map readNat toks)
  | otherwise = error kParse
  where
    s = trim (normalize input)

normalize :: String -> String
normalize = replaceAll "->" "→" . map one
  where
    one '，' = ','
    one '；' = ';'
    one c = c

replaceAll :: String -> String -> String -> String
replaceAll pat rep = go
  where
    go [] = ""
    go s@(c : cs)
      | pat `isPrefixOf` s = rep ++ go (drop (length pat) s)
      | otherwise = c : go cs

trim :: String -> String
trim = dropWhile isSpace . reverse . dropWhile isSpace . reverse

readNat :: String -> Integer
readNat ds =
  case readMaybe ds :: Maybe Integer of
    Just v -> v
    Nothing -> error "wbm: input too long"

-- | Column list: every bracket group is [d:P;...] with only d and P read;
-- the rest is validated by the exact round-trip below, as in the JS source.
parseList :: String -> [Col]
parseList s =
  let exact = filter (not . isSpace) s
      chunks = bracketContents exact
      build i ch
        | null ch = emptyCol
        | otherwise = case parseHeader ch of
            Nothing -> error kBadList
            Just (d, ps)
              | d < 1 || d > maxD + 1 || length ps > i || any (>= i) ps ->
                  error kBadList
              | otherwise -> Col d ps 0 0 0 []
      partial = zipWith build [0 ..] chunks
      a = recover (countsOf partial)
   in if length chunks > maxWidth
        then error "wbm: input above the column limit"
        else
          if listText a /= exact then error kBadList else a

bracketContents :: String -> [String]
bracketContents = go
  where
    go [] = []
    go (c : cs)
      | c /= '[' = go cs
      | otherwise = case span (/= ']') cs of
          (inside, ']' : rest)
            | '[' `notElem` inside -> inside : go rest
          _ -> go cs

parseHeader :: String -> Maybe (Int, [Int])
parseHeader s0 = do
  let (pre, rest) = case break (== ':') s0 of
        (a, ':' : b) | not (null a) && all isDigit a -> (Just a, b)
        _ -> (Nothing, s0)
      (body, _after) = break (== ';') rest
  let parts = splitOn ',' body
  if null parts || any (\p -> null p || not (all isDigit p)) parts
    then Nothing
    else do
      let d = case pre of
            Just ds -> readNat ds
            Nothing -> 1
      Just (fromInteger d, map (fromInteger . readNat) parts)

splitOn :: Char -> String -> [String]
splitOn sep s = case break (== sep) s of
  (a, []) -> [a]
  (a, _ : b) -> a : splitOn sep b

-- | S<n>[i][j]... : seed n, then one widening per bracket.
parseSeedForm :: String -> Maybe (Int, [Int])
parseSeedForm s = case s of
  (c : rest) | c == 'S' || c == 's' -> do
    let (ds, r1) = span isDigit rest
    if null ds then Nothing else do
      steps <- brackets r1
      let n = readNat ds
      if n > toInteger (maxD + 2)
        then error "wbm: layer count above the limit"
        else
          if any (> toInteger maxWidth) steps
            then error "wbm: expansion count above the limit"
            else Just (fromInteger n, map fromInteger steps)
  _ -> Nothing
  where
    brackets [] = Just []
    brackets ('[' : cs) =
      let (ds, r1) = span isDigit cs
       in if null ds
            then Nothing
            else case r1 of
              (']' : r2) -> (readNat ds :) <$> brackets r2
              _ -> Nothing
    brackets _ = Nothing

-- | Count sequence: digits separated by one comma or one run of spaces.
countTokens :: String -> Maybe [String]
countTokens s
  | null s = Nothing
  | otherwise = go s
  where
    go str =
      let (ds, rest) = span isDigit str
       in if null ds
            then Nothing
            else case dropWhile isSpace rest of
              [] -> Just [ds]
              (',' : tl) -> (ds :) <$> go (dropWhile isSpace tl)
              other -> (ds :) <$> go other

countTokensChecked :: String -> Maybe [String]
countTokensChecked s = case countTokens s of
  Nothing -> Nothing
  Just toks
    | length toks > maxWidth -> error "wbm: input above the column limit"
    | any (\t -> length t > 1500) toks -> error "wbm: input too long"
    | otherwise -> Just toks

countsText :: [Col] -> String
countsText a
  | null a = "0"
  | otherwise = intercalate "," (map show (countsOf a))

listText :: [Col] -> String
listText a
  | null a = "0"
  | otherwise = concatMap columnText a

columnText :: Col -> String
columnText c
  | colD c <= 1 = "[" ++ joinComma (colP c) ++ "]"
  | otherwise =
      "["
        ++ show (colD c)
        ++ ":"
        ++ joinComma (colP c)
        ++ ";"
        ++ show (colQ c)
        ++ ";"
        ++ show (colB c)
        ++ ( if colB c == colA c
               then ""
               else "," ++ show (colA c) ++ ";" ++ edgesText c
           )
        ++ "]"

joinComma :: [Int] -> String
joinComma = intercalate "," . map show

edgesText :: Col -> String
edgesText c =
  intercalate
    ","
    [ show u ++ "→" ++ show v
        ++ (if length ks == colD c then "" else "@" ++ intercalate "." (map show ks))
    | ((u, v), (_, ks)) <- sortOn (\((_, _), (o, _)) -> o) (M.toList groups)
    ]
  where
    groups :: M.Map (Int, Int) (Int, [Int])
    groups = foldl' step M.empty (zip [0 ..] (colM c))
    step :: M.Map (Int, Int) (Int, [Int]) -> (Int, Triple)
         -> M.Map (Int, Int) (Int, [Int])
    step m (idx, (k, u, v)) =
      M.alter (Just . maybe (idx, [k]) (\(o, ks) -> (o, ks ++ [k]))) (u, v) m
