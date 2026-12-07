-- 对应 C++ bmlike_share.hpp
module OmegaY.Fam.M1ynss.PP
  ( kParseError
  , P(..)
  , runP
  , sp
  , atEnd
  , peek
  , startsWith
  , advance
  , numTok
  , err
  ) where

import Control.Monad (ap, unless)

kParseError :: String
kParseError = "parse failed; check for full-width parentheses or commas"

newtype P a = P { unP :: String -> Int -> Either String (a, Int) }

runP :: String -> P a -> Either String (a, Int)
runP s p = unP p s 0

instance Functor P where
  fmap f (P g) = P $ \s i -> case g s i of
    Left e -> Left e
    Right (a, i') -> Right (f a, i')

instance Applicative P where
  pure a = P $ \_ i -> Right (a, i)
  (<*>) = ap

instance Monad P where
  P g >>= h = P $ \s i -> case g s i of
    Left e -> Left e
    Right (a, i') -> unP (h a) s i'

err :: P a
err = P $ \_ _ -> Left "illegal"

sp :: P ()
sp = P $ \s i -> Right ((), dropSp s i)
  where
    dropSp s i = case drop i s of
      (' ' : rest) -> dropSp s (i + 1)
      _ -> i

atEnd :: P Bool
atEnd = P $ \s i -> Right (i >= length s, i)

peek :: P (Maybe Char)
peek = P $ \s i -> Right (if i < length s then Just (s !! i) else Nothing, i)

startsWith :: String -> P Bool
startsWith lit = P $ \s i -> Right (take (length lit) (drop i s) == lit, i)

advance :: P ()
advance = P $ \_ i -> Right ((), i + 1)

numTok :: P Int
numTok = P $ \s i0 -> do
  let i1 = dropSp s i0
      ds = takeWhile (\c -> c >= '0' && c <= '9') (drop i1 s)
  unless (not (null ds)) (Left "illegal")
  let v = foldl (\acc c -> acc * 10 + (fromEnum c - fromEnum '0')) 0 ds
  Right (v, i1 + length ds)
  where
    dropSp s i = case drop i s of
      (' ' : rest) -> dropSp s (i + 1)
      _ -> i
