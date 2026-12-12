-- Detects error text in expansion output; shared by the CLI and the front-end filters.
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
    , "input matrix is not a standard expression"
    , "successor expansion is an empty matrix"
    , "input too large"
    , "input text too long"
    , "expansion failed"
    ]
  where
    y = dropWhile (== ' ') x
