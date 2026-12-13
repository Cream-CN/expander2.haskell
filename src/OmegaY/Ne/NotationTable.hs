-- | Notation grouping table for --list and the default-expression self-check.
-- Group membership is registered explicitly in groupById, in idOrder order.
module OmegaY.Ne.NotationTable
  ( NeNotation (..)
  , neExpand
  , neGroups
  , neGroupNames
  , neGroupMeta
  , neById
  , neAll
  , neGroupOf
  ) where

import Data.Maybe (mapMaybe)
import qualified Data.Map.Strict as M
import OmegaY.Notation.Types (Notation (..), expandNotation)
import qualified OmegaY.Registry as R

data NeNotation = NeNotation
  { neId :: String
  , neName :: String
  , neGroup :: String
  , neDesc :: String
  , neTags :: [String]
  , neParam :: Maybe (Int, Int, Int, String)
  , neNotation :: Notation
  }

neExpand :: NeNotation -> String -> Int -> Int -> Either String String
neExpand = expandNotation . neNotation

groupsMeta :: [(String, String, String)]
groupsMeta =
  [ ( "Basic"
    , "Basic"
    , "basic sequence family: empty / PrSS / PPS / PPS4 (SeqBasic), sharing the w-Y magma kernel" )
  , ( "BMS"
    , "BMS"
    , "BMS matrix family: 10 BMS versions + UPMS" )
  , ( "MRSS"
    , "MRSS"
    , "MRSS / w-Y sequence family: MrSS1.2.1 and w-Y sequence / medium / strong" )
  , ( "BM-like"
    , "BM-like"
    , "BM-like other BM matrices: BSM / BHM / 1-3BM-BHM / CMS / DSM / BLM / wMM" )
  , ( "GMS"
    , "GMS"
    , "GMS general matrix family: GBMS / UPMS / LPMS2 x 5 projections, plus LPMS / LPTSS" )
  , ( "Tree"
    , "Tree"
    , "tree Bashicu matrices: TBM / TUPMS / BTBM / BTBM-weak / BBM / TMS2.1" )
  , ( "1ynss"
    , "1ynss"
    , "minus-one Y sequence system (the only parametric family, ParamCaps)" )
  , ( "DEN"
    , "DEN"
    , "DEN labeled entry row family: DEN1 / blp / iblp" )
  , ( "Ton"
    , "Ton"
    , "TON ordinal tree family (9 configuration variants)" )
  , ( "MN"
    , "MN"
    , "MN ordinal matrix family" )
  , ( "UPMN"
    , "UPMN"
    , "UPMN upward MN family" )
  , ( "DBMS"
    , "DBMS"
    , "DBMS ordinal matrix family" )
  , ( "AW2MN"
    , "AW2MN"
    , " AW2MN predecessor subtraction and column-extension family" )
  , ( "Y-seq"
    , "Y-seq"
    , "e-Y / G-Y mountain sequence" )
  , ( "XY"
    , "XY"
    , "X-Y mountain sequence v1 / v2 / v3" )
  , ( "11242"
    , "11242"
    , " 11242 budget-limited graph family: SRD / RPD / ARD / ARD2 / IPD" )
  , ( "FOS"
    , "FOS"
    , "FOS: ordinal sequence kernel + bFOS first-order fragment" )
  , ( "FDS"
    , "FDS"
    , "FDS fan-descendant sequence: address sequence expansion" )
  , ( "WBM"
    , "WBM"
    , "WBM wired Bashicu matrices: column wiring + reverse return search" )
  ]

