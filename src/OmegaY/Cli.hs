-- | CLI 核心：参数收集与各分支执行，供 app/Main.hs 与 OmegaY.Repl 共用。
--   REPL 中以 @--@ 开头的行会原样交给 'cliRun'，所以命令行与交互模式的语义完全一致。
--
--   expander2-hs --list
--   expander2-hs --translators
--   expander2-hs --version | --copyright | --license
--   expander2-hs --id <id> [--term N] [--param N] [--file <path>]
--   expander2-hs --translate <translator-id> [--file <path>]
--
-- 每个记号只有一种展开（对齐 C++ dev：FS / FS_alter 已移除，不做通用截断）。
-- 互译器是对齐 C++ @kTranslatorTable@ 的另一类功能：不展开，只在两种记号
-- 写法之间转换，保持序数意义；错误文本与结果共用同一条字符串通道。
module OmegaY.Cli
  ( Opts (..)
  , opts0
  , collect
  , runOpts
  , cliRun
  , cliMain
  , usage
  , readInput
  , stripEol
  , pageLines
  ) where

import Control.Monad (unless)
import OmegaY.Info (copyrightText, versionText)
import OmegaY.LicenseText (licenseText)
import OmegaY.Notation.Types (Notation (..), expandNotation)
import OmegaY.Registry (allNotations, byId)
import OmegaY.Translator (Translator (..), byTranslatorId, runTranslator, translators)
import System.Exit (ExitCode (..), exitWith)
import System.IO
  ( BufferMode (..)
  , hFlush
  , hGetChar
  , hGetEcho
  , hIsTerminalDevice
  , hPutStrLn
  , hSetBuffering
  , hSetEcho
  , stderr
  , stdin
  , stdout
  )

data Opts = Opts
  { optHelp :: Bool
  , optVersion :: Bool
  , optCopyright :: Bool
  , optLicense :: Bool
  , optList :: Bool
  , optTranslators :: Bool
  , optId :: Maybe String
  , optTranslate :: Maybe String
  , optTerm :: Int
  , optParam :: Int
  , optFile :: Maybe FilePath
  , optExpr :: Maybe String
  }

-- | 只去掉用于对齐的 ASCII 前导空格（--list / --translators 展示用）。
trim :: String -> String
trim = dropWhile (== ' ')

opts0 :: Opts
opts0 =
  Opts
    { optHelp = False
    , optVersion = False
    , optCopyright = False
    , optLicense = False
    , optList = False
    , optTranslators = False
    , optId = Nothing
    , optTranslate = Nothing
    , optTerm = 0
    , optParam = 0
    , optFile = Nothing
    , optExpr = Nothing
    }

-- | 命令行入口：解析失败时直接以退出码 2 结束。
cliMain :: [String] -> IO ()
cliMain args = case collect opts0 args of
  Left err -> hPutStrLn stderr err >> usage >> exitWith (mkExit 1)
  Right o -> do
    code <- runOpts o
    unless (code == 0) (exitWith (mkExit code))

mkExit :: Int -> ExitCode
mkExit 0 = ExitSuccess
mkExit n = ExitFailure n

-- | 供 REPL 调用：解析一行 @--@ 开头的参数串并执行，返回退出码而不退出进程。
cliRun :: [String] -> IO Int
cliRun args = case collect opts0 args of
  Left err -> hPutStrLn stderr err >> usage >> pure 1
  Right o -> runOpts o

-- | 执行一条 CLI 分支，返回退出码。为与参考实现逐位一致，除成功（0）外一律 1；
--   展开失败的 @ERR:@ 分支同样按 0 处理（原 @main@ 就是这样）。
runOpts :: Opts -> IO Int
runOpts o
  | optHelp o = usage >> pure 0
  | optVersion o = putStr versionText >> pure 0
  | optCopyright o = putStr copyrightText >> pure 0
  | optLicense o = pageLines (lines licenseText) >> pure 0
  | optList o = do
      mapM_ (\n -> putStrLn (nId n ++ "\t" ++ trim (nName n))) allNotations
      pure 0
  | optTranslators o = do
      mapM_
        ( \t ->
            putStrLn
              ( trId t ++ "\t" ++ trim (trDisplayName t) ++ "\t"
                  ++ trim (trSource t) ++ " -> " ++ trim (trTarget t)
              )
        )
        translators
      pure 0
  | Just ident <- optTranslate o = do
      text <- fmap stripEol (readInput o)
      case byTranslatorId ident of
        Nothing -> putStrLn "ERR_NO_TRANSLATOR" >> pure 1
        Just t -> putStrLn (runTranslator t text) >> pure 0
  | otherwise =
      case optId o of
        Nothing -> hPutStrLn stderr "missing --id or --translate" >> usage >> pure 1
        Just ident -> do
          text <- readInput o
          case byId ident of
            Nothing -> putStrLn "ERR_NO_NOTATION" >> pure 1
            Just n ->
              case expandNotation n text (optTerm o) (optParam o) of
                Left err -> putStrLn ("ERR:" ++ err) >> pure 0 -- 与原实现一致：展开失败仍算正常退出
                Right out -> putStrLn out >> pure 0

