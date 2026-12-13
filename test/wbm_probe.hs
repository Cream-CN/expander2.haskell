-- Probe for the WBM port: prints the surfaces of one expansion, or a whole
-- batch, for differential testing against WBM.ne-rewritten.js. CI runs
-- check_wbm.py instead; this file is the interactive counterpart.
--
--   wbm_probe counts|list|input-list <expr> <term>
--   wbm_probe batch          (stdin: one "term<TAB>expr" per line;
--                             stdout: "counts<TAB>list<TAB>parsed-list", or
--                             "ERR<TAB>message")
module Main (main) where

import Control.Exception (ErrorCall, SomeException, evaluate, try)
import Data.Char (isSpace)
import System.Environment (getArgs)
import System.IO (hSetBuffering, stdout, BufferMode (..))
import OmegaY.Fam.Wbm.WbmCore (widen)
import OmegaY.Fam.Wbm.WbmText (countsText, listText, parseWbm)

main :: IO ()
main = do
  hSetBuffering stdout LineBuffering
  args <- getArgs
  case args of
    ["batch"] -> mapM_ batchLine . lines =<< getContents
    [mode, expr, termS] -> do
      let term = read termS :: Int
      putStrLn $ case mode of
        "counts" -> countsText (widen (parseWbm expr) term Nothing)
        "list" -> listText (widen (parseWbm expr) term Nothing)
        "input-list" -> listText (parseWbm expr)
        _ -> "unknown mode"
    _ -> putStrLn "usage: wbm_probe counts|list|input-list <expr> <term>"

batchLine :: String -> IO ()
batchLine line
  | null line = pure ()
  | otherwise = do
      let (termS, rest) = break (== '\t') line
          expr = drop 1 rest
      r <- try (evaluate (forceTriple (run termS expr)))
      case r of
        Right s -> putStrLn s
        Left (e :: SomeException) -> putStrLn ("ERR\t" ++ oneLine (show e))
  where
    run termS expr =
      let term = read termS :: Int
          a = parseWbm expr
          out = widen a term Nothing
       in countsText out ++ "\t" ++ listText out ++ "\t" ++ listText a

forceTriple :: String -> String
forceTriple s = case length s of
  0 -> ""
  _ -> s

oneLine :: String -> String
oneLine = map (\c -> if isSpace c then ' ' else c)