groupById :: [(String, String)]
groupById =
  -- Basic
  [ ("empty", "Basic"), ("prss", "Basic"), ("pps", "Basic")
  , ("pps4", "Basic"), ("wpps4", "Basic"), ("tpps4", "Basic")
  , ("ewpps4", "Basic"), ("spps4", "Basic"), ("2-pps4", "Basic")
  -- BMS
  , ("bms-v1", "BMS"), ("bms-v2", "BMS"), ("bms-v21", "BMS")
  , ("bms-v22", "BMS"), ("bms-v23", "BMS"), ("bms-v3", "BMS")
  , ("bms-v31", "BMS"), ("bms-v32", "BMS"), ("bms-v33", "BMS")
  , ("bms-v4", "BMS"), ("upms", "BMS")
  -- MRSS / omega-Y
  , ("omega-y-medium", "MRSS"), ("omega-y-strong", "MRSS")
  , ("mrss121", "MRSS"), ("omega-y-sequence", "MRSS")
  -- BM-like
  , ("bsm", "BM-like"), ("bhm", "BM-like"), ("1-bm-bhm", "BM-like")
  , ("2-bm-bhm", "BM-like"), ("3-bm-bhm", "BM-like"), ("cms", "BM-like")
  , ("dsm", "BM-like"), ("blm", "BM-like"), ("wmm", "BM-like")
  -- GMS
  , ("gms-gbms-omega-p", "GMS"), ("gms-gbms-pqss", "GMS")
  , ("gms-gbms-qss", "GMS"), ("gms-gbms-full", "GMS")
  , ("gms-gbms-weird", "GMS"), ("gms-upms-omega-p", "GMS")
  , ("gms-upms-pqss", "GMS"), ("gms-upms-qss", "GMS")
  , ("gms-upms-full", "GMS"), ("gms-upms-weird", "GMS")
  , ("gms-lpms2-omega-p", "GMS"), ("gms-lpms2-pqss", "GMS")
  , ("gms-lpms2-qss", "GMS"), ("gms-lpms2-full", "GMS")
  , ("gms-lpms2-weird", "GMS"), ("lpms", "GMS"), ("lptss", "GMS")
  -- Tree
  , ("tbm", "Tree"), ("tupms", "Tree"), ("btbm", "Tree")
  , ("btbm-weak", "Tree"), ("bbm", "Tree"), ("tms2.1.120822", "Tree")
  -- 1ynss (parameterized)
  , ("-1y-(n+1)ss", "1ynss"), ("t--1y-(n+1)ss", "1ynss")
  , ("bt1ynss", "1ynss"), ("bt2ynss", "1ynss"), ("bt3ynss", "1ynss")
  , ("btlynss", "1ynss"), ("abs-bm1ynss", "1ynss"), ("rel-bm1ynss", "1ynss")
  -- DEN
  , ("den1", "DEN"), ("blp", "DEN"), ("iblp", "DEN")
  -- Ton
  , ("ton-m", "Ton"), ("ton-i", "Ton"), ("ton-dr", "Ton")
  , ("ton-drc", "Ton"), ("ton-drp", "Ton"), ("ton-drpc", "Ton")
  , ("ton-ibp", "Ton"), ("ton-mc", "Ton"), ("ton-mpc", "Ton")
  -- MN
  , ("e0mn", "MN"), ("strong-e0mn", "MN"), ("omega-mn", "MN")
  , ("pcf-omega-mn", "MN"), ("t-omega-mn", "MN"), ("1-mn", "MN")
  , ("2-mn", "MN"), ("3-mn", "MN"), ("s-omega2-mn", "MN")
  , ("sa-omega2-mn", "MN"), ("s-omega-pow-omega-mn", "MN")
  , ("omega-marked-row-ms", "MN")
  , ("omega-mn-ver-1-1-prototype", "MN")
  -- UPMN
  , ("up1mn", "UPMN"), ("up2mn-v1a", "UPMN"), ("up2mn-v1b", "UPMN")
  , ("up2mn-v1b-plus", "UPMN")
  -- DBMS
  , ("up1dbms", "DBMS"), ("up2dbms-v1", "DBMS")
  , ("up2dbms-v1b-plus", "DBMS"), ("up2dbms-v1c", "DBMS")
  , ("up2dbms-v2", "DBMS"), ("s1dbms", "DBMS"), ("s2dbms", "DBMS")
  , ("s-omega-dbms", "DBMS"), ("s-omega-dbms-v2", "DBMS")
  , ("s-omega-dbms-v3", "DBMS"), ("s-omega-p1-dbms", "DBMS")
  , ("s-omega2-dbms", "DBMS"), ("s-omega-square-dbms", "DBMS")
  , ("ts-2-dbms", "DBMS"), ("ts-omega-dbms", "DBMS")
  -- AW2MN
  , ("a-omega2-mn-2", "AW2MN"), ("weak-a-omega2-mn-2", "AW2MN")
  , ("a-omega2-mn-3", "AW2MN"), ("weak-a-omega2-mn-3", "AW2MN")
  -- Y-seq
  , ("epsilon-y", "Y-seq"), ("g-y", "Y-seq")
  -- XY
  , ("xy-v1", "XY"), ("xy-v2", "XY"), ("xy-v3", "XY")
  -- 11242
  , ("srd", "11242"), ("rpd", "11242"), ("ard", "11242")
  , ("ard2", "11242"), ("ipd", "11242")
  -- FOS
  , ("fos-ordseq", "FOS"), ("bfos-l1", "FOS"), ("fos812-l1", "FOS")
  , ("pv812-ps-strict", "FOS"), ("pv812-ps-loose", "FOS")
  , ("pv812-one-struct", "FOS"), ("pv812-one-value", "FOS")
  , ("pv812-root-direct", "FOS"), ("pv812-root-proj", "FOS")
  , ("pv812-pad-off", "FOS"), ("pv812-pad-on", "FOS")
  , ("pv729-find-first", "FOS"), ("pv729-find-skip", "FOS")
  , ("pv729rev", "FOS"), ("pv729rev-ps-loose", "FOS")
  , ("pv812-basis-value", "FOS"), ("pv812-basis-shape", "FOS")
  , ("pv812-ret-sub", "FOS"), ("pv812-ret-plain", "FOS")
  , ("pv910", "FOS"), ("pv910-basis-shape", "FOS")
  , ("pv910-root-proj", "FOS"), ("pv911", "FOS")
  , ("pv911-ns-off", "FOS"), ("pv911-basis-shape", "FOS")
  , ("pv-ppmpn-0209", "FOS"), ("pv-ppmpn-0312", "FOS")
  , ("pv-ppmpn-col0", "FOS"), ("pv-ppmpn-leg-max", "FOS")
  , ("pv812-rem-map0", "FOS"), ("pv812-rem-map1", "FOS")
  , ("pv812-rem-drop-del", "FOS"), ("pv812-rem-drop-zero", "FOS")
  , ("pv812-rem-ret1", "FOS"), ("pv812-rem-retmax", "FOS")
  , ("pv812-remdump-map0", "FOS"), ("pv812-remdump-map1", "FOS")
  , ("pv812-remdump-drop-del", "FOS"), ("pv812-remdump-drop-zero", "FOS")
  , ("pv812-remdump-ret1", "FOS"), ("pv812-remdump-retmax", "FOS")
  -- FDS
  , ("fds-fan-descendant-20261212", "FDS")
  -- WBM
  , ("wired-bashicu-matrices-20261212", "WBM")
  ]

neGroupMeta :: String -> Maybe (String, String)
neGroupMeta g =
  case [ (disp, desc) | (k, disp, desc) <- groupsMeta, k == g ] of
    [(disp, desc)] -> Just (disp, desc)
    _ -> Nothing

neEntry :: String -> Maybe NeNotation
neEntry ident = do
  n <- R.byId ident
  g <- lookup ident groupById
  let desc = maybe (nName n) snd (neGroupMeta g)
  pure NeNotation
    { neId = nId n
    , neName = nName n
    , neGroup = g
    , neDesc = desc
    , neTags = nTags n
    , neParam = nParam n
    , neNotation = n
    }

neAll :: [NeNotation]
neAll = mapMaybe neEntry (map fst groupById)

neById :: String -> Maybe NeNotation
neById ident = M.lookup ident (M.fromList [(neId x, x) | x <- neAll])

neGroups :: [(String, [NeNotation])]
neGroups =
  [ (g, [e | e <- neAll, neGroup e == g])
  | (g, _, _) <- groupsMeta
  ]

neGroupNames :: [String]
neGroupNames = map (\(g, _, _) -> g) groupsMeta

neGroupOf :: String -> Maybe String
neGroupOf = flip lookup groupById
