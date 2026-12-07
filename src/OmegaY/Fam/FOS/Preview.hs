-- [Preview] FOS 双读法假设版。
-- 812 的 8 个 id 对应 OPEN.md 1.5.3 的四条语义冲突，每条各做两种读法；
-- 729 / 729rev / 910 / 911 的 id 对应 OPEN.md §6 Z-6（可找元素）、Z-3b（最小内项基准）、
-- Z-8（返回重合加读法）与 §8 的 910/911 分支差异。
-- 引擎统一走 'OmegaY.Fam.FOS.RowEngine'：这不是规范实现，
-- 行引擎跳过 2.2/2.3 余项（按“无余项”近似），
-- 2.4.3 的“(v-1)阶后继”用值 +1 近似，3.2 用一阶推广。
-- 所有近似都在 docs/FOS/OPEN.md 1.7 列明。
-- 用途：让作者对同一输入比较两种读法的输出，裁定后再落规范版。
module OmegaY.Fam.FOS.Preview
  ( Reading (..)
  , baseReading
  , expandPreview
  , previewNotations
  ) where

import qualified OmegaY.Fam.FOS.RowEngine as RE
import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation)

-- | 812 的四条歧义各一个开关；字段名对应 OPEN 1.5.3 的条目号。
-- 保留窄接口供既有断言使用，计算委托给 RowEngine 的 Variant。
data Reading = Reading
  { rdPsStrict :: Bool -- ① True=按 2.1①“PS 是末内项则不可做”；False=忽略该限制
  , rdOneValue :: Bool -- ③ True=“末内项是 1”指值 1；False=指结构自然数 1
  , rdRootProj :: Bool -- ② True=父项按映射项投影进根集判“属于”；False=同层直接判
  , rdPadNats :: Bool -- ④ True=按 1.2 把自然数补齐到 v 阶；False=保持原样
  }
  deriving (Eq, Show)

-- | 基线读法：严格次序列 + 结构 1 + 同层属于 + 不补齐（逐字面读原文）。
-- 每对 [Preview] 记号只翻转其中一个开关，其余取基线。
baseReading :: Reading
baseReading = Reading True False False False

toVariant :: Reading -> RE.Variant
toVariant rd =
  RE.variant812
    { RE.rdPsStrict = rdPsStrict rd
    , RE.rdOneValue = rdOneValue rd
    , RE.rdRootProj = rdRootProj rd
    , RE.rdPadNats = rdPadNats rd
    }

expandPreview :: Reading -> Term -> Int -> Either String Term
expandPreview rd = RE.expandRow (toVariant rd)

