-- Port of TMS2.1.120822 by Alice (TMS2.1-ne-rewritten.js).
-- The engine is transcribed from the JavaScript source; only the
-- notation-facing part (parse, display, FS) is kept here.
module OmegaY.Fam.Tree.Tms21
  ( expandText
  , parse
  , display
  , fs
  , TExpr (..)
  , isLegal
  ) where

import Data.Char (isDigit, isSpace)
import Control.Monad (foldM)
import Data.List (findIndex, foldl', sortOn)
import qualified Data.Map.Strict as M

data Item = Item
  { itPCol :: !Int
  , itPIdx :: !Int
  , itB :: !Int
  , itH :: !Int
  } deriving (Eq, Show)

type Expr = [[Item]]

data TExpr = TLimit | TMat Expr deriving (Eq, Show)

data Pos = Pos { pCol :: !Int, pIdx :: !Int } deriving (Eq, Ord, Show)

emptyIdx, pendingIdx :: Int
emptyIdx = -1
pendingIdx = -2

colAt :: Expr -> Int -> [Item]
colAt e c
  | c < 1 || c > length e = []
  | otherwise = e !! (c - 1)

itemAt :: Expr -> Int -> Int -> Maybe Item
itemAt e c i
  | i < 0 = Nothing
  | otherwise =
      let col = colAt e c
      in if i < length col then Just (col !! i) else Nothing

updateAt :: Int -> a -> [a] -> [a]
updateAt i x xs = take i xs ++ [x] ++ drop (i + 1) xs

setItem :: Expr -> Int -> Int -> Item -> Expr
setItem e c i it = updateAt (c - 1) (updateAt i it (colAt e c)) e

cmpItem :: Item -> Item -> Ordering
cmpItem a b =
  compare (itPCol a) (itPCol b)
    <> compare (itB a) (itB b)
    <> compare (itH a) (itH b)

cmpExpr :: Expr -> Expr -> Ordering
cmpExpr = go
 where
  go [] [] = EQ
  go [] _ = LT
  go _ [] = GT
  go (ca : as) (cb : bs) =
    case cmpCol ca cb of
      EQ -> go as bs
      o -> o
  cmpCol [] [] = EQ
  cmpCol [] _ = LT
  cmpCol _ [] = GT
  cmpCol (x : xs) (y : ys) =
    case cmpItem x y of
      EQ -> cmpCol xs ys
      o -> o

-- ---------------------------------------------------------------- parsing

parse :: String -> Either String TExpr
parse text0 =
  let s = filter (not . isSpace) text0
  in if null s || s == "0"
       then Right (TMat [])
       else if s == "Limit" || s == "Infinity"
         then Right TLimit
         else TMat <$> go s []
 where
  go :: String -> Expr -> Either String Expr
  go [] cols = Right cols
  go ('(' : rest) cols = do
    let (body, after) = takeParens rest
    (col, cols') <- parseCol body cols
    go after (cols ++ [col])
  go _ _ = Left "parse failed; expected '('"

  takeParens :: String -> (String, String)
  takeParens s0 = loop 0 [] s0
   where
    loop _ acc [] = (reverse acc, [])
    loop d acc (c : cs)
      | c == '(' = loop (d + 1) (c : acc) cs
      | c == ')' =
          if d == 0
            then (reverse acc, cs)
            else loop (d - 1) (c : acc) cs
      | otherwise = loop d (c : acc) cs

  parseCol :: String -> Expr -> Either String ([Item], Expr)
  parseCol body cols
    | null body = Right ([], cols)
    | otherwise = foldM step ([], cols) (splitTop body)
   where
    step (col, cs) piece = do
      (it, cs') <- parseBlock piece cs
      Right (col ++ [it], cs')

  splitTop :: String -> [String]
  splitTop = loop 0 [] []
   where
    loop _ cur acc [] =
      let done = reverse cur
      in reverse (if null done then acc else done : acc)
    loop d cur acc (c : cs)
      | c `elem` "([{" = loop (d + 1) (c : cur) acc cs
      | c `elem` ")]}" = loop (d - 1) (c : cur) acc cs
      | c == ',' && d == 0 = loop 0 [] (reverse cur : acc) cs
      | otherwise = loop d (c : cur) acc cs

  parseBlock :: String -> Expr -> Either String (Item, Expr)
  parseBlock piece cols = do
    let (pPart, rest0) = breakOn "^(" piece
    rest <- case rest0 of
      '^' : '(' : xs -> Right xs
      _ -> Left ("parse failed; block " ++ piece)
    (pcol, mpidx) <- parsePHead pPart piece
    (b, h, legacyIdx) <- parseSup rest piece
    let pidxTxt = case mpidx of
          Just x -> Just x
          Nothing -> legacyIdx
    pidx <- resolvePIdx pcol pidxTxt piece cols
    let it = Item pcol pidx b h
    if pcol >= length cols + 1
      then Left ("parse failed; parent column is not on the left: " ++ piece)
      else Right (it, cols)

  breakOn :: String -> String -> (String, String)
  breakOn pat s0 = go [] s0
   where
    go acc [] = (reverse acc, [])
    go acc s@(c : cs)
      | take (length pat) s == pat = (reverse acc, s)
      | otherwise = go (c : acc) cs

  parsePHead :: String -> String -> Either String (Int, Maybe Int)
  parsePHead s piece =
    let (pdigits, r1) = span isDigit s
    in if null pdigits
         then Left ("parse failed; block " ++ piece)
         else case r1 of
           "" -> Right (read pdigits, Nothing)
           ('#' : r2) ->
             let (idigits, r3) = span isDigit r2
             in if null idigits || not (null r3)
                  then Left ("parse failed; block " ++ piece)
                  else Right (read pdigits, Just (read idigits - 1))
           _ -> Left ("parse failed; block " ++ piece)

  parseSup :: String -> String -> Either String (Int, Int, Maybe Int)
  parseSup s piece =
    let (bdigits, r1) = span isDigit s
    in if null bdigits || not (startsWith "^" r1)
         then Left ("parse failed; block superscript " ++ piece)
         else
           let (hdigits, r2) = span isDigit (drop 1 r1)
           in if null hdigits
                then Left ("parse failed; block height " ++ piece)
                else case r2 of
                  ")" -> Right (read bdigits, read hdigits, Nothing)
                  (')' : '#' : r3) ->
                    let (idigits, r4) = span isDigit r3
                    in if null idigits || not (null r4)
                         then Left ("parse failed; block legacy index " ++ piece)
                         else Right (read bdigits, read hdigits, Just (read idigits - 1))
                  _ -> Left ("parse failed; block superscript tail " ++ piece)
   where
    startsWith p q = take (length p) q == p

  resolvePIdx :: Int -> Maybe Int -> String -> Expr -> Either String Int
  resolvePIdx pcol mpidx piece cols =
    let target = colAt cols pcol
    in case mpidx of
      Just want ->
        if want < 0 || want >= length target
          then Left ("parse failed; parent index out of range: " ++ piece)
          else Right want
      Nothing ->
        if null target then Right emptyIdx
        else if length target == 1 then Right 0
        else Left ("parse failed; parent column has "
                   ++ show (length target) ++ " items but no #i: " ++ piece)

-- ---------------------------------------------------------------- display

display :: TExpr -> String
display TLimit = "Limit"
display (TMat e) = concatMap showCol (zip [1 ..] e)
 where
  showCol (_, col) = "(" ++ commaJoin (map showItem col) ++ ")"
  showItem it =
    let sup = "^(" ++ show (itB it) ++ "^" ++ show (itH it) ++ ")"
    in if itPIdx it == emptyIdx
         then show (itPCol it) ++ sup
         else
           let pcol = colAt e (itPCol it)
           in if length pcol == 1
                then show (itPCol it) ++ sup
                else show (itPCol it) ++ "#" ++ show (itPIdx it + 1) ++ sup
  commaJoin [] = ""
  commaJoin [x] = x
  commaJoin (x : xs) = x ++ "," ++ commaJoin xs

-- ---------------------------------------------------------------- legality

isLegal :: TExpr -> Bool
isLegal TLimit = True
isLegal (TMat e) = and
  [ itPCol it >= 1 && itPCol it < k
      && itPIdx it /= pendingIdx
      && (itPIdx it == emptyIdx
          || (itPIdx it >= 0 && itPIdx it < length (colAt e (itPCol it))))
      && itH it >= 1 && itB it >= 0 && itB it < k
      && (case secondParentByItem e it of
            Just p -> pCol p == itB it
            Nothing -> False)
  | (k, col) <- zip [1 ..] e
  , it <- col
  ]

-- secondParent by coordinates (colNo, idx)
secondParent :: Expr -> Int -> Int -> Maybe Pos
secondParent e c i = itemAt e c i >>= secondParentByItem e

secondParentByItem :: Expr -> Item -> Maybe Pos
secondParentByItem e it = go (itPCol it) (itPIdx it)
 where
  go col idx
    | idx == emptyIdx = Just (Pos col emptyIdx)
    | otherwise = do
        t <- itemAt e col idx
        if col == itB it
          then Just (Pos col idx)
          else go (itPCol t) (itPIdx t)

-- ---------------------------------------------------------------- seqOf

seqOf :: Expr -> Int -> Int -> M.Map Int (Item, Int, Int)
seqOf e c i =
  case itemAt e c i of
    Nothing -> M.empty
    Just self ->
      let hSelf = itH self
          spSelf = secondParent e c i
          reaches k =
            case spSelf of
              Nothing -> True
              Just target -> walk (Pos c k)
               where
                walk cur
                  | cur == target = True
                  | pIdx cur == emptyIdx = False
                  | otherwise = case secondParent e (pCol cur) (pIdx cur) of
                      Nothing -> False
                      Just nx -> walk nx
          base = M.singleton hSelf (self, c, i)
          filled = foldl' (stepH reaches c i) base [1 .. hSelf - 1]
          slots = foldl' (fillOne hSelf) filled [1 .. hSelf - 1]
      in slots
 where
  stepH reaches c i m h =
    case [k | k <- [i - 1, i - 2 .. 0]
            , maybe False (\x -> itH x == h) (itemAt e c k)
            , reaches k] of
      k : _ -> M.insert h (maybe (error "seqOf: item vanished") (\x -> (x, c, k)) (itemAt e c k)) m
      [] -> m
  fillOne hMax mm p
    | M.member p mm = mm
    | otherwise =
        case [q | q <- [p + 1 .. hMax], M.member q mm] of
          q : _ -> M.insert p (mm M.! q) mm
          [] -> mm

-- ---------------------------------------------------------------- chains

chainHasPos :: Expr -> Pos -> Maybe Pos -> Bool
chainHasPos e start target = go start
 where
  go cur =
    case target of
      Nothing -> False
      Just t
        | cur == t -> True
        | pCol cur < pCol t -> False
        | pIdx cur == emptyIdx -> False
        | otherwise -> case secondParent e (pCol cur) (pIdx cur) of
            Nothing -> False
            Just nx -> go nx

chainHasPos1 :: Expr -> Pos -> Maybe Pos -> Bool
chainHasPos1 e start target = go start
 where
  go cur =
    case target of
      Nothing -> False
      Just t
        | cur == t -> True
        | pIdx cur == emptyIdx -> False
        | otherwise -> case itemAt e (pCol cur) (pIdx cur) of
            Nothing -> False
            Just it -> go (Pos (itPCol it) (itPIdx it))

chainReachStep :: Expr -> Pos -> Maybe Pos -> (Bool, Maybe Int)
chainReachStep e start target = go start Nothing
 where
  go cur prev =
    case target of
      Nothing -> (False, Nothing)
      Just t
        | cur == t -> (True, fmap itH prev)
        | pCol cur < pCol t -> (False, Nothing)
        | pIdx cur == emptyIdx -> (False, Nothing)
        | otherwise -> case secondParent e (pCol cur) (pIdx cur) of
            Nothing -> (False, Nothing)
            Just nx -> case itemAt e (pCol cur) (pIdx cur) of
              Nothing -> (False, Nothing)
              Just it -> go nx (Just it)

-- ---------------------------------------------------------------- floor

floorFromSeq :: Expr -> Int -> Int -> Int -> Int
floorFromSeq e c i cand =
  foldl' step 0 (M.toList (seqOf e c i))
 where
  step acc (_, (it, vc, vi))
    | vc == c && vi == i = acc
    | itPCol it /= cand = acc
    | itPIdx it == pendingIdx || itPIdx it == emptyIdx = acc
    | otherwise = max acc (itPIdx it)

-- ---------------------------------------------------------------- parent pick

pickParentCopy :: Expr -> Int -> Int -> Maybe Pos -> [Pos] -> Int -> Maybe Int -> Maybe Int -> Bool -> Int -> (Int, Int)
pickParentCopy e candNo srcH ref1 ref2 floor rightEnd forcedPending onlyFinal srcB =
  let cand = colAt e candNo
      n = length cand
  in if n == 0
       then (-1, -1)
       else
         let lo = max 0 (min floor (n - 1))
             hi = maybe (n - 1) (\r -> min r (n - 1)) rightEnd
             usable i = i >= 0 && i < n
             passes01 i = usable i && chainHasPos1 e (Pos candNo i) ref1
             passes02 i =
               usable i && not (null ref2)
                 && all (chainHasPos e (Pos candNo i) . Just) ref2
                 && ownCondition i
             ownCondition i =
               let start = Pos candNo i
                   spA2 = firstToB start
                   firstToB cur
                     | pIdx cur == emptyIdx = Nothing
                     | otherwise = case itemAt e (pCol cur) (pIdx cur) of
                         Nothing -> Nothing
                         Just it
                           | pCol cur == srcB -> Just cur
                           | otherwise -> firstToB (Pos (itPCol it) (itPIdx it))
                   loop2 cur =
                     case spA2 of
                       Nothing -> True
                       Just target
                         | cur == target -> True
                         | pIdx cur == emptyIdx -> True
                         | otherwise -> case itemAt e (pCol cur) (pIdx cur) of
                             Nothing -> True
                             Just it2 ->
                               case secondParent e (pCol cur) (pIdx cur) of
                                 Just sp2 | sp2 == target && itH it2 < srcH -> False
                                 _ -> loop2 (Pos (itPCol it2) (itPIdx it2))
               in case spA2 of
                    Nothing -> False
                    Just _ -> loop2 start
             pending =
               case forcedPending of
                 Just f | f >= 0 -> Just (min f (n - 1))
                 _ | onlyFinal -> Just (n - 1)
                   | otherwise -> case [i | i <- [0 .. hi], passes01 i] of
                       i : _ -> Just i
                       [] -> Nothing
         in case pending of
             Just p ->
               case [i | i <- [lo .. n - 1], passes02 i] of
                 i : _ -> (p, i)
                 [] -> (p, p)
             Nothing -> (-1, -1)

-- ---------------------------------------------------------------- decrement

data Meta = Meta
  { mDec :: Maybe Int
  , mFrom :: Maybe Pos
  , mHT :: Maybe Pos
  , mSrcItem :: Maybe Item
  , mKeepZ :: Bool
  , mSrc :: Maybe Int
  }

data W = W { wItem :: Item, wMeta :: Meta }

noMeta :: Meta
noMeta = Meta Nothing Nothing Nothing Nothing False Nothing

plainW :: Item -> W
plainW it = W it noMeta

viewOf :: Expr -> [W] -> Expr
viewOf src ws = init src ++ [map wItem ws]

decrementWithMap :: Expr -> (Expr, [Int], M.Map Int Int)
decrementWithMap src
  | not (isLegal (TMat src)) = error "decrement: input is not a legal expression"
  | null src = ([], [], M.empty)
  | null (last src) = (init src, [], M.empty)
  | otherwise =
      let l = length src
          last0 = last src
          z = last last0
          zh = itH z
          r1 = itPCol z
          rIdx = itPIdx z
          srcCol = colAt src r1
          seqZ = seqOf src l (length last0 - 1)
          prevSlot = if zh >= 2 then M.lookup (zh - 1) seqZ else Nothing
          keepZ = maybe False (\(_, c, i) -> c == l && i == length last0 - 1) prevSlot
          rest0 = map plainW (init last0)
          r2 = secondParent src l (length last0 - 1)
          r2Ok = case r2 of
            Just p | pIdx p /= emptyIdx -> itemAt src (pCol p) (pIdx p) /= Nothing
            _ -> False
          r2Item = case r2 of
            Just p -> itemAt src (pCol p) (pIdx p)
            Nothing -> Nothing
          sibs =
            case (r2, r2Item) of
              (Just rp, Just ri) | r2Ok ->
                [ (i, c)
                | (i, c) <- zip [0 ..] (colAt src (pCol rp))
                , itPCol c == itPCol ri && itPIdx c == itPIdx ri
                , itH c >= zh
                ]
              _ -> []
          sibsSorted = sortOn (itH . snd) sibs
          rItems =
            [ let fromP = Pos (pCol rp) i
                  srcIt = itemAt src (pCol rp) i
                  ht = secondParent src (pCol rp) i
              in W (Item r1 pendingIdx (itB c) (itH c))
                   (Meta (Just (itH c)) (Just fromP) ht srcIt False Nothing)
            | (rp, _) <- maybe [] (\p -> [(p, ())]) r2
            , r2Ok
            , (i, c) <- sibsSorted
            ]
          keepW =
            [ W (Item (itPCol z) (itPIdx z) (itB z) (zh - 1))
                (noMeta { mKeepZ = True })
            | keepZ
            ]
          copyW =
            [ W (Item (itPCol c) (itPIdx c) (itB c) (itH c)) (noMeta { mSrc = Just i })
            | (i, c) <- zip [0 ..] srcCol
            ]
          ws0 = rest0 ++ keepW ++ rItems ++ copyW
          view0 = viewOf src ws0
          -- keepZ parent
          seqR1 = seqOf view0 r1 rIdx
          slotK = M.lookup (zh - 1) seqR1
          colR1 = colAt view0 r1
          fallback = max 0 (min rIdx (max 0 (length colR1 - 1)))
          keepParent = maybe fallback (\(_, c, i) -> if c == r1 then i else fallback) slotK
          ws1 = map (\w -> if mKeepZ (wMeta w) then w { wItem = (wItem w) { itPIdx = keepParent } } else w) ws0
          ws2 = assign ws1 0
          finalItems = map wItem ws2
          out = init src ++ [finalItems]
          bad = any (\it -> itPIdx it == pendingIdx) finalItems
          lastColIds = [maybe (-1) id (mSrc (wMeta w)) | w <- ws2]
          idMap = M.fromList [(s, p) | (p, w) <- zip [0 ..] ws2, Just s <- [mSrc (wMeta w)]]
      in if bad
           then error ("decrement: undecided parent in column " ++ show l ++ " of " ++ display (TMat src))
           else (out, lastColIds, idMap)
 where
  assign ws i
    | i >= length ws = ws
    | otherwise =
        case mDec (wMeta (ws !! i)) of
          Nothing -> assign ws (i + 1)
          Just _ ->
            let view = viewOf src ws
                w = ws !! i
                it = wItem w
                srcItem = mSrcItem (wMeta w)
                ref1 = fmap (\s -> Pos (itPCol s) (itPIdx s)) srcItem
                floorR = floorFromSeq view (length src) i (itPCol z')
                z' = last (last src)
                r1' = itPCol z'
                rIdx' = itPIdx z'
                ref2 = ref2ListDec src (mFrom (wMeta w))
                ref2Use = if null ref2 then maybe [] (\p -> [p]) (mHT (wMeta w)) else ref2
                (_, parent) = pickParentCopy view r1' (itH it) ref1 ref2Use floorR (Just rIdx') (Just rIdx') False (-1)
                pid = if parent >= 0 then parent else rIdx'
                ws' = updateAt i (w { wItem = it { itPIdx = pid } }) ws
            in assign ws' (i + 1)

ref2ListDec :: Expr -> Maybe Pos -> [Pos]
ref2ListDec src fromPos =
  case fromPos of
    Just (Pos sc si) | sc >= 1 && si >= 0 ->
      let inSubD c2 i2 = walk (Pos c2 i2)
           where
            walk cur
              | pCol cur == sc && pIdx cur == si = True
              | pIdx cur == emptyIdx = False
              | otherwise = case itemAt src (pCol cur) (pIdx cur) of
                  Nothing -> False
                  Just it -> walk (Pos (itPCol it) (itPIdx it))
          subKeys = [ (c2, i2) | c2 <- [1 .. length src], i2 <- [0 .. length (colAt src c2) - 1], inSubD c2 i2 ]
          inKeys (Pos c i) = (c, i) `elem` subKeys
          candidates =
            [ (sp, itH it2)
            | c2 <- [1 .. length src]
            , i2 <- [0 .. length (colAt src c2) - 1]
            , inSubD c2 i2
            , Just it2 <- [itemAt src c2 i2]
            , Just sp <- [secondParent src c2 i2]
            , not (inKeys sp)
            ]
          dedup [] = []
          dedup ((p, h) : xs)
            | any ((== p) . fst) xs = dedup xs
            | otherwise = p : dedup xs
      in dedup candidates
    _ -> []

-- ---------------------------------------------------------------- normalize

normalizeColumnNew :: Expr -> Int -> [Int]
normalizeColumnNew e0 colNo = go e0 0 []
 where
  go e a removed =
    let col = colAt e colNo
    in if a >= length col
         then removed
         else
           let aa = col !! a
               bCands = takeWhile (\k -> itH (col !! k) >= itH aa) [a - 1, a - 2 .. 0]
           in if null bCands
                then go e (a + 1) removed
                else
                  let inSub c2 i2 = walk (Pos c2 i2)
                       where
                        walk cur
                          | pCol cur == colNo && pIdx cur == a = True
                          | pIdx cur == emptyIdx = False
                          | otherwise = case itemAt e (pCol cur) (pIdx cur) of
                              Nothing -> False
                              Just it -> walk (Pos (itPCol it) (itPIdx it))
                      sub = [ Pos c2 i2 | c2 <- [1 .. length e], i2 <- [0 .. length (colAt e c2) - 1], inSub c2 i2 ]
                      subKeys = [ (pCol p, pIdx p) | p <- sub ]
                      checkB candB =
                        all (checkX candB) sub
                      checkX candB (Pos c i) =
                        case itemAt e c i of
                          Nothing -> False
                          Just x ->
                            case secondParent e c i of
                              Nothing -> False
                              Just sp
                                | (pCol sp, pIdx sp) `elem` subKeys -> True
                                | otherwise ->
                                    let (hit, prevH) = chainReachStep e (Pos colNo candB) (Just sp)
                                    in hit && maybe True (>= itH x) prevH
                      okB = [b | b <- bCands, checkB b]
                  in case okB of
                       bIdx : _ ->
                         let bItem = col !! bIdx
                             removedItem = col !! a
                             col1 = take a col ++ drop (a + 1) col
                             e1 = updateAt (colNo - 1) col1 e
                             e2 = map (\c -> map (\it -> if itPCol it == colNo && itPIdx it /= emptyIdx
                                                          then if itPIdx it == a then it { itPIdx = bIdx }
                                                               else if itPIdx it > a then it { itPIdx = itPIdx it - 1 }
                                                               else it
                                                          else it) c) e1
                         in bItem `seq` removedItem `seq` go e2 a (removed ++ [a])
                       [] -> go e (a + 1) removed

-- ---------------------------------------------------------------- extend

data Pick = Pick
  { pkDstCol :: !Int
  , pkDstIdx :: !Int
  , pkSrcCol :: !Int
  , pkSrcIdx :: !Int
  , pkE :: Item
  , pkCand :: Maybe Int
  , pkForced :: Maybe Int
  , pkOnly2 :: Bool
  }

data CoverRec = CoverRec
  { crSplit :: Bool
  , crDst :: Int
  , crSrcIdx :: Int
  , crOldPos :: Int
  , crHCov :: Int
  }

extendAfterDecrement :: Expr -> Expr
extendAfterDecrement src
  | not (isLegal (TMat src)) = error "extension: input is not a legal expression"
  | null src = []
  | null (last src) = let (e, _, _) = decrementWithMap src in e
  | otherwise =
      let l = length src
          z = last (last src)
          r1 = itPCol z
          d = l - r1
          decInfo = decrementWithMap src
          decE = let (e,_,_) = decInfo in e
          lastIds = let (_,l,_) = decInfo in l
          idMap = let (_,_,m) = decInfo in m
          out0 = decE
          -- copy columns r1+1 .. l
          (out1a, copyPos) = copyCols out0
          out1 = out1a
          copyCols o = foldl' addCol (o, M.empty) [r1 + 1 .. l]
           where
            addCol (oAcc, cp) j =
              let dst = j + d
                  oAcc' = oAcc ++ replicate (max 0 (dst - length oAcc)) []
                  srcColJ = colAt src j
                  base = length (colAt oAcc' dst)
                  newItems =
                    [ Item (if itPIdx e == emptyIdx && itB e >= r1 then itPCol e + d else itPCol e)
                           (itPIdx e)
                           (if itB e >= r1 then itB e + d else itB e)
                           (itH e)
                    | e <- srcColJ
                    ]
                  oAcc'' = setCol oAcc' dst (colAt oAcc' dst ++ newItems)
                  cp' = M.insert j (M.fromList (zip [0 ..] [base .. base + length newItems - 1])) cp
              in (oAcc'', cp')
          -- cover heights
          zSeq = seqOf src l (length (last src) - 1)
          hCovH = itH z - 1
          coverHeights = [h | h <- [1 .. l], h == hCovH && h >= 1]
          spZ = secondParent src l (length (last src) - 1)
          transfer p =
            let pc = pCol p
                pi' = pIdx p
            in if pc < r1 then p
               else if pc == r1
                 then if pi' == emptyIdx then Pos l emptyIdx
                      else case M.lookup pi' idMap of
                        Just pos -> Pos l pos
                        Nothing -> case findIndex (== pi') lastIds of
                          Just pos -> Pos l pos
                          Nothing -> p
                 else let newCol = pc + d
                      in if pi' == emptyIdx then Pos newCol emptyIdx
                         else case M.lookup pc copyPos >>= M.lookup pi' of
                           Just pos -> Pos newCol pos
                           Nothing -> p
          -- step 1
          (out2a, picks1) = foldl' link (out1, []) [r1 + 1 .. l]
           where
            link (oAcc, ps) j =
              let dst = j + d
                  cpj = M.findWithDefault M.empty j copyPos
                  step (oA, pA) (i, e) =
                    let pos = cpj M.! i
                        it = colAt oA dst !! pos
                    in if itPCol e == r1
                         then (oA, pA ++ [Pick dst pos j i e Nothing Nothing False])
                         else if itPCol e < r1
                           then (oA, pA)
                           else
                             let pi2 = M.lookup (itPCol e) copyPos >>= M.lookup (itPIdx e)
                                 it' = it { itPCol = itPCol e + d
                                          , itPIdx = maybe (itPIdx e) id pi2 }
                             in (setItem oA dst pos it', pA)
              in foldl' step (oAcc, ps) (zip [0 ..] (colAt src j))
          out2 = out2a
          -- step 2: cover source items
          coverSrc =
            [ (j, i)
            | j <- [r1 + 1 .. l]
            , not (null coverHeights)
            , (i, e) <- zip [0 ..] (colAt src j)
            , hitsR1 j i
            , let spE = secondParent src j i
            , case (spE, spZ) of
                (Just a, Just b) -> a == b
                _ -> False
            , itB e < l
            ]
           where
            hitsR1 j i = go (Pos j i)
             where
              go cur =
                case itemAt src (pCol cur) (pIdx cur) of
                  Nothing -> False
                  Just it
                    | itPCol it == r1 -> True
                    | itPIdx it == emptyIdx -> False
                    | otherwise -> go (Pos (itPCol it) (itPIdx it))
          coverRecs = [ rec | (j, i) <- coverSrc, Just rec <- [mkCover j i] ]
           where
            mkCover j i =
              case (M.lookup j copyPos >>= M.lookup i, itemAt src j i) of
                (Just pos, Just srcIt)
                  | itB srcIt < l
                  , let copyIt = colAt out2 (j + d) !! pos
                  , itB copyIt < l ->
                  if itH srcIt <= hCovH
                    then Just (CoverRec False (j + d) i pos (itH srcIt))
                    else
                      let own = ownHeights j i srcIt
                      in if null own then Nothing
                         else Just (CoverRec True (j + d) i pos (maximum own))
                _ -> Nothing
            ownHeights j i srcIt =
              [ h
              | (h, (v, vc, vi)) <- M.toList (seqOf src j i)
              , h `elem` coverHeights
              , not (vc == j && vi /= i && isSib v)
              ]
             where
              isSib other = itPCol other == itPCol srcIt && itPIdx other == itPIdx srcIt
          -- group and rebuild columns descending
          dstCols = sortOn negate (dedup [crDst r | r <- coverRecs])
          dedup [] = []
          dedup (x : xs) | x `elem` xs = dedup xs | otherwise = x : dedup xs
          (out3a, picks2) = foldl' rebuild (out2, picks1) dstCols
           where
            rebuild (oAcc, ps) dst =
              let srcColNo = dst - d
                  cpj = M.findWithDefault M.empty srcColNo copyPos
                  col = colAt oAcc dst
                  recs = [r | r <- coverRecs, crDst r == dst]
                  before = M.fromListWith (flip (++))
                    [ (crOldPos r, [r]) | r <- recs, crSplit r ]
                  (rebuilt, oldToNew, clonePos) = goBuild 0 [] M.empty M.empty
                   where
                    goBuild i acc om cm
                      | i >= length col = (acc, om, cm)
                      | otherwise =
                          let rs = M.findWithDefault [] i before
                              (acc1, cm1) = foldl' addClone (acc, cm) rs
                              oldPos = length acc1
                              om1 = M.insert i oldPos om
                              acc2 = acc1 ++ [col !! i]
                          in goBuild (i + 1) acc2 om1 cm1
                    addClone (a, cm) r =
                      let pos = length a
                          oPos = crOldPos r
                          it = Item (itPCol (col !! oPos)) (itPIdx (col !! oPos)) l (crHCov r)
                      in (a ++ [it], M.insert (crDst r, crSrcIdx r) pos cm)
                  rebuilt1 = map (\it -> if itPCol it == dst && itPIdx it /= emptyIdx
                                           then it { itPIdx = M.findWithDefault (itPIdx it) (itPIdx it) oldToNew }
                                           else it) rebuilt
                  oAcc1 = setCol oAcc dst rebuilt1
                  oAcc2 = map (\c -> map (\it -> if itPCol it == dst && itPIdx it /= emptyIdx
                                                   then it { itPIdx = M.findWithDefault (itPIdx it) (itPIdx it) oldToNew }
                                                   else it) c) oAcc1
                  ps1 = [ p { pkDstIdx = M.findWithDefault (pkDstIdx p) (pkDstIdx p) oldToNew }
                        | p <- ps, pkDstCol p == dst ]
                        ++ [p | p <- ps, pkDstCol p /= dst]
                  cpj1 = M.map (\v -> M.findWithDefault v v oldToNew) cpj
                  copyPos1 = M.insert srcColNo cpj1 copyPos
                  -- push cover picks
                  (oAcc3, ps2) = foldl' pushCover (oAcc2, ps1) recs
                   where
                    pushCover (oa, pa) r =
                      if crSplit r
                        then
                          let pos = M.findWithDefault (-1) (crDst r, crSrcIdx r) clonePos
                          in if pos < 0 then (oa, pa)
                             else let it = colAt oa dst !! pos

                                      it1 = it { itPIdx = pendingIdx }
                                      oa1 = setItem oa dst pos it1
                                      e = colAt src srcColNo !! crSrcIdx r
                                      cand = if itPCol it1 > r1 then Just (itPCol it1) else Nothing
                                      forced = if itPCol it1 > r1 then Just (itPIdx it1) else Nothing
                                      only2 = itPCol it1 > r1
                                  in if itPCol it1 < r1 then (oa1, pa)
                                     else (oa1, pa ++ [Pick dst pos srcColNo (crSrcIdx r) e cand forced only2])
                        else
                          let pos = M.findWithDefault (-1) (crOldPos r) oldToNew
                          in if pos < 0 then (oa, pa)
                             else
                               let it = colAt oa dst !! pos
                                   it1 = it { itB = l, itPIdx = pendingIdx }
                                   oa1 = setItem oa dst pos it1
                                   e = colAt src srcColNo !! crSrcIdx r
                                   cand = if itPCol it1 > r1 then Just (itPCol it1) else Nothing
                                   forced = if itPCol it1 > r1 then Just (itPIdx it1) else Nothing
                                   only2 = itPCol it1 > r1
                               in if itPCol it1 < r1 then (oa1, pa)
                                  else (oa1, pa ++ [Pick dst pos srcColNo (crSrcIdx r) e cand forced only2])
              in (oAcc2, ps2)
          out3 = out3a
          picksSorted = sortOn (\p -> (pkDstCol p, pkDstIdx p)) picks2
          (out4, errs4) = foldl' settle (out3, []) picksSorted
           where
            settle (oa, errs) p =
              let item = colAt oa (pkDstCol p) !! pkDstIdx p
                  e = pkE p
                  parItem = if itPIdx e == emptyIdx then Nothing else itemAt src (itPCol e) (itPIdx e)
                  ref1 = if itPIdx e == emptyIdx || parItem /= Nothing
                           then Just (transfer (Pos (itPCol e) (itPIdx e)))
                           else Nothing
                  inSubE c2 i2 = walk (Pos c2 i2)
                   where
                    walk cur
                      | pCol cur == pkSrcCol p && pIdx cur == pkSrcIdx p = True
                      | pIdx cur == emptyIdx = False
                      | otherwise = case itemAt src (pCol cur) (pIdx cur) of
                          Nothing -> False
                          Just it -> walk (Pos (itPCol it) (itPIdx it))
                  subKeys = [ (c2, i2) | c2 <- [1 .. length src], i2 <- [0 .. length (colAt src c2) - 1], inSubE c2 i2 ]
                  ref2 = dedup
                    [ transfer sp
                    | c2 <- [1 .. length src]
                    , i2 <- [0 .. length (colAt src c2) - 1]
                    , inSubE c2 i2
                    , Just sp <- [secondParent src c2 i2]
                    , (pCol sp, pIdx sp) `notElem` subKeys
                    , let tp = transfer sp
                    ]
                   where
                    dedup [] = []
                    dedup (x : xs) | x `elem` xs = dedup xs | otherwise = x : dedup xs
                  candNo = maybe l id (pkCand p)
                  floorC = floorFromSeq oa (pkDstCol p) (pkDstIdx p) candNo
                  picked = pickParentCopy oa candNo (itH item) ref1 ref2 floorC Nothing (pkForced p) (pkOnly2 p) (itB item)
                  parent = snd picked
              in if parent >= 0
                   then (setItem oa (pkDstCol p) (pkDstIdx p) (item { itPCol = candNo, itPIdx = parent }), errs)
                   else if null (colAt oa l)
                     then (setItem oa (pkDstCol p) (pkDstIdx p) (item { itPCol = l, itPIdx = emptyIdx }), errs)
                     else (oa, errs ++ [p])
          hasPending = any (\c -> any (\it -> itPIdx it == pendingIdx) c) out4
          hasErr = not (null errs4)
          out5 = if hasPending
                   then error ("extension: undecided parent in " ++ display (TMat src))
                   else if hasErr
                     then error ("extension: no pending parent in column " ++ show l ++ " of " ++ display (TMat src))
                     else out4
          out7 = foldl' norm out5 [l .. l + d]
          norm e dst = if null (colAt e dst) then e else normalizeExpr e dst
          out8 = out7
      in out8

-- Pure normalization that actually returns the rewritten expression.
normalizeExpr :: Expr -> Int -> Expr
normalizeExpr e0 colNo = go e0 0
 where
  go e a =
    let col = colAt e colNo
    in if a >= length col
         then e
         else
           let aa = col !! a
               bCands = takeWhile (\k -> itH (col !! k) >= itH aa) [a - 1, a - 2 .. 0]
           in if null bCands
                then go e (a + 1)
                else
                  let inSub c2 i2 = walk (Pos c2 i2)
                       where
                        walk cur
                          | pCol cur == colNo && pIdx cur == a = True
                          | pIdx cur == emptyIdx = False
                          | otherwise = case itemAt e (pCol cur) (pIdx cur) of
                              Nothing -> False
                              Just it -> walk (Pos (itPCol it) (itPIdx it))
                      sub = [ Pos c2 i2 | c2 <- [1 .. length e], i2 <- [0 .. length (colAt e c2) - 1], inSub c2 i2 ]
                      subKeys = [ (pCol p, pIdx p) | p <- sub ]
                      checkB candB =
                        all (checkX candB) sub
                      checkX candB (Pos c i) =
                        case itemAt e c i of
                          Nothing -> False
                          Just x ->
                            case secondParent e c i of
                              Nothing -> False
                              Just sp
                                | (pCol sp, pIdx sp) `elem` subKeys -> True
                                | otherwise ->
                                    let (hit, prevH) = chainReachStep e (Pos colNo candB) (Just sp)
                                    in hit && maybe True (>= itH x) prevH
                      okB = [b | b <- bCands, checkB b]
                  in case okB of
                       bIdx : _ ->
                         let col1 = take a col ++ drop (a + 1) col
                             e1 = updateAt (colNo - 1) col1 e
                             e2 = map (\c -> map (\it -> if itPCol it == colNo && itPIdx it /= emptyIdx
                                                          then if itPIdx it == a then it { itPIdx = bIdx }
                                                               else if itPIdx it > a then it { itPIdx = itPIdx it - 1 }
                                                               else it
                                                          else it) c) e1
                         in go e2 a
                       [] -> go e (a + 1)

setCol :: Expr -> Int -> [Item] -> Expr
setCol e c col = updateAt (c - 1) col e

-- ---------------------------------------------------------------- FS

limitCols :: Int -> Expr
limitCols n = [[]] ++
  [ [ Item (if i == 1 then 1 else i)
           (if i == 1 then emptyIdx else 0)
           i i
    ]
  | i <- [1 .. n]
  ]

fs :: TExpr -> Int -> TExpr
fs TLimit n = TMat (limitCols (max 0 n))
fs (TMat src) n
  | not (isLegal (TMat src)) = error "FS: input is not a legal expression"
  | null src = TMat []
  | null (last src) = TMat (init src)
  | otherwise =
      let go 0 e = e
          go k e = go (k - 1) (extendAfterDecrement e)
          out = go (max 0 n) src
      in TMat (init out)

expandText :: String -> Int -> String
expandText text term =
  case parse text of
    Left _ -> "parse failed; expected a TMS2.1 expression such as ()(1^(1^1))"
    Right e -> display (fs e term)
