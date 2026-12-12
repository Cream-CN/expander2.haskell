{-# LANGUAGE CPP #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | Expansion-time exception guard and top-level crash reporting.
--
-- guardExpand turns synchronous exceptions into Left "expansion failed: ...";
-- stack/heap overflow writes .log/.dump and exits 70. installCrashHandler wraps main.
-- Crash directory: EXPANDER_CRASH_DIR overrides the platform default.
-- EXPANDER_NO_SIGNAL_GUARD=1 disables the POSIX signal hooks.
module OmegaY.Guard
  ( Expansion (..)
  , guardExpand
  , lastExpansion
  , installCrashHandler
  , reportException
  , crashDir
  ) where

import Control.Exception
  ( ArithException
  , ArrayException
  , AsyncException (..)
  , ErrorCall
  , IOException
  , PatternMatchFail
  , SomeAsyncException
  , SomeException
  , displayException
  , evaluate
  , fromException
  , throwIO
  , try
  )
import Data.Char (isSpace)
import Data.IORef
import Data.List (intercalate, isPrefixOf)
import Data.Maybe (isJust)
import Data.Time.LocalTime (ZonedTime, getZonedTime)
import Data.Time.Format (defaultTimeLocale, formatTime)
import Data.Typeable (typeOf)
import GHC.Stats (getRTSStats, getRTSStatsEnabled)
import System.Directory (createDirectoryIfMissing, getCurrentDirectory, getHomeDirectory)
import System.Environment (getArgs, getExecutablePath, lookupEnv)
import System.Exit (ExitCode (..), exitWith)
import System.IO
import System.Info (arch, os)
import System.IO.Unsafe (unsafePerformIO)

import OmegaY.Info (compilerTag, versionString)


data Expansion = Expansion
  { exNotation :: String
  , exInput :: String
  , exTerm :: Int
  , exParam :: Int
  }
  deriving (Show)

{-# NOINLINE lastExpansionRef #-}
lastExpansionRef :: IORef (Maybe Expansion)
lastExpansionRef = unsafePerformIO (newIORef Nothing)

lastExpansion :: IO (Maybe Expansion)
lastExpansion = readIORef lastExpansionRef


{-# NOINLINE guardExpand #-}
guardExpand :: String -> String -> Int -> Int -> Either String String -> Either String String
guardExpand ident text term param result = unsafePerformIO $ do
  writeIORef lastExpansionRef (Just (Expansion ident text term param))
  r <- try (forceResult result)
  case r of
    Right v -> pure v
    Left (e :: SomeException)
      | isResourceOverflow e -> fatalResource e
      | Just (a :: SomeAsyncException) <- fromException e -> throwIO a
      | otherwise -> pure (Left (expandFailureText e))

forceResult :: Either String String -> IO (Either String String)
forceResult r0 = do
  e <- evaluate r0
  case e of
    Left err -> evaluate (forceSpine err) >> pure (Left err)
    Right out -> evaluate (forceSpine out) >> pure (Right out)

fatalResource :: SomeException -> IO a
fatalResource e = do
  paths <- report "expand" (exceptionType e) (show e) (displayException e)
  hPutStrLn stderr ("[fatal] " ++ oneLineText (displayException e) ++ " while expanding")
  hPutStrLn stderr ("[log] " ++ fst paths)
  hPutStrLn stderr ("[dump] " ++ snd paths)
  hFlush stderr
  exitWith (ExitFailure 70)

isResourceOverflow :: SomeException -> Bool
isResourceOverflow e = case fromException e :: Maybe AsyncException of
  Just StackOverflow -> True
  Just HeapOverflow -> True
  _ -> False

forceSpine :: String -> ()
forceSpine = go
 where
  go [] = ()
  go (c : cs) = c `seq` go cs

expandFailureText :: SomeException -> String
expandFailureText e =
  "expansion failed: illegal expression: "
    ++ clip 160 (oneLine (displayException e))
 where
  oneLine = oneLineText
  clip n s = if length s > n then take n s ++ "..." else s

oneLineText :: String -> String
oneLineText = map (\c -> if c == '\n' || c == '\r' || c == '\t' then ' ' else c)


{-# NOINLINE reportedRef #-}
reportedRef :: IORef (Maybe (FilePath, FilePath))
reportedRef = unsafePerformIO (newIORef Nothing)

{-# NOINLINE crashSeqRef #-}
crashSeqRef :: IORef Int
crashSeqRef = unsafePerformIO (newIORef 0)

installCrashHandler :: IO () -> IO ()
installCrashHandler act = do
  hSetBuffering stderr LineBuffering
  r <- try act
  case r of
    Right () -> pure ()
    Left (e :: SomeException) -> topLevel e

topLevel :: SomeException -> IO ()
topLevel e
  | Just (ec :: ExitCode) <- fromException e = throwIO ec
  | Just (a :: SomeAsyncException) <- fromException e =
      case fromException e :: Maybe AsyncException of
        Just UserInterrupt -> hPutStrLn stderr "[interrupt] user interrupt (Ctrl-C)" >> exitWith (ExitFailure 130)
        _ -> throwIO a
  | otherwise = do
      prev <- readIORef reportedRef
      paths <- case prev of
        Just p -> pure p
        Nothing -> do
          p <- reportException "main" e
          writeIORef reportedRef (Just p)
          pure p
      hPutStrLn stderr (banner e)
      hPutStrLn stderr ("[log] " ++ fst paths)
      hPutStrLn stderr ("[dump] " ++ snd paths)
      exitWith (ExitFailure 70)

banner :: SomeException -> String
banner e =
  "[crash] " ++ exceptionType e ++ "\n"
    ++ unlines ["  " ++ l | l <- take 12 (lines (displayException e))]


reportException :: String -> SomeException -> IO (FilePath, FilePath)
reportException tag e = report tag (exceptionType e) (show e) (displayException e)

exceptionType :: SomeException -> String
exceptionType e
  | Just (_ :: ErrorCall) <- fromException e = "ErrorCall (error / partial function out of range)"
  | Just (_ :: ArithException) <- fromException e = "ArithException (integer division by zero, etc.)"
  | Just (_ :: ArrayException) <- fromException e = "ArrayException (array index out of bounds)"
  | Just (_ :: PatternMatchFail) <- fromException e = "PatternMatchFail (pattern match failure)"
  | Just (_ :: IOException) <- fromException e = "IOException (file / pipe)"
  | Just (_ :: AsyncException) <- fromException e = "AsyncException (asynchronous interruption)"
  | Just (_ :: ExitCode) <- fromException e = "ExitCode"
  | otherwise = show (typeOf e)

report :: String -> String -> String -> String -> IO (FilePath, FilePath)
report tag kind shown displayed = do
  dir <- crashDir
  createDirectoryIfMissing True dir
  now <- getZonedTime
  n <- atomicModifyIORef' crashSeqRef (\k -> (k + 1, k + 1))
  let stamp = formatTime defaultTimeLocale "%Y%m%d-%H%M%S" now
      base = dir ++ "/expander2-crash-" ++ stamp ++ "-" ++ show n
      logPath = base ++ ".log"
      dumpPath = base ++ ".dump"
  writeUtf8 logPath =<< buildLog tag kind shown displayed now
  writeUtf8 dumpPath =<< buildDump
  pure (logPath, dumpPath)

crashDir :: IO FilePath
crashDir = do
  ov <- lookupEnv "EXPANDER_CRASH_DIR"
  case ov of
    Just d | not (null d) -> pure d
    _ -> defaultCrashDir

defaultCrashDir :: IO FilePath
#ifdef mingw32_HOST_OS
defaultCrashDir = do
  la <- lookupEnv "LOCALAPPDATA"
  pure (maybe "." (++ "\\expander2-hs\\crash") la)
#elif defined(darwin_HOST_OS)
defaultCrashDir = do
  h <- getHomeDirectory
  pure (h ++ "/Library/Logs/expander2-hs")
#else
defaultCrashDir = do
  x <- lookupEnv "XDG_STATE_HOME"
  case x of
    Just d | not (null d) -> pure (d ++ "/expander2-hs")
    _ -> do
      h <- getHomeDirectory
      pure (h ++ "/.local/state/expander2-hs")
#endif

writeUtf8 :: FilePath -> String -> IO ()
writeUtf8 path body =
  withFile path WriteMode $ \h -> do
    hSetEncoding h utf8
    hPutStr h body
    hPutStr h "\n"

buildLog :: String -> String -> String -> String -> ZonedTime -> IO String
buildLog tag kind shown displayed now = do
  args <- getArgs
  cwd <- getCurrentDirectory
  exe <- try getExecutablePath :: IO (Either SomeException FilePath)
  expn <- lastExpansion
  let exeS = either (const "(unknown)") id exe
  pure $
    intercalate
      "\n"
      ( [ "=== expander2-hs crash log ==="
        , "time      : " ++ formatTime defaultTimeLocale "%Y-%m-%dT%H:%M:%S%z" now
        , "entry     : " ++ tag
        , "version   : " ++ versionString ++ " / " ++ compilerTag
        , "platform  : " ++ os ++ " / " ++ arch ++ platformTag
        , "executable: " ++ exeS
        , "workdir   : " ++ cwd
        , "command   : " ++ unwords (map quoteArg args)
        , ""
        , "=== exception ==="
        , "type      : " ++ kind
        , "show      :"
        , indent shown
        , "display   :"
        , indent displayed
        , ""
        , "=== last expansion request ==="
        ]
          ++ expansionLines expn
          ++ [ ""
             , "=== suggestions ==="
             , "1) If illegal input still crashes, reproduce with --id <notation> --expr '<input>'."
             , "2) For a Haskell call stack, rebuild with -prof -fprof-auto and run with +RTS -xc."
             , "3) Attach this file and the matching .dump to an issue."
             ]
      )

buildDump :: IO String
buildDump = do
  args <- getArgs
  cwd <- getCurrentDirectory
  envLines <- envSnapshot
  expn <- lastExpansion
  rts <- rtsBlock
  mem <- platformMemBlock
  pure $
    intercalate
      "\n"
      ( [ "=== expander2-hs crash dump ==="
        , "command : " ++ unwords (map quoteArg args)
        , "workdir : " ++ cwd
        , ""
        , "=== last expansion request ==="
        ]
          ++ expansionLines expn
          ++ [""]
          ++ rts
          ++ mem
          ++ [""]
          ++ envLines
      )

expansionLines :: Maybe Expansion -> [String]
expansionLines Nothing = [" (no expansion has happened in this process yet)"]
expansionLines (Just x) =
  [ "notation: " ++ exNotation x
  , "term: " ++ show (exTerm x)
  , "param: " ++ show (exParam x)
  , "input: " ++ clipLong 2000 (exInput x)
  ]

rtsBlock :: IO [String]
rtsBlock = do
  on <- getRTSStatsEnabled
  if not on
    then pure ["[RTS] stats disabled; run with +RTS -T to enable"]
    else do
      st <- getRTSStats
      pure ["[RTS] " ++ take 1200 (show st)]

platformMemBlock :: IO [String]
#if defined(linux_HOST_OS)
platformMemBlock = do
  r <- try (readFile "/proc/self/status") :: IO (Either SomeException String)
  pure $ case r of
    Left _ -> []
    Right s ->
      ["[memory /proc/self/status]"]
        ++ ["  " ++ l | l <- lines s, wanted l]
 where
  wanted l =
    any
      (`isPrefixOf` l)
      ["VmRSS:", "VmHWM:", "Threads:"]
#elif defined(darwin_HOST_OS)
platformMemBlock = pure ["[memory] not collected natively on macOS; use /usr/bin/footprint <pid> or leaks."]
#else
platformMemBlock = pure ["[memory] not collected natively on Windows; use Task Manager / VMMap, see the RTS statistics above."]
#endif

envSnapshot :: IO [String]
envSnapshot = do
  vals <- mapM keep interesting
  pure ("[environment]" : concat vals)
 where
  interesting =
    [ "EXPANDER_CRASH_DIR"
    , "EXPANDER_NO_SIGNAL_GUARD"
    , "GHCRTS"
    , "LANG"
    , "LC_ALL"
    , "TERM"
    ]
  keep k = do
    mv <- lookupEnv k
    pure [k ++ "=" ++ v | isJust mv, let v = maybe "" id mv]

quoteArg :: String -> String
quoteArg a
  | null a = "\"\""
  | any isSpace a = "\"" ++ a ++ "\""
  | otherwise = a

indent :: String -> String
indent s = intercalate "\n" ["  " ++ l | l <- lines s]

clipLong :: Int -> String -> String
clipLong n s
  | length s <= n = s
  | otherwise = take n s ++ " ... (truncated, total " ++ show (length s) ++ " chars)"


platformTag :: String
#if defined(mingw32_HOST_OS)
platformTag = " (Windows)"
#elif defined(darwin_HOST_OS)
platformTag = " (macOS)"
#elif defined(linux_HOST_OS)
platformTag = " (Linux)"
#else
platformTag = ""
#endif


-- A real SIGSEGV cannot be caught at the Haskell level: the handler returns and the
-- faulting instruction re-executes. No FFI here, so every observed crash is a Haskell
-- exception caught by guardExpand and reported as an illegal expression.
