-- Text adaptation for BMS and UPMS (registry.hpp).
module OmegaY.Fam.Bms.BmsText
  ( bmsExpandTextWith
  , bmsTruncateFs
  , upmsExpandText
  , upmsTruncateFs
  ) where

import Data.Char (isDigit)
import OmegaY.Matrix
import OmegaY.Parse (parseMatrix, matrixToString)
import qualified OmegaY.Fam.Bms.BmsCore as BC
import qualified OmegaY.Fam.Bms.UpmsCore as UC


kParseError :: String
kParseError = "parse failed; check for full-width parentheses or commas"

kNonStandard :: String
kNonStandard = " input matrix is not a standard expression"

bmsExpandTextWith :: BC.Version -> String -> Int -> String
bmsExpandTextWith ver text cliTerm =
  let (m, mTerm) = parseMatrix text
  in if matEmpty m
       then kParseError
       else if not (BC.bmsIsStandard ver m)
              then kNonStandard
              else
                let parsedTerm = case mTerm of
                                   Just n -> n
                                   Nothing -> cliTerm
                    t = if parsedTerm < 1 then 1 else parsedTerm
                    result = BC.bmsExpand ver m t
                in matrixToString result 0

bmsTruncateFs :: String -> Int -> String
bmsTruncateFs out _term =
  let (m, _) = parseMatrix out
  in if matCols m > 1
       then matrixToString (matResizeCols (matCols m - 1) m) 0
       else out


kUpmsEmpty :: String
kUpmsEmpty = "successor expansion is an empty matrix, or the bad root could not be located"

-- Scan quirks: columns split on parentheses only, non-digits keep accumulating, ',' resets
-- the current value, '-' counts as a digit, an empty column becomes [0].
parseUpmsText :: String -> Matrix
parseUpmsText s =
  let cols = parseCols s
  in if null cols
       then emptyMatrix
       else
         let maxRows = maximum (0 : map length cols)
         in fromColumns
              [ take maxRows (c ++ repeat 0) | c <- cols ]
  where
    parseCols :: String -> [[Int]]
    parseCols str =
      case dropWhile (/= '(') str of
        [] -> []
        (_ : afterOpen) ->
          let (inside, afterClose) = break (== ')') afterOpen
              col = scanCol inside
              rest = case afterClose of
                       (')' : r) -> r
                       _ -> []
          in (if null col then [0] else col) : parseCols rest

    scanCol :: String -> [Int]
    scanCol = go [] 0 False False
      where
        go acc cur neg inNum [] =
          if inNum then acc ++ [if neg then negate cur else cur] else acc
        go acc cur neg inNum (c : cs)
          | isDigit c = go acc (cur * 10 + fromEnum c - fromEnum '0') neg True cs
          | c == '-' && not inNum = go acc cur True True cs
          | c == ',' =
              let acc' = if inNum then acc ++ [if neg then negate cur else cur] else acc
               in go acc' 0 False False cs
          | otherwise = go acc cur neg inNum cs

formatUpmsText :: Matrix -> String
formatUpmsText m
  | matEmpty m = ""
  | otherwise = concat [ formatCol c | c <- [0 .. matCols m - 1] ]
  where
    formatCol c =
      let lastNz = findLastNz (matRows m - 1)
          findLastNz r
            | r < 0 = 0
            | matAt m r c /= 0 = r
            | otherwise = findLastNz (r - 1)
          vals = [ show (matAt m r c) | r <- [0 .. lastNz] ]
      in "(" ++ joinComma vals ++ ")"
    joinComma [] = ""
    joinComma [x] = x
    joinComma (x : xs) = x ++ "," ++ joinComma xs

upmsExpandText :: String -> Int -> String
upmsExpandText text term =
  let m = parseUpmsText text
  in if matEmpty m
       then kParseError
       else
         let result = UC.upmsExpand m term
             out = formatUpmsText result
         in if null out
              then kUpmsEmpty
              else out

upmsTruncateFs :: String -> Int -> String
upmsTruncateFs out _term =
  let m = parseUpmsText out
  in if matCols m > 1
       then formatUpmsText (matResizeCols (matCols m - 1) m)
       else out
