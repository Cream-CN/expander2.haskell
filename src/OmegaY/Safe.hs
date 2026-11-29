-- | 列表取值的"总函数"工具箱，用来替代 Prelude 里的部分函数
--   @head@ / @tail@（GHC 的 @-Wx-partial@ 会对它们报警告）。
--
--   这里每个函数都把"列表为空 / 下标越界"变成调用点显式给出的默认值，
--   与项目里 @atV@ / @matAt@ 等"越界读到 0 / 空行"的既有约定一致：
--   不变量成立时结果与 @head@ 逐位相同，不变量被破坏时也只退化成默认值，
--   而不是把进程打崩。
module OmegaY.Safe
  ( headDef
  , headMaybe
  , headMapDef
  , tailDef
  , atDef
  , colHeadDef
  ) where

-- | 取首元素；空列表返回默认值。
headDef :: a -> [a] -> a
headDef d [] = d
headDef _ (x : _) = x

-- | 取首元素；空列表返回 'Nothing'。只比较 / 判空时用它。
headMaybe :: [a] -> Maybe a
headMaybe [] = Nothing
headMaybe (x : _) = Just x

-- | 取首元素再投射；空列表返回默认值。@headMapDef 0 deValue row@ 就是
--   "行的步长，空行按 0 处理"。
headMapDef :: b -> (a -> b) -> [a] -> b
headMapDef d _ [] = d
headMapDef _ f (x : _) = f x

-- | 去掉首元素；空列表返回默认值。
tailDef :: [a] -> [a] -> [a]
tailDef d [] = d
tailDef _ (_ : xs) = xs

-- | 安全下标；越界或负下标返回默认值（对齐 @atV@ / @matAt@ 的越界读 0）。
atDef :: a -> [a] -> Int -> a
atDef d xs i
  | i < 0 = d
  | otherwise = go i xs
 where
  go _ [] = d
  go 0 (x : _) = x
  go k (_ : rest) = go (k - 1) rest

-- | 二维表取第 @i@ 列的首元素；缺列或空列返回默认值。
--   对应 C++ 侧 @m[i].front()@ 的常见用法（那里越界是 UB，这里退化成默认值）。
colHeadDef :: a -> [[a]] -> Int -> a
colHeadDef d rows i = headDef d (atDef [] rows i)
