module OmegaY.Fam.FOS.OrdSeq
  ( expandOrdSeq
  , ordSeqNotation
  ) where

import OmegaY.Fam.FOS.Syntax
import OmegaY.Notation.Types (Notation, textNotation)

expandOrdSeq :: Term -> Int -> Term
expandOrdSeq t x
  | x < 0 = t
  | otherwise =
      case t of
        N _ -> t
        S [] -> S []
        S [N 0] -> S []
        S xs
          | endsWithZero xs -> S (init xs)
          | otherwise ->
              let b = last xs
               in case b of
                    S ys
                      | not (null ys) && endsWithZero ys ->
                          case lastIndexLt (init xs) b of
                            Nothing -> S xs
                            Just r ->
                              let b' = S (init ys)
                                  prefix = take r xs
                                  mid = drop r (init xs)
                               in S (prefix ++ concat (replicate (x + 1) (mid ++ [b'])))
                    _ ->
                      S (init xs ++ [expandOrdSeq b x])
 where
  endsWithZero ys = not (null ys) && last ys == N 0

lastIndexLt :: [Term] -> Term -> Maybe Int
lastIndexLt xs b =
  case [i | (i, a) <- zip [0 ..] xs, cmpTerm a b == LT] of
    [] -> Nothing
    is -> Just (last is)

ordSeqNotation :: Notation
ordSeqNotation =
  textNotation
    "fos-ordseq"
    "FOS ordinal sequence kernel"
    ["FOS", "ordinal sequence", "kernel"]
    (\txt n -> either id (renderTop . (`expandOrdSeq` max 1 n)) (parseExpr txt))
    ""
