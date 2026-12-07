-- | 判断展开输出是否为错误文案。CLI 与前端过滤器共用。
-- 匹配前去掉行首空格；只做前缀匹配，避免正常输出里的 error 被误判。
module OmegaY.ErrorText
  ( isErrorOutput
  ) where

import Data.List (isPrefixOf)

isErrorOutput :: String -> Bool
isErrorOutput x =
  any (`isPrefixOf` y)
    [ "parse failed"
    , "expected"
    , "parent column"
    , "the parent column"
    , "illegal"
    , "out of range"
    , "error"
    , "format error"
    , "routing expansion format error"
    , "cannot"
    , "does not exist"
    , "ERR:"
    -- 界面层两条不带 ERR: 前缀的内部文案。
    , "input matrix is not a standard expression"
    , "successor expansion is an empty matrix"
    , "input too large"
    , "input text too long"
    -- OmegaY.Guard 的兜底文案。
    , "expansion failed"
    ]
  where
    y = dropWhile (== ' ') x
