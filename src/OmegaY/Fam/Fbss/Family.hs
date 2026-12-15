-- | FBSS · Zω 序数序列 13 —— 家族注册层
--
-- 署名：满世界的百花香
--
-- 输入一个显式记法或注读（如 @ω^ω@、@e0@、@Z4@、@q@、@(0,1,ω)@），
-- 输出其规范原序列标签。若 @--term n@（n ≥ 1）给出，则先把该项展开 n 步
-- 再输出标签（与 @expand@ 视图一致）。
module OmegaY.Fam.Fbss.Family (familyNotations, fbssZw13Notation) where

import OmegaY.Fam.Fbss.Zomega (expandT, ingestText, labelT)
import OmegaY.Notation.Types (Notation, textNotation)

-- | 「FBSS · Zω 13」的注册条目。署名保存在显示名与标签中。
fbssZw13Notation :: Notation
fbssZw13Notation =
  textNotation
    "fbss-ordinal-sequences-v13"
    "FBSS · Zω 序数序列 13（满世界的百花香）"
    ["FBSS", "Zω", "13", "ordinal", "text", "满世界的百花香"]
    expand
    ""
 where
  expand text term
    | term >= 1 = labelT (expandT (ingestText text) term)
    | otherwise = labelT (ingestText text)

familyNotations :: [Notation]
familyNotations = [fbssZw13Notation]
