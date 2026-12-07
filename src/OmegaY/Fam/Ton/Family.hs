module OmegaY.Fam.Ton.Family (familyNotations) where

import OmegaY.Notation.Types (Notation, textAlterNotation)
import OmegaY.Fam.Ton.TonCore (tonExpandText, TonConfig (..))
import OmegaY.Fam.Ton.Variants

mkNot :: String -> String -> [String] -> TonConfig -> Notation
mkNot ident name tags cfg =
  textAlterNotation ident name tags
    (\text term -> tonExpandText cfg text term)
    (\text term -> tonExpandText cfg text term)
    ""

familyNotations :: [Notation]
familyNotations =
  [ mkNot "ton-m"    "TON"      ["TON", "ordinal notation", "text"]        tonMConfig
  , mkNot "ton-i"    "TON_I"    ["TON", "n-built", "text"]           tonIConfig
  , mkNot "ton-dr"   "TON_DoR"  ["TON", "reflection degree", "text"]            tonDrConfig
  , mkNot "ton-drc"  "TON_DRC"  ["TON", "reflection config", "text"]          tonDrcConfig
  , mkNot "ton-drp"  "TON_DRP"  ["TON", "passthrough", "text"]       tonDrpConfig
  , mkNot "ton-drpc" "TON_DRPC" ["TON", "reflection config", "passthrough", "text"] tonDrpcConfig
  , mkNot "ton-ibp"  "TON_IBP"  ["TON", "n-built", "text"]           tonIbpConfig
  , mkNot "ton-mc"   "TON_MC"   ["TON", "reflection config", "text"]           tonMcConfig
  , mkNot "ton-mpc"  "TON_MPC"  ["TON", "reflection config", "passthrough", "text"] tonMpcConfig
  ]
