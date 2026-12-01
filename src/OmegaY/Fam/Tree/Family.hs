module OmegaY.Fam.Tree.Family (familyNotations) where
import OmegaY.Notation.Types (Notation, textNotation)
import qualified OmegaY.Fam.Tree.Tbm as Tbm
import qualified OmegaY.Fam.Tree.Tupms as Tupms
import qualified OmegaY.Fam.Tree.Btbm as Btbm

familyNotations :: [Notation]
familyNotations =
  [ textNotation "tbm" "TBM 超限巴斯丘矩阵" [] Tbm.expandText ""
  , textNotation "tupms" "TUPMS 超限 UPMS" [] Tupms.expandText ""
  , textNotation "btbm" "BTBM Bubby3 超限巴斯丘矩阵" [] Btbm.btbmExpandText ""
  , textNotation "btbm-weak" "BTBM-weak 弱版 Bubby3 超限巴斯丘矩阵" [] Btbm.btbwExpandText ""
  , textNotation "bbm" "BBM 分支巴斯丘矩阵" [] Btbm.bbmExpandText ""
  ]
