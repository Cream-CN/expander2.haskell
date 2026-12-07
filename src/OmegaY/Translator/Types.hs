-- 对应 C++ notation/translator.hpp
--
-- 互译器是纯函数：只把一种记号的写法换成另一种，序数不变，不负责展开。
-- 内部用 Either String String 承载错误，到 CLI 边缘由 renderResult 压平成 C++ 那条
-- 单字符串通道，错误文本逐字对齐 C++。
module OmegaY.Translator.Types
  ( TranslateFn
  , Translator (..)
  , kParseError
  , kRangeError
  , kNotSupported
  , renderResult
  ) where

type TranslateFn = String -> String

-- 一条登记项 = 一个有方向的互译（A→B 与 B→A 是两条）。source == target 表示恒等。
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
