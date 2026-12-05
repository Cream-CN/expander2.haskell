{-# LANGUAGE CApiFFI #-}
{-# LANGUAGE CPP #-}
{-# LANGUAGE ForeignFunctionInterface #-}
{-# LANGUAGE ScopedTypeVariables #-}

-- | 终端底层：raw 模式 + 备用屏幕、按键解码（kitty 默认转义序列，含 CSI u）、
--   显示宽度（CJK 双宽）与窗口尺寸查询。目标终端 kitty，纯键盘操作。
--
--   不依赖任何 Hackage 包：POSIX 上 termios / ioctl 直接走 FFI；
--   Windows 上优先走 kernel32 控制台 API（GetConsoleMode / ReadConsoleInputW /
--   GetConsoleScreenBufferInfo），并打开 VT 处理让同样的 ANSI 转义序列生效。
--   如果 stdin 不是 Windows 控制台（mintty / MSYS2 / Cygwin pty、管道、某些
--   低级 TTY 模拟器），自动退回 VT 转义序列输入，输出仍走同一套 ANSI。
module OmegaY.Tui.Term
  ( Key (..)
  , Size (..)
  , withTerminal
  , readKey
  , waitKeyEvent
  , terminalSize
  , displayWidth
  , takeDisplay
  , dropDisplay
  , padDisplay
  , fitDisplay
  ) where

import Control.Concurrent (threadDelay)
import Control.Exception (SomeException, try)
import Control.Monad (void, when)
import Data.Bits ((.&.), (.|.), complement)
import Data.Char (chr, ord, toLower)
import Data.Maybe (fromMaybe)
import Data.Word (Word16, Word32)
import Foreign (Ptr, alloca, allocaBytes, peek, peekByteOff, plusPtr, pokeByteOff, withForeignPtr)
import Foreign.C.Types (CInt (..), CULong (..))
import System.IO

#ifndef mingw32_HOST_OS
import Foreign.ForeignPtr (mallocForeignPtrBytes)
import Foreign.Marshal.Utils (copyBytes)
import System.Posix.IO (stdInput, stdOutput)
import System.Posix.Types (Fd (..))
#else
import System.Environment (lookupEnv)
import Text.Read (readMaybe)
#endif

-- | 终端尺寸（行 / 列）。
data Size = Size {szRows, szCols :: Int}
  deriving (Eq, Show)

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

#ifdef mingw32_HOST_OS

-- ---------------------------------------------------------------------------
-- Windows 控制台
-- ---------------------------------------------------------------------------

stdInNo, stdOutNo :: CInt
stdInNo = -10 -- STD_INPUT_HANDLE
stdOutNo = -11 -- STD_OUTPUT_HANDLE

-- 输入模式位
eNABLE_PROCESSED_INPUT, eNABLE_LINE_INPUT, eNABLE_ECHO_INPUT :: Word32
eNABLE_WINDOW_INPUT, eNABLE_MOUSE_INPUT, eNABLE_QUICK_EDIT_MODE, eNABLE_EXTENDED_FLAGS :: Word32
eNABLE_PROCESSED_INPUT = 0x0001
eNABLE_LINE_INPUT = 0x0002
eNABLE_ECHO_INPUT = 0x0004
eNABLE_WINDOW_INPUT = 0x0008
eNABLE_MOUSE_INPUT = 0x0010
eNABLE_QUICK_EDIT_MODE = 0x0040
eNABLE_EXTENDED_FLAGS = 0x0080

-- 输出模式位
eNABLE_PROCESSED_OUTPUT, eNABLE_VIRTUAL_TERMINAL_PROCESSING :: Word32
eNABLE_PROCESSED_OUTPUT = 0x0001
eNABLE_VIRTUAL_TERMINAL_PROCESSING = 0x0004

-- Win32 (i386) 的 WinAPI 是 stdcall；Win64 只有一种调用约定，写 stdcall 会触发
-- -Wunsupported-calling-conventions 噪音，按架构选择调用约定宏。
#if defined(i386_HOST_ARCH)
#define WINCONV stdcall
#else
#define WINCONV ccall
#endif

foreign import WINCONV unsafe "windows.h GetStdHandle"
  c_GetStdHandle :: CInt -> IO (Ptr ())

foreign import WINCONV unsafe "windows.h GetConsoleMode"
  c_GetConsoleMode :: Ptr () -> Ptr Word32 -> IO CInt

foreign import WINCONV unsafe "windows.h SetConsoleMode"
  c_SetConsoleMode :: Ptr () -> Word32 -> IO CInt

foreign import WINCONV unsafe "windows.h GetConsoleScreenBufferInfo"
  c_GetConsoleScreenBufferInfo :: Ptr () -> Ptr () -> IO CInt

foreign import WINCONV unsafe "windows.h ReadConsoleInputW"
  c_ReadConsoleInputW :: Ptr () -> Ptr () -> Word32 -> Ptr Word32 -> IO CInt

foreign import WINCONV unsafe "windows.h GetNumberOfConsoleInputEvents"
  c_GetNumberOfConsoleInputEvents :: Ptr () -> Ptr Word32 -> IO CInt

getMode :: Ptr () -> IO (Maybe Word32)
getMode h = alloca $ \p -> do
  ok <- c_GetConsoleMode h p
  if ok == 0 then pure Nothing else Just <$> peek p

-- | 查询窗口大小；不是控制台或查询失败时退回 80x24。
--   CONSOLE_SCREEN_BUFFER_INFO.srWindow 在偏移 10：Left/Top/Right/Bottom 各 Word16。
consoleTerminalSize :: IO Size
consoleTerminalSize = do
  hOut <- c_GetStdHandle stdOutNo
  allocaBytes 32 $ \p -> do
    ok <- c_GetConsoleScreenBufferInfo hOut p
    if ok == 0
      then envTerminalSize
      else do
        l <- peekByteOff p 10 :: IO Word16
        t <- peekByteOff p 12 :: IO Word16
        r <- peekByteOff p 14 :: IO Word16
        b <- peekByteOff p 16 :: IO Word16
        let rows = fromIntegral b - fromIntegral t + 1 :: Int
            cols = fromIntegral r - fromIntegral l + 1 :: Int
        if rows <= 0 || cols <= 0 then envTerminalSize else pure (Size rows cols)

-- | 非控制台（mintty / 管道）拿不到窗口尺寸时，从环境变量读，缺省 80x24。
--   EXPANDER2_COLS / EXPANDER2_ROWS 优先，方便 mintty 里显式指定。
envTerminalSize :: IO Size
envTerminalSize = do
  mc0 <- lookupEnv "EXPANDER2_COLS"
  ml0 <- lookupEnv "EXPANDER2_ROWS"
  mc <- maybe (lookupEnv "COLUMNS") (pure . Just) mc0
  ml <- maybe (lookupEnv "LINES") (pure . Just) ml0
  let pos s = case readMaybe s :: Maybe Int of
        Just n | n > 0 -> Just n
        _ -> Nothing
  pure (Size (fromMaybe 24 (ml >>= pos)) (fromMaybe 80 (mc >>= pos)))

-- | stdin 是否真的是 Win32 控制台。mintty / MSYS2 / Cygwin pty 下
--   GetConsoleMode 会失败，此时走 VT 转义序列回退路径。
consoleAvailable :: IO Bool
consoleAvailable = do
  hIn <- c_GetStdHandle stdInNo
  alloca $ \p -> do
    ok <- c_GetConsoleMode hIn p
    pure (ok /= 0)

terminalSize :: IO Size
terminalSize = do
  console <- consoleAvailable
  if console then consoleTerminalSize else envTerminalSize

-- | 进入 raw 模式 + 备用屏幕 + 隐藏光标执行动作；无论正常返回还是抛异常都恢复原状。
withConsoleTerminal :: IO a -> IO a
withConsoleTerminal act = do
  hIn <- c_GetStdHandle stdInNo
  hOut <- c_GetStdHandle stdOutNo
  savedIn <- getMode hIn
  savedOut <- getMode hOut
  when (savedIn == Nothing) $
    ioError (userError "TUI 需要交互式 Windows 控制台（conhost / Windows Terminal）")
  savedEncIn <- hGetEncoding stdin
  savedEncOut <- hGetEncoding stdout
  savedBufOut <- hGetBuffering stdout
  let rawIn = case savedIn of
        Just m ->
          ( m
              .&. complement
                ( eNABLE_LINE_INPUT
                    .|. eNABLE_ECHO_INPUT
                    .|. eNABLE_PROCESSED_INPUT
                    .|. eNABLE_WINDOW_INPUT
                    .|. eNABLE_MOUSE_INPUT
                    .|. eNABLE_QUICK_EDIT_MODE
                )
          )
            .|. eNABLE_EXTENDED_FLAGS
        Nothing -> 0
      newOut = case savedOut of
        Just m -> m .|. eNABLE_PROCESSED_OUTPUT .|. eNABLE_VIRTUAL_TERMINAL_PROCESSING
        Nothing -> 0
  void (c_SetConsoleMode hIn rawIn)
  void (c_SetConsoleMode hOut newOut)
  let restore = do
        case savedIn of
          Just m -> void (c_SetConsoleMode hIn m)
          Nothing -> pure ()
        case savedOut of
          Just m -> void (c_SetConsoleMode hOut m)
          Nothing -> pure ()
        void (try (hSetBuffering stdout savedBufOut) :: IO (Either SomeException ()))
        void (try (hSetEncoding stdin (fromMaybe utf8 savedEncIn)) :: IO (Either SomeException ()))
        void (try (hSetEncoding stdout (fromMaybe utf8 savedEncOut)) :: IO (Either SomeException ()))
        void (try (hFlush stdout) :: IO (Either SomeException ()))
        pure ()
  r0 <- try $ do
    hSetEncoding stdin utf8
    hSetEncoding stdout utf8
    hPutStr stdout "\ESC[?1049h\ESC[?25l\ESC[2J\ESC[H"
    hFlush stdout
    act
  case r0 of
    Right r -> do
      hPutStr stdout "\ESC[0m\ESC[?25h\ESC[?1049l"
      hFlush stdout
      restore
      pure r
    Left (e :: SomeException) -> do
      void (try (hPutStr stdout "\ESC[0m\ESC[?25h\ESC[?1049l" >> hFlush stdout) :: IO (Either SomeException ()))
      restore
      ioError (userError ("TUI 异常: " ++ show e))

-- | VT 回退使用哪种字符编码。
--
--   默认 UTF-8（管道、Windows Terminal、ConPTY 外壳）。mintty 的默认字符集
--   跟随 Windows 系统 ANSI 代码页（中文系统是 CP936/GBK），此时若仍写 UTF-8，
--   mintty 会按 GBK 解码，中文变成双重编码乱码。因此：
--
--     * TERM_PROGRAM=mintty 且 locale 未显式声明 UTF-8 → 用 localeEncoding；
--     * EXPANDER2_TTY_ENCODING=utf-8 / locale 可强制覆盖。
--
--   这样默认 mintty 与系统代码页一致；把 mintty 配成 UTF-8 并从 UTF-8 locale
--   启动时，又会自动走 UTF-8。
vtEncoding :: IO TextEncoding
vtEncoding = do
  override <- fmap (fmap (map toLower)) (lookupEnv "EXPANDER2_TTY_ENCODING")
  case override of
    Just "utf-8" -> pure utf8
    Just "utf8" -> pure utf8
    Just "locale" -> pure localeEncoding
    _ -> do
      tp <- lookupEnv "TERM_PROGRAM"
      case tp of
        -- mintty 的默认字符集跟系统 ANSI 代码页走，且它可能把继承来的
        -- LC_CTYPE=UTF-8 原样传下来，不能据此判断终端真实字符集；这里直接
        -- 以 Windows localeEncoding 为准，需要 UTF-8 时用
        -- EXPANDER2_TTY_ENCODING=utf-8 显式覆盖。其他 VT 终端（Windows
        -- Terminal、管道、CI）一律 UTF-8。
        Just "mintty" -> pure localeEncoding
        _ -> pure utf8

-- | 非控制台回退：mintty / MSYS2 / Cygwin pty、管道、ConPTY 外的低级 TTY。
--   没有 Win32 控制台模式可改，只能设编码 / 无缓冲，并靠 VT 转义序列收发。
withVtTerminal :: IO a -> IO a
withVtTerminal act = do
  enc <- vtEncoding
  savedEncIn <- hGetEncoding stdin
  savedEncOut <- hGetEncoding stdout
  savedBufIn <- hGetBuffering stdin
  savedBufOut <- hGetBuffering stdout
  let restore = do
        void (try (hSetBuffering stdin savedBufIn) :: IO (Either SomeException ()))
        void (try (hSetBuffering stdout savedBufOut) :: IO (Either SomeException ()))
        void (try (hSetEncoding stdin (fromMaybe utf8 savedEncIn)) :: IO (Either SomeException ()))
        void (try (hSetEncoding stdout (fromMaybe utf8 savedEncOut)) :: IO (Either SomeException ()))
        void (try (hFlush stdout) :: IO (Either SomeException ()))
        pure ()
  r0 <- try $ do
    hSetEncoding stdin enc
    hSetEncoding stdout enc
    hSetBuffering stdin NoBuffering
    hSetBuffering stdout (BlockBuffering Nothing)
    -- 不推 kitty 键盘协议：mintty / xterm 不认，Shift+Enter 只能按普通 Enter 处理。
    hPutStr stdout "\ESC[?1049h\ESC[?25l\ESC[2J\ESC[H"
    hFlush stdout
    act
  case r0 of
    Right r -> do
      hPutStr stdout "\ESC[0m\ESC[?25h\ESC[?1049l"
      hFlush stdout
      restore
      pure r
    Left (e :: SomeException) -> do
      void (try (hPutStr stdout "\ESC[0m\ESC[?25h\ESC[?1049l" >> hFlush stdout) :: IO (Either SomeException ()))
      restore
      ioError (userError ("TUI 异常: " ++ show e))

-- | 有真控制台走 kernel32，否则走 VT 回退。
withTerminal :: IO a -> IO a
withTerminal act = do
  console <- consoleAvailable
  if console then withConsoleTerminal act else withVtTerminal act

-- | 阻塞读取一个按键：读 KEY_EVENT 记录，跳过 keyup / 鼠标 / 尺寸事件。
--
--   INPUT_RECORD（32 位对齐）布局：
--   0 EventType(WORD) | 4 bKeyDown(BOOL) | 8 wRepeatCount | 10 wVirtualKeyCode
--   12 wVirtualScanCode | 14 UnicodeChar(WCHAR) | 16 dwControlKeyState(DWORD)
readConsoleKey :: IO Key
readConsoleKey = do
  hIn <- c_GetStdHandle stdInNo
  allocaBytes 32 $ \rec -> alloca $ \pn -> loop hIn rec pn
  where
    loop hIn rec pn = do
      ok <- c_ReadConsoleInputW hIn rec 1 pn
      when (ok == 0) $
        ioError (userError "TUI: ReadConsoleInputW 失败（需要交互式控制台）")
      n <- peek pn
      if n /= 1
        then loop hIn rec pn
        else do
          et <- peekByteOff rec 0 :: IO Word16
          down <- peekByteOff rec 4 :: IO Word32
          if et /= 1 || down == 0
            then loop hIn rec pn
            else decodeRecord rec

-- | 取走当前队列里已经排队的按键；没有就立刻返回 Nothing。
--   一次把队列里的事件全部读出（最多 32 条），只返回第一条 keydown，
--   顺手丢掉 keyup，避免它们留在队列里干扰下一次等待。
readPendingKey :: Ptr () -> IO (Maybe Key)
readPendingKey hIn = alloca $ \pCount -> do
  ok <- c_GetNumberOfConsoleInputEvents hIn pCount
  if ok == 0
    then pure Nothing
    else do
      n <- peek pCount
      if n == 0
        then pure Nothing
        else do
          let cnt = fromIntegral (min n 32) :: Int
          allocaBytes (cnt * 20) $ \base -> alloca $ \pGot -> do
            ok2 <- c_ReadConsoleInputW hIn base (fromIntegral cnt) pGot
            if ok2 == 0
              then pure Nothing
              else do
                got <- peek pGot
                let scan i
                      | i >= fromIntegral got = pure Nothing
                      | otherwise = do
                          let rec = base `plusPtr` (i * 20)
                          et <- peekByteOff rec 0 :: IO Word16
                          down <- peekByteOff rec 4 :: IO Word32
                          if et == 1 && down /= 0 then Just <$> decodeRecord rec else scan (i + 1)
                scan 0

-- | 最多等 @ms@ 毫秒取一个按键；超时返回 Nothing（用于轮询窗口尺寸）。
--
--   不用 @hWaitForInput@：它走 GHC 的 Handle 层，和这里的 ReadConsoleInputW
--   共用同一个控制台输入队列时，第一个键可能被 Handle 读走。
waitConsoleKeyEvent :: Int -> IO (Maybe Key)
waitConsoleKeyEvent ms = go 0
  where
    go waited = do
      hIn <- c_GetStdHandle stdInNo
      mk <- readPendingKey hIn
      case mk of
        Just k -> pure (Just k)
        Nothing
          | waited >= ms -> pure Nothing
          | otherwise -> threadDelay 15000 >> go (waited + 15)

decodeRecord :: Ptr () -> IO Key
decodeRecord rec = do
  vk <- peekByteOff rec 10 :: IO Word16
  ch <- peekByteOff rec 14 :: IO Word16
  st <- peekByteOff rec 16 :: IO Word32
  let shift = st .&. 0x0010 /= 0
      alt = st .&. 0x0003 /= 0
      ctrl = st .&. 0x000C /= 0
  pure $ case vk of
    0x0D -> if shift then KShiftEnter else if ctrl then KCtrlEnter else KEnter
    0x09 -> if shift then KBackTab else KTab
    0x1B -> KEsc
    0x08 -> if ctrl then KCtrl 'h' else KBackspace
    0x2E -> KDelete
    0x2D -> KInsert
    0x24 -> KHome
    0x23 -> KEnd
    0x21 -> KPageUp
    0x22 -> KPageDown
    0x26 -> if alt then KAltUp else if shift then KShiftUp else KUp
    0x28 -> if alt then KAltDown else if shift then KShiftDown else KDown
    0x25 -> KLeft
    0x27 -> KRight
    n | n >= 0x70 && n <= 0x87 -> KFun (fromIntegral (n - 0x6F))
    _ -> charKeyOrVk ch vk shift ctrl alt

-- | UnicodeChar 为空时（部分控制台会给 0）退回用虚拟键码，A–Z / 0–9 的
--   虚拟键码正好等于 ASCII 大写字母与数字。
charKeyOrVk :: Word16 -> Word16 -> Bool -> Bool -> Bool -> Key
charKeyOrVk 0 vk shift ctrl alt
  -- 部分控制台把 Ctrl+X 这类组合键直接给成 0x01–0x1A 的虚拟键码
  | vk >= 0x01 && vk <= 0x1A = KCtrl (chr (fromIntegral vk + 96))
  | vk >= 0x41 && vk <= 0x5A =
      let upper = chr (fromIntegral vk)
          c = toLower upper
       in if ctrl then KCtrl c else if alt then KAlt c else KChar (if shift then upper else c)
  | vk >= 0x30 && vk <= 0x39 = KChar (chr (fromIntegral vk))
  | otherwise = KUnknown
charKeyOrVk ch _ _ ctrl alt = charKey ch ctrl alt

charKey :: Word16 -> Bool -> Bool -> Key
charKey 0 _ _ = KUnknown
charKey w ctrl alt =
  let c = chr (fromIntegral w)
   in if ord c < 32
        then case c of
          '\r' -> KEnter
          '\t' -> KTab
          '\b' -> KBackspace
          '\ESC' -> KEsc
          _ | ord c >= 1 && ord c <= 26 -> KCtrl (chr (ord c + 96))
            | otherwise -> KUnknown
        else
          if ctrl
            then KCtrl (toLower c)
            else
              if alt
                then KAlt (toLower c)
                else KChar c

-- ---------------------------------------------------------------------------
-- Windows 的 VT 回退：stdin 不是控制台时（mintty / MSYS2 / Cygwin pty、管道）
-- ---------------------------------------------------------------------------

-- | 阻塞读一个 VT 按键。与 POSIX 的 readKey 同源，但独立命名，避免 CPP 分支冲突。
readVtKey :: IO Key
readVtKey = do
  c <- hGetChar stdin
  case c of
    '\ESC' -> do
      more <- hReady stdin
      if not more
        then pure KEsc
        else do
          c2 <- hGetChar stdin
          case c2 of
            '[' -> readVtCsi
            'O' -> readVtSs3
            _ -> pure (KAlt (normVt c2))
    '\r' -> pure KEnter
    '\n' -> pure KEnter
    '\t' -> pure KTab
    '\DEL' -> pure KBackspace
    _
      | ord c < 32 && ord c <= 26 -> pure (KCtrl (chr (ord c + 96)))
      | ord c < 32 -> pure (KCtrl (chr (ord c + 64)))
      | otherwise -> pure (KChar c)
  where
    normVt ch = if ord ch >= 65 && ord ch <= 90 then chr (ord ch + 32) else ch

readVtCsi :: IO Key
readVtCsi = go []
  where
    go acc = do
      c <- hGetChar stdin
      if ord c >= 0x40 && ord c <= 0x7E
        then pure (decodeCsiVt (reverse acc) c)
        else go (c : acc)

readVtSs3 :: IO Key
readVtSs3 = do
  c <- hGetChar stdin
  pure $ case c of
    'P' -> KFun 1
    'Q' -> KFun 2
    'R' -> KFun 3
    'S' -> KFun 4
    'A' -> KUp
    'B' -> KDown
    'C' -> KRight
    'D' -> KLeft
    'H' -> KHome
    'F' -> KEnd
    _ -> KUnknown

splitParamsVt :: String -> [Int]
splitParamsVt s = case break (== ';') s of
  (a, []) -> reads' a
  (a, _ : rest) -> reads' a ++ splitParamsVt rest
  where
    reads' x = case reads x :: [(Int, String)] of
      [(n, "")] -> [n]
      _ -> []

decodeCsiVt :: String -> Char -> Key
decodeCsiVt params final =
  let ps = splitParamsVt (takeWhile (/= '<') params)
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
        '~' -> case ps of
          -- xterm modifyOtherKeys：CSI 27 ; mod ; code ~
          (27 : m : code : _) -> decodeCsiUVt code ((m - 1) .&. 1 /= 0) ((m - 1) .&. 4 /= 0) ((m - 1) .&. 2 /= 0)
          _ -> case p1 of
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
        -- kitty / xterm 对无法用旧编码表达的键发送 CSI u（如 Shift+Enter = CSI 13;2u）
        'u' -> decodeCsiUVt p1 shifted ctrlm altm
        _ -> KUnknown

decodeCsiUVt :: Int -> Bool -> Bool -> Bool -> Key
decodeCsiUVt code shifted ctrlm altm = case code of
  13 -> if shifted then KShiftEnter else if ctrlm then KCtrlEnter else KEnter
  9 -> if shifted then KBackTab else KTab
  27 -> KEsc
  127 -> KBackspace
  32 -> KChar ' '
  _
    | code >= 65 && code <= 90 ->
        if ctrlm then KCtrl (chr (code + 32))
        else if altm then KAlt (chr (code + 32))
        else KChar (if shifted then chr code else chr (code + 32))
    | code >= 97 && code <= 122 ->
        if ctrlm then KCtrl (chr code)
        else if altm then KAlt (chr code)
        else if shifted then KChar (chr (code - 32))
        else KChar (chr code)
    | code >= 32 && code <= 0x10FFFF -> KChar (chr code)
    | otherwise -> KUnknown

-- | 最多等 @ms@ 毫秒取一个 VT 按键；超时返回 Nothing。
waitVtKeyEvent :: Int -> IO (Maybe Key)
waitVtKeyEvent ms = do
  rdy <- hWaitForInput stdin ms
  if rdy then Just <$> readVtKey else pure Nothing

-- | 按终端能力选择控制台事件或 VT 转义序列。
readKey :: IO Key
readKey = do
  console <- consoleAvailable
  if console then readConsoleKey else readVtKey

waitKeyEvent :: Int -> IO (Maybe Key)
waitKeyEvent ms = do
  console <- consoleAvailable
  if console then waitConsoleKeyEvent ms else waitVtKeyEvent ms

#else

-- ---------------------------------------------------------------------------
-- POSIX（Linux / macOS / BSD）
-- ---------------------------------------------------------------------------

-- TIOCGWINSZ 的数值按平台分两派：
--   * BSD 系（macOS/iOS/FreeBSD/OpenBSD/NetBSD）：_IOR('t', 104, struct winsize) = 0x40087468
--   * Linux：0x5413
-- 注意 GHC 的 CPP 只定义 <os>_HOST_OS 形式的宏（如 darwin_HOST_OS），
-- 短名 darwin/linux 并不存在——旧写法 #ifdef darwin 永远不成立，
-- macOS 上会拿 Linux 常量去 ioctl，查询失败退回 80x24，resize 永远检测不到。
#if defined(darwin) || defined(darwin_HOST_OS) || defined(ios_HOST_OS) || defined(freebsd_HOST_OS) || defined(openbsd_HOST_OS) || defined(netbsd_HOST_OS)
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

-- ioctl 是 C 可变参数函数；Apple arm64 的可变参数调用约定与固定参数不同，
-- 直接 ccall FFI 调用会让 ioctl 拿到垃圾参数而失败（x86_64 上两种约定重合所以
-- 看不出问题）。用 capi 让 C 编译器生成真正的 C 调用点，可变参数 ABI 由
-- 编译器正确处理；请求常量数值见上方 tioCGWINSZ。
foreign import capi unsafe "sys/ioctl.h ioctl" c_ioctl
  :: CInt -> CULong -> Ptr () -> IO CInt

fdOf :: Fd -> CInt
fdOf (Fd n) = n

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

-- | 最多等 @ms@ 毫秒取一个按键；超时返回 Nothing（用于轮询窗口尺寸）。
waitKeyEvent :: Int -> IO (Maybe Key)
waitKeyEvent ms = do
  rdy <- hWaitForInput stdin ms
  if rdy then Just <$> readKey else pure Nothing

#endif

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
