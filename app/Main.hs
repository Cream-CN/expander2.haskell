-- | 唯一入口：顶层路由。
--
--   expander2-hs --list | --translators | --version | --copyright | --license
--   expander2-hs --id <id> [--term N] [--param N] [--file <path>]
--   expander2-hs --translate <translator-id> [--file <path>]
--   expander2-hs --repl        强制进入交互提示符
--   expander2-hs --tui         直接进入 TUI（便于脚本/测试，不经过提示符）
--   expander2-hs               无参数且 stdin 为终端（如 kitty）→ 交互提示符
--
-- 交互提示符里键入 tui 进入 TUI（ne-rewritten 样式，纯键盘），TUI 内 Ctrl+X 退回提示符。
-- CLI 各分支的实现见 "OmegaY.Cli"，提示符见 "OmegaY.Repl"。
--
-- 每个记号只有一种展开（对齐 C++ dev：FS / FS_alter 已移除，不做通用截断）。
-- 互译器是对齐 C++ @kTranslatorTable@ 的另一类功能：不展开，只在两种记号
-- 写法之间转换，保持序数意义；错误文本与结果共用同一条字符串通道。
module Main (main) where

import OmegaY.Cli (cliMain)
import OmegaY.Repl (runRepl)
import OmegaY.Tui (runTui)
import System.Environment (getArgs)
import System.IO (hIsTerminalDevice, stdin)

main :: IO ()
main = do
  args <- getArgs
  if args == ["--repl"]
    then runRepl
    else
      if args == ["--tui"]
        then runTui
        else
          if null args
            then do
              tty <- hIsTerminalDevice stdin
              if tty then runRepl else cliMain args
            else cliMain args
