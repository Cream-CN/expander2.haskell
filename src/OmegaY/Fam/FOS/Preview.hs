-- Preview readings for the FOS ambiguities; RowEngine-based, not normative (docs/FOS/OPEN.md 1.7).
module OmegaY.Fam.FOS.Preview
  ( Reading (..)
  , baseReading
  , expandPreview
  , previewNotations
  ) where

import qualified OmegaY.Fam.FOS.RowEngine as RE
import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation)

data Reading = Reading
  { rdPsStrict :: Bool  -- OPEN 1.5.3(1): PS_k as last inner item makes s impossible
  , rdOneValue :: Bool  -- OPEN 1.5.3(3): "last inner item is 1" means the value 1
  , rdRootProj :: Bool  -- OPEN 1.5.3(2): parent enters the root set by projection
  , rdPadNats :: Bool   -- OPEN 1.5.3(4): pad naturals to order v
  }
  deriving (Eq, Show)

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

previewNotations :: [Notation]
previewNotations =
  [ -- 812: the four OPEN 1.5.3 conflicts
    pv "pv812-ps-strict" " [Preview]812 strict secondary sequence" RE.variant812
  , pv "pv812-ps-loose" " [Preview]812 loose secondary sequence" RE.variant812{RE.rdPsStrict = False}
  , pv "pv812-one-struct" " [Preview]812 last inner term structure 1" RE.variant812
  , pv "pv812-one-value" " [Preview]812 last inner term value 1" RE.variant812{RE.rdOneValue = True}
  , pv "pv812-root-direct" " [Preview]812 root set same level" RE.variant812
  , pv "pv812-root-proj" " [Preview]812 root set projection" RE.variant812{RE.rdRootProj = True}
  , pv "pv812-pad-off" " [Preview]812 no padding" RE.variant812
  , pv "pv812-pad-on" " [Preview]812 natural-number padding" RE.variant812{RE.rdPadNats = True}
  , -- 729 / 729rev: Z-6 findable-element readings (729rev drops the branch)
    pv "pv729-find-first" " [Preview]729 can-find with first" RE.variant729{RE.rdFindFirst = True}
  , pv "pv729-find-skip" " [Preview]729 can-find without first" RE.variant729
  , pv "pv729rev" " [Preview]729 stripped" RE.variant729Rev
  , pv "pv729rev-ps-loose" " [Preview]729rev loose secondary sequence" RE.variant729Rev{RE.rdPsStrict = False}
  , -- Z-3b: min inner item by value vs shape
    pv "pv812-basis-value" " [Preview]812 min inner term by value" RE.variant812
  , pv "pv812-basis-shape" " [Preview]812 min inner term by shape" RE.variant812{RE.rdMinBasis = True}
  , -- Z-8/B-4: return overlap-add reading
    pv "pv812-ret-sub" " [Preview]812 return with secondary comparison" RE.variant812
  , pv "pv812-ret-plain" " [Preview]812 return pure maximal overlap" RE.variant812{RE.rdRetSub = False}
  , -- 910: 2.1 coordinate PS test; no pre-root is illegal
    pv "pv910" " [Preview]910 baseline" RE.variant910
  , pv "pv910-basis-shape" " [Preview]910 min inner term by shape" RE.variant910{RE.rdMinBasis = True}
  , pv "pv910-root-proj" " [Preview]910 root set projection" RE.variant910{RE.rdRootProj = True}
  , -- 911: 2.4.1 skip to 2.5; 3.3(1) n_s left-leg branch
    pv "pv911" " [Preview]911 baseline" RE.variant911
  , pv "pv911-ns-off" " [Preview]911 disable n_s left-leg branch" RE.variant911{RE.vNsLeftLeg = False}
  , pv "pv911-basis-shape" " [Preview]911 min inner term by shape" RE.variant911{RE.rdMinBasis = True}
  , -- Z-4 / Z-7 / Z-8: the three remainder ambiguities (Remainder.hs)
    pv "pv812-rem-map0" " [Preview]812 remainder index-from-0" remOn{RE.rdMapIdx = False}
  , pv "pv812-rem-map1" " [Preview]812 remainder index-from-1" remOn{RE.rdMapIdx = True}
  , pv "pv812-rem-drop-del" " [Preview]812 remainder drop-last-inner=delete" remOn{RE.rdDropZero = False}
  , pv "pv812-rem-drop-zero" " [Preview]812 remainder drop-last-inner=zero" remOn{RE.rdDropZero = True}
  , pv "pv812-rem-ret1" " [Preview]812 remainder discard-delete-one" remOn{RE.rdDropOne = True}
  , pv "pv812-rem-retmax" " [Preview]812 remainder discard-delete-as-many" remOn{RE.rdDropOne = False}
  , -- single step: one 3.1 remainder advance, shows the three readings diverge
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
