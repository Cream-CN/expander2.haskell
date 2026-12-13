-- Translators are pure notation rewrites; Either String String until the CLI flattens it.
module OmegaY.Translator.Types
  ( TranslateFn
  , Translator (..)
  , kParseError
  , kRangeError
  , kNotSupported
  , renderResult
  ) where

type TranslateFn = String -> String

data Translator = Translator
  { trDisplayName :: String
  , trId :: String
  , trSource :: String
  , trTarget :: String
  , trDescription :: String
  , trTranslate :: TranslateFn
  }

kParseError :: String
kParseError = "translation failed: cannot parse the input"

kRangeError :: String
kRangeError = "translation failed: input is outside this translator's scope"

kNotSupported :: String
kNotSupported = "translation failed: this expression is not supported yet"

renderResult :: Either String String -> String
renderResult = either id id
