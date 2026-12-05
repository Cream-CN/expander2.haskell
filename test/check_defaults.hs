-- | 自检：全部 160 个记号的「默认表达式」是否都能被 neExpand 解析。
--   只求值到 WHNF，速度快；深展开/超时保护请用 REPL 的 check-defaults（注意重记号可能卡住）。
--   用法：runghc -isrc test/check_defaults.hs
import Data.List (isPrefixOf)
import OmegaY.Ne.NotationTable
import OmegaY.Tui (defaultExprFor, defaultMayDiverge)

paramOf n = case neParam n of
  Just (_, _, d, _) -> d
  Nothing -> 0

-- 只把明确的错误文案算失败；正常结果里也常含中文（如 FOS 的 remdump 诊断）。
isErr s =
  any (`isPrefixOf` s)
    [ "解析失败"
    , "请输入"
    , "父列"
    , "不合法"
    , "超出"
    , "错误"
    , "无法"
    , "TUI 异常"
    ]

main :: IO ()
main = do
  let ns = [(n, defaultExprFor n) | n <- neAll]
      skipped = [i | (n, _) <- ns, defaultMayDiverge n, let i = neId n]
      rs = [(neGroup n, neId n, e, neExpand n e 1 (paramOf n)) | (n, e) <- ns, not (defaultMayDiverge n)]
      bad = [r | r@(_, _, _, x) <- rs, case x of Left _ -> True; Right o -> isErr o]
  putStrLn ("总数 " ++ show (length ns) ++ "，按设计发散跳过 " ++ show (length skipped) ++ "，默认表达式不可解析 " ++ show (length bad))
  mapM_ (\i -> putStrLn ("  [SKIP] " ++ i ++ "（发散，不参与求值自检）")) skipped
  mapM_
    (\(g, i, e, x) -> putStrLn ("  [" ++ g ++ "] " ++ i ++ "  expr=" ++ e ++ "  => " ++ either ("ERR:" ++) (take 40) x))
    bad
