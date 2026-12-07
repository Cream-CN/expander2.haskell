module OmegaY.Fam.Aw2mn.Family (familyNotations) where
import OmegaY.Notation.Types (Notation)
import OmegaY.Fam.Aw2mn.Aw2mn (aw2mnNotation)
import OmegaY.Fam.Aw2mn.Aw2mnShare (SubtractKind(..))

familyNotations :: [Notation]
familyNotations =
  [ aw2mnNotation "a-omega2-mn-2" "Aw2MN2" False V2
  , aw2mnNotation "weak-a-omega2-mn-2" "wAw2MN2" True V2
  , aw2mnNotation "a-omega2-mn-3" "Aw2MN3" False V3
  , aw2mnNotation "weak-a-omega2-mn-3" "wAw2MN3" True V3
  ]
