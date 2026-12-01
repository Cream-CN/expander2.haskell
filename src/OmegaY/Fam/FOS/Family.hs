-- | FOS 族。只在本目录新增模块；注册表接线见 src/OmegaY/Registry.hs。
--
--   当前只接线两条已实现且有明确边界的记号：
--
--   * @fos-ordseq@：fos1.pdf 第 3 页的序数序列内核（四条展开规则）；
--   * @bfos-l1@：bFOS 的一阶片段（坏根复制，PrSS 同构）。
--
--   FOSnn / zFOS / FOS729 / FOS812 / FOS910 / FOS911 / PAS / PPMPN
--   的规则抽取见 docs/FOS/，未实现前不注册，避免空壳 id。
module OmegaY.Fam.FOS.Family (familyNotations) where

import OmegaY.Fam.FOS.BFOS (bfosL1Notation)
import OmegaY.Fam.FOS.OrdSeq (ordSeqNotation)
import OmegaY.Notation.Types (Notation)

familyNotations :: [Notation]
familyNotations = [ordSeqNotation, bfosL1Notation]
