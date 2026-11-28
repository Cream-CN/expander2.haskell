-- | 互译器（Translator）—— 接口契约，对齐 C++ 侧 @notation/translator.hpp@。
--
-- 定义：一个"互译器"是一个纯函数，把某一种记号（源记号 @source@）的合法表达式
-- 文本，映射为另一种记号（目标记号 @target@）中表示同一序数的表达式文本。
-- 它不负责展开（那是记号的事），只负责"翻译"——在两种记号的写法之间转换，
-- 并保证所表达的序数不变。
--
-- 规范详见：@docs/互译器规范.md@。
--
-- 与 C++ 的差别只在错误通道：C++ 用 @std::string@ 同时承载结果与错误文本，
-- 这里内部统一用 @Either String String@（@Left@ 为错误文本），到 CLI / UI 边缘
-- 再用 'renderResult' 压平成同一条字符串通道，逐字保持 C++ 的错误文本。
module OmegaY.Translator.Types
  ( TranslateFn
  , Translator (..)
  , kParseError
  , kRangeError
  , kNotSupported
  , renderResult
  ) where

-- | 互译函数签名：输入源记号表达式文本，输出目标记号表达式文本（或错误文本）。
--
-- 约定（与记号 expand_text 一脉相承）：
--
--   * 必须是纯函数：无副作用、无全局可变状态，同一输入必然得到同一输出；
--   * 任何输入都不得抛异常 / 不得 undefined；解析失败、超范围、语义不可译
--     分别返回 'kParseError' / 'kRangeError' / 'kNotSupported'；
--   * 返回的普通文本不会被当作合法表达式提交给展开器。
type TranslateFn = String -> String

-- | 登记在互译器表中的一项，对应一个"源记号 → 目标记号"的互译方向。
--
-- 互译是"有方向的"：A→B 与 B→A 是两个不同的互译器（多数互译不可逆，或两个
-- 方向需要分别实现）。source 与 target 相同表示"不改写"，仅作占位 / 调试。
data Translator = Translator
  { trDisplayName :: String
  -- ^ 展示名（如 @"恒等互译器"@），用于 UI / CLI 列表
  , trId :: String
  -- ^ 唯一英文 id（如 @"identity"@），稳定引用 / 调试；全小写 + 连字符
  , trSource :: String
  -- ^ 源记号名（人类可读）
  , trTarget :: String
  -- ^ 目标记号名（人类可读）
  , trDescription :: String
  -- ^ 一句话说明（展示在互译器页面）
  , trTranslate :: TranslateFn
  -- ^ 互译函数（必填，不得为空）
  }

-- | 解析失败。
kParseError :: String
kParseError = "互译失败：无法解析输入"

-- | 输入合法但超出该互译器声称覆盖的范围。
kRangeError :: String
kRangeError = "互译失败：输入超出该互译器的适用范围"

-- | 语义上无法互译（目标记号没有对应表示）。
kNotSupported :: String
kNotSupported = "互译失败：该表达式暂不支持互译"

-- | 把内部的 @Either String String@ 压平成 C++ 契约里的单一字符串通道。
renderResult :: Either String String -> String
renderResult = either id id
