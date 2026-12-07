module OmegaY.Fam.M1ynss.Family (familyNotations) where
import OmegaY.Notation.Types (Notation, paramNotation, paramAlterNotation)
import qualified OmegaY.Fam.M1ynss.Flat as Flat
import qualified OmegaY.Fam.M1ynss.Tm1 as Tm1
import qualified OmegaY.Fam.M1ynss.Bm1 as Bm1
import qualified OmegaY.Fam.M1ynss.Bt as Bt
import qualified OmegaY.Fam.M1ynss.Bt3 as Bt3
import qualified OmegaY.Fam.M1ynss.Btl as Btl

familyNotations :: [Notation]
familyNotations =
  [ paramNotation
      "-1y-(n+1)ss"
      " (-1)Y-(n+1)SS minus-one Y sequence system"
      ["Minus1", "BM-like", "parametric", "text"]
      (0, 25, 0, "n (0-25):")
      Flat.expand
      ""
  , paramNotation
      "t--1y-(n+1)ss"
      " T(n+1)SS transfinite minus-one Y sequence system"
      ["Minus1", "BM-like", "parametric", "recursive nesting", "text"]
      (0, 25, 0, "n (0-25):")
      Tm1.expandTm1
      ""
  , paramNotation
      "abs-bm1ynss"
      " AbsB(n+1)SS absolute-branch minus-one Y sequence system"
      ["Minus1", "BM-like", "parametric", "recursive nesting", "text"]
      (0, 25, 0, "n (0-25):")
      Bm1.expandAbs
      ""
  , paramNotation
      "rel-bm1ynss"
      " RelB(n+1)SS relative-branch minus-one Y sequence system"
      ["Minus1", "BM-like", "parametric", "recursive nesting", "text"]
      (0, 25, 0, "n (0-25):")
      Bm1.expandRel
      ""
  , paramNotation
      "bt1ynss"
      "BT*(n+1)SS v1 transfinite-star minus-one Y sequence system"
      ["Minus1", "BT", "parametric", "text"]
      (1, 25, 1, "n (1-25):")
      (Bt.expandBt Bt.Bt1)
      ""
  , paramNotation
      "bt2ynss"
      "strong BT*(n+1)SS v2 transfinite-star minus-one Y sequence system"
      ["Minus1", "BT", "parametric", "text"]
      (1, 25, 1, "n (1-25):")
      (Bt.expandBt Bt.Bt2)
      ""
  , paramAlterNotation
      "bt3ynss"
      "weak BT*(n+1)SS v3 transfinite-star minus-one Y sequence system"
      ["Minus1", "BT", "parametric", "text"]
      (1, 25, 1, "n (1-25):")
      Bt3.expandBt3
      Bt3.expandBt3Alter
      ""
  , paramNotation
      "btlynss"
      "BTL(n+1)SS labeled transfinite-star minus-one Y sequence system"
      ["Minus1", "BT", "parametric", "text"]
      (1, 25, 1, "n (1-25):")
      Btl.expandBtl
      ""
  ]
