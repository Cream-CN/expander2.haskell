module OmegaY.Fam.Yseq.Family (familyNotations) where
import OmegaY.Notation.Types (Notation)
import OmegaY.Fam.Yseq.EpsilonY (epsilonYNotation)
import OmegaY.Fam.Yseq.GY (gYNotation)
import OmegaY.Fam.Yseq.SelfY1101 (selfYNotation)

familyNotations :: [Notation]
familyNotations = [ epsilonYNotation, gYNotation, selfYNotation ]
