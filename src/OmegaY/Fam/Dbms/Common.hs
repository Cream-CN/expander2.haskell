{-# LANGUAGE OverloadedStrings #-}
module OmegaY.Fam.Dbms.Common
  ( Err
  , errParse
  , errResource
  , skipSp
  , skipIdx
  , parseNum
  , expect
  , parseCol
  , dropTrailing
  , sgn
  , cmpI
  ) where

errParse :: String
errParse = "parse failed; check for full-width parentheses, commas or semicolons"

errResource :: String
errResource = "expansion exceeded resource limits (expression or index too large)"

type Err = String

cmpI :: Int -> Int -> Int
cmpI a b = if a < b then -1 else if a > b then 1 else 0

sgn :: Int -> Int
sgn v = if v < 0 then -1 else if v > 0 then 1 else 0

skipSp :: String -> String
skipSp = dropWhile (== ' ')

skipIdx :: String -> String
skipIdx (':' : rest) = takeWhile (`elem` ("0123456789" :: String)) (skipSp rest)
skipIdx s = s

parseNum :: String -> Maybe (Int, String)
parseNum s =
  case span (`elem` ("0123456789" :: String)) (skipSp s) of
    ([], _) -> Nothing
    (ds, rest) -> Just (read ds, rest)

expect :: Char -> String -> Maybe String
expect c (x : rest) | x == c = Just rest
expect _ _ = Nothing

parseCol :: (String -> Maybe (e, String)) -> String -> Maybe ([e], String)
parseCol entryP s0 = do
  s1 <- expect '(' (skipSp s0)
  let s2 = skipSp s1
  (entries, s3) <- case s2 of
    (')' : _) -> Just ([], s2)
    (':' : _) -> Just ([], s2)
    [] -> Just ([], s2)
    _ -> do
      (e, s2') <- entryP s2
      entriesLoop s2' [e]
  let s4 = skipIdx (skipSp s3)
  s5 <- expect ')' s4
  Just (entries, s5)
  where
    entriesLoop s acc =
      case skipSp s of
        (',' : r) ->
          let sr = skipSp r
           in case sr of
                (')' : _) -> Just (reverse acc, sr)
                _ -> do
                  (e, sr') <- entryP sr
                  entriesLoop sr' (e : acc)
        _ -> Just (reverse acc, skipSp s)

dropTrailing :: [e] -> (e -> Int) -> [e]
dropTrailing entries valOf =
  reverse (dropWhile ((== (-1)) . valOf) (reverse entries))
