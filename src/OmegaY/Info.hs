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
    , compilerTag ++ " " ++ buildProfile ++ ", built " ++ buildStamp
    ]

copyrightText :: String
copyrightText =
  unlines
    [ "Expander2.Haskell " ++ versionString ++ " (" ++ buildProfile ++ ")"
    , "Copyright (C) 2026 Cream-CN, ylc1145, 5bccf, 5bwt1"
    , "Cream-CN/expander2.haskell"
    , compilerTag ++ ", built " ++ buildStamp
    , ""
    , "Rewritten from Cream-CN/Expander2 (the original repository); the"
    , "computation part is ported to Haskell."
    , "Declaration: the vast majority of the code in this project was"
    , "synthesized with artificial intelligence."
    , ""
    , "License GPLv3+: GNU GPL version 3 or later"
    , "<https://gnu.org/licenses/gpl.html>"
    , "This is free software: you are free to change and redistribute it."
    , "There is NO WARRANTY, to the extent permitted by law."
    , ""
    , "Credits:"
    , "FOS is defined by 3183`4139"
    , "Mountain notations and related code are modified from"
    , "Smilelee-lyx/ne-rewritten <https://github.com/smilelee-lyx/ne-rewritten>"
    , "The BMS v1-v4 expansion engine (Fam/Bms/BmsCore.hs) is modified from"
    , "kyodaisuu/basmat <https://github.com/kyodaisuu/basmat> under GPL-3.0;"
    , "license text: COPYING(BASMAT), authors: AUTHORS(BASMAT)."
    , "UPMS and other modules in the same directory are not derived from basmat."
    , "The translators are modified from scripts by zball"
    , "TMS2.1 and FDS are defined by Alice"
    , "ΩMN ver 1.1 prototype is defined by 忆汐Re1i and GPT-6 Astra"
    , "The true author of the core expansion in Ω-Y expander 1.1.01 cannot be traced"
    , "WBM is defined by Sigmoid"
    ]
