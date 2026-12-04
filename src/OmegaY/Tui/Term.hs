{-# LANGUAGE CPP #-}
{-# LANGUAGE ForeignFunctionInterface #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | 终端底层：raw 模式 + 备用屏幕、按键解码（kitty 默认转义序列，含 CSI u）、
--   显示宽度（CJK 双宽）与窗口尺寸查询。目标终端 kitty，纯键盘操作。
--
--   不依赖任何 Hackage 包：termios / ioctl 直接走 FFI，输出直接写 ANSI 转义序列。
module OmegaY.Tui.Term
  ( Key (..)
  , Size (..)
  , withTerminal
  , readKey
  , terminalSize
  , displayWidth
  , takeDisplay
  , dropDisplay
  , padDisplay
  , fitDisplay
  ) where

import Control.Exception (SomeException, try)
import Control.Monad (void, when)
import Data.Bits ((.&.))
import Data.Char (chr, ord)
import Data.Maybe (fromMaybe)
import Data.Word (Word16)
import Foreign (Ptr, allocaBytes, peekByteOff, pokeByteOff, withForeignPtr)
import Foreign.C.Types (CInt (..), CULong (..))
import Foreign.ForeignPtr (mallocForeignPtrBytes)
import Foreign.Marshal.Utils (copyBytes)
import System.IO
import System.Posix.IO (stdInput, stdOutput)
import System.Posix.Types (Fd (..))

#ifdef darwin
tioCGWINSZ :: CULong
tioCGWINSZ = 0x40087468
#else
tioCGWINSZ :: CULong
tioCGWINSZ = 0x5413
#endif

foreign import ccall unsafe "termios.h tcgetattr" c_tcgetattr
  :: CInt -> Ptr () -> IO CInt

foreign import ccall unsafe "termios.h tcsetattr" c_tcsetattr
  :: CInt -> CInt -> Ptr () -> IO CInt

foreign import ccall unsafe "termios.h cfmakeraw" c_cfmakeraw
  :: Ptr () -> IO ()

foreign import ccall unsafe "sys/ioctl.h ioctl" c_ioctl
  :: CInt -> CULong -> Ptr () -> IO CInt

fdOf :: Fd -> CInt
fdOf (Fd n) = n

-- | 终端尺寸（行 / 列）。
data Size = Size {szRows, szCols :: Int}
  deriving (Eq, Show)

-- | 查询窗口大小；不是终端或查询失败时退回 80x24。
terminalSize :: IO Size
terminalSize =
  allocaBytes 8 $ \p -> do
    pokeByteOff p 0 (0 :: Word16)
    pokeByteOff p 2 (0 :: Word16)
    pokeByteOff p 4 (0 :: Word16)
    pokeByteOff p 6 (0 :: Word16)
    r1 <- c_ioctl (fdOf stdOutput) tioCGWINSZ p
    r2 <- if r1 < 0 then c_ioctl (fdOf stdInput) tioCGWINSZ p else pure r1
    if r2 < 0
      then pure (Size 24 80)
      else do
        rw <- peekByteOff p 0 :: IO Word16
        cw <- peekByteOff p 2 :: IO Word16
        if rw == 0 || cw == 0 then pure (Size 24 80) else pure (Size (fromIntegral rw) (fromIntegral cw))

-- | 进入 raw 模式 + 备用屏幕 + 隐藏光标执行动作；无论正常返回还是抛异常都恢复原状。
withTerminal :: IO a -> IO a
withTerminal act = do
  savedEncIn <- hGetEncoding stdin
  savedEncOut <- hGetEncoding stdout
  savedBufIn <- hGetBuffering stdin
  savedBufOut <- hGetBuffering stdout
  savedEchoE <- try (hGetEcho stdin) :: IO (Either SomeException Bool)
  let savedEcho = either (const True) id savedEchoE
  savedTio <- mallocForeignPtrBytes 128 -- 原始 termios（只读保存）
  rawTio <- mallocForeignPtrBytes 128 -- 工作副本（会被 cfmakeraw 改写）
  rawOk <-
    withForeignPtr savedTio $ \pSaved ->
      withForeignPtr rawTio $ \pRaw -> do
        r <- c_tcgetattr (fdOf stdInput) pSaved
        if r < 0
          then pure False
          else do
            copyBytes pRaw pSaved 128
            c_cfmakeraw pRaw
            r2 <- c_tcsetattr (fdOf stdInput) 0 pRaw -- TCSANOW
            pure (r2 >= 0)
  let restore = do
        when rawOk $ withForeignPtr savedTio $ \p -> void (c_tcsetattr (fdOf stdInput) 0 p)
        void (try (hSetEcho stdin savedEcho) :: IO (Either SomeException ()))
        void (try (hSetBuffering stdin savedBufIn) :: IO (Either SomeException ()))
        void (try (hSetBuffering stdout savedBufOut) :: IO (Either SomeException ()))
        void (try (hSetEncoding stdin (fromMaybe utf8 savedEncIn)) :: IO (Either SomeException ()))
        void (try (hSetEncoding stdout (fromMaybe utf8 savedEncOut)) :: IO (Either SomeException ()))
        void (try (hFlush stdout) :: IO (Either SomeException ()))
        pure ()
  r0 <- try $ do
    when rawOk $ do
      hSetEncoding stdin utf8
      hSetEncoding stdout utf8
      hSetBuffering stdin NoBuffering
      hSetBuffering stdout (BlockBuffering Nothing)
      hSetEcho stdin False
    -- 开启 kitty 键盘协议（flag 1：消歧转义码），Shift+Enter / Shift+↑ / Alt+↑ 才会走 CSI u；
    -- 不支持的终端会忽略这条私有序列。
    hPutStr stdout "\ESC[?1049h\ESC[?25l\ESC[2J\ESC[H\ESC[>1u"
    hFlush stdout
    act
  case r0 of
    Right r -> do
      hPutStr stdout "\ESC[<u\ESC[0m\ESC[?25h\ESC[?1049l"
      hFlush stdout
      restore
      pure r
    Left (e :: SomeException) -> do
      void (try (hPutStr stdout "\ESC[<u\ESC[0m\ESC[?25h\ESC[?1049l" >> hFlush stdout) :: IO (Either SomeException ()))
      restore
      ioError (userError ("TUI 异常: " ++ show e))

-- | 按键。Ctrl/Alt 统一规范为小写字母。
data Key
  = KChar Char
  | KCtrl Char
  | KAlt Char
  | KEnter
  | KShiftEnter
  | KCtrlEnter
  | KBackspace
  | KDelete
  | KTab
  | KBackTab
  | KEsc
  | KUp
  | KDown
  | KLeft
  | KRight
  | KShiftUp
  | KShiftDown
  | KAltUp
  | KAltDown
  | KHome
  | KEnd
  | KPageUp
  | KPageDown
  | KInsert
  | KFun Int
  | KUnknown
  deriving (Eq, Show)

-- | 阻塞读取一个按键。
readKey :: IO Key
readKey = do
  c <- hGetChar stdin
  case c of
    '\ESC' -> do
      more <- hReady stdin
      if not more
        then pure KEsc
        else do
          c2 <- hGetChar stdin
          case c2 of
            '[' -> readCsi
            'O' -> readSs3
            _ -> pure (KAlt (norm c2))
    '\r' -> pure KEnter
    '\n' -> pure KEnter
    '\t' -> pure KTab
    '\DEL' -> pure KBackspace
    _
      | ord c < 32 && ord c <= 26 -> pure (KCtrl (chr (ord c + 96)))
      | ord c < 32 -> pure (KCtrl (chr (ord c + 64)))
      | otherwise -> pure (KChar c)
  where
    norm ch = if ord ch >= 65 && ord ch <= 90 then chr (ord ch + 32) else ch

-- | CSI 序列：@ESC [ 参数... 终止字节@。
readCsi :: IO Key
readCsi = go []
  where
    go acc = do
      c <- hGetChar stdin
      if ord c >= 0x40 && ord c <= 0x7E
        then pure (decodeCsi (reverse acc) c)
        else go (c : acc)

-- | SS3 序列（F1~F4 等）：@ESC O x@。
readSs3 :: IO Key
readSs3 = do
  c <- hGetChar stdin
  pure $ case c of
    'P' -> KFun 1
    'Q' -> KFun 2
    'R' -> KFun 3
    'S' -> KFun 4
    _ -> KUnknown

splitParams :: String -> [Int]
splitParams s = case break (== ';') s of
  (a, []) -> reads' a
  (a, _ : rest) -> reads' a ++ splitParams rest
  where
    reads' x = case reads x :: [(Int, String)] of
      [(n, "")] -> [n]
      _ -> []

decodeCsi :: String -> Char -> Key
decodeCsi params final =
  let ps = splitParams (takeWhile (/= '<') params)
      p1 = case ps of (x : _) -> x; [] -> 1
      mods = if length ps >= 2 then (ps !! 1 - 1) .&. 7 else 0
      shifted = mods .&. 1 /= 0
      ctrlm = mods .&. 4 /= 0
      altm = mods .&. 2 /= 0
   in case final of
        'A' -> if altm then KAltUp else if shifted then KShiftUp else KUp
        'B' -> if altm then KAltDown else if shifted then KShiftDown else KDown
        'C' -> KRight
        'D' -> KLeft
        'H' -> KHome
        'F' -> KEnd
        'Z' -> KBackTab
        '~' -> case p1 of
          1 -> KHome
          7 -> KHome
          4 -> KEnd
          8 -> KEnd
          2 -> KInsert
          3 -> KDelete
          5 -> KPageUp
          6 -> KPageDown
          n
            | n >= 11 && n <= 15 -> KFun (n - 10)
            | n >= 17 && n <= 21 -> KFun (n - 11)
            | n >= 23 && n <= 26 -> KFun (n - 12)
          _ -> KUnknown
        -- kitty 对无法用旧编码表达的键发送 CSI u（如 Shift+Enter = CSI 13;2u）
        'u' -> decodeCsiU p1 shifted ctrlm altm
        _ -> KUnknown

decodeCsiU :: Int -> Bool -> Bool -> Bool -> Key
decodeCsiU code shifted ctrlm altm = case code of
  13 -> if shifted then KShiftEnter else if ctrlm then KCtrlEnter else KEnter
  9 -> if shifted then KBackTab else KTab
  27 -> KEsc
  127 -> KBackspace
  32 -> KChar ' '
  _
    | code >= 65 && code <= 90 -> (if ctrlm then KCtrl else KChar) (if ctrlm then chr (code + 32) else chr code)
    | code >= 97 && code <= 122 ->
        if ctrlm then KCtrl (chr code) else if shifted then KChar (chr (code - 32)) else KChar (chr code)
    | code >= 32 && code <= 0x10FFFF -> KChar (chr code)
    | otherwise -> KUnknown
  where
    _unused = altm

-- | 显示宽度：CJK 全角/宽符号算 2，组合符号算 0。
displayWidth :: String -> Int
displayWidth = foldr (\c acc -> charWidth c + acc) 0

charWidth :: Char -> Int
charWidth c
  | c == '\0' = 0
  | inRange (0x0300, 0x036F) = 0
  | inRange (0x200B, 0x200F) = 0
  | inRange (0xFE00, 0xFE0F) = 0
  | inRange (0x20D0, 0x20FF) = 0
  | c == '\xFEFF' = 0
  | ord c < 32 || ord c == 127 = 0
  | inRange (0x1100, 0x115F) = 2
  | inRange (0x2E80, 0x303E) = 2
  | inRange (0x3041, 0x33FF) = 2
  | inRange (0x3400, 0x4DBF) = 2
  | inRange (0x4E00, 0x9FFF) = 2
  | inRange (0xA000, 0xA4CF) = 2
  | inRange (0xAC00, 0xD7A3) = 2
  | inRange (0xF900, 0xFAFF) = 2
  | inRange (0xFE30, 0xFE4F) = 2
  | inRange (0xFF00, 0xFF60) = 2
  | inRange (0xFFE0, 0xFFE6) = 2
  | inRange (0x1F300, 0x1F64F) = 2
  | inRange (0x1F900, 0x1F9FF) = 2
  | inRange (0x20000, 0x3FFFD) = 2
  | otherwise = 1
  where
    inRange (lo, hi) = ord c >= lo && ord c <= hi

-- | 按显示宽度截取前 @n@ 列。
takeDisplay :: Int -> String -> String
takeDisplay n = go 0
  where
    go _ [] = []
    go w (c : cs)
      | w + cw > n = []
      | otherwise = c : go (w + cw) cs
      where
        cw = charWidth c

-- | 从左侧按显示宽度丢掉 @n@ 列（用于输入框横向滚动）。
dropDisplay :: Int -> String -> String
dropDisplay n0 = go n0
  where
    go n [] = []
    go n (c : cs)
      | n <= 0 = c : cs
      | otherwise = go (n - charWidth c) cs

-- | 按显示宽度右侧补空格到 @n@ 列。
padDisplay :: Int -> String -> String
padDisplay n s = s ++ replicate (max 0 (n - displayWidth s)) ' '

-- | 超过 @n@ 列则截断并以 @…@ 结尾，否则原样。
fitDisplay :: Int -> String -> String
fitDisplay n s
  | displayWidth s > n = takeDisplay (max 0 (n - 1)) s ++ "…"
  | otherwise = s
