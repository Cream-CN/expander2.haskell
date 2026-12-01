module OmegaY.Fam.Xy.Family (familyNotations) where
import OmegaY.Fam.Xy.XyV1 (xyV1Notation)
import OmegaY.Fam.Xy.XyV2 (xyV2Notation)
import OmegaY.Fam.Xy.XyV3 (xyV3Notation)
import OmegaY.Notation.Types (Notation)

familyNotations :: [Notation]
familyNotations =
  [ xyV1Notation
  , xyV2Notation
  , xyV3Notation
  ]
