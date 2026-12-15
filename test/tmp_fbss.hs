module Main (main) where

import System.IO

import OmegaY.Fam.Fbss.Col
import OmegaY.Fam.Fbss.Hco
import OmegaY.Fam.Fbss.Zomega

main :: IO ()
main = do
  hSetBuffering stdout NoBuffering
  let t = parseText "(0,1,(0,1))"
  putStrLn ("ph=" ++ show (projectHead [CNat 0, CNat 1, CArr [CNat 0, CNat 1]]))
  putStrLn ("dec=" ++ show (rawT (decodeRaw (RArr [CNat 0, CArr [CNat 0, CNat 1]]))))
  putStrLn ("parse=" ++ show (rawT t))
  putStrLn ("label=" ++ labelT t)