-- | 全部 [Preview] 记号。812 的四对只翻转 1.5.3 的开关；
-- 729/729rev/910/911 的各对只翻转 RowEngine 里的一个读法开关。
previewNotations :: [Notation]
previewNotations =
  [ -- 812：OPEN 1.5.3 四条冲突
    pv "pv812-ps-strict" " [Preview]812 strict secondary sequence" RE.variant812
  , pv "pv812-ps-loose" " [Preview]812 loose secondary sequence" RE.variant812{RE.rdPsStrict = False}
  , pv "pv812-one-struct" " [Preview]812 last inner term structure 1" RE.variant812
  , pv "pv812-one-value" " [Preview]812 last inner term value 1" RE.variant812{RE.rdOneValue = True}
  , pv "pv812-root-direct" " [Preview]812 root set same level" RE.variant812
  , pv "pv812-root-proj" " [Preview]812 root set projection" RE.variant812{RE.rdRootProj = True}
  , pv "pv812-pad-off" " [Preview]812 no padding" RE.variant812
  , pv "pv812-pad-on" " [Preview]812 natural-number padding" RE.variant812{RE.rdPadNats = True}
  , -- 729 / 729rev：Z-6 可找元素双读法（729rev = 删去该分支）
    pv "pv729-find-first" " [Preview]729 can-find with first" RE.variant729{RE.rdFindFirst = True}
  , pv "pv729-find-skip" " [Preview]729 can-find without first" RE.variant729
  , pv "pv729rev" " [Preview]729 stripped" RE.variant729Rev
  , pv "pv729rev-ps-loose" " [Preview]729rev loose secondary sequence" RE.variant729Rev{RE.rdPsStrict = False}
  , -- Z-3b：最小内项比较基准（值 vs 形状）
    pv "pv812-basis-value" " [Preview]812 min inner term by value" RE.variant812
  , pv "pv812-basis-shape" " [Preview]812 min inner term by shape" RE.variant812{RE.rdMinBasis = True}
  , -- Z-8/B-4：返回重合加读法
    pv "pv812-ret-sub" " [Preview]812 return with secondary comparison" RE.variant812
  , pv "pv812-ret-plain" " [Preview]812 return pure maximal overlap" RE.variant812{RE.rdRetSub = False}
  , -- 910：§2.1 坐标式 PS 判定 + 找不到预根判不合法
    pv "pv910" " [Preview]910 baseline" RE.variant910
  , pv "pv910-basis-shape" " [Preview]910 min inner term by shape" RE.variant910{RE.rdMinBasis = True}
  , pv "pv910-root-proj" " [Preview]910 root set projection" RE.variant910{RE.rdRootProj = True}
  , -- 911：§2.4.1 找不到 p 值跳 2.5 + §3.3① nₛ 左腿分支
    pv "pv911" " [Preview]911 baseline" RE.variant911
  , pv "pv911-ns-off" " [Preview]911 disable n_s left-leg branch" RE.variant911{RE.vNsLeftLeg = False}
  , pv "pv911-basis-shape" " [Preview]911 min inner term by shape" RE.variant911{RE.rdMinBasis = True}
  , -- Z-4 / Z-7 / Z-8：余项模块的三个歧义（Remainder.hs）
    pv "pv812-rem-map0" " [Preview]812 remainder index-from-0" remOn{RE.rdMapIdx = False}
  , pv "pv812-rem-map1" " [Preview]812 remainder index-from-1" remOn{RE.rdMapIdx = True}
  , pv "pv812-rem-drop-del" " [Preview]812 remainder drop-last-inner=delete" remOn{RE.rdDropZero = False}
  , pv "pv812-rem-drop-zero" " [Preview]812 remainder drop-last-inner=zero" remOn{RE.rdDropZero = True}
  , pv "pv812-rem-ret1" " [Preview]812 remainder discard-delete-one" remOn{RE.rdDropOne = True}
  , pv "pv812-rem-retmax" " [Preview]812 remainder discard-delete-as-many" remOn{RE.rdDropOne = False}
  , -- 单步预演：只输出一次 §3.1 余项提前的结果，直接暴露三种读法的差异
    pv "pv812-remdump-map0" " [Preview]812 remainder diag index-from-0" remDump{RE.rdMapIdx = False}
  , pv "pv812-remdump-map1" " [Preview]812 remainder diag index-from-1" remDump{RE.rdMapIdx = True}
  , pv "pv812-remdump-drop-del" " [Preview]812 remainder diag drop-last-inner=delete" remDump{RE.rdDropZero = False}
  , pv "pv812-remdump-drop-zero" " [Preview]812 remainder diag drop-last-inner=zero" remDump{RE.rdDropZero = True}
  , pv "pv812-remdump-ret1" " [Preview]812 remainder diag discard-delete-one" remDump{RE.rdDropOne = True}
  , pv "pv812-remdump-retmax" " [Preview]812 remainder diag discard-delete-as-many" remDump{RE.rdDropOne = False}
  ]
 where
  remOn = RE.variant812{RE.rdUseRem = True}
  remDump = RE.variant812{RE.rdUseRem = True, RE.rdRemDump = True}
  pv ident name vr = RE.previewNotation vr ident name ["FOS", "Preview", " hypothetical", RE.vTag vr]
