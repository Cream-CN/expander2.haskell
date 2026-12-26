-- Port of notation/upms.hpp; not derived from basmat (see BmsCore.hs).
module OmegaY.Fam.Bms.UpmsCore
  ( upmsExpand
  ) where

import Data.List (foldl')
import qualified Data.IntMap.Strict as IM
import qualified Data.IntSet as IS
import OmegaY.Matrix
import OmegaY.Safe (headDef)

type Cache2 v = IM.IntMap (IM.IntMap v)

lookup2 :: Cache2 v -> Int -> Int -> Maybe v
lookup2 m a b = IM.lookup a m >>= IM.lookup b

insert2 :: Cache2 v -> Int -> Int -> v -> Cache2 v
insert2 m a b v = IM.alter (\mi -> Just (IM.insert b v (maybe IM.empty id mi))) a m


type Cols = [[Int]]

colCount :: Cols -> Int
colCount = length

rowCount :: Cols -> Int
rowCount c
  | null c = 0
  | otherwise = length (headDef [] c)


type AncestorCache = Cache2 IS.IntSet

getBParent :: Cols -> Int -> Int -> AncestorCache -> (Int, AncestorCache)
getBParent m colIdx b cache0 =
  let nr = rowCount m
      rowIdx = b - 1
  in if rowIdx >= nr
       then (-1, cache0)
       else
         let cVal = (m !! colIdx) !! rowIdx
             (ancestors, cache1) = getAAncestors m colIdx (b - 1) cache0
             bestCol = IS.foldl' (\best anc ->
                       if anc >= colIdx
                          then best
                          else let v = (m !! anc) !! rowIdx
                               in if v < cVal && anc > best then anc else best)
                       (-1) ancestors
         in (bestCol, cache1)

