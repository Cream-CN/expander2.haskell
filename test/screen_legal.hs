{-# LANGUAGE ScopedTypeVariables #-}

-- 前端（界面层）合法性筛查调用方。
--
-- 判据完全复用前端既有逻辑，不另立标准：
--   1. OmegaY.Notation.Types.uiExpand：MFC 原版界面层校验
--      （docs/VALIDATION.md §1.2、§4.1 三条分支）；
--   2. 展开结果的前缀判定沿用 src/OmegaY/Repl.hs 的 isErrOut 口径，
--      并按 docs/VALIDATION.md §4.2 表格补齐两条前端前缀表漏掉的判据。
--
-- 用法: runghc -isrc test/screen_legal.hs <id> <corpus-file>
-- 输出: 行号 <TAB> 裁决 <TAB> 原因 <TAB> 原文
--   裁决 = OK | UI_ERR | ERR_OUT | CRASH | SLOW
module Main (main) where

import Control.Exception (SomeException, evaluate, try)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.IO
import System.Timeout (timeout)

import OmegaY.ErrorText (isErrorOutput)
import OmegaY.Notation.Types (Notation (..), uiExpand)
import OmegaY.Registry (byId)

-- 判定表与 src/OmegaY/Repl.hs 共用 OmegaY.ErrorText，避免三处漂移。
-- 其中包含 docs/VALIDATION.md §4.2 表格里两条不带 ERR: 前缀的内部判据：
--   bms-v1..v4 的 is_standard 失败 -> "input matrix is not a standard expression"
--   upms 展开成空矩阵             -> "successor expansion is an empty matrix, or the bad root could not be located"
isErrOut :: String -> Bool
isErrOut = isErrorOutput

main :: IO ()
main = do
  as <- getArgs
  case as of
    [ident, path] -> do
      n <- case byId ident of
        Just x -> pure x
        Nothing -> hPutStrLn stderr ("unknown id: " ++ ident) >> exitFailure
      let prm = case nParam n of
            Just (_, _, d, _) -> d
            Nothing -> 0
      ls <- fmap lines (readFile path)
      mapM_ (one n prm) (zip [1 :: Int ..] ls)
    _ -> hPutStrLn stderr "usage: screen_legal <id> <corpus-file>" >> exitFailure

one :: Notation -> Int -> (Int, String) -> IO ()
one n prm (i, raw) = do
  let s = verdict n prm raw
  r <- try (timeout 1000000 (evaluate (length s) >> pure s))
  case r of
    Left (_ :: SomeException) -> emit i "CRASH" "" raw
    Right Nothing -> emit i "SLOW" "" raw
    Right (Just v) ->
      let (tag, msg) = break (== ' ') v
       in emit i tag (drop 1 msg) raw
 where
  emit i' v msg raw' =
    putStrLn (show i' ++ "\t" ++ v ++ "\t" ++ take 40 msg ++ "\t" ++ raw')

verdict :: Notation -> Int -> String -> String
verdict n prm text =
  case uiExpand n "1" (show prm) text of
    Left e -> "UI_ERR " ++ e
    Right o
      | isErrOut o -> "ERR_OUT " ++ o
      | otherwise -> "OK"
