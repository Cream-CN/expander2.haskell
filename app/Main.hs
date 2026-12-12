-- | Program entry: argument routing.
--
--   expander2-hs --list | --translators | --version | --copyright | --license
--   expander2-hs --id <id> [--term N] [--param N] [--file <path>]
--   expander2-hs --translate <translator-id> [--file <path>]
--   expander2-hs --repl        force the interactive prompt
--   expander2-hs               no arguments and stdin a terminal -> interactive prompt
--
-- Branch implementations live in "OmegaY.Cli", the prompt in "OmegaY.Repl".
-- Each notation has one expansion; translators only rewrite between two surfaces.
-- Crash handling lives in "OmegaY.Guard".

module Main (main) where

import OmegaY.Cli (cliMain)
import OmegaY.Guard (installCrashHandler)
import OmegaY.Repl (runRepl)
import System.Environment (getArgs)
import System.IO (hIsTerminalDevice, stdin)

main :: IO ()
main = installCrashHandler $ do
  args <- getArgs
  if args == ["--repl"]
    then runRepl
    else
      if null args
        then do
          tty <- hIsTerminalDevice stdin
          if tty then runRepl else cliMain args
        else cliMain args
