-- | FOS 组件级断言，不依赖 CLI。
--
--   运行：
--
--   > ghc -O0 -isrc -outputdir .build-fos-unit -o .build-fos-unit/fos-unit test/fos_unit.hs
--   > .build-fos-unit/fos-unit
module Main (main) where

import OmegaY.Fam.FOS.BFOS
import OmegaY.Fam.FOS.Coincide
import OmegaY.Fam.FOS.Syntax

p :: String -> Term
p = either error id . parseExpr

check :: String -> Term -> Term -> IO ()
check name got want =
  if got == want
    then putStrLn ("ok   " ++ name)
    else error (name ++ ": got " ++ renderTerm got ++ ", want " ++ renderTerm want)

main :: IO ()
main = do
  check
    "subsequence1/fos1-p5"
    (subsequence1 (p "(0,(0,1),(0,1,2),(0,1,2,2),(0,1,2,2,1),(0,1,2,2,1,2),(0,1,2,2,1,2,2))"))
    (p "((1),(1,2),(1,2,2),(1),(1,2),(1,2,2))")
  check "coincide/full-absorb" (coincideAdd (p "(1,2)") (p "(1,2,3)")) (p "(1,2,3)")
  check "coincide/overlap" (coincideAdd (p "(1,2)") (p "(2,3)")) (p "(1,2,3)")
  check "coincide/no-overlap" (coincideAdd (p "(1,2)") (p "(3)")) (p "(1,2,3)")
  check "coincide/empty-left" (coincideAdd (p "()") (p "(1)")) (p "(1)")
  check "coincide812/append-all" (coincideAdd812L1 (p "(0,1,2)") (p "(1,2,3)")) (p "(0,1,2,3)")
  putStrLn "fos-unit: all ok"
