{-# LANGUAGE OverloadedStrings #-}
module OmegaY.Fam.Dbms.Up2V1c (expandText, expandAlter) where
import OmegaY.Fam.Dbms.Up2DbmsCore (expandWith)
expandText :: String -> Int -> String
expandText t i = expandWith False True t i False
expandAlter :: String -> Int -> String
expandAlter t i = expandWith False True t i True
