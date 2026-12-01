module Main (main) where

import OmegaY.Info (copyrightText, versionText)
import OmegaY.LicenseText (licenseText)
import OmegaY.Notation.Types (Notation (..), expandNotation)
import OmegaY.Registry (allNotations, byId)
import OmegaY.Translator (Translator (..), byTranslatorId, runTranslator, translators)
import System.Environment (getArgs)
import System.Exit (exitFailure)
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
  }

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
    }

main :: IO ()
main = do
  args <- getArgs
  case collect opts0 args of
    Left err -> hPutStrLn stderr err >> usage >> exitFailure
    Right o
      | optHelp o -> usage
      | optVersion o -> putStr versionText
      | optCopyright o -> putStr copyrightText
      | optLicense o -> pageLines (lines licenseText)
      | optList o -> mapM_ (\n -> putStrLn (nId n ++ "\t" ++ nName n)) allNotations
      | optTranslators o ->
          mapM_
            ( \t ->
                putStrLn
                  ( trId t ++ "\t" ++ trDisplayName t ++ "\t"
                      ++ trSource t ++ " → " ++ trTarget t
                  )
            )
            translators
      | Just ident <- optTranslate o -> do
          text <- fmap stripEol (readInput o)
          case byTranslatorId ident of
            Nothing -> putStrLn "ERR_NO_TRANSLATOR" >> exitFailure
            Just t -> putStrLn (runTranslator t text)
      | otherwise ->
          case optId o of
            Nothing -> hPutStrLn stderr "缺少 --id 或 --translate" >> usage >> exitFailure
            Just ident -> do
              text <- readInput o
              case byId ident of
                Nothing -> putStrLn "ERR_NO_NOTATION" >> exitFailure
                Just n ->
                  case expandNotation n text (optTerm o) (optParam o) of
                    Left err -> putStrLn ("ERR:" ++ err)
                    Right out -> putStrLn out

-- 不 trim：互译器要求逐字节保真，行尾同样是输入的一部分。
readInput :: Opts -> IO String
readInput o = case optFile o of
  Just path -> readFile path
  Nothing -> getContents

-- 只给 --translate 用。参考实现把行尾当非法字符，而从文件 / 管道读入必然带 CR/LF，
-- 不剥就一律解析失败。只剥结尾，行内空白一律不动。
stripEol :: String -> String
stripEol = reverse . dropWhile isEol . reverse
  where
    isEol c = c == '\n' || c == '\r'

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
collect o (a : _)
  | take 2 a == "--" = Left ("未知参数：" ++ a)
collect o (a : _) = Left ("多余的位置参数：" ++ a)

intArg :: String -> String -> Either String Int
intArg flag v = case reads v of
  [(n, "")] -> Right n
  _ -> Left (flag ++ " 需要整数：" ++ v)

usage :: IO ()
usage =
  mapM_
    (hPutStrLn stderr)
    [ "usage: expander2-hs --id <id> [--term N] [--param N] [--file <path>]"
    , "       expander2-hs --translate <translator-id> [--file <path>]"
    , "       expander2-hs --list   列出全部记号"
    , "       expander2-hs --translators   列出全部互译器"
    , "       expander2-hs --version       显示版本与编译信息"
    , "       expander2-hs --copyright     显示版权与致谢"
    , "       expander2-hs --license       显示 GPLv3 全文（终端内分页）"
    , "未给 --file 时表达式从 stdin 读。"
    ]

-- 只在 stdout 与 stdin 都是终端时分页，管道 / 重定向整篇直出。
-- 分页期间关回显，结束后必须把 echo 与缓冲模式恢复原值。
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
          putStr "更多：空格/回车继续，q 退出"
          hFlush stdout
          k <- hGetChar stdin
          putStrLn ""
          if k == 'q' || k == 'Q' then pure () else pages more
