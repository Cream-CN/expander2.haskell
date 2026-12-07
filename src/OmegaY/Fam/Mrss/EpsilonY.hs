-- 对应 C++ notation/epsilon-y.hpp
module OmegaY.Fam.Mrss.EpsilonY
  ( epsilonYNotation
  ) where

import Control.Monad.ST (ST, runST)
import OmegaY.Notation.Types (Notation, seqNotation)

expandEpsilonY :: [Int] -> Int -> [Int]
expandEpsilonY seq _term = seq

epsilonYNotation :: Notation
epsilonYNotation =
  seqNotation "epsilon-y" "e-Y" ["Y sequence", "e-Y", "sequence"] expandEpsilonY ""
