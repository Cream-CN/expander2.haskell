-- | 0-Y 序列 <-> BMS 矩阵 互译器（移植自 C++ @Header/notation/translator_0y_bms.hpp@）。
--
-- 原理（见 C++ 侧注释与 @Docs/互译器规范.md@）：
--   前向 0-Y → BMS：把 0-Y 序列作为山脉图第 0 层，逐阶求阶差序列，
--   直到最上方一层全部为 1；再按本层父项森林深度重编号；删掉最顶层，
--   把各层上下颠倒得到 BMS 矩阵。
--   反向 BMS → 0-Y：BMS 上下颠倒得到重编号矩阵，补一个全 1 顶层，
--   按"左边第一个深度恰为本层深度 - 1 的列"反推父项，逐层向下还原阶差。
--
-- 移植对齐说明：
--
--   * 序列解析对齐 @common/sequence.hpp@ 的 @parse_sequence@：逗号切分、
--     去 ASCII 空白、空 token 跳过、@std::stoi@ 前缀语义；无数字 / 超出
--     int32 范围的 token 被丢弃（对应 C++ 的 @catch (...)@）。
--   * 矩阵解析对齐 @common/Matrix.hpp@ 的 @parse_matrix@：两遍扫描，
--     行数取最外层括号内最大逗号数 + 1；负号只置标志、不参与数值
--     （C++ 侧 @(void)sign@）；无法识别的字符重置数字累积；@'['@ 之后
--     整串忽略；短列补 0。
--   * 已知偏差（唯一无法逐字节对齐处）：C++ 侧列缓冲是固定 @int cur[64]@，
--     行数落在 @[64,128)@ 时数字分支仍会写入缓冲，属于越界写（UB）；
--     本实现用无界映射保存各格，该范围内的值自然不参与落列，不会越界。
module OmegaY.Translator.ZeroYBms
  ( zeroYToBms
  , bmsToZeroY
  ) where

import Control.Monad (guard)
import Data.Char (digitToInt, isDigit)
import Data.List (intercalate)
import qualified Data.Map.Strict as Map

import OmegaY.Translator.Types (kNotSupported, kParseError, kRangeError)

-- ---------------------------------------------------------------------------
-- 安全索引（不使用 @!!@ / @head@ / @fromJust@）
-- ---------------------------------------------------------------------------

-- | 列表安全取值，越界 / 负索引返回 'Nothing'。
(!!?) :: [a] -> Int -> Maybe a
xs !!? i
  | i < 0 = Nothing
  | otherwise = go i xs
  where
    go _ [] = Nothing
    go 0 (x : _) = Just x
    go k (_ : rest) = go (k - 1) rest

-- | 列表取值，越界时给默认值。
atDef :: a -> [a] -> Int -> a
atDef d xs i = maybe d id (xs !!? i)

-- ---------------------------------------------------------------------------
-- 序列解析（对齐 common/sequence.hpp: parse_sequence）
-- ---------------------------------------------------------------------------

-- | C 语言 @std::isspace@（C locale）认可的 ASCII 空白。
asciiSpace :: Char -> Bool
asciiSpace c =
  c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\v' || c == '\f'

splitComma :: String -> [String]
splitComma s =
  case break (== ',') s of
    (a, _ : b) -> a : splitComma b
    (a, []) -> [a]

-- | 对齐 @std::stoi@：可选前导符号 + 前导十进制数字；无数字或超出 int32
--   范围则失败（对应 C++ 的 invalid_argument / out_of_range，被 catch 丢弃）。
stoiPrefix :: String -> Maybe Int
stoiPrefix tok = do
  (sign, rest0) <- case tok of
    ('-' : r) -> Just (-1, r)
    ('+' : r) -> Just (1, r)
    _ -> Just (1, tok)
  let ds = takeWhile isDigit rest0
  guard (not (null ds))
  let v = sign * foldl (\a d -> a * 10 + digitToInt d) 0 ds
  guard (v >= -2147483648 && v <= 2147483647)
  Just v

parseSequence :: String -> [Int]
parseSequence str =
  [ v
  | part <- splitComma str
  , let tok = filter (not . asciiSpace) part
  , not (null tok)
  , Just v <- [stoiPrefix tok]
  ]

findChar :: Char -> String -> Maybe Int
findChar c = go 0
  where
    go _ [] = Nothing
    go i (x : xs)
      | x == c = Just i
      | otherwise = go (i + 1) xs

findLastChar :: Char -> String -> Maybe Int
findLastChar c = go Nothing 0
  where
    go acc _ [] = acc
    go acc i (x : xs) = go (if x == c then Just i else acc) (i + 1) xs

