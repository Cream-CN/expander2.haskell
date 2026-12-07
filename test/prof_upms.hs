-- upms 热点剖析 harness（仅性能定位用，不进测试/不进 CI）
import System.Environment (getArgs)
import OmegaY.Fam.Bms.BmsText (upmsExpandText)

main :: IO ()
main = do
  [termS] <- getArgs
  text <- getContents
  let ln = head (lines text)
      out = upmsExpandText ln (read termS)
  putStrLn (show (length out))
