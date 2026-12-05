{-# LANGUAGE CPP #-}
{-# LANGUAGE TemplateHaskell #-}

module OmegaY.Info
  ( versionString
  , buildProfile
  , compilerTag
  , buildStamp
  , versionText
  , copyrightText
  ) where

import Data.Char (toUpper)
import Data.Time.Clock (getCurrentTime)
import Data.Version (showVersion)
import Data.Time.Format (defaultTimeLocale, formatTime)
import Language.Haskell.TH (litE, runIO, stringL)

versionString :: String
versionString = "1.3"

buildProfile :: String
#ifdef DEBUG
buildProfile = "Debug"
#else
buildProfile = "Release"
#endif

compilerTag :: String
compilerTag = "GHC " ++ majorMinor ++ patch
  where
    majorMinor = show (__GLASGOW_HASKELL__ `div` 100) ++ "." ++ show (__GLASGOW_HASKELL__ `mod` 100)
#ifdef __GLASGOW_HASKELL_PATCHLEVEL1__
    patch = "." ++ show __GLASGOW_HASKELL_PATCHLEVEL1__
#else
    patch = ""
#endif

buildStamp :: String
buildStamp =
  $( do
       t <- runIO getCurrentTime
       let s = formatTime defaultTimeLocale "%Y-%m-%dT%H:%M:%SZ" t
       litE (stringL s)
   )

versionText :: String
versionText =
  unlines
    [ "expander2-hs " ++ versionString
    , compilerTag ++ "  " ++ buildProfile ++ "  built UTC+0 " ++ buildStamp
    ]

copyrightText :: String
copyrightText =
  unlines
    [ "Expander2.Haskell"
    , "Copyright(C) 2026 Cream-CN,ylc1145,5bccf,5bwt1"
    , "Cream-CN/expander2.haskell"
    , compilerTag ++ " built UTC+0 " ++ buildStamp
    , buildProfile ++ " Version " ++ versionString
    , "Version " ++ versionString
    , "Rewritten from Cream-CN/Expander2."
    , "License GPLv3+: GNU GPL version 3 or later :"
    , "<https://gnu.org/licenses/gpl.html>"
    , "This is free software: you are free to change and redistribute it."
    , "There is NO WARRANTY, to the extent permitted by law."
    , ""
    , "Credits:"
    , "FOS is defined by 3183`4139"
    , "Code for mountain notations etc. and the TUI engine are modified from"
    , "Smilelee-lyx/ne-rewritten <https://github.com/smilelee-lyx/ne-rewritten>"
    , "The BMS v1-v4 expansion engine (Fam/Bms/BmsCore.hs) is derived under"
    , "GPL-3.0 from kyodaisuu/basmat <https://github.com/kyodaisuu/basmat>;"
    , "license: COPYING(BASMAT), authors: AUTHORS(BASMAT)"
    , "The translators are modified from scripts by zball"
    ]
