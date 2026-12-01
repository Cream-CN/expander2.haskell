module OmegaY.Fam.Dbms.Family (familyNotations) where
import OmegaY.Notation.Types (Notation, textAlterNotation)
import qualified OmegaY.Fam.Dbms.Up1Dbms as Up1
import qualified OmegaY.Fam.Dbms.S1Dbms as S1
import qualified OmegaY.Fam.Dbms.S2Dbms as S2
import qualified OmegaY.Fam.Dbms.Up2V1 as Up2V1
import qualified OmegaY.Fam.Dbms.Up2V1bPlus as Up2V1b
import qualified OmegaY.Fam.Dbms.Up2V1c as Up2V1c
import qualified OmegaY.Fam.Dbms.Up2V2 as Up2V2
import qualified OmegaY.Fam.Dbms.SOmegaV1 as SΩV1
import qualified OmegaY.Fam.Dbms.SOmegaV2 as SΩV2
import qualified OmegaY.Fam.Dbms.SOmegaV3 as SΩV3
import qualified OmegaY.Fam.Dbms.SOmegaP1 as SΩP1
import qualified OmegaY.Fam.Dbms.SOmega2 as SΩ2
import qualified OmegaY.Fam.Dbms.SOmegaSquare as SΩSq
import qualified OmegaY.Fam.Dbms.Ts2Dbms as Ts2
import qualified OmegaY.Fam.Dbms.TsOmegaDbms as TsΩ

familyNotations :: [Notation]
familyNotations =
  [ textAlterNotation "up1dbms" "UP1DBMS" ["MN","UPMN","DBMS","文本"]
      Up1.expandText Up1.expandAlter ""
  , textAlterNotation "s1dbms" "S1DBMS" ["MN","DBMS","文本"]
      S1.expandText S1.expandAlter ""
  , textAlterNotation "s2dbms" "S2DBMS" ["MN","DBMS","文本"]
      S2.expandText S2.expandAlter ""
  , textAlterNotation "up2dbms-v1" "UP2DBMS v1" ["MN","UPMN","DBMS","文本"]
      Up2V1.expandText Up2V1.expandAlter ""
  , textAlterNotation "up2dbms-v1b-plus" "UP2DBMS v1B+" ["MN","UPMN","DBMS","文本"]
      Up2V1b.expandText Up2V1b.expandAlter ""
  , textAlterNotation "up2dbms-v1c" "UP2DBMS v1C" ["MN","UPMN","DBMS","文本"]
      Up2V1c.expandText Up2V1c.expandAlter ""
  , textAlterNotation "up2dbms-v2" "UP2DBMS v2" ["MN","UPMN","DBMS","文本"]
      Up2V2.expandText Up2V2.expandAlter ""
  , textAlterNotation "s-omega-dbms" "SωDBMS v1" ["MN","DBMS","文本"]
      SΩV1.expandText SΩV1.expandAlter ""
  , textAlterNotation "s-omega-dbms-v2" "SωDBMS v2" ["MN","DBMS","文本"]
      SΩV2.expandText SΩV2.expandAlter ""
  , textAlterNotation "s-omega-dbms-v3" "SωDBMS v3" ["MN","DBMS","文本"]
      SΩV3.expandText SΩV3.expandAlter ""
  , textAlterNotation "s-omega-p1-dbms" "Sω+1DBMS" ["MN","DBMS","文本"]
      SΩP1.expandText SΩP1.expandAlter ""
  , textAlterNotation "s-omega2-dbms" "Sω2DBMS" ["MN","DBMS","文本"]
      SΩ2.expandText SΩ2.expandAlter ""
  , textAlterNotation "s-omega-square-dbms" "Sω^2DBMS" ["MN","DBMS","文本"]
      SΩSq.expandText SΩSq.expandAlter ""
  , textAlterNotation "ts-2-dbms" "TS2DBMS" ["MN","DBMS","文本"]
      Ts2.expandText Ts2.expandAlter ""
  -- 已知差异（ts-omega-dbms）：Height=[HeightEntry{anchor,position}] 的 CNF 互转与 C++
  -- 对不上，(1^(1@w)) 这类输入解析失败。位置在 TsOmegaDbms.convertMatrixOne 的
  -- to_relative=False 分支：suspend 结果 [[],[(1,HE 0 [])]] 的 pureLow 被判成 anchor=1，
  -- 需要对照 C++ clean_matrix_padding 的 anchor 重置逻辑修。
  , textAlterNotation "ts-omega-dbms" "TSωDBMS" ["MN","DBMS","文本"]
      TsΩ.expandText TsΩ.expandAlter ""
  ]