getAAncestors :: Cols -> Int -> Int -> AncestorCache -> (IS.IntSet, AncestorCache)
getAAncestors m colIdx a cache0 =
  case lookup2 cache0 colIdx a of
    Just anc -> (anc, cache0)
    Nothing ->
      let (ancestors, cache1) = worklist (IS.singleton colIdx) cache0
       in (ancestors, insert2 cache1 colIdx a ancestors)
  where
    worklist curSet cache1 =
      let current = IS.toList curSet
          (finalSet, cache2) =
            foldl' (\(s, c) col ->
                     let (parent, c') =
                           if a == 0
                             then (if col > 0 then col - 1 else (-1), c)
                             else getBParent m col a c
                     in if parent >= 0 && not (IS.member parent s)
                          then (IS.insert parent s, c')
                          else (s, c'))
                   (curSet, cache1) current
      in if finalSet == curSet
           then (finalSet, cache2)
           else worklist finalSet cache2


data BadRoot = BadRoot
  { brRoot :: !Int
  , brT    :: !Int
  } deriving (Eq, Show)

findBadRoot :: Cols -> AncestorCache -> (Maybe BadRoot, AncestorCache)
findBadRoot m cache0 =
  let nc = colCount m
      nr = rowCount m
      last = m !! (nc - 1)
      t = findT (nr - 1)
      findT r
        | r < 0 = (-1)
        | last !! r /= 0 = r + 1
        | otherwise = findT (r - 1)
  in if t < 0
       then (Nothing, cache0)
       else
         let (root, cache1) = getBParent m (nc - 1) t cache0
         in if root < 0
              then (Nothing, cache1)
              else (Just (BadRoot root t), cache1)


computeDelta :: Cols -> Int -> Int -> [Int]
computeDelta m rootCol t =
  let nr = rowCount m
      last = m !! (length m - 1)
      root = m !! rootCol
  in [ if r + 1 < t then (last !! r) - (root !! r) else 0
     | r <- [0 .. nr - 1]
     ]


type VrCache = Cache2 Int

vrGet :: VrCache -> Int -> Int -> Int
vrGet vr col row = maybe (-1) id (lookup2 vr col row)

vrSet :: VrCache -> Int -> Int -> Int -> VrCache
vrSet vr col row v = insert2 vr col row v


computeVr :: Cols -> Int -> Int -> AncestorCache -> VrCache
computeVr m rootCol t cache0 =
  let nc = colCount m
      alpha = nc - 1
      y = rootCol
      nr = rowCount m
      isInBadPart col row = col >= y && col < alpha && row < t - 1
      getVr col row =
        if not (isInBadPart col row) then -1 else vrGet IM.empty col row
  in fst $ foldl' (\(vr, c) row ->
                      foldl' (\(vr2, c2) col -> processCell vr2 c2 row col)
                             (vr, c) [y .. alpha - 1])
                  (IM.empty, cache0) [0 .. t - 2]
  where
    processCell vr cache row col =
      let k = row + 1
      in if col == y
           then (vrSet vr col row 1, cache)
           else if row == 0
             then (vrSet vr col row 1, cache)
             else
               let (kAnc, cache1) = getAAncestors m col k cache
                   ayk = (m !! y) !! row
                   containsAyk = IS.member y kAnc
                   ancestorHasVr0 =
                     any (\anc ->
                           let gv = if not (isInBadPart' anc row)
                                      then -1
                                      else vrGet vr anc row
                           in gv == 0)
                         (IS.toList kAnc)
                   (bParent, cache2) = getBParent m col k cache1
                   isInBadPart' c r = c >= y && c < alpha && r < t - 1
                   getVr' c r =
                     if not (isInBadPart' c r) then -1 else vrGet vr c r
               in if not containsAyk || ancestorHasVr0 || bParent < 0
                    then (vrSet vr col row 0, cache2)
                    else if bParent /= y
                      then (vrSet vr col row 1, cache2)
                      else
                        let existsWVr0 =
                              any (\w -> getVr' col w == 0) [0 .. row - 1]
                        in if existsWVr0
                             then (vrSet vr col row 0, cache2)
                             else
                               let existsVCond =
                                     any (\vRow ->
                                           let (bp, _) = getBParent m col (vRow + 1) cache2
                                           in bp /= y)
                                         [row + 1 .. t - 2]
                               in if existsVCond
                                    then (vrSet vr col row 0, cache2)
                                    else
                                      let (vr3, cache3) =
                                            doComplex vr cache2 row col k ayk
                                      in (vr3, cache3)
      where
        alpha = colCount m - 1
        y = rootCol
        doComplex vr cache row col k ayk =
          let baseCol = [ if r < row then (m !! col !! r) + 1 else m !! col !! r
                        | r <- [0 .. row] ]
              (u, cache1) = findU row col baseCol cache
          in if u < 0
               then (vrSet vr col row 1, cache)
               else
                 let startX = col
                     endX = u - 2
                     xCols = [ m !! c | c <- [startX .. endX] ]
                     (kAncAlpha, cache2) = getAAncestors m alpha k cache1
                     j = findJ kAncAlpha ayk
                     j' = if j < 0 then alpha + 1 else j
                     startY = j' - 1
                     endY = alpha
                     yCols = [ m !! c | c <- [startY .. endY] ]
                     maxVal = maximum [ v | colV <- m, v <- colV ]
                     xVal = maxVal * 2
                     xc0 = map (take (rowCount m)) xCols
                     xc1 = transformX xc0 xVal row col startX vr [1 .. k - 1]
                     yc0 = map (take (rowCount m)) yCols
                     (yc1, cache3) = transformY yc0 xVal row startY startY [1 .. k - 1] cache2
                     cmp = compareCols xc1 yc1
                     newVal = if cmp < 0 then 0 else 1
                 in (vrSet vr col row newVal, cache3)
          where
            alpha = colCount m - 1
            findU r col bc cacheU = go (col + 1) cacheU
              where
                go c cacheU2
                  | c > alpha = (-1, cacheU2)
                  | otherwise =
                      let (less, cacheU3) = checkRow c bc cacheU2
                      in if less then (c + 1, cacheU3) else go (c + 1) cacheU3
                checkRow c bc cacheU2 = goR 0 cacheU2
                  where
                    goR rIdx cacheU3
                      | rIdx > r = (False, cacheU3)
                      | otherwise =
                          let v = m !! c !! rIdx
                          in if v < bc !! rIdx then (True, cacheU3)
                             else if v > bc !! rIdx then (False, cacheU3)
                             else goR (rIdx + 1) cacheU3
            findJ kAnc ayk = goJ (IS.toList kAnc)
              where
                goJ [] = (-1)
                goJ (anc : rest) =
                  if m !! anc !! row == ayk + 1 then anc + 1 else goJ rest
            transformX xc xVal row col startX vr sList = foldl' applyS xc sList
              where
                applyS xcAcc s =
                  let sRow = s - 1
                      dx = xVal - (m !! col !! sRow)
                  in [ if vrGet vr (startX + xi) sRow == 1
                         then updateAt sRow (colV !! sRow + dx) colV
                         else colV
                     | (xi, colV) <- zip [0 ..] xcAcc ]
            transformY yc xVal row startY origStartY sList cacheTY =
              foldl' (\(ycAcc, cAcc) s ->
                       let sRow = s - 1
                           dy = xVal - (m !! startY !! sRow)
                           (ycNew, cNew) =
                             foldl' (\(yAcc, cAcc2) yi ->
                                      let origCol = startY + yi
                                          (sAnc, cAcc3) = getAAncestors m origCol s cAcc2
                                      in if origCol == startY || IS.member startY sAnc
                                           then (updateAt sRow ((yAcc !! yi) !! sRow + dy) (yAcc !! yi) : take yi yAcc ++ drop (yi+1) yAcc, cAcc3)
                                           else (yAcc, cAcc3))
                                   (ycAcc, cAcc) [0 .. length ycAcc - 1]
                       in (reverse ycNew, cNew))
                     (reverse yc, cacheTY) sList
            compareCols xc yc =
              let mc = min (length xc) (length yc)
                  goCI ci
                    | ci >= mc =
                        if length xc < length yc then (-1)
                        else if length xc > length yc then 1
                        else 0
                    | otherwise =
                        let mr = min (length (xc !! ci)) (length (yc !! ci))
                            goRI ri
                              | ri >= mr =
                                  if length (xc !! ci) < length (yc !! ci) then (-1)
                                  else if length (xc !! ci) > length (yc !! ci) then 1
                                  else goCI (ci + 1)
                              | otherwise =
                                  let xv = xc !! ci !! ri
                                      yv = yc !! ci !! ri
                                  in if xv < yv then (-1)
                                     else if xv > yv then 1
                                     else goRI (ri + 1)
                        in goRI 0
              in goCI 0
            updateAt i v xs = take i xs ++ [v] ++ drop (i + 1) xs


generateBh :: Cols -> [Int] -> Int -> Int -> Int -> VrCache -> Cols
generateBh bCols delta t h rootCol vr =
  [ [ let k = if r + 1 < t && vrGet vr origCol r == 1 then 1 else 0
      in colV !! r + h * (delta !! r) * k
    | r <- [0 .. nr - 1]
    ]
  | (ci, colV) <- zip [0 ..] bCols
  , let origCol = rootCol + ci
  ]
  where
    nr = rowCount bCols


upmsExpand :: Matrix -> Int -> Matrix
upmsExpand m term
  | matRows m == 0 || matCols m == 0 = emptyMatrix
  | term < 1 = emptyMatrix
  | otherwise =
      let nr = matRows m
          nc = matCols m
          cols0 = [ [ matAt m r c | r <- [0 .. nr - 1] ] | c <- [0 .. nc - 1] ]
          lastAllZero = all (== 0) (last cols0)
      in if lastAllZero
           then
             let cols1 = init cols0
             in colsToMatrix cols1
           else
             let (bad, cache1) = findBadRoot cols0 IM.empty
             in case bad of
                  Nothing -> emptyMatrix
                  Just (BadRoot root t) ->
                    let gCols = take root cols0
                        bCols = take (nc - root - 1) (drop root cols0)
                        delta = computeDelta cols0 root t
                        vr = computeVr cols0 root t cache1
                        resultCols =
                          gCols
                          ++ bCols
                          ++ concat [ generateBh bCols delta t h root vr
                                   | h <- [1 .. term]
                                   ]
                    in colsToMatrix resultCols

colsToMatrix :: Cols -> Matrix
colsToMatrix cols
  | null cols = emptyMatrix
  | otherwise =
      let nr = rowCount cols
      in fromColumns [ take nr (c ++ repeat 0) | c <- cols ]
