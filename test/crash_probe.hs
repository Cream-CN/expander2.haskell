-- | CI 探针：在展开入口制造栈溢出，确认 Guard 写 .log/.dump 并以 70 退出。
module Main (main) where

import OmegaY.Guard (guardExpand)

main :: IO ()
main = print (guardExpand "crash-probe" "probe" 1 0 (Right (show (go (0 :: Int)))))
  where
    go n = 1 + go (n + 1)