-- | 提取 0-Y 序列：若同时存在 @'('@ 与 @')'@ 且右括号在后，只取最外层
--   括号内的内容（对齐 @extractSequence@）；否则按裸逗号列表解析。
extractSequence :: String -> [Int]
extractSequence inp =
  case (findChar '(' inp, findLastChar ')' inp) of
    (Just lp, Just rp)
      | rp > lp -> parseSequence (take (rp - lp - 1) (drop (lp + 1) inp))
    _ -> parseSequence inp

-- ---------------------------------------------------------------------------
-- 前向：0-Y 序列 -> BMS 矩阵
-- ---------------------------------------------------------------------------

-- | 山脉图的一层：@lvVal@ 为阶差值，@lvPar@ 为本层父项列（'Nothing' 无父项）。
data Level = Level
  { lvVal :: [Int]
  , lvPar :: [Maybe Int]
  }

-- | 在 levels 末尾的一层上计算本层父项（对齐 @computeParents@）。
--   第 0 层：左边第一个更小者；第 l>=1 层：还要求正下方一层中，j 列在
--   i 列的祖先链上。
computeParents :: [Level] -> [Maybe Int]
computeParents levels = map (uncurry parent) indexed
  where
    lv = length levels - 1
    cur = last levels
    vals = lvVal cur
    indexed = zip [(0 :: Int) ..] vals
    below = case levels !!? (lv - 1) of
      Just b -> lvPar b
      Nothing -> []
    parent i vi =
      case [ j
           | j <- [i - 1, i - 2 .. 0]
           , Just vj <- [vals !!? j]
           , vj < vi
           , lv == 0 || ancestor i j
           ] of
        (j : _) -> Just j
        [] -> Nothing
    ancestor i j = walk i
      where
        walk c
          | c == j = True
          | otherwise = case below !!? c of
              Just (Just c') -> walk c'
              _ -> False

-- | 重编号：每层森林深度；最顶层无父项，全 0（对齐 @R@ 计算）。
renumber :: [Level] -> [[Int]]
renumber levels = map renumOne (zip [(0 :: Int) ..] levels)
  where
    h = length levels
    renumOne (l, lvl)
      | l == h - 1 = replicate (length (lvVal lvl)) 0
      | otherwise =
          let par = lvPar lvl
              vals =
                [ case par !!? i of
                    Just (Just p) -> maybe 0 (+ 1) (vals !!? p)
                    _ -> 0
                | i <- [0 .. length par - 1]
                ]
           in vals

-- | 各层上下颠倒后序列化：BMS 行 r = R[H-2-r]。
render :: [Level] -> String
render levels =
  if rows <= 0
    then ""
    else concatMap renderCol [0 .. cols - 1]
  where
    h = length levels
    rows = h - 1
    cols = case levels of (l0 : _) -> length (lvVal l0); [] -> 0
    rs = renumber levels
    renderCol c =
      "(" ++ intercalate "," [show (atDef 0 (atDef [] rs l) c) | l <- [h - 2, h - 3 .. 0]] ++ ")"

forward :: [Int] -> Either String String
forward seq = go [Level seq par0] 0
  where
    n = length seq
    par0 = computeParents [Level seq (replicate n Nothing)]
    go levels guard
      | all (== 1) topVal = Right (render levels)
      | guard + 1 > 64 = Left kNotSupported
      | otherwise = go nextLevels (guard + 1)
      where
        cur = last levels
        topVal = lvVal cur
        nxtVal =
          [ case lvPar cur !!? i of
              Just (Just p) -> v - atDef v (lvVal cur) p
              _ -> v
          | (i, v) <- zip [0 ..] topVal
          ]
        nextRaw = Level nxtVal (replicate (length topVal) Nothing)
        nextLevel = nextRaw {lvPar = computeParents (levels ++ [nextRaw])}
        nextLevels = levels ++ [nextLevel]

-- | 0-Y 序列（可带 @0-Y(...)@ / @ω-Y(...)@ 外壳，裸逗号列表亦可）→ BMS 矩阵文本。
zeroYToBms :: String -> Either String String
zeroYToBms input =
  let seq = extractSequence input
   in if null seq || any (<= 0) seq
        then Left kParseError
        else forward seq

-- ---------------------------------------------------------------------------
-- 反向：BMS 矩阵文本 -> 0-Y 序列
-- ---------------------------------------------------------------------------

-- | 第一遍扫描：确定行数 nr（最外层括号内最大逗号数 + 1），@'['@ 处截断。
firstScan :: String -> Int
firstScan = go False 0 0
  where
    go _ _ nr [] = nr
    go inPar rowCnt nr (ch : rest)
      | ch == '[' = nr
      | ch == '(' = go True 1 nr rest
      | ch == ',' = go inPar (if inPar then rowCnt + 1 else rowCnt) nr rest
      | ch == ')' =
          go False 0 (if inPar && rowCnt > nr then rowCnt else nr) rest
      | otherwise = go inPar rowCnt nr rest

-- | 第二遍扫描：逐列填充；返回每列长度 nr 的值列表（对齐 @parse_matrix@）。
secondScan :: String -> Int -> [[Int]]
secondScan s nr = reverse colsRev
  where
    initState = (0, False, False, Map.empty, [], False)
    (_, _, _, _, colsRev, _) = foldl step initState s
    step (row, hd, neg, cur, cols, stopped) ch
      | stopped = (row, hd, neg, cur, cols, True)
      | otherwise = case ch of
          '(' -> (0, False, False, cur, cols, False)
          ',' -> (row + 1, False, False, cur, cols, False)
          ')' ->
            let row' = row + 1
                vals =
                  [ if r < row' then Map.findWithDefault 0 r cur else 0
                  | r <- [0 .. nr - 1]
                  ]
             in (0, False, False, cur, vals : cols, False)
          '[' -> (row, hd, neg, cur, cols, True)
          d
            | isDigit d ->
                if row >= 128
                  then (row, hd, neg, cur, cols, False)
                  else
                    let cur' = if not hd then Map.insert row 0 cur else cur
                        prev = Map.findWithDefault 0 row cur'
                        cur'' = Map.insert row (prev * 10 + digitToInt d) cur'
                     in (row, True, False, cur'', cols, False)
          '-' ->
            if row < 64 && not hd
              then (row, True, True, Map.insert row 0 cur, cols, False)
              else (row, hd, neg, cur, cols, False)
          c
            | asciiSpace c -> (row, hd, neg, cur, cols, False)
          _ -> (row, False, neg, cur, cols, False)

-- | 解析 BMS 文本，返回 (rows, cols, 列主序数据)；无法解析时 rows/cols 为 0。
parseBmsMatrix :: String -> (Int, Int, [[Int]])
parseBmsMatrix s =
  let nr = firstScan s
   in if nr <= 0
        then (0, 0, [])
        else
          let cols = secondScan s nr
              ncols = length cols
           in (nr, ncols, cols)

-- | 反推每层父项：深度 0 ⇒ 无父项；否则父项 = 左边第一个深度恰为 d-1 的列；
--   找不到则 'kRangeError'（对齐 @p@ 计算与 hpp:158）。
buildParents :: Int -> Int -> [[Int]] -> Either String [[Maybe Int]]
buildParents rows cols mat = mapM level [0 .. rows - 1]
  where
    level l =
      let mrow = rows - 1 - l
       in mapM (colParent mrow) [0 .. cols - 1]
    colParent mrow i =
      let d = matVal (i, mrow)
       in if d <= 0
            then Right Nothing
            else case [ j | j <- [i - 1, i - 2 .. 0], matVal (j, mrow) == d - 1 ] of
              (j : _) -> Right (Just j)
              [] -> Left kRangeError
    matVal (c, r) = maybe 0 id (mat !!? c >>= (!!? r))

-- | 从全 1 顶层逐层向下还原阶差：
--   @d[l][i] = d[l+1][i] + (有父项 ? d[l][父项] : 0)@（对应 C++ 的
--   @d[l-1][i] = d[l][i] + p[l-1][i]@）。返回顺序为 @[d0, d1, …, dRows]@。
descend :: Int -> Int -> [Int] -> [[Maybe Int]] -> [[Int]]
descend rows cols top parents = go 0
  where
    go l
      | l == rows = [top]
      | otherwise =
          let next@(above : _) = go (l + 1)
              parL = atDef [] parents l
              cur =
                [ atDef 0 above i + maybe 0 (atDef 0 cur) parI
                | i <- [0 .. cols - 1]
                , let parI = atDef Nothing parL i
                ]
           in cur : next

reverseBms :: Int -> Int -> [[Int]] -> Either String String
reverseBms rows cols mat = do
  parents <- buildParents rows cols mat
  let d0 = atDef [] (descend rows cols (replicate cols 1) parents) 0
  Right (intercalate "," (map show d0))

-- | BMS 矩阵文本 → 0-Y 序列（逗号分隔正整数）。
bmsToZeroY :: String -> Either String String
bmsToZeroY input =
  let (rows, cols, mat) = parseBmsMatrix input
   in -- 对齐 wrapper：@m.empty()@（rows==0||cols==0）先于 detail 函数的
      -- kRangeError 分支，返回 kParseError；可观测的 kRangeError 只有
      -- "深度 d>0 但左侧找不到深度 d-1 的列" 这一条。
      if rows == 0 || cols == 0
        then Left kParseError
        else reverseBms rows cols mat
