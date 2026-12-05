-- | 自检：全部 160 个记号的「默认表达式」是否都能被 neExpand 解析。
--   只求值到 WHNF，速度快；深展开/超时保护请用 REPL 的 check-defaults（注意重记号可能卡住）。
--   用法：runghc -isrc test/check_defaults.hs
import Data.Char (ord)
import OmegaY.Ne.NotationTable
import OmegaY.Tui (defaultExprFor)

paramOf n = case neParam n of
  Just (_, _, d, _) -> d
  Nothing -> 0

isErr s = any (\c -> ord c > 0x2000) s

main :: IO ()
main = do
  let rs = [(neGroup n, neId n, e, neExpand n e 1 (paramOf n)) | n <- neAll, let e = defaultExprFor n]
      bad = [r | r@(_, _, _, x) <- rs, case x of Left _ -> True; Right o -> isErr o]
  putStrLn ("总数 " ++ show (length rs) ++ "，默认表达式不可解析 " ++ show (length bad))
  mapM_
    (\(g, i, e, x) -> putStrLn ("  [" ++ g ++ "] " ++ i ++ "  expr=" ++ e ++ "  => " ++ either ("ERR:" ++) (take 40) x))
    bad
