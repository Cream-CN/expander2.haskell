{-# LANGUAGE OverloadedStrings #-}
module OmegaY.Fam.Dbms.Up2V1bPlus (expandText, expandAlter) where
import OmegaY.Fam.Dbms.Up2DbmsCore (expandWith)
expandText :: String -> Int -> String
expandText t i = expandWith False False t i False
expandAlter :: String -> Int -> String
expandAlter t i = expandWith False False t i True
