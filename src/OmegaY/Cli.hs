-- CLI argument handling, shared by app/Main.hs and OmegaY.Repl.
-- Lines starting with `--` from the REPL are passed through unchanged.
module OmegaY.Cli
  ( Opts (..)
  , opts0
  , collect
  , intArg
  , runOpts
  , cliRun
  , cliMain
  , usage
  , readInput
  , stripEol
  , pageLines
  ) where

import Control.Exception (IOException, displayException, evaluate, try)
import Control.Monad (unless)
import qualified Data.ByteString as BS
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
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

cliMain :: [String] -> IO ()
cliMain args = case collect opts0 args of
  Left err -> hPutStrLn stderr err >> usage >> exitWith (mkExit 1)
  Right o -> do
    code <- runOpts o
    unless (code == 0) (exitWith (mkExit code))

mkExit :: Int -> ExitCode
mkExit 0 = ExitSuccess
mkExit n = ExitFailure n

cliRun :: [String] -> IO Int
cliRun args = case collect opts0 args of
  Left err -> hPutStrLn stderr err >> usage >> pure 1
  Right o -> runOpts o

-- Exit status: 0 on success, 1 on every other path; an ERR: expansion also exits 0.
runOpts :: Opts -> IO Int
runOpts o
  | optHelp o = usage >> pure 0
  | optVersion o = putStr versionText >> pure 0
  | optCopyright o = putStr copyrightText >> pure 0
  | optLicense o = pageLines (lines licenseText) >> pure 0
  | optList o = do
      -- Two aligned columns: id padded to the longest id, then two spaces, then name.
      let width = maximum (0 : map (length . nId) allNotations)
          pad s = s ++ replicate (width - length s) ' '
      mapM_ (\n -> putStrLn (pad (nId n) ++ "  " ++ trim (nName n))) allNotations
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
  | Just ident <- optTranslate o =
      case byTranslatorId ident of
        Nothing -> putStrLn "ERR_NO_TRANSLATOR" >> pure 1
        Just t
          | ident == "identity" ->
              withInput (identityInput o) (\bytes -> BS.hPut stdout bytes >> pure 0)
          | otherwise -> withInput (readInput o) (\text -> putStrLn (runTranslator t (stripEol text)) >> pure 0)
  | otherwise =
      case optId o of
        Nothing -> hPutStrLn stderr "missing --id or --translate" >> usage >> pure 1
        Just ident ->
          case byId ident of
            Nothing -> putStrLn "ERR_NO_NOTATION" >> pure 1
            Just n -> withInput (readInput o) $ \text ->
              case expandNotation n text (optTerm o) (optParam o) of
                Left err -> putStrLn ("ERR:" ++ err) >> pure 0
                Right out -> putStrLn out >> pure 0

-- Catch read errors, not errors in the command using the input.
withInput :: IO a -> (a -> IO Int) -> IO Int
withInput readValue use = do
  result <- try readValue
  case result of
    Left e -> hPutStrLn stderr ("cannot read input: " ++ displayException (e :: IOException)) >> pure 1
    Right v -> use v

-- Identity is the only translator whose stdout is the payload itself, with no added line ending.
identityInput :: Opts -> IO BS.ByteString
identityInput o = case optExpr o of
  Just text -> pure (TE.encodeUtf8 (T.pack text))
  Nothing -> case optFile o of
    Just path -> BS.readFile path
    Nothing -> BS.hGetContents stdin

-- Input comes from --file or stdin, untrimmed: translators are byte-faithful.
readInput :: Opts -> IO String
readInput o = case optExpr o of
  Just e -> pure e
  Nothing -> case optFile o of
    Just path -> do
      text <- readFile path
      _ <- evaluate (length text)
      pure text
    Nothing -> do
      text <- getContents
      _ <- evaluate (length text)
      pure text

-- --translate strips trailing CR/LF only; both references treat line endings as illegal input.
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
collect o ("--expr" : v : xs) = collect o {optExpr = Just v} xs
collect _ (a : _)
  | take 2 a == "--" = Left ("unknown option: " ++ a)
collect _ (a : _) = Left ("unexpected positional arguments: " ++ a)

intArg :: String -> String -> Either String Int
intArg flag v = case reads v :: [(Integer, String)] of
  [(n, "")]
    | n >= -2147483648 && n <= 2147483647 -> Right (fromInteger n)
    | otherwise -> Left (flag ++ ": integer out of range (32-bit): " ++ v)
  _ -> Left (flag ++ ": expected an integer: " ++ v)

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

-- Pager: 22 lines per screen on a terminal, whole text when redirected.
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
