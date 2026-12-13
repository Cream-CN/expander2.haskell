module OmegaY.Fam.Wbm.Family (familyNotations) where

import OmegaY.Fam.Wbm.WbmText (wbmExpandText)
import OmegaY.Notation.Types (Notation, textNotation)

wbmNotation :: Notation
wbmNotation =
  textNotation
    "wired-bashicu-matrices-20261212"
    "WBM"
    ["WBM", "matrix", "text"]
    wbmExpandText
    ""

familyNotations :: [Notation]
familyNotations = [wbmNotation]
