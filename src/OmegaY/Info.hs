{-# LANGUAGE CPP #-}
{-# LANGUAGE TemplateHaskell #-}

-- | 版本、编译信息与版权横幅。
--
-- 编译时间在编译期取一次（UTC），所以二进制里带的是真正编译它的时刻，
-- 而不是运行时刻。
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

-- | 对外版本号，与版权横幅里的 @Version@ 一致。
versionString :: String
versionString = "1.3"

-- | 构建档。默认发布档；调试构建可在编译时用 @-DDEBUG@ 覆盖。
buildProfile :: String
#ifdef DEBUG
buildProfile = "Debug"
#else
buildProfile = "Release"
#endif

-- | 编译器与后端版本。@System.Info.compilerVersion@ 在 GHC 8.8 上只给到
--   “8.8”（丢掉补丁号），所以这里用 CPP 宏拼出完整的 8.8.4。
compilerTag :: String
compilerTag = "GHC " ++ majorMinor ++ patch
  where
    majorMinor = show (__GLASGOW_HASKELL__ `div` 100) ++ "." ++ show (__GLASGOW_HASKELL__ `mod` 100)
#ifdef __GLASGOW_HASKELL_PATCHLEVEL1__
    patch = "." ++ show __GLASGOW_HASKELL_PATCHLEVEL1__
#else
    patch = ""
#endif

-- | 编译时刻，UTC，ISO-8601（编译期求值）。
buildStamp :: String
buildStamp =
  $( do
       t <- runIO getCurrentTime
       let s = formatTime defaultTimeLocale "%Y-%m-%dT%H:%M:%SZ" t
       litE (stringL s)
   )

-- | @--version@ 的两行输出。
versionText :: String
versionText =
  unlines
    [ "expander2-hs " ++ versionString
    , compilerTag ++ "  " ++ buildProfile ++ "  编译UTC+0 " ++ buildStamp
    ]

-- | @--copyright@ 的横幅，内容取自项目给定的版权文件；方括号占位符
-- 在这里替换成真实的编译器、版本与编译时刻。
copyrightText :: String
copyrightText =
  unlines
    [ "Expander2.Haskell"
    , "Copyright(C) 2026 Cream-CN,ylc1145,5bccf,5bwt1"
    , "Cream-CN/expander2.haskell"
    , compilerTag ++ " 编译UTC+0 " ++ buildStamp
    , buildProfile ++ " Version " ++ versionString
    , "Version " ++ versionString
    , "Rewritten from Cream-CN/Expander2."
    , "License GPLv3+: GNU GPL version 3 or later :"
    , "<https://gnu.org/licenses/gpl.html>"
    , "This is free software: you are free to change and redistribute it."
    , "There is NO WARRANTY, to the extent permitted by law."
    , ""
    , "Thanks List:"
    , "Smilelee-lyx (GitHub) : Portions of the code were rewritten from"
    , "smilelee-lyx/ne-rewritten"
    , "zball : 134258a Translators' code is rewritten from the code of 134258a.py"
    ]
