-- | 自检：全部记号的默认表达式是否都能被 neExpand 解析。
--   只求值到 WHNF，速度快；深展开/超时保护请用 REPL 的 check-defaults（注意重记号可能卡住）。
--   用法：runghc -isrc test/check_defaults.hs
import Data.List (isPrefixOf)
import OmegaY.Ne.NotationTable
import OmegaY.Defaults (defaultExprFor, defaultMayDiverge)

paramOf n = case neParam n of
  Just (_, _, d, _) -> d
  Nothing -> 0

-- 只把明确的错误文案算失败；正常结果里也常含中文（如 FOS 的 remdump 诊断）。
isErr s =
  any (`isPrefixOf` s)
    [ "parse failed"
    , "expected"
    , "parent column"
    , "illegal"
    , "out of range"
    , "error"
    , "cannot"
    ]

main :: IO ()
main = do
  let ns = [(n, defaultExprFor n) | n <- neAll]
      skipped = [i | (n, _) <- ns, defaultMayDiverge n, let i = neId n]
      rs = [(neGroup n, neId n, e, neExpand n e 1 (paramOf n)) | (n, e) <- ns, not (defaultMayDiverge n)]
      bad = [r | r@(_, _, _, x) <- rs, case x of Left _ -> True; Right o -> isErr o]
  putStrLn ("total " ++ show (length ns) ++ ", skipped as divergent " ++ show (length skipped) ++ ", default expression does not parse " ++ show (length bad))
  mapM_ (\i -> putStrLn ("  [SKIP] " ++ i ++ " (diverges; excluded from the evaluation self-check)")) skipped
  mapM_
    (\(g, i, e, x) -> putStrLn ("  [" ++ g ++ "] " ++ i ++ "  expr=" ++ e ++ "  => " ++ either ("ERR:" ++) (take 40) x))
    bad
