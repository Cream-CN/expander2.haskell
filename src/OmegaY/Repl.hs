-- | 交互提示符（REPL）。
--
--   expander2-hs            # 无参数且 stdin 为终端 → 进入本提示符（也可 --repl 强制）
--   expander2-hs> tui       # 进入 TUI（ne-rewritten 样式）；TUI 内 Ctrl+X 退回到这里
--
-- 其他命令见 'printHelp'。以 @--@ 开头的行原样交给 CLI 参数解析（'OmegaY.Cli.cliRun'）。
module OmegaY.Repl
  ( runRepl
  , replPrompt
  ) where

import Control.Exception (IOException, SomeException, evaluate, try)
import Data.Char (toLower)
import Data.List (isInfixOf, isPrefixOf)
import Data.Maybe (listToMaybe)
import System.IO
import System.Timeout (timeout)

import OmegaY.Cli (cliRun)
import OmegaY.Ne.NotationTable
import OmegaY.Translator
import OmegaY.Tui (defaultExprFor, defaultMayDiverge, runTui)

replPrompt :: String
replPrompt = "expander2-hs> "

runRepl :: IO ()
runRepl = do
  putStrLn "expander2-hs 交互模式。输入 help 查看命令；键入 tui 进入 TUI（TUI 内 Ctrl+X 退出）；quit 退出。"
  loop
  where
    loop = do
      putStr replPrompt
      hFlush stdout
      r <- try getLine :: IO (Either IOException String)
      case r of
        Left _ -> putStrLn "" -- EOF
        Right line -> do
          cont <- dispatchLine line
          if cont then loop else pure ()

-- | 简单分词：支持双引号包裹含空格的参数。
tokenize :: String -> [String]
tokenize = go
  where
    go [] = []
    go (c : cs)
      | c == ' ' || c == '\t' = go cs
      | c == '"' =
          let (tok, rest) = break (== '"') cs
           in tok : go (drop 1 rest)
      | otherwise =
          let (tok, rest) = break (\x -> x == ' ' || x == '\t') (c : cs)
           in tok : go rest

readInt :: String -> Maybe Int
readInt s = case reads s :: [(Int, String)] of
  [(n, "")] -> Just n
  _ -> Nothing

dispatchLine :: String -> IO Bool
dispatchLine raw = case tokenize raw of
  [] -> pure True
  (cmd : rest) -> case cmd of
    _ | cmd `elem` ["quit", "exit", ":q", "q"] -> putStrLn "再见。" >> pure False
    "tui" -> do
      r <- try runTui :: IO (Either SomeException ())
      case r of
        Left e -> putStrLn ("TUI 异常: " ++ show e)
        Right () -> putStrLn "已退出 TUI（Ctrl+X），回到提示符。"
      pure True
    "help" -> printHelp >> pure True
    "?" -> printHelp >> pure True
    "list" -> printNotations (listToMaybe rest) >> pure True
    "find" -> printNotations (Just (unwords rest)) >> pure True
    "translators" -> printTranslators >> pure True
    "check-defaults" -> checkDefaults >> pure True
    "expand" -> case rest of
      (i : e : more) -> doExpand i e more >> pure True
      _ -> putStrLn "用法: expand <记号id> <表达式> [项数] [参数]    例: expand prss 0,0,1,1 3" >> pure True
    "translate" -> case rest of
      (i : e) -> doTranslate i (unwords e) >> pure True
      _ -> putStrLn "用法: translate <互译器id> <表达式>" >> pure True
    _ | take 2 cmd == "--" ->
      if hasInlineInput (cmd : rest)
        then cliRun (cmd : rest) >> pure True
        else do
          putStrLn
            "REPL 里的 -- 行请用 --expr 给出表达式，例如: --id prss --expr 0,0,1,1 --term 2"
          pure True
    _ -> putStrLn ("未知命令: " ++ cmd ++ "（输入 help 查看命令列表）") >> pure True

-- | REPL 不能像管道那样从 stdin 读表达式，否则会卡住提示符，所以要求内联给出。
hasInlineInput :: [String] -> Bool
hasInlineInput = any (`elem` ["--expr", "--file"])

