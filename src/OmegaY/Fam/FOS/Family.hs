module OmegaY.Fam.FOS.Family (familyNotations) where

import OmegaY.Fam.FOS.BFOS (bfosL1Notation)
import OmegaY.Fam.FOS.OrdSeq (ordSeqNotation)
import OmegaY.Notation.Types (Notation)

familyNotations :: [Notation]
familyNotations = [ordSeqNotation, bfosL1Notation]