-- | 输入统一走 --file，缺省读 stdin。互译器需要逐字节保真（含行尾），
--   因此不做 trim。
readInput :: Opts -> IO String
readInput o = case optExpr o of
  Just e -> pure e
  Nothing -> case optFile o of
    Just path -> readFile path
    Nothing -> getContents

-- | 只给 @--translate@ 用：去掉结尾的 CR/LF。参考实现（Python / C++）都把
--   行尾当非法字符，而从文件/管道读进来的输入必然带行尾，不剥掉会一律
--   "cannot parse the input"。只剥行尾，不动中间与行内空白。
stripEol :: String -> String
stripEol = reverse . dropWhile isEol . reverse
  where
    isEol c = c == '\n' || c == '\r'

-- | 只认 --flag value、--list、--help；任何不认识的参数都直接报错，不做猜测。
collect :: Opts -> [String] -> Either String Opts
collect o [] = Right o
collect o ("--help" : xs) = collect o {optHelp = True} xs
collect o ("--version" : xs) = collect o {optVersion = True} xs
collect o ("--copyright" : xs) = collect o {optCopyright = True} xs
collect o ("--license" : xs) = collect o {optLicense = True} xs
collect o ("--list" : xs) = collect o {optList = True} xs
collect o ("--translators" : xs) = collect o {optTranslators = True} xs
collect o ("--id" : v : xs) = collect o {optId = Just v} xs
collect o ("--translate" : v : xs) = collect o {optTranslate = Just v} xs
collect o ("--term" : v : xs) = do
  n <- intArg "--term" v
  collect o {optTerm = n} xs
collect o ("--param" : v : xs) = do
  n <- intArg "--param" v
  collect o {optParam = n} xs
collect o ("--file" : v : xs) = collect o {optFile = Just v} xs
collect o ("--expr" : v : xs) = collect o {optExpr = Just v} xs
collect _ (a : _)
  | take 2 a == "--" = Left ("unknown option: " ++ a)
collect _ (a : _) = Left ("unexpected positional arguments: " ++ a)

intArg :: String -> String -> Either String Int
intArg flag v = case reads v of
  [(n, "")] -> Right n
  _ -> Left (flag ++ "  expected an integer: " ++ v)

usage :: IO ()
usage =
  mapM_
    (hPutStrLn stderr)
    [ "usage: expander2-hs --id <id> [--term N] [--param N] [--expr <text> | --file <path>]"
    , "       expander2-hs --translate <translator-id> [--expr <text> | --file <path>]"
    , "        expander2-hs --list   list all notations"
    , "        expander2-hs --translators   list all translators"
    , "        expander2-hs --repl   start the interactive prompt (default when no arguments and stdin is a terminal)"
    , "        expander2-hs --version       show version and build information"
    , "        expander2-hs --copyright     show copyright and credits"
    , "        expander2-hs --license       show the full GPLv3 text (paged in the terminal)"
    , "Without --expr/--file the expression is read from stdin."
    ]

-- | 分页显示长文本：终端里每 22 行一屏，空格/回车继续，@q@ 退出；
--   输出被重定向或输入不是终端时整篇直出。
pageLines :: [String] -> IO ()
pageLines ls = do
  tOut <- hIsTerminalDevice stdout
  tIn <- hIsTerminalDevice stdin
  if not (tOut && tIn)
    then mapM_ putStrLn ls
    else do
      hSetBuffering stdin NoBuffering
      echo0 <- hGetEcho stdin
      hSetEcho stdin False
      pages ls
      hSetEcho stdin echo0
      hSetBuffering stdin LineBuffering
  where
    pageSize = 22
    pages [] = pure ()
    pages rest = do
      let (pg, more) = splitAt pageSize rest
      mapM_ putStrLn pg
      case more of
        [] -> pure ()
        _ -> do
          putStr "more: Space/Enter to continue, q to quit"
          hFlush stdout
          k <- hGetChar stdin
          putStrLn ""
          if k == 'q' || k == 'Q' then pure () else pages more