-- | 自检：为每个记号生成默认表达式并试展开一次，报告不能解析的条目。
checkDefaults :: IO ()
checkDefaults = do
  putStrLn ("共 " ++ show (length neAll) ++ " 个记号，逐条检查默认表达式（带超时保护）")
  mapM_ one neAll
  where
    one n
      | defaultMayDiverge n = do
          putStrLn (neId n ++ "\t" ++ defaultExprFor n ++ "\tDIVERGES（按设计发散，跳过求值）")
          hFlush stdout
      | otherwise = do
          let p = case neParam n of Just (_, _, d, _) -> d; Nothing -> 0
              cands = defaultExprFor n : "0,1,2" : "(0,0)(1,1)" : "(1)(2)" : "()" : "(0)" : ["1,1", "0", "00C", "(1,0)1;0", "[][(1,0,1)]"]
          best <- pick n p cands
          putStrLn (neId n ++ "\t" ++ defaultExprFor n ++ "\t" ++ maybe "NONE" id best)
          case best of
            Nothing -> pure ()
            Just e -> mapM_ (\t -> probeTerm n e t p) [1, 2, 3]
          hFlush stdout
    probeTerm n e t p = do
      let x = neExpand n e t p
      r <- try (timeout 800000 (evaluate (length (show x))))
      case r of
        Left (_ :: SomeException) -> putStrLn ("CRASH\t" ++ neId n ++ "\tterm=" ++ show t)
        Right Nothing -> putStrLn ("SLOW\t" ++ neId n ++ "\tterm=" ++ show t)
        Right (Just _) -> case x of
          Left err -> putStrLn ("BADT\t" ++ neId n ++ "\tterm=" ++ show t ++ "\t" ++ take 30 err)
          Right out | isErrOut out -> putStrLn ("BADT\t" ++ neId n ++ "\tterm=" ++ show t ++ "\t" ++ take 30 out)
          Right _ -> pure ()
    -- 正常结果也常含中文（如 FOS 的 remdump 诊断），只有明确的错误文案才算失败。
    isErrOut x =
      any (`isPrefixOf` x)
        [ "解析失败"
        , "请输入"
        , "父列"
        , "不合法"
        , "超出"
        , "错误"
        , "无法"
        , "TUI 异常"
        ]
    pick _ _ [] = pure Nothing
    pick n p (c : cs) = do
      let x = neExpand n c 1 p
      r <- try (timeout 300000 (evaluate (length (show x))))
      case r of
        Left (_ :: SomeException) -> pick n p cs
        Right (Just _) -> case x of
          Right out | not (isErrOut out) -> pure (Just c)
          _ -> pick n p cs
        Right Nothing -> pick n p cs

printHelp :: IO ()
printHelp =
  mapM_
    putStrLn
    [ "命令列表："
    , "  tui                       进入 TUI（ne-rewritten 样式，纯键盘）；TUI 内 Ctrl+X 退出"
    , "  list [关键字]              列出全部记号（可按 id/名称/标签过滤）"
    , "  find <关键字>              同 list <关键字>"
    , "  expand <id> <表达式> [项数] [参数]"
    , "                            展开一次，等价于 --id <id> --term <项数> --param <参数>"
    , "  translators                列出全部互译器"
    , "  check-defaults             自检：121 个记号的默认表达式是否都能解析"
    , "  translate <id> <表达式>    运行互译器"
    , "  --<任意 CLI 参数>           原样执行 CLI，如 --id prss --term 3 --file expr.txt"
    , "  help | ?                   显示本帮助"
    , "  quit | exit | :q | q       退出"
    ]

printNotations :: Maybe String -> IO ()
printNotations mfilter = do
  let fs = map toLower (maybe "" id mfilter)
      hits =
        [ n
        | n <- neAll
        , null fs || fs `isInfixOf` map toLower (neId n ++ " " ++ neName n ++ " " ++ unwords (neTags n))
        ]
  if null hits
    then putStrLn "（无匹配记号）"
    else
      mapM_
        ( \n ->
            putStrLn
              ( neId n ++ "\t" ++ neName n ++ "\t[" ++ neGroup n ++ "]\t"
                  ++ unwords (take 4 (neTags n))
              )
        )
        hits
  putStrLn ("共 " ++ show (length hits) ++ " 个记号")

printTranslators :: IO ()
printTranslators =
  mapM_
    (\t -> putStrLn (trId t ++ "\t" ++ trDisplayName t ++ "\t" ++ trSource t ++ " → " ++ trTarget t))
    translators

defaultParamOf :: NeNotation -> Int
defaultParamOf n = case neParam n of
  Just (_, _, d, _) -> d
  Nothing -> 0

doExpand :: String -> String -> [String] -> IO ()
doExpand ident expr more = case neById ident of
  Nothing -> putStrLn "ERR_NO_NOTATION"
  Just n -> do
    let term = maybe 1 id (listToMaybe more >>= readInt)
        param = case drop 1 more of
          (p : _) -> maybe (defaultParamOf n) id (readInt p)
          _ -> defaultParamOf n
    case neExpand n expr term param of
      Left err -> putStrLn ("ERR:" ++ err)
      Right out -> putStrLn out

doTranslate :: String -> String -> IO ()
doTranslate ident expr = case byTranslatorId ident of
  Nothing -> putStrLn "ERR_NO_TRANSLATOR"
  Just t -> putStrLn (runTranslator t expr)
