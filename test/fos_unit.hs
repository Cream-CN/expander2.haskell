module Main (main) where

import Data.Either (isLeft)
import OmegaY.Fam.FOS.BFOS
import OmegaY.Fam.FOS.Coincide
import OmegaY.Fam.FOS.FOS812
import OmegaY.Fam.FOS.Nested
import OmegaY.Fam.FOS.Preview
import OmegaY.Fam.FOS.Remainder
import OmegaY.Fam.FOS.PreviewPPMPN (PVariant (..), baseP, expandP)
import qualified OmegaY.Fam.FOS.RowEngine as RE
import OmegaY.Fam.FOS.Syntax

p :: String -> Term
p = either error id . parseExpr

row :: String -> [Term]
row s = case p s of
  S xs -> xs
  _ -> error "row: not a sequence"

check :: String -> Term -> Term -> IO ()
check name got want =
  if got == want
    then putStrLn ("ok   " ++ name)
    else error (name ++ ": got " ++ renderTerm got ++ ", want " ++ renderTerm want)

checkInt :: String -> Int -> Int -> IO ()
checkInt name got want =
  if got == want
    then putStrLn ("ok   " ++ name)
    else error (name ++ ": got " ++ show got ++ ", want " ++ show want)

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
  checkInt "nested/order-3" (order (p "(1,(1,2))")) 3
  check "nested/natAt-2-2" (natAt 2 2) (p "(1,1)")
  check "nested/toLevel-2-of-1" (maybe (S []) id (toLevel 2 (p "(1)"))) (p "(1)")
  check "nested/toLevel-2-of-2" (maybe (S []) id (toLevel 2 (p "2"))) (p "(1,1)")
  checkInt "nested/seqLevel-(1,2)" (seqLevel (p "(1,2)")) 2
  checkInt "nested/seqLevel-(0,1,2)" (seqLevel (p "(0,1,2)")) 1
  checkInt "nested/seqLevel-(1,(1,2))" (seqLevel (p "(1,(1,2))")) 3
  checkInt "nested/parentIndex" (maybe (-1) id (parentIndex (row "(0,1,2)") 2)) 1
  check
    "nested/preSubsequence-k2"
    (maybe (S []) (\(ps, _, _) -> ps) (preSubsequence (row "(0,(0,1),(0,1,2))") 2))
    (p "1")
  checkInt "nested/canSubsequence-k2" (fromEnum (canSubsequence (row "(0,(0,1),(0,1,2))") 2)) 1
  check
    "nested/subsequenceK-k2"
    (maybe (S []) S (subsequenceK (row "(0,(0,1),(0,1,2))") 2))
    (p "(1,1,2)")
  checkInt "nested/rootStart" (maybe (-1) id (rootStart (row "(0,(0,1,2))") 1)) 1
  check "fos812-l1/(0,1,2)@2" (either error id (expandFOS812L1 (p "(0,1,2)") 2)) (p "(0,1,1)")
  check "fos812-l1/(0,1,2,2)@2" (either error id (expandFOS812L1 (p "(0,1,2,2)") 2)) (p "(0,1,2,1,2)")
  check "fos812-l1/(1,2)@2" (either error id (expandFOS812L1 (p "(1,2)") 2)) (p "(1,1)")
  checkInt "fos812-l1/nested-rejects" (fromEnum (isLeft (expandFOS812L1 (p "(0,(0,1))") 1))) 1
  -- [Preview] 双读法：每对只翻转一个开关，断言分歧点。
  check "preview/flat-delegates" (either error id (expandPreview baseReading (p "(0,1,2,2)") 2)) (p "(0,1,2,1,2)")
  check "preview/pad-on-(1,2)" (either error id (expandPreview baseReading{rdPadNats = True} (p "(1,2)") 2)) (p "((1),(1))")
  checkInt "preview/pad-off-rejects" (fromEnum (isLeft (expandPreview baseReading (p "(1,2)") 2))) 1
  check "preview/one-value" (either error id (expandPreview baseReading{rdOneValue = True} (p "(1,(1,(1)))") 2)) (p "(1,1)")
  checkInt "preview/one-struct-rejects" (fromEnum (isLeft (expandPreview baseReading (p "(1,(1,(1)))") 2))) 1
  check "preview/root-proj" (either error id (expandPreview baseReading{rdRootProj = True} (p "(1,(1,2),(1,2,2))") 2)) (p "(1,(1,2),(1,2))")
  checkInt "preview/root-direct-rejects" (fromEnum (isLeft (expandPreview baseReading (p "(1,(1,2),(1,2,2))") 2))) 1
  checkInt
    "preview/ps-row-differs"
    ( fromEnum
        ( let e1 = expandPreview baseReading (p "(1,(1,2,2))") 2
              e2 = expandPreview baseReading{rdPsStrict = False} (p "(1,(1,2,2))") 2
           in isLeft e1 && isLeft e2 && e1 /= e2
        )
    )
    1
  -- 729 可找元素（Z-6）双读法
  check
    "pv729/find-first-(1,(1,2))"
    (either error id (RE.expandRow RE.variant729{RE.rdFindFirst = True} (p "(1,(1,2))") 2))
    (p "(1,1)")
  checkInt "pv729/find-skip-rejects" (fromEnum (isLeft (RE.expandRow RE.variant729 (p "(1,(1,2))") 2))) 1
  -- 910/911 §2.4.1 找不到 p 值分支分歧
  checkInt
    "pv910-vs-911/no-root-differs"
    ( fromEnum
        ( let e1 = RE.expandRow RE.variant910 (p "(1,2)") 2
              e2 = RE.expandRow RE.variant911 (p "(1,2)") 2
           in isLeft e1 && isLeft e2 && e1 /= e2
        )
    )
    1
  check
    "pv910/root-proj"
    (either error id (RE.expandRow RE.variant910{RE.rdRootProj = True} (p "(1,(1,2),(1,2,2))") 2))
    (p "(1,(1,2),(1,2))")
  -- pPMPN 末列展开与 Q-1 双读法
  check
    "ppmpn/copy-grow"
    (either error id (expandP baseP (p "(((1,0,1,1),(1,0,2,1)),((2,0,1,5),(1,0,1,1)))") 1))
    (p "(((1,0,1,1),(1,0,2,1)),((1,0,1,1),(1,0,2,1),(2,0,1,5)))")
  checkInt
    "ppmpn/col-missing-differs"
    ( fromEnum
        ( let e1 = expandP baseP (p "(((1,0,1,1)),((1,0,1,3)))") 1
              e2 = expandP baseP{rdCol0 = True} (p "(((1,0,1,1)),((1,0,1,3)))") 1
           in isLeft e1 && isLeft e2 && e1 /= e2
        )
    )
    1
  -- 余项模块（Z-4 / Z-7 / Z-8）：三种读法在定义点上的分歧
  checkInt
    "pv812/z4-dump-differs"
    ( fromEnum
        ( RE.previewBody RE.variant812{RE.rdUseRem = True, RE.rdRemDump = True}
            (p "(1,(1,2,1),(1,2),(1,2,1,2))")
            /= RE.previewBody
              RE.variant812{RE.rdUseRem = True, RE.rdRemDump = True, RE.rdMapIdx = True}
              (p "(1,(1,2,1),(1,2),(1,2,1,2))")
        )
    )
    1
  checkInt
    "pv812/z4-control-same"
    ( fromEnum
        ( RE.previewBody RE.variant812{RE.rdUseRem = True, RE.rdRemDump = True}
            (p "(1,(1,2))")
            == RE.previewBody
              RE.variant812{RE.rdUseRem = True, RE.rdRemDump = True, RE.rdMapIdx = True}
              (p "(1,(1,2))")
        )
    )
    1
  let remRow = [S [N 1, N 2, N 3, N 4]]
      rootR = [Rem RRoot 0 0 (N 1), Rem RRoot 0 2 (N 3)]
      grandR = [Rem RGrand 0 0 (N 1), Rem RGrand 0 1 (N 2)]
  check
    "pv812/z7-drop-zero"
    (head (fst (advance baseRemPolicy{rpDropZero = True} remRow (rootR ++ grandR))))
    (p "(1,2,0,4)")
  check
    "pv812/z7-drop-del"
    (head (fst (advance baseRemPolicy remRow (rootR ++ grandR))))
    (p "(1,2,4)")
  check
    "pv812/z8-drop-one"
    (coincideAddDrop baseRemPolicy{rpDropOne = True} (p "(1,1)") (p "(1,1,2)"))
    (p "(1,1,1,2)")
  check
    "pv812/z8-drop-max"
    (coincideAddDrop baseRemPolicy (p "(1,1)") (p "(1,1,2)"))
    (p "(1,1,2)")
  putStrLn "fos-unit: all ok"