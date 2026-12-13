-- Total replacements for head/tail/!!; out-of-range yields the caller's default.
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
