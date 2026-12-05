module OmegaY.Fam.FOS.Family (familyNotations) where

import OmegaY.Fam.FOS.BFOS (bfosL1Notation)
import OmegaY.Fam.FOS.FOS812 (fos812L1Notation)
import OmegaY.Fam.FOS.OrdSeq (ordSeqNotation)
import OmegaY.Fam.FOS.Preview (previewNotations)
import OmegaY.Fam.FOS.PreviewPPMPN (ppmpnNotations)
import OmegaY.Notation.Types (Notation)

familyNotations :: [Notation]
familyNotations = [ordSeqNotation, bfosL1Notation, fos812L1Notation] ++ previewNotations ++ ppmpnNotations
