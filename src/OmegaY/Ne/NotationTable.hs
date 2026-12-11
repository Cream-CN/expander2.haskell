-- | 记号分组导航表：把 'OmegaY.Registry' 里注册的全部记号按 Family 来源
--   重组为「分类分组 → 组内记号」的结构，供 @--list@ 分组展示与默认表达式
--   自检使用。
--
-- = 分组规则
--
--   * 分组依据是每个记号在注册表装配时的 Family 来源（对应各族
--     @src/OmegaY/Fam/<Group>/Family.hs@ 的 @familyNotations@ 列表；基础组对应
--     @OmegaY.Notation.SeqBasic@ 与 @OmegaY.Notation.YMagma@ 同源的基础序列内核）。
--   * 'Notation' 记录本身不带 Family 字段，因此本模块在下面的 'groupById'
--     表里按 nId 显式登记归属；该表是从各族 Family.hs 导出列表逐一对照得出的，
--     组内顺序与 'OmegaY.Registry' 的 @idOrder@（C++ @kMetaArray@ 展示顺序）一致。
--   * 基础组 Basic 收 SeqBasic 9 条；其余 16 个组各对应一个 Family。
--   * 备注：@omega-y-medium@ / @omega-y-strong@ 的注册源码位于
--     @src/OmegaY/Fam/Mrss/OmegaYSeq.hs@（手册归类上称 YMagma 族），本表按
--     注册源码目录归入 MRSS 组；如需在 UI 上并入 Y-seq 展示，调整 'groupsMeta'
--     与 'groupById' 即可。
--
-- = term / param 语义（简要）
--
--   * @text@：表达式原文（SeqCaps 为逗号分隔整数序列；TextCaps/ParamCaps 为
--     矩阵 / 序数树等记号自有语法的文本）。
--   * @term@：展开次数（复制波数 / 迭代轮次）；SeqCaps 在分派层强制 @term ≥ 1@，
--     TextCaps / ParamCaps 各实现内部一般以 @max 1 term@ 兜底。
--   * @param@：仅 ParamCaps（1ynss 族 8 条）使用的参数 n；分派层先校验
--     @nParam@ 四元组 @(min, max, default, label)@ 的上下界，越界返回错误。
--
-- = 缺口说明
--
--   当前 @OmegaY.Registry.missingIds@ 为空：@idOrder@ 中的 121 个 id 全部在
--   来源池内有实现，本表不登记任何未实现 id。若后续 @idOrder@ 追加了尚未接线
--   的 id，'neEntry' 会因 'OmegaY.Registry.byId' 返回 'Nothing' 而跳过它，
--   不会伪造空壳记号；届时应在本表补充归属或在此注释注明缺口。
--
-- = 依赖
--
--   仅使用 @base@ / @containers@ 与仓库内的 @OmegaY.Registry@、
--   @OmegaY.Notation.Types@，不引入任何需要额外 cabal 包的库。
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

-- | 分组导航表中的一条记号记录。
data NeNotation = NeNotation
  { neId :: String
  -- ^ 稳定 id（与注册表 @nId@ 一致，全小写 + 连字符）。
  , neName :: String
  -- ^ 展示名（与注册表 @nName@ 一致）。
  , neGroup :: String
  -- ^ 所属分组的英文短名（键，见 'groupsMeta' 第一列）。
  , neDesc :: String
  -- ^ 简要说明（取 Family 分组注释；缺省时回退到展示名）。
  , neTags :: [String]
  -- ^ 标签（直接透传注册表 @nTags@）。
  , neParam :: Maybe (Int, Int, Int, String)
  -- ^ 参数四元组 @(min, max, default, label)@；非参数化记号为 'Nothing'。
  , neNotation :: Notation
  -- ^ 原始注册表记号（携带展开函数与后缀）。
  }

-- | 统一展开入口，直接包一层 'OmegaY.Notation.Types.expandNotation'：
--   @neExpand ne text term param@。
neExpand :: NeNotation -> String -> Int -> Int -> Either String String
neExpand = expandNotation . neNotation

-- | 分组元数据：@(组键, 展示名, 简要说明)@，顺序即导航栏建议顺序。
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
  ]

-- | id → 组键登记表。顺序与注册表 @idOrder@ 展示顺序一致；
--   组内记号也按该顺序排列。
groupById :: [(String, String)]
groupById =
  -- Basic 基础序列
  [ ("empty", "Basic"), ("prss", "Basic"), ("pps", "Basic")
  , ("pps4", "Basic"), ("wpps4", "Basic"), ("tpps4", "Basic")
  , ("ewpps4", "Basic"), ("spps4", "Basic"), ("2-pps4", "Basic")
    -- BMS 矩阵系
  , ("bms-v1", "BMS"), ("bms-v2", "BMS"), ("bms-v21", "BMS")
  , ("bms-v22", "BMS"), ("bms-v23", "BMS"), ("bms-v3", "BMS")
  , ("bms-v31", "BMS"), ("bms-v32", "BMS"), ("bms-v33", "BMS")
  , ("bms-v4", "BMS"), ("upms", "BMS")
    -- MRSS / ω-Y 序列系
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
    -- 1ynss（参数化）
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
  ]

-- | 按组键取元数据 @(展示名, 说明)@。
neGroupMeta :: String -> Maybe (String, String)
neGroupMeta g =
  case [ (disp, desc) | (k, disp, desc) <- groupsMeta, k == g ] of
    [(disp, desc)] -> Just (disp, desc)
    _ -> Nothing

-- | 单个 id 查表；注册表中不存在的 id 返回 'Nothing'。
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

-- | 全部记号，顺序与注册表 @idOrder@ 展示顺序一致。
neAll :: [NeNotation]
neAll = mapMaybe neEntry (map fst groupById)

-- | 按 id 快速查找。
neById :: String -> Maybe NeNotation
neById ident = M.lookup ident (M.fromList [(neId x, x) | x <- neAll])

-- | 分组导航：@[(组键, 组内记号)]@，组顺序见 'groupsMeta'，
--   组内保持注册表展示顺序。
neGroups :: [(String, [NeNotation])]
neGroups =
  [ (g, [e | e <- neAll, neGroup e == g])
  | (g, _, _) <- groupsMeta
  ]

-- | 全部组键，顺序同 'neGroups'。
neGroupNames :: [String]
neGroupNames = map (\(g, _, _) -> g) groupsMeta

-- | 记号所属组键（未登记时 'Nothing'）。
neGroupOf :: String -> Maybe String
neGroupOf = flip lookup groupById
