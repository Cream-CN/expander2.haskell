-- 取代 head / tail / !!（-Wx-partial 会对它们报警告）。越界一律退化成调用方给的
-- 默认值，与本项目「越界读 0 / 越界读空行」的约定一致，不抛异常、不 undefined。
module OmegaY.Safe
  ( headDef
  , headMaybe
  , headMapDef
  , tailDef
  , atDef
  , colHeadDef
  ) where

headDef :: a -> [a] -> a
headDef d [] = d
headDef _ (x : _) = x

headMaybe :: [a] -> Maybe a
headMaybe [] = Nothing
headMaybe (x : _) = Just x

headMapDef :: b -> (a -> b) -> [a] -> b
headMapDef d _ [] = d
headMapDef _ f (x : _) = f x

tailDef :: [a] -> [a] -> [a]
tailDef d [] = d
tailDef _ (_ : xs) = xs

atDef :: a -> [a] -> Int -> a
atDef d xs i
  | i < 0 = d
  | otherwise = go i xs
 where
  go _ [] = d
  go 0 (x : _) = x
  go k (_ : rest) = go (k - 1) rest

colHeadDef :: a -> [[a]] -> Int -> a
colHeadDef d rows i = headDef d (atDef [] rows i)
