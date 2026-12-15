module Main (main) where
import System.IO
import OmegaY.Fam.Fbss.Col
import OmegaY.Fam.Fbss.Hco
main :: IO ()
main = do
  hSetBuffering stdout NoBuffering
  putStrLn ("val=" ++ show (valOf (CArr [CNat 0, CNat 1])))
  putStrLn ("pairs=" ++ show (pairsOf [P 1 []]))
  putStrLn ("dec=" ++ show (decO (EncCols [CNat 0, CArr [CNat 0, CNat 1]])))
