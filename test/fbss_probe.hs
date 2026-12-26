-- | FBSS 差分探针：逐行读 “op<TAB>文本<TAB>n”，输出一行结果。
module Main (main) where

import Control.Exception (SomeException, evaluate, try)
import System.IO

import OmegaY.Fam.Fbss.Zomega

main :: IO ()
main = do
  hSetEncoding stdin utf8
  hSetEncoding stdout utf8
  hSetBuffering stdout NoBuffering
  loop

loop :: IO ()
loop = do
  eof <- isEOF
  if eof
    then pure ()
    else do
      line <- getLine
      r <- try (evaluate (lengthS (run line))) :: IO (Either SomeException Int)
      case r of
        Right _ -> putStrLn (run line)
        Left e -> putStrLn ("ERR: " ++ oneLine (show e))
      loop
 where
  oneLine = map (\c -> if c == '\n' || c == '\r' then ' ' else c)

lengthS :: String -> Int
lengthS = length

run :: String -> String
run line = case splitTabs line of
  ["label", t] -> labelT (ingestText t)
  ["gloss", t] -> glossT (ingestText t)
  ["value", t] -> valueT (ingestText t)
  ["line", t] -> lineT (ingestText t)
  ["whole", t] -> wholeT (ingestText t)
  ["expand", t, n] -> labelT (expandT (ingestText t) (read n))
  ["limit", t] -> if isLimitT (ingestText t) then "true" else "false"
  ["arity", t] -> maybe "null" show (arityT (ingestText t))
  ["cmp", a, b] -> showInt (compareT (ingestText a) (ingestText b))
  ["parse", t] -> labelT (parseText t)
  _ -> "ERR: bad request"

showInt :: Ordering -> String
showInt LT = "-1"
showInt EQ = "0"
showInt GT = "1"

splitTabs :: String -> [String]
splitTabs s = case break (== '\t') s of
  (a, []) -> [a]
  (a, _ : rest) -> a : splitTabs rest
