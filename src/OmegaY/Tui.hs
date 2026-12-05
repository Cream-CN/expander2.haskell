{-# LANGUAGE ScopedTypeVariables #-}

-- | TUI 模式：用 Haskell 还原 ne-rewritten（Notation Explorer Rewritten）的界面与纯键盘操作。
--
-- 页面自上而下对应 ne-rewritten 的 App.vue：
--
--   1. 标题栏（主色条）
--   2. 记号导航：分组行 + 当前分组的记号行（对应 NotationNav 的 grouped 模式）
--   3. 设置栏：记号 / 项数 / 基本列 / 参数 / 层级（对应 SettingsBar）
--   4. 表达式输入行（对应展开树的根输入框）
--   5. 说明行（记号标签，对应 description-line）
--   6. 展开树：│ ├ └ 树线、▼/▸ 折叠图标、n: 基本列标号（对应 NotationTree / NotationTreeItem）
--   7. 状态栏：按焦点区域显示快捷键提示；消息 / 查找提示也在这里
--
-- 子节点生成规则（对齐 ne-rewritten 的基本列语义）：节点的第 k 个子节点 =
--   'neExpand' 记号 表达式 k 参数，即基本列 fs(expr, k)（Haskell 侧项数从 1 起）。
--
-- 快捷键映射（kitty，纯键盘）：Ctrl+X 退出 TUI；Tab/Shift+Tab 切换区域；
--   Enter 单次展开（项数 N），Shift+Enter 一层展开；←→/Space/Ctrl+H 折叠；
--   ↑↓ 移动，Shift+↑↓ 跳过子项；Ctrl+N/E/T 跳到导航/表达式/树；/ 查找记号；
--   Ctrl+K 快捷键面板；Ctrl+R 重置；Ctrl+S 导出；Ctrl+G 切换配色。
module OmegaY.Tui
  ( runTui
  , defaultExprFor -- 供自检脚本使用：每个记号的默认表达式
  , defaultMayDiverge -- 该记号的默认表达式按设计发散，自检时应跳过求值
  ) where

import Control.Exception (SomeException, evaluate, try)
import Control.Monad (forM)
import Data.IORef (newIORef, readIORef, writeIORef)
import Data.Char (ord, toLower)
import Data.List (findIndex, intercalate, isInfixOf, isPrefixOf, isSuffixOf)
import Data.Maybe (fromMaybe, isJust, listToMaybe)
import System.IO

import OmegaY.Ne.NotationTable
import OmegaY.Tui.Term

-- ===== 颜色与样式 =====

-- | 0xRRGGBB。取自 ne-rewritten App.vue 的 CSS 变量。
type Color = Int

rgb :: Int -> Int -> Int -> Color
rgb r g b = r * 65536 + g * 256 + b

data Theme = Theme
  { thBg :: Color
  , thFg :: Color
  , thSecondary :: Color
  , thPrimary :: Color
  , thPrimaryBg :: Color
  , thCategory :: Color
  , thCategoryBg :: Color
  , thAccent :: Color
  , thAccentBg :: Color
  , thDanger :: Color
  , thSuccess :: Color
  , thBorder :: Color
  , thBorderLight :: Color -- #ddd，树线
  , thPrimaryActive :: Color -- #60a，当前记号底
  , thTreeHover :: Color
  , thSelected :: Color
  , thMuted :: Color
  }

-- | 默认（浅色）配色：--color-* 变量的原值。
lightTheme :: Theme
lightTheme =
  Theme
    { thBg = rgb 255 255 255
    , thFg = rgb 0 0 0
    , thSecondary = rgb 0x88 0x88 0x88
    , thPrimary = rgb 0x99 0x00 0xFF -- #90f
    , thPrimaryBg = rgb 0xDD 0xAA 0xFF -- #daf
    , thCategory = rgb 0xFF 0x99 0x00 -- #f90
    , thCategoryBg = rgb 0xFF 0xEE 0xBB -- #feb
    , thAccent = rgb 0x00 0x66 0xCC -- #06c
    , thAccentBg = rgb 0xCC 0xDD 0xFF -- #cdf
    , thDanger = rgb 0xCC 0x00 0x00 -- #c00
    , thSuccess = rgb 0x00 0x88 0x00 -- #080
    , thBorder = rgb 0xCC 0xCC 0xCC -- #ccc
    , thBorderLight = rgb 0xDD 0xDD 0xDD -- #ddd
    , thPrimaryActive = rgb 0x66 0x00 0xAA -- #60a
    , thTreeHover = rgb 0xCC 0xFF 0xFF -- #cff
    , thSelected = rgb 0xCC 0xFF 0xCC -- #cfc
    , thMuted = rgb 0x99 0x99 0x99 -- #999
    }

-- | 暗色配色（对应「切换配色」里的暗色）。
darkTheme :: Theme
darkTheme =
  Theme
    { thBg = rgb 0x1E 0x1E 0x1E
    , thFg = rgb 0xDD 0xDD 0xDD
    , thSecondary = rgb 0xAA 0xAA 0xAA
    , thPrimary = rgb 0xC0 0x88 0xFF
    , thPrimaryBg = rgb 0x3A 0x2A 0x55
    , thCategory = rgb 0xFF 0xAA 0x44
    , thCategoryBg = rgb 0x4A 0x3A 0x1A
    , thAccent = rgb 0x66 0xAA 0xFF
    , thAccentBg = rgb 0x1A 0x2A 0x44
    , thDanger = rgb 0xFF 0x66 0x66
    , thSuccess = rgb 0x66 0xDD 0x66
    , thBorder = rgb 0x55 0x55 0x55
    , thBorderLight = rgb 0x4A 0x4A 0x4A
    , thPrimaryActive = rgb 0x5A 0x2A 0x8A
    , thTreeHover = rgb 0x1A 0x3A 0x3A
    , thSelected = rgb 0x2A 0x4A 0x2A
    , thMuted = rgb 0x77 0x77 0x77
    }

data Style = Style
  { sFg :: Maybe Color
  , sBg :: Maybe Color
  , sBold :: Bool
  }

data Seg = Seg Style String

type Row = (Style, [Seg])

sgr :: Style -> String
sgr (Style fg bg bold) =
  "\ESC[0m"
    ++ maybe "" (\c -> "\ESC[38;2;" ++ colorParams c ++ "m") fg
    ++ maybe "" (\c -> "\ESC[48;2;" ++ colorParams c ++ "m") bg
    ++ (if bold then "\ESC[1m" else "")
  where
    colorParams c = show (c `div` 65536) ++ ";" ++ show ((c `div` 256) `mod` 256) ++ ";" ++ show (c `mod` 256)

onBg :: Color -> Style
onBg bg = Style Nothing (Just bg) False

textOn :: Color -> Color -> Style
textOn fg bg = Style (Just fg) (Just bg) False

boldOn :: Color -> Color -> Style
boldOn fg bg = Style (Just fg) (Just bg) True

-- | 渲染一行：超宽截断、右侧按 base 样式补齐。
renderRow :: Int -> Row -> String
renderRow w (base, segs) = go w segs
  where
    go 0 _ = ""
    go remW [] = sgr base ++ replicate remW ' ' ++ "\ESC[0m"
    go remW (Seg st s : rest) =
      let s' = fitDisplay remW s
          rem' = remW - displayWidth s'
       in sgr st ++ s' ++ go rem' rest

-- ===== 数据模型 =====

data Tree = Tree
  { tExpr :: String
  , tKids :: [Tree]
  , tFold :: Bool
  , tK :: Int -- 产生本节点的基本列项序号（根为 0）；部分失败后位置≠序号，标号要用它
  , tIndex :: Int -- 本节点下次续展开的起始序号；失败项也占号，避免重复展开同一项
  }
  deriving (Show, Eq)

-- | 从根到节点的子索引路径；根为 @[]@。
type Path = [Int]

data Focus = FNav | FSettings | FExpr | FTree
  deriving (Eq, Show, Enum, Bounded)

data Field = FnN | FnParam | FnTier
  deriving (Eq, Show, Enum, Bounded)

-- | 可见树行（先根遍历，跳过折叠节点的子树）。
data VRow = VRow
  { rPath :: Path
  , rDepth :: Int
  , rAnc :: [Bool] -- 各层祖先（含自身）是否还有下一个兄弟
  , rNode :: Tree
  }

data St = St
  { stGroups :: [(String, [NeNotation])]
  , stGroupIx :: Int
  , stNotIx :: Int
  , stNotation :: NeNotation
  , stFocus :: Focus
  , stField :: Field
  , stExpr :: String
  , stCursor :: Int
  , stTree :: Tree
  , stSel :: Path
  , stN :: Int
  , stParam :: Int
  , stTier :: Int
  , stScroll :: Int
  , stMsg :: Maybe (Bool, String) -- (是否错误, 文本)
  , stHelp :: Bool
  , stFind :: Maybe String
  , stDark :: Bool
  , stDescShow :: Bool -- 说明行展开/收起（对应「显示说明 / 隐藏说明」）
  , stDebug :: Bool -- Ctrl+D 调试面板
  }

-- ===== 入口 =====

-- | 进入 TUI；Ctrl+X 返回。
runTui :: IO ()
runTui = withTerminal $ do
  st0 <- initialState
  loop st0
  where
    loop st = do
      sz <- terminalSize
      st' <- draw st
      ek <- waitKey sz
      case ek of
        Nothing -> loop st' -- 窗口尺寸变了：不等按键，直接重绘
        Just k -> do
          m <- handleKey st' k
          case m of
            Nothing -> pure ()
            Just s -> loop s
    -- 每 150ms 醒一次：有键读键；没键就比对窗口尺寸，变了就返回 Nothing 触发重绘。
    waitKey sz = do
      mk <- waitKeyEvent 150
      case mk of
        Just k -> pure (Just k)
        Nothing -> do
          sz' <- terminalSize
          if sz' /= sz then pure Nothing else waitKey sz

initialState :: IO St
initialState = do
  let groups = neGroups
      pos = listToMaybe [(gi, ni) | (gi, (_, ns)) <- zip [0 ..] groups, (ni, n) <- zip [0 ..] ns, neId n == "bms-v1"]
      (gi, ni) = fromMaybe (0, 0) pos
  pure (mkSt groups gi ni)

mkSt :: [(String, [NeNotation])] -> Int -> Int -> St
mkSt groups gi ni =
  let n = fromMaybe (error "neGroups 为空") (atIdx gi groups >>= \(c, ns) -> atIdx ni ns >>= \x -> pure x)
      e = defaultExprFor n
   in St
        { stGroups = groups
        , stGroupIx = gi
        , stNotIx = ni
        , stNotation = n
        , stFocus = FNav
        , stField = FnN
        , stExpr = e
        , stCursor = length e
        , stTree = Tree e [] False 0 0
        , stSel = []
        , stN = 3
        , stParam = defaultParamOf n
        , stTier = 0
        , stScroll = 0
        , stMsg = Nothing
        , stHelp = False
        , stFind = Nothing
        , stDark = False
        , stDescShow = True
        , stDebug = False
        }

-- | 切换记号：表达式、树、参数回到默认值，保留项数/配色/面板状态。
selectNot :: St -> Int -> Int -> St
selectNot st gi ni =
  let n = fromMaybe (error "记号索引越界") (atIdx gi (stGroups st) >>= \(_, ns) -> atIdx ni ns)
      e = defaultExprFor n
   in st
        { stGroupIx = gi
        , stNotIx = ni
        , stNotation = n
        , stExpr = e
        , stCursor = length e
        , stTree = Tree e [] False 0 0
        , stSel = []
        , stParam = defaultParamOf n
        , stField = FnN
        , stScroll = 0
        , stMsg = Just (False, "已选择记号 " ++ neName n ++ "（" ++ neId n ++ "）")
        }

atIdx :: Int -> [a] -> Maybe a
atIdx i xs = listToMaybe (drop i xs)

defaultParamOf :: NeNotation -> Int
defaultParamOf n = case neParam n of
  Just (_, _, d, _) -> d
  Nothing -> 0

-- | 各记号的默认（初始）表达式，取自仓库 test/corpus 各家族语料的首批合法样例。
-- | 默认表达式＝「针对具体 id 的实测覆盖」优先，其次「分组惯用形状」。
--   **不做运行时试算**：早先的实现会把候选逐个展开验证，遇到重记号会卡住界面。
defaultExprFor :: NeNotation -> String
defaultExprFor n = fromMaybe groupDef (overrideExpr n)
  where
    groupDef = fromMaybe "(0,0)(1,1)" (listToMaybe (groupCandidates (neGroup n)))

-- | 默认表达式按设计就会发散的记号。它们保留为终止性/求值行为的测试样例，
--   但自动自检不能真的去求值，否则纯计算无法被 timeout 打断。
defaultMayDiverge :: NeNotation -> Bool
defaultMayDiverge n = neId n `elem` ["pcf-omega-mn"]

-- | 各分组惯用的表达式形状（按展开成功率排序）。
groupCandidates :: String -> [String]
groupCandidates g = case g of
  "Basic" -> ["0,1,2", "1,2,3", "0"]
  "BMS" -> ["(0,0)(1,1)", "(0,0)", "(0)(1)"]
  "MRSS" -> ["1,1", "1,2", "0,1"]
  "BM-like" -> ["(1)(2)", "(0)(1)", "(1)"]
  "GMS" -> ["(0)(0,0)(1,0)", "(0)", "(0)(1)"]
  "Tree" -> ["()(1,1)", "()", "(1,1)"]
  "1ynss" -> ["(1)(2)", "(1)", "(0)(1)"]
  "DEN" -> ["(1,0)1;0", "1;0", "1"]
  "Ton" -> ["00C", "0C", "C"]
  "MN" -> ["()(,1)", "(,1)", "()"]
  "UPMN" -> ["(1)(2)", "(1)", "(0)(1)"]
  "DBMS" -> ["(1^1)(2^1)", "(1^1)", "(0)"]
  "AW2MN" -> ["(1)(2)", "(0)(1)", "(0)"]
  "Y-seq" -> ["1,1", "1,2", "1"]
  "XY" -> ["1,1", "1", "1,2"]
  "11242" -> ["[][(1,0,1)]", "[]", "[(1,0,1)]"]
  _ -> ["(0,1)", "()", "(0)", "0,1"]

overrideExpr :: NeNotation -> Maybe String
overrideExpr n
  | Just v <- lookup i exactIds = Just v
  | i == "pcf-omega-mn" = Just "(1:1)"
  | i == "ipd" = Just "A1[2]"
  | Just v <- listToMaybe [v | (p, v) <- overrides, p `isPrefixOf` i] = Just v
  | "mn" `isSuffixOf` i = Just "(,1)"
  | otherwise = Nothing
  where
    i = neId n
    -- 实测校正过的具体 id（优先于按前缀的猜测）
    exactIds :: [(String, String)]
    exactIds =
      [ ("blp", "(1,0)1")
      , ("iblp", "(1,0)1")
      , ("up2dbms-v2", "(1)(2)")
      -- FOS：这些读法的“冲突样例”本身按设计就不合法（docs/FOS/OPEN.md 1.5.3），
      -- 默认表达式改用同语料里合法、且能正常展开的样例，避免 UI 一进去就报错。
      , ("pv812-one-struct", "(1,(1,2))")
      , ("pv812-root-direct", "(1,(1,2))")
      , ("pv812-pad-off", "(0,1,2,2)")
      , ("pv-ppmpn-0209", "(((1,0,1,1),(1,0,2,1)),((2,0,1,5),(1,0,1,1)))")
      , ("pv-ppmpn-0312", "(((1,0,1,1),(1,0,2,1)),((2,0,1,5),(1,0,1,1)))")
      , ("pv-ppmpn-col0", "(((1,0,1,1),(1,0,2,1)),((2,0,1,5),(1,0,1,1)))")
      , ("pv-ppmpn-leg-max", "(((1,0,1,1),(1,0,2,1)),((2,0,1,5),(1,0,1,1)))")
      -- Mn 的列条目必须写成 序号:序数；(,1) 是旧的分组猜测，解析器不接受。
      , ("e0mn", "(1:1)")
      , ("strong-e0mn", "(1:1)")
      -- MnUp2 系（up2dbms / s*dbms / ts*dbms）用 (1)(2) 这种列文本，
      -- 不能直接喂 BMS 的 (1^1)(2^1)。
      , ("up2dbms-v1", "(1)(2)")
      , ("up2dbms-v1b-plus", "(1)(2)")
      , ("up2dbms-v1c", "(1)(2)")
      , ("s2dbms", "(1)(2)")
      , ("s-omega-dbms", "(1^(1,1))")
      , ("s-omega-dbms-v2", "(1^(1))")
      , ("s-omega-dbms-v3", "(1^(1@1))")
      , ("s-omega-p1-dbms", "(1^(1@w))")
      , ("s-omega2-dbms", "(1^(1@w))")
      , ("s-omega-square-dbms", "(1^(1@w))")
      , ("ts-2-dbms", "(0)(0)")
      , ("ts-omega-dbms", "(1^(1@w))")
      -- 11242 的文本型列列表
      , ("srd", "[0][][0]")
      , ("rpd", "A2[2][0]")
      , ("ard", "[][(0,0,0),(0,0,0)][(0,1,1)][]")
      ]
    overrides :: [(String, String)]
    overrides =
      [ ("empty", "1,2")
      , ("prss", "0,0,1,1")
      , ("pps", "0,0,1,1")
      , ("wpps4", "0,0,1,1")
      , ("tpps4", "0,0,1,1")
      , ("ewpps4", "0,0,1,1")
      , ("spps4", "0,0,1,1")
      , ("2-pps4", "0,0,1,1")
      , ("omega-y", "1,2")
      , ("mrss121", "1,1,2")
      , ("epsilon-y", "1,2")
      , ("g-y", "1,1")
      , ("xy-", "1,1")
      , ("bms", "(0,0)(1,1)")
      , ("upms", "(1)(2)")
      , ("bsm", "(1)(2)")
      , ("bhm", "(1)(2)")
      , ("1-bm-bhm", "(1)(2)")
      , ("2-bm-bhm", "(1)(2)")
      , ("3-bm-bhm", "(1)(2)")
      , ("cms", "(1)(2)")
      , ("dsm", "(1)(2)")
      , ("blm", "(1)(2)")
      , ("wmm", "(1)(2)")
      , ("gms", "(0)(0,0)(1,0)")
      , ("lpms", "(0,0)(1,0)")
      , ("lptss", "(0,0)(1,0)")
      , ("tbm", "()(1,1)")
      , ("tupms", "()(1,1)")
      , ("btbm", "()(1,1)")
      , ("bbm", "()(1,1)")
      , ("-1y-(n+1)ss", "(1)(2)")
      , ("t--1y-(n+1)ss", "(1)(2)")
      , ("bt1ynss", "(1)(2)")
      , ("bt2ynss", "(1)(2)")
      , ("bt3ynss", "(1)(2)")
      , ("btlynss", "(1)(2)")
      , ("abs-bm1ynss", "(1)(2)")
      , ("rel-bm1ynss", "(1)(2)")
      , ("den1", "(1,0)1;0")
      , ("ton-", "00C")
      , ("up1mn", "(1)(2)")
      , ("up2mn", "(1)(2)")
      , ("dbms", "(1^1)(2^1)")
      , ("a-omega2-mn", "()(,1)")
      , ("weak-a-omega2-mn", "()(,1)")
      , ("srd", "[][(1,0,1)]")
      , ("rpd", "[][(1,0,1)]")
      , ("ard", "[][(1,0,1)]")
      , ("fos-ordseq", "(0,1)")
      , ("bfos-l1", "(0,1)")
      , ("fos812-l1", "(0,1)")
      , ("pv812-ps-strict", "(1,(1,2))")
      , ("pv812-ps-loose", "(1,(1,2))")
      , ("pv812-one-struct", "(1,(1,(1)))")
      , ("pv812-one-value", "(1,(1,(1)))")
      , ("pv812-root-direct", "(1,(1,2),(1,2,2))")
      , ("pv812-root-proj", "(1,(1,2),(1,2,2))")
      , ("pv812-pad-off", "(1,2)")
      , ("pv812-pad-on", "(1,2)")
      ]

-- ===== 树操作 =====

leafK :: Int -> String -> Tree
leafK k e = Tree e [] False k 0

visibleRows :: Tree -> [VRow]
visibleRows root = VRow [] 0 [] root : go [] [] 0 (tKids root)
  where
    go ppath panc d kids =
      let n = length kids
       in concat
            [ let isLast = j == n - 1
                  anc = panc ++ [not isLast]
                  r = VRow (ppath ++ [j]) (d + 1) anc k
               in r : if tFold k then [] else go (ppath ++ [j]) anc (d + 1) (tKids k)
            | (j, k) <- zip [0 ..] kids
            ]

countDesc :: [Tree] -> Int
countDesc = sum . map (\k -> 1 + countDesc (tKids k))

lookupPath :: Path -> Tree -> Maybe Tree
lookupPath [] t = Just t
lookupPath (i : is) t = case atIdx i (tKids t) of
  Nothing -> Nothing
  Just c -> lookupPath is c

replacePath :: Path -> (Tree -> Tree) -> Tree -> Tree
replacePath [] f t = f t
replacePath (i : is) f t =
  t {tKids = [if j == i then replacePath is f c else c | (j, c) <- zip [0 ..] (tKids t)]}

-- | 给节点追加 @m@ 个子节点（第 k 个子节点 = fs(expr, k)）。
-- | 去掉输出末尾的「(尚在重构中)」提示：它只是告警，不是序列的一部分，
--   不剥掉的话，继续展开这个子节点会把它当表达式解析而失败。
stripRefactorSuffix :: String -> String
stripRefactorSuffix x0 =
  let x1
        | "（尚在重构中）" `isSuffixOf` x0 = take (length x0 - 7) x0
        | "(尚在重构中)" `isSuffixOf` x0 = take (length x0 - 7) x0
        | otherwise = x0
   in reverse (dropWhile (== ' ') (reverse x1))

-- | 输出里出现中文（含全角标点）就说明这是解析/资源类错误文案，不是展开结果。
--   expander2 的正常输出都是 ASCII：逗号分隔整数、BM 矩阵、括号串、00C 等。
isErrorOutput :: String -> Bool
isErrorOutput = any (\c -> ord c > 0x2000) . dropSuffix
  where
    dropSuffix x
      | "（尚在重构中）" `isSuffixOf` x = dropSuffix (take (length x - 7) x)
      | "(尚在重构中)" `isSuffixOf` x = dropSuffix (take (length x - 7) x)
      | otherwise = x

-- | 展开一段基本列 [from+1 .. from+m]：逐项 try，坏项只记录不拖垮整批。
addKidsIO :: NeNotation -> Int -> Int -> Tree -> IO (Tree, [(Int, String)])
addKidsIO n param m t = do
  let from = tIndex t
  rs <- forM [from + 1 .. from + m] $ \k -> do
    let x = neExpand n (stripRefactorSuffix (tExpr t)) k param
    -- 强制求值才能在 try 里接住上游的 partial 函数异常（见 Up2V2 的 !!）
    r <- try (evaluate (length (show x) `seq` x)) :: IO (Either SomeException (Either String String))
    pure (k, r)
  let good =
        [ leafK k out
        | (k, Right (Right out)) <- rs
        , not (isErrorOutput out)
        ]
      bad = [(k, msgOf res) | (k, res) <- rs, badRes res]
      badRes (Left _) = True
      badRes (Right (Left _)) = True
      badRes (Right (Right out)) = isErrorOutput out
      badRes _ = False
      msgOf (Left e) = show e
      msgOf (Right (Left err)) = err
      msgOf (Right (Right out)) = out
      msgOf _ = ""
  pure (t {tKids = tKids t ++ good, tFold = False, tIndex = from + m}, bad)

-- | 展开层级名称（对应 ne-rewritten 的「展开层级」下拉）。
tierName :: Int -> String
tierName t = case t of
  0 -> "单次展开"
  1 -> "1 层展开"
  2 -> "2 层展开"
  _ -> "3 层展开"

-- | 展开节点。tier 0 = 追加 N 个基本列项；tier ≥ 1 = 铺完 N 项后沿「末子链」往下钻：
--   每步只给链上当前节点追加 1 项，直到展开不动；tier ≥ 2 = 链上每个新节点再套一层
--   tier-1 展开（对应 ne-rewritten「铺完兄弟链后对链上节点追加更深层」）。
--   安全阀：单条链最多 64 步、单次按键合计最多 512 项——纯计算无法被 timeout 打断，
--   必须有硬上限。链的自然终止（展开不动）不算失败，只有首批的坏项才报错。
--   返回 (新树, 首批失败列表, 是否触到上限)。
expandTreeIO :: NeNotation -> Int -> Int -> Int -> Tree -> IO (Tree, [(String, String)], Bool)
expandTreeIO n param tier cnt t = do
  b <- newIORef (512 :: Int)
  go tier cnt b t
  where
    takeB b m = do
      left <- readIORef b
      let m' = max 0 (min m left)
      writeIORef b (left - m')
      pure m'
    go d c b node = do
      m <- takeB b c
      if m <= 0
        then pure (node, [], True)
        else do
          (t1, bad) <- addKidsIO n param m node
          let bad' = [("k=" ++ show k, msg) | (k, msg) <- bad]
              k0 = length (tKids node)
              newKids = drop k0 (tKids t1)
          if d <= 0 || null newKids
            then pure (t1, bad', m < c)
            else do
              (lc, cap1) <- chainGo d b (last newKids) (64 :: Int)
              let t2 = t1 {tKids = take k0 (tKids t1) ++ init newKids ++ [lc]}
              pure (t2, bad', m < c || cap1)
    chainGo d b node steps = do
      m <- takeB b 1
      if m <= 0 || steps <= 0
        then pure (node, True)
        else do
          (t1, _) <- addKidsIO n param 1 node
          let k0 = length (tKids node)
              newKids = drop k0 (tKids t1)
          if null newKids
            then pure (t1, False)
            else do
              (lc1, cap2) <-
                if d >= 2
                  then do
                    (lc', _, c2) <- go (d - 1) 1 b (last newKids)
                    pure (lc', c2)
                  else pure (last newKids, False)
              (lc2, cap3) <- chainGo d b lc1 (steps - 1)
              let t2 = t1 {tKids = take k0 (tKids t1) ++ init newKids ++ [lc2]}
              pure (t2, cap2 || cap3)

selIndex :: St -> [VRow] -> Int
selIndex st rows = fromMaybe 0 (findIndex ((== stSel st) . rPath) rows)

-- ===== 按键处理 =====

handleKey :: St -> Key -> IO (Maybe St)
handleKey st0 k
  | k == KCtrl 'x' = pure Nothing
  | stHelp st = pure $ Just st {stHelp = False, stMsg = Nothing}
  | Just q <- stFind st = pure (handleFind st q k)
  | otherwise = case k of
      KCtrl 'x' -> pure Nothing
      KCtrl 'k' -> pure (Just st {stHelp = True})
      KCtrl 'n' -> pure (Just (setFocus FNav st))
      KCtrl 'e' -> pure (Just (setFocus FExpr st {stCursor = length (stExpr st)}))
      KCtrl 't' -> pure (Just (setFocus FTree st))
      KCtrl 'g' -> pure (Just st {stDark = not (stDark st), stMsg = Just (False, if stDark st then "已切换到浅色配色" else "已切换到暗色配色")})
      KCtrl 'y' -> pure (Just st {stDescShow = not (stDescShow st), stMsg = Just (False, if stDescShow st then "已收起说明行" else "已展开说明行")})
      KCtrl 'd' -> pure (Just st {stDebug = not (stDebug st), stMsg = Just (False, if stDebug st then "已关闭调试面板" else "已打开调试面板")})
      KCtrl 'r' -> pure (Just (resetTree st))
      KCtrl 's' -> exportTree st
      KTab -> pure (Just (cycleFocus st 1))
      KBackTab -> pure (Just (cycleFocus st (-1)))
      KChar '/' | stFocus st /= FExpr -> pure (Just st {stFind = Just ""})
      _ -> handleFocus st k
  where
    st = st0 {stMsg = Nothing}

handleFocus :: St -> Key -> IO (Maybe St)
handleFocus st k = case stFocus st of
  FNav -> pure (navKey st k)
  FSettings -> pure (settingsKey st k)
  FExpr -> pure (exprKey st k)
  FTree -> treeKey st k

cycleFocus :: St -> Int -> St
cycleFocus st d =
  let f = fromEnum (stFocus st)
      f' = toEnum ((f + d + n) `mod` n) :: Focus
      n = fromEnum (maxBound :: Focus) + 1
   in setFocus f' st

-- | 离开表达式行时把「手上改过但还没 Enter」的文本落成新树的根，
--   避免表达式行显示新文本、树却还是旧表达式算出来的旧结果。
setFocus :: Focus -> St -> St
setFocus f st =
  ( if stFocus st == FExpr && f /= FExpr && stExpr st /= tExpr (stTree st)
      then st {stTree = Tree (stExpr st) [] False 0 0, stSel = [], stScroll = 0}
      else st
  )
    { stFocus = f
    , stMsg = Nothing
    }

-- | 记号导航（对应 NotationNav）：←→ 切换分组，↑↓ 切换记号，Enter 转到表达式。
navKey :: St -> Key -> Maybe St
navKey st k = case k of
  KRight -> Just (switchGroup st 1)
  KLeft -> Just (switchGroup st (-1))
  KDown -> Just (switchNot st 1)
  KUp -> Just (switchNot st (-1))
  KEnter -> Just st {stFocus = FExpr, stCursor = length (stExpr st)}
  _ -> Just st

switchGroup :: St -> Int -> St
switchGroup st d
  | n == 0 = st
  | otherwise = selectNot st ((stGroupIx st + d) `mod` n) 0
  where
    n = length (stGroups st)

switchNot :: St -> Int -> St
switchNot st d = case atIdx (stGroupIx st) (stGroups st) of
  Just (_, ns) | not (null ns) -> selectNot st (stGroupIx st) ((stNotIx st + d) `mod` length ns)
  _ -> st

settingsFields :: St -> [Field]
settingsFields st =
  [FnN] ++ [FnParam | isJust (neParam (stNotation st))] ++ [FnTier]

nextField :: St -> Int -> Field
nextField st d =
  let fs = settingsFields st
      i = fromMaybe 0 (findIndex (== stField st) fs)
   in fs !! ((i + d + length fs) `mod` length fs)

-- | 设置栏（对应 SettingsBar）：↑↓ 调整项数 / 参数 / 层级，←→ 切换字段。
settingsKey :: St -> Key -> Maybe St
settingsKey st k = case k of
  KRight -> Just st {stField = nextField st 1}
  KLeft -> Just st {stField = nextField st (-1)}
  KUp -> Just (adjustField st 1)
  KDown -> Just (adjustField st (-1))
  KEnter -> Just st {stFocus = FExpr, stCursor = length (stExpr st)}
  _ -> Just st

adjustField :: St -> Int -> St
adjustField st d = case stField st of
  FnN -> st {stN = max 1 (min 99 (stN st + d))}
  FnParam -> case neParam (stNotation st) of
    Just (mn, mx, _, _) ->
      let p' = max mn (min mx (stParam st + d))
       in if p' == stParam st
            then st
            else
              st
                { stParam = p'
                , stTree = Tree (stExpr st) [] False 0 0
                , stSel = []
                , stScroll = 0
                , stMsg = Just (False, "参数改为 " ++ show p' ++ "，已按新参数重置展开树")
                }
    Nothing -> st
  FnTier -> st {stTier = max 0 (min 3 (stTier st + d))}

-- | 表达式输入：对应树根输入框；Enter 重建展开树。
exprKey :: St -> Key -> Maybe St
exprKey st k = case k of
  KChar c -> Just (insertChar st c)
  KBackspace ->
    Just $
      if stCursor st > 0
        then st {stExpr = delAt (stCursor st - 1) (stExpr st), stCursor = stCursor st - 1}
        else st
  KDelete -> Just $ if stCursor st < length (stExpr st) then st {stExpr = delAt (stCursor st) (stExpr st)} else st
  KLeft -> Just st {stCursor = max 0 (stCursor st - 1)}
  KRight -> Just st {stCursor = min (length (stExpr st)) (stCursor st + 1)}
  KHome -> Just st {stCursor = 0}
  KEnd -> Just st {stCursor = length (stExpr st)}
  KCtrl 'u' -> Just st {stExpr = "", stCursor = 0}
  KEnter -> Just (rebuild st)
  KUp -> Just (setFocus FSettings st)
  KDown -> Just (setFocus FTree st)
  _ -> Just st

insertChar :: St -> Char -> St
insertChar st c =
  let (a, b) = splitAt (stCursor st) (stExpr st)
   in st {stExpr = a ++ [c] ++ b, stCursor = stCursor st + 1}

delAt :: Int -> String -> String
delAt i s = take i s ++ drop (i + 1) s

rebuild :: St -> St
rebuild st =
  st
    { stTree = Tree (stExpr st) [] False 0 0
    , stSel = []
    , stScroll = 0
    , stFocus = FTree
    , stMsg = Just (False, "已重建展开树：Enter 展开子项，Shift+Enter 一层展开")
    }

resetTree :: St -> St
resetTree st =
  st
    { stTree = Tree (stExpr st) [] False 0 0
    , stSel = []
    , stScroll = 0
    , stMsg = Just (False, "已重置展开树")
    }

-- | 展开树（对应 NotationTreeItem 的 on_keydown）。
treeKey :: St -> Key -> IO (Maybe St)
treeKey st k = case k of
  KDown -> pure (moveSel st 1 False)
  KUp -> pure (moveSel st (-1) False)
  KShiftDown -> pure (moveSel st 1 True)
  KShiftUp -> pure (moveSel st (-1) True)
  KPageDown -> pure (moveSel st 10 False)
  KPageUp -> pure (moveSel st (-10) False)
  KHome -> pure (moveTo st 0)
  KEnd -> pure (moveTo st (length (visibleRows (stTree st)) - 1))
  KAltDown -> pure (jumpAnalyzed st 1)
  KAltUp -> pure (jumpAnalyzed st (-1))
  KLeft -> pure (foldOrParent st)
  KRight -> rightKey st
  KEnter -> expandSel st (stTier st)
  KShiftEnter -> expandSel st 1
  KChar ' ' -> pure (toggleFold st)
  KCtrl 'h' -> pure (toggleFold st)
  _ -> pure (Just st)

moveSel :: St -> Int -> Bool -> Maybe St
moveSel st d skip
  | d == 0 = Just st
  | otherwise = Just st {stSel = rPath (rows !! j')}
  where
    rows = visibleRows (stTree st)
    n = length rows
    ci = min (max 0 (selIndex st rows)) (n - 1)
    dcur = rDepth (rows !! ci)
    step = if d > 0 then 1 else -1
    cands = if d > 0 then [ci + 1 .. n - 1] else [ci - 1, ci - 2 .. 0]
    j' =
      if skip
        then fromMaybe (max 0 (min (n - 1) (ci + d))) (listToMaybe [j | j <- cands, rDepth (rows !! j) <= dcur])
        else max 0 (min (n - 1) (ci + d))

-- | Alt+↑/↓：跳到上/下一个「已有分析」（已展开出子节点）的节点，对应 ne-rewritten 的 Alt 跳转。
jumpAnalyzed :: St -> Int -> Maybe St
jumpAnalyzed st d = Just st {stSel = rPath (rows !! j)}
  where
    rows = visibleRows (stTree st)
    n = length rows
    ci = min (max 0 (selIndex st rows)) (n - 1)
    cands = if d > 0 then [ci + 1 .. n - 1] else [ci - 1, ci - 2 .. 0]
    j = fromMaybe ci (listToMaybe [i | i <- cands, not (null (tKids (rNode (rows !! i))))])

moveTo :: St -> Int -> Maybe St
moveTo st i = Just st {stSel = rPath (rows !! j)}
  where
    rows = visibleRows (stTree st)
    j = max 0 (min (length rows - 1) i)

foldOrParent :: St -> Maybe St
foldOrParent st = case lookupPath (stSel st) (stTree st) of
  Just t
    | not (null (tKids t)) && not (tFold t) -> toggleFold st
    | not (null (stSel st)) -> Just st {stSel = init (stSel st)}
  _ -> Just st

-- | →：已折叠则展开显示，否则继续展开子项。
rightKey :: St -> IO (Maybe St)
rightKey st = case lookupPath (stSel st) (stTree st) of
  -- 已经有子项：→ 只负责把折叠的打开，不追加新批次（追加用 Enter）
  Just t | not (null (tKids t)) -> if tFold t then pure (toggleFold st) else pure (Just st)
  _ -> expandSel st (stTier st)

toggleFold :: St -> Maybe St
toggleFold st = case lookupPath (stSel st) (stTree st) of
  -- 只折叠/展开「选中的节点本身」，因此选中路径始终有效
  Just t | not (null (tKids t)) -> Just st {stTree = replacePath (stSel st) (\x -> x {tFold = not (tFold x)}) (stTree st)}
  _ -> Just st

expandSel :: St -> Int -> IO (Maybe St)
expandSel st tier = expandAt st (stSel st) tier

expandAt :: St -> Path -> Int -> IO (Maybe St)
expandAt st path tier = case lookupPath path (stTree st) of
  Nothing -> pure (Just st {stMsg = Just (True, "内部错误：节点路径不存在")})
  Just nd -> do
    r <- try (expandTreeIO (stNotation st) (stParam st) tier (stN st) nd)
    case r of
      Left (e :: SomeException) -> pure (Just st {stMsg = Just (True, "展开异常: " ++ show e)})
      Right (nd', bads, capped) -> do
        let added = countDesc (tKids nd') - countDesc (tKids nd)
            capNote = if capped then "（已达本次展开上限）" else ""
            firstBad = case bads of
              [] -> ""
              ((tag, m) : _) -> tag ++ ": " ++ take 64 m
            msg
              | null bads = "已展开：" ++ neName (stNotation st) ++ " " ++ tExpr nd ++ " → +" ++ show added ++ " 子项" ++ capNote
              | added == 0 =
                  "无法展开：" ++ neId (stNotation st) ++ " " ++ tExpr nd ++ "（" ++ firstBad ++ "）"
              | otherwise =
                  "部分展开：" ++ neName (stNotation st) ++ " " ++ tExpr nd ++ " → +" ++ show added
                    ++ " 子项，" ++ show (length bads) ++ " 项失败（" ++ firstBad ++ "）" ++ capNote
        pure
          ( Just
              st
                { stTree = replacePath path (const nd' {tFold = False}) (stTree st)
                , stMsg = Just (not (null bads), msg)
                }
          )

-- | 查找记号（对应 SettingsBar 的「跳转到」）。
handleFind :: St -> String -> Key -> Maybe St
handleFind st q k = case k of
  KEsc -> Just st {stFind = Nothing}
  KBackspace -> Just st {stFind = Just (if null q then "" else init q)}
  KEnter -> applyFind st q
  KChar c -> Just st {stFind = Just (q ++ [c])}
  _ -> Just st

applyFind :: St -> String -> Maybe St
applyFind st q
  | null q = Just st {stFind = Nothing}
  | otherwise =
      let qs = map toLower q
          hits =
            [ (gi, ni, n)
            | (gi, (_, ns)) <- zip [0 ..] (stGroups st)
            , (ni, n) <- zip [0 ..] ns
            , qs `isInfixOf` map toLower (neId n ++ " " ++ neName n ++ " " ++ unwords (neTags n))
            ]
       in case hits of
            [] -> Just st {stFind = Nothing, stMsg = Just (True, "未找到记号: " ++ q)}
            ((gi, ni, n) : _) ->
              Just
                ( (selectNot st gi ni)
                    { stFind = Nothing
                    , stMsg = Just (False, "已跳转到 " ++ neName n ++ "（" ++ neId n ++ "）")
                    }
                )

-- | 导出当前展开树为缩进文本（对应「导出」）。
exportTree :: St -> IO (Maybe St)
exportTree st = do
  let path = "ne-tui-" ++ neId (stNotation st) ++ ".txt"
      head_ =
        [ "# expander2-hs TUI 导出"
        , "# 记号: " ++ neName (stNotation st) ++ " (" ++ neId (stNotation st) ++ ")   分组: " ++ neGroup (stNotation st)
        , "# 表达式: " ++ stExpr st ++ "   项数: " ++ show (stN st) ++ "   层级: " ++ tierName (stTier st)
            ++ (case neParam (stNotation st) of Just _ -> "   参数: " ++ show (stParam st); Nothing -> "")
        , "# 子项标号 k = 基本列项序号（fs(expr,k)，从 1 起）"
        ]
      root = if stExpr st /= tExpr (stTree st) then Tree (stExpr st) [] False 0 0 else stTree st
      body = unlines (head_ ++ go 0 root)
      go d t =
        ( replicate (d * 2) ' '
            ++ (if d > 0 then show (tK t) ++ ": " else "")
            ++ tExpr t
            ++ (if tFold t && not (null (tKids t)) then "  [折叠]" else "")
        )
          : concatMap (go (d + 1)) (tKids t)
  r <- try (writeFile path body)
  case r of
    Left (e :: SomeException) -> pure (Just st {stMsg = Just (True, "导出失败: " ++ show e)})
    Right () -> pure (Just st {stMsg = Just (False, "已导出到 " ++ path)})

-- ===== 绘制 =====

fixedRows :: Int
fixedRows = 9 -- 标题、分组、记号、分隔、设置、表达式、说明、分隔、状态

treeViewport :: Int -> Int
treeViewport h = max 1 (h - fixedRows)

topFor :: St -> Int -> Int -> Int
topFor st h rowsN =
  let vh = treeViewport h
      ci = selIndex st (visibleRows (stTree st))
      s0 = stScroll st
      s1 = if ci < s0 then ci else max s0 (ci - vh + 1)
   in max 0 (min s1 (max 0 (rowsN - vh)))

draw :: St -> IO St
draw st = do
  Size h w <- terminalSize
  let th = if stDark st then darkTheme else lightTheme
      rows = frameRows st th h w
      base = Style (Just (thFg th)) (Just (thBg th)) False
  hPutStr stdout ("\ESC[H" ++ concatMap (\r -> renderRow w r ++ "\r\n") rows ++ "\ESC[J")
  hFlush stdout
  pure st {stScroll = topFor st h (length (visibleRows (stTree st)))}

frameRows :: St -> Theme -> Int -> Int -> [Row]
frameRows st th h w
  | h < 6 =
      let base = Style (Just (thFg th)) (Just (thBg th)) False
       in [titleRow st th w, statusRow st th w] ++ replicate (max 0 (h - 2)) (base, [])
  | otherwise =
      let vh = treeViewport h
          rows = visibleRows (stTree st)
          top = topFor st h (length rows)
          shown = take vh (drop top rows)
          base = Style (Just (thFg th)) (Just (thBg th)) False
          credit = "界面参考 ne-rewritten · 记号引擎 expander2-hs"
          creditRow =
            ( base
            , [Seg (Style (Just (thMuted th)) (Just (thBg th)) False) (replicate (max 0 ((w - displayWidth credit) `div` 2)) ' ' ++ credit)]
            )
          area
            | stHelp st = helpRows th vh w
            | stDebug st = debugRows st th vh w
            | otherwise =
                let body = map (treeRow st th) shown ++ replicate (max 0 (vh - length shown)) (base, [])
                 in if vh >= 6 then init body ++ [creditRow] else body
          hline = Seg (Style (Just (thBorder th)) (Just (thBg th)) False) (replicate w '─')
       in [ titleRow st th w
          , (base, groupsRow st th w)
          , (base, notationsRow st th w)
          , (base, [hline])
          , (base, settingsRow st th)
          , (base, exprRow st th w)
          , (base, descRow st th)
          , (base, [hline])
          ]
            ++ area
            ++ [statusRow st th w]

titleRow :: St -> Theme -> Int -> Row
titleRow _ th w =
  let right = " Ctrl+X 退出 "
      left = " Notation Explorer Rewritten · TUI — expander2-hs"
      leftW = max 0 (w - displayWidth right)
      bg = thPrimaryBg th
   in ( onBg bg
      , [ Seg (boldOn (thPrimary th) bg) (padDisplay leftW (fitDisplay leftW left))
        , Seg (textOn (thSecondary th) bg) (fitDisplay w right)
        ]
      )

-- | 分组行（对应 NotationNav 的分类按钮：浅橙底；当前分组加粗并带 ▼ 打开指示）。
groupsRow :: St -> Theme -> Int -> [Seg]
groupsRow st th w =
  let hint = Seg (textOn (thSecondary th) (thBg th)) "   ←→ 切换分组"
      avail = max 12 (w - displayWidth "   ←→ 切换分组")
      items = zip [0 ..] (stGroups st)
      len = length items
      wOf (j, (g, _)) = 2 + displayWidth g + (if j == stGroupIx st then 2 else 0)
      ell = 2 -- 前置 "… " 的宽度
      fitsFrom j = sum [wOf x | x <- take (stGroupIx st - j + 1) (drop j items)] + (if j > 0 then ell else 0) <= avail
      -- 从左边丢分组，直到「当前分组在内的后缀」放得下
      start = fromMaybe (stGroupIx st) (listToMaybe [j | j <- [0 .. stGroupIx st], fitsFrom j])
      fitsTo j = sum [wOf x | x <- take (j - start + 1) (drop start items)] + (if start > 0 then ell else 0) <= avail
      lastJ = fromMaybe start (listToMaybe (reverse [j | j <- [start .. len - 1], fitsTo j]))
      shown = take (lastJ - start + 1) (drop start items)
      rest = len - lastJ - 1
   in (if start > 0 then [Seg (textOn (thMuted th) (thBg th)) "… "] else [])
        ++ concat
          [ [ Seg
                ( if j == stGroupIx st
                    then boldOn (thCategory th) (thCategoryBg th)
                    else textOn (thCategory th) (thCategoryBg th)
                )
                (" " ++ g ++ (if j == stGroupIx st then " ▼" else "") ++ " ")
            ]
          | (j, (g, _)) <- shown
          ]
        ++ (if rest > 0 then [Seg (textOn (thMuted th) (thBg th)) " …"] else [])
        ++ [hint]

-- | 记号行（对应 NotationNav 的记号按钮：浅紫底；当前记号深紫底白字）。
--   按终端宽度取窗口：保证当前记号一定在屏幕内，两侧用 … 表示还有更多。
notationsRow :: St -> Theme -> Int -> [Seg]
notationsRow st th w =
  case atIdx (stGroupIx st) (stGroups st) of
    Nothing -> [Seg (textOn (thSecondary th) (thBg th)) "（无记号）"]
    Just (g, ns) ->
      let n = length ns
          sel = stNotIx st
          pref = g ++ ": "
          prefW = displayWidth pref
          hint = Seg (textOn (thSecondary th) (thBg th)) "   ↑↓ 切换记号"
          hintW = displayWidth "   ↑↓ 切换记号"
          avail = max 8 (w - prefW - hintW)
          itemW j = 2 + displayWidth (neName (ns !! j))
          sumW a b = sum [itemW j | j <- [a .. b]]
          fitsFrom a = sumW a sel + (if a > 0 then 2 else 0) <= avail
          start = fromMaybe sel (listToMaybe [j | j <- [0 .. sel], fitsFrom j])
          fitsTo b = sumW start b + (if start > 0 then 2 else 0) + (if b < n - 1 then 2 else 0) <= avail
          lastJ = fromMaybe start (listToMaybe (reverse [j | j <- [start .. n - 1], fitsTo j]))
          shown = [(j, ns !! j) | j <- [start .. lastJ]]
       in [Seg (textOn (thSecondary th) (thBg th)) pref]
            ++ (if start > 0 then [Seg (textOn (thMuted th) (thBg th)) "… "] else [])
            ++ concat
              [ [ Seg
                    ( if j == sel
                        then boldOn (rgb 255 255 255) (thPrimaryActive th)
                        else textOn (thPrimary th) (thPrimaryBg th)
                    )
                    (" " ++ neName x ++ " ")
                ]
              | (j, x) <- shown
              ]
            ++ (if lastJ < n - 1 then [Seg (textOn (thMuted th) (thBg th)) " …"] else [])
            ++ [hint]

settingsRow :: St -> Theme -> [Seg]
settingsRow st th =
  let n = stNotation st
      focused f = stFocus st == FSettings && stField st == f
      fld f s = Seg (if focused f then boldOn (thPrimary th) (thSelected th) else textOn (thFg th) (thBg th)) s
      lab s = Seg (textOn (thSecondary th) (thBg th)) s
      mut s = Seg (textOn (thMuted th) (thBg th)) s
      prm = neParam n
      tierLabel = tierName (stTier st)
   in [ lab "记号: "
      , Seg (boldOn (thPrimary th) (thBg th)) (neName n)
      , mut (" (" ++ neId n ++ ")")
      , lab "   项数: "
      , fld FnN (show (stN st))
      , lab " 基本列: "
      , mut ("1-" ++ show (stN st))
      ]
        ++ case prm of
          Just (mn, mx, _, lbl) ->
            [ lab "   参数: "
            , fld FnParam (show (stParam st))
            , mut (" (" ++ lbl ++ " " ++ show mn ++ "-" ++ show mx ++ ")")
            ]
          Nothing -> []
        ++ [lab "   层级: ", fld FnTier tierLabel]

exprRow :: St -> Theme -> Int -> [Seg]
exprRow st th w =
  let e = stExpr st
      c = stCursor st
      (a, b) = splitAt c e
      focused = stFocus st == FExpr
      dirty = e /= tExpr (stTree st)
      reserve =
        displayWidth "表达式: "
          + (if dirty then displayWidth " *（Enter 重建）" else 0)
          + (if focused then displayWidth "   Tab 切换区域" else 0)
      availText = max 6 (w - reserve - 1)
      -- 光标在屏幕外时向右滚动，保证输入框里始终看得到光标
      curW = case b of
        (ch : _) -> max 1 (displayWidth [ch])
        [] -> 1
      off = let need = displayWidth a + curW in if need > availText then need - availText else 0
      win = takeDisplay availText (dropDisplay off e)
      posW = displayWidth (dropDisplay off a)
      wa = takeDisplay posW win
      wb = dropDisplay posW win
      cur = case wb of
        (ch : _) -> [ch]
        [] -> " "
      rest = drop 1 wb
      inputStyle = if focused then textOn (thFg th) (thAccentBg th) else textOn (thFg th) (thBg th)
      curStyle = textOn (thBg th) (thAccent th)
   in [ Seg (textOn (thSecondary th) (thBg th)) "表达式: "
      , Seg inputStyle wa
      , Seg curStyle cur
      , Seg inputStyle rest
      ]
        ++ [ Seg (textOn (thDanger th) (thBg th)) " *（Enter 重建）" | dirty
           ]
        ++ [ Seg (textOn (thMuted th) (thBg th)) "   Tab 切换区域" | focused
           ]

descRow :: St -> Theme -> [Seg]
descRow st th =
  let n = stNotation st
      tags = neTags n
   in if not (stDescShow st)
        then
          [ Seg (textOn (thSecondary th) (thBg th)) "说明: "
          , Seg (textOn (thMuted th) (thBg th)) "显示说明"
          , Seg (textOn (thMuted th) (thBg th)) "   分组: "
          , Seg (textOn (thSecondary th) (thBg th)) (neGroup n)
          , Seg (textOn (thMuted th) (thBg th)) "   Ctrl+Y 展开"
          ]
        else
          [ Seg (textOn (thSecondary th) (thBg th)) "说明: "
          , Seg (textOn (thFg th) (thBg th)) (if null tags then "（无说明）" else intercalate " · " tags)
          , Seg (textOn (thMuted th) (thBg th)) ("   分组: " ++ neGroup n)
          , Seg (textOn (thMuted th) (thBg th)) "   Ctrl+Y 收起"
          ]

treeRow :: St -> Theme -> VRow -> Row
treeRow st th r =
  let node = rNode r
      d = rDepth r
      kids = tKids node
      sel = rPath r == stSel st
      focused = stFocus st == FTree
      bg = if sel then (if focused then thSelected th else thTreeHover th) else thBg th
      base = Style (Just (thFg th)) (Just bg) False
      bars = concat [if b then "│  " else "   " | b <- init (rAnc r)]
      conn = if rLastOf r then "└─ " else "├─ "
      prefix = if d == 0 then "" else bars ++ conn
      icon
        | null kids = "  "
        | tFold node = "▶"
        | otherwise = "▼"
      hidden = if tFold node && not (null kids) then " (+" ++ show (countDesc kids) ++ ")" else ""
      pending = null kids
      idx = if d == 0 then "" else show (tK node) ++ ": "
   in ( base
      , [ Seg (Style (Just (thBorderLight th)) (Just bg) False) prefix
        , Seg (Style (Just (thSecondary th)) (Just bg) False) icon
        , Seg base " "
        ]
        ++ [Seg (Style (Just (thMuted th)) (Just bg) False) idx | d > 0]
        ++ [Seg (Style (Just (thFg th)) (Just bg) (d == 0)) (tExpr node)]
        ++ [ Seg (Style (Just (thDanger th)) (Just bg) False) (" (" ++ show (stN st) ++ ")") | pending ]
        ++ [Seg (Style (Just (thMuted th)) (Just bg) False) hidden]
      )
  where
    rLastOf v = case reverse (rAnc v) of
      (x : _) -> not x
      [] -> True

statusRow :: St -> Theme -> Int -> Row
statusRow st th w = case stFind st of
  Just q ->
    ( onBg (thAccentBg th)
    , [ Seg (textOn (thAccent th) (thAccentBg th)) "查找记号: "
      , Seg (textOn (thFg th) (thAccentBg th)) q
      , Seg (textOn (thBg th) (thAccent th)) "▏"
      , Seg (textOn (thSecondary th) (thAccentBg th)) "  Enter 跳转  Esc 取消"
      ]
    )
  Nothing -> case stMsg st of
    Just (True, m) -> (onBg (thDanger th), [Seg (textOn (rgb 255 255 255) (thDanger th)) (fitDisplay w m)])
    Just (False, m) ->
      ( onBg (thAccentBg th)
      , [ Seg (textOn (thSuccess th) (thAccentBg th)) "✓ "
        , Seg (textOn (thFg th) (thAccentBg th)) (fitDisplay w m)
        ]
      )
    Nothing ->
      ( onBg (thAccentBg th)
      , [Seg (textOn (thAccent th) (thAccentBg th)) (fitDisplay w (hintsFor st))]
      )
  where
    _unusedW = w

hintsFor :: St -> String
hintsFor st = case stFocus st of
  FNav -> "记号导航: ←→ 分组  ↑↓ 记号  Enter 表达式  / 查找  Tab 区域  Ctrl+K 快捷键  Ctrl+X 退出"
  FSettings -> "设置栏: ↑↓ 调整  ←→ 切换字段  Enter 表达式  Tab 区域  Ctrl+K 快捷键  Ctrl+X 退出"
  FExpr -> "表达式: 直接输入  Enter 重建树  Ctrl+U 清空  ↑↓ 切换区域  Tab 区域  Ctrl+X 退出"
  FTree -> "展开树: ↑↓ 移动  Shift+↑↓ 跳过子项  Enter 展开  Shift+Enter 一层  ←→/Space 折叠  Ctrl+R 重置  Ctrl+S 导出  Ctrl+X 退出"

helpRows :: Theme -> Int -> Int -> [Row]
helpRows th vh w =
  let texts =
        [ "全局"
        , "  Ctrl+X 退出 TUI          Tab / Shift+Tab 切换区域"
        , "  Ctrl+N 记号导航          Ctrl+E 表达式输入"
        , "  Ctrl+T 展开树            Ctrl+K 本面板"
        , "  Ctrl+R 重置树            Ctrl+S 导出树到文件"
        , "  Ctrl+G 切换配色          /  查找记号"
        , "  Ctrl+Y 说明行开合        Ctrl+D 调试面板"
        , "记号导航"
        , "  ←/→ 切换分组    ↑/↓ 切换记号（即时生效）    Enter 转到表达式"
        , "设置栏"
        , "  ↑/↓ 调整 项数 / 参数 / 层级（单次 / 1 / 2 / 3 层）    ←/→ 切换字段"
        , "展开树"
        , "  ↑/↓ 移动   Shift+↑/↓ 跳过子项   Alt+↑/↓ 跳到有分析的节点"
        , "  Home/End 首尾   PgUp/PgDn 翻页   Enter 按层级展开   Shift+Enter 强制一层"
        , "  ← 折叠/回父节点   → / Space / Ctrl+H 展开/折叠"
        , "表达式输入"
        , "  直接输入   Enter 重建树   Ctrl+U 清空   Home/End 光标"
        ]
      title = " 快捷键（ne-rewritten 映射） "
      bw = max 4 (min (w - 2) (max 20 (maximum (map displayWidth (title : texts)) + 4)))
      inner = bw - 4
      boxLine s = "│ " ++ padDisplay inner (fitDisplay inner s) ++ " │"
      topLine = "┌─" ++ padDisplay (bw - 4) title ++ "─┐"
      botLine = "└" ++ replicate (bw - 2) '─' ++ "┘"
      allLines = topLine : map boxLine texts ++ [botLine]
      base = Style (Just (thFg th)) (Just (thBg th)) False
      emptyRow = (base, [])
      shown = take vh allLines
      padTop = max 0 ((vh - length allLines) `div` 2)
      left = max 0 ((w - bw) `div` 2)
      toRow s = (base, [Seg base (replicate left ' ' ++ s)])
   in replicate padTop emptyRow ++ map toRow shown ++ replicate (max 0 (vh - length shown - padTop)) emptyRow

-- | Ctrl+D 调试面板（对应 ne-rewritten 的调试视图）：只读地展示当前状态。
debugRows :: St -> Theme -> Int -> Int -> [Row]
debugRows st th vh w =
  let node = fromMaybe (stTree st) (lookupPath (stSel st) (stTree st))
      depth = length (stSel st)
      n = stNotation st
      stat = "树节点 " ++ show (countDesc [stTree st]) ++ " 个 · 可见行 " ++ show (length (visibleRows (stTree st)))
      lines_ =
        [ "记号        " ++ neName n ++ "  (" ++ neId n ++ ")"
        , "分组        " ++ neGroup n
        , "标签        " ++ (if null (neTags n) then "（无）" else intercalate " · " (neTags n))
        , "参数范围    " ++ maybe "（无参数）" (\(mn, mx, df, l) -> l ++ " " ++ show mn ++ "-" ++ show mx ++ " 默认 " ++ show df) (neParam n)
        , "表达式      " ++ stExpr st
        , "项数/层级   " ++ show (stN st) ++ " 项 / " ++ tierName (stTier st)
        , "选中节点    深度 " ++ show depth ++ " · 路径 " ++ (if null (stSel st) then "根" else intercalate "." (map (show . (+ 1)) (stSel st)))
        , "选中表达式  " ++ tExpr node
        , "子项        " ++ show (length (tKids node)) ++ " 个" ++ (if null (tKids node) then "（未展开）" else "")
        , "折叠状态    " ++ (if tFold node && not (null (tKids node)) then "已折叠" else "展开")
        , stat
        , "最近消息    " ++ maybe "（无）" snd (stMsg st)
        ]
      title = " 调试（Ctrl+D 关闭） "
      bw = max 4 (min (w - 2) (max 20 (maximum (map displayWidth (title : lines_)) + 4)))
      inner = bw - 4
      boxLine x = "│ " ++ padDisplay inner (fitDisplay inner x) ++ " │"
      topLine = "┌─" ++ padDisplay (bw - 4) title ++ "─┐"
      botLine = "└" ++ replicate (bw - 2) '─' ++ "┘"
      allLines = topLine : map boxLine lines_ ++ [botLine]
      base = Style (Just (thFg th)) (Just (thBg th)) False
      emptyRow = (base, [])
      shown = take vh allLines
      left = max 0 ((w - bw) `div` 2)
      toRow x = (base, [Seg base (replicate left ' ' ++ x)])
   in map toRow shown ++ replicate (max 0 (vh - length shown)) emptyRow
