-- Port of the OmegaMN 1.1 prototype (OmegaMN-ver-1.1-试作.js) by 忆汐Re1i and GPT-6 Astra.
-- Only the plain fundamental sequence is ported: the prototype's FS_short,
-- FS_fast and Limit sentinel are not reachable in this project.
module OmegaY.Fam.Mn.OmegaMnV11
  ( omegaMnV11Notation
  , expandText
  ) where

import Control.Monad (filterM, foldM, forM, forM_, unless, when)
import Control.Monad.State.Strict (StateT, get, put, runStateT)
import Control.Monad.Trans.Class (lift)
import Data.Char (isDigit, isSpace, toLower)
import Data.List (intercalate, isPrefixOf)
import qualified Data.Map.Strict as M

import OmegaY.Notation.Types (Notation, textNotation)

-- ---------------------------------------------------------------------------
-- limits

maxOps, maxColumns, maxDepthLimit, maxFSIndex, maxInputLength :: Int
maxOps = 2000000
maxColumns = 20000
maxDepthLimit = 256
maxFSIndex = 1000
maxInputLength = 200000

-- | Operation budget, threaded like the reference context object.
type C a = StateT Int (Either String) a

tick :: C ()
tick = do
  n <- get
  if n >= maxOps then lift (Left "RESOURCE_LIMIT") else put (n + 1)

depthCheck :: Int -> C ()
depthCheck d = when (d > maxDepthLimit) (lift (Left "RESOURCE_LIMIT"))

columnsCheck :: Int -> C ()
columnsCheck n = when (n > maxColumns) (lift (Left "RESOURCE_LIMIT"))

indexCheck :: Int -> C ()
indexCheck n
  | n < 0 = lift (Left "BAD_INTEGER")
  | n > maxFSIndex = lift (Left "RESOURCE_LIMIT")
  | otherwise = pure ()

-- | Run an action and keep its budget only when it succeeds; canonicalisation
-- treats NOT_PRSS / NON_FOREST as "not a single-row PrSS".
tryM :: C a -> C (Either String a)
tryM act = do
  n <- get
  case runStateT act n of
    Left e -> pure (Left e)
    Right (a, n') -> put n' >> pure (Right a)

-- ---------------------------------------------------------------------------
-- CNF ordinals

data Cnf = Cnf [(Cnf, Int)]
  deriving (Eq, Show)

ordZero, ordOne :: Cnf
ordZero = Cnf []
ordOne = Cnf [(Cnf [], 1)]

isOneCnf :: Cnf -> Bool
isOneCnf (Cnf [(Cnf [], 1)]) = True
isOneCnf _ = False

cmpCnf :: Cnf -> Cnf -> C Ordering
cmpCnf (Cnf a) (Cnf b) = go a b
  where
    go [] [] = pure EQ
    go [] _ = pure LT
    go _ [] = pure GT
    go ((ea, ca) : as) ((eb, cb) : bs) = do
      tick
      o <- cmpCnf ea eb
      case o of
        EQ -> case compare ca cb of
          EQ -> go as bs
          o2 -> pure o2
        _ -> pure o

cmpCnfPure :: Cnf -> Cnf -> Ordering
cmpCnfPure (Cnf a) (Cnf b) = go a b
  where
    go [] [] = EQ
    go [] _ = LT
    go _ [] = GT
    go ((ea, ca) : as) ((eb, cb) : bs) = case cmpCnfPure ea eb of
      EQ -> case compare ca cb of
        EQ -> go as bs
        o2 -> o2
      o -> o

checkCnf :: Cnf -> C ()
checkCnf (Cnf ms0) = go ms0 Nothing
  where
    go [] _ = pure ()
    go ((e, c) : rest) prev = do
      when (c < 1) (lift (Left "BAD_INTEGER"))
      checkCnf e
      case prev of
        Nothing -> go rest (Just e)
        Just p -> do
          o <- cmpCnf p e
          when (o /= GT) (lift (Left "BAD_CNF"))
          go rest (Just e)

addCnf :: Cnf -> Cnf -> C Cnf
addCnf a b = case b of
  Cnf [] -> pure a
  Cnf ((eb, cb) : bTail) -> do
    tick
    let Cnf aMon = a
        kept = popBelow aMon eb
    pure . Cnf $
      case kept of
        [] -> (eb, cb) : bTail
        _ -> case last kept of
          (e, c)
            | cmpCnfPure e eb == GT -> kept ++ ((eb, cb) : bTail)
            | otherwise -> init kept ++ [(e, c + cb)] ++ bTail
  where
    popBelow (x : xs) e = case cmpCnfPure (fst x) e of
      LT -> popBelow xs e
      _ -> x : xs
    popBelow [] _ = []

fsCnf :: Cnf -> Int -> C Cnf
fsCnf (Cnf o0) n = case reverse o0 of
  [] -> pure (Cnf [])
  (lastT : rest) -> do
    tick
    let head0 = reverse rest
        head1 =
          if snd lastT > 1
            then head0 ++ [(fst lastT, snd lastT - 1)]
            else head0
    case fst lastT of
      Cnf [] -> pure (Cnf head1)
      Cnf exps -> case reverse exps of
        (tailT : _)
          | fst tailT == Cnf [] ->
              if n == 0
                then pure (Cnf head1)
                else do
                  e' <- fsCnf (fst lastT) 0
                  pure (Cnf (head1 ++ [(e', n)]))
        _ -> do
          e' <- fsCnf (fst lastT) n
          pure (Cnf (head1 ++ [(e', 1)]))

tower :: Int -> C Cnf
tower n = foldM (\o i -> tick >> depthCheck (i + 1) >> pure (Cnf [(o, 1)])) ordOne [1 .. n]

cnfText :: Cnf -> String
cnfText (Cnf []) = "0"
cnfText (Cnf ms0) = intercalate "+" (map term ms0)
  where
    term (e, c)
      | e == Cnf [] = show c
      | otherwise =
          "ω"
            ++ (if isOneCnf e then "" else "^{" ++ cnfText e ++ "}")
            ++ (if c /= 1 then show c else "")

-- ---------------------------------------------------------------------------
-- expressions

data Row = RCnf Cnf | RMn Expr
  deriving (Eq, Show)

type Item = (Int, Row)

type Expr = [[Item]]

rowIsZero :: Row -> Bool
rowIsZero (RCnf (Cnf [])) = True
rowIsZero _ = False

cnfToMN :: Cnf -> Expr
cnfToMN o0 = snd (emitCnf o0 0 0 [])
  where
    emitCnf (Cnf []) _ i acc = (i, acc)
    emitCnf (Cnf ((e, c) : rest)) p i acc =
      let (i1, acc1) = emitTimes c e p i acc
       in emitCnf (Cnf rest) p i1 acc1
    emitTimes 0 _ _ i acc = (i, acc)
    emitTimes k e p i acc =
      let i' = i + 1
          col = if p == 0 then [] else [(p, RCnf ordOne)]
          (ir, accr) = emitCnf e i' i' (acc ++ [col])
       in emitTimes (k - 1) e p ir accr

-- | Parent array (1-based, 0 = root) and subtree end index per column.
forest :: Expr -> C ([Int], M.Map Int Int)
forest e = go 1 [] [] M.empty
  where
    n = length e
    parentAt i = case e !! (i - 1) of
      [] -> 0
      (t : _) -> fst t
    go i stack pars ends
      | i > n =
          let ends' = foldl (\m sid -> M.insert sid n m) ends stack
           in pure (reverse pars, ends')
      | otherwise = do
          tick
          let p = parentAt i
          (stack', ends') <- pop p i stack ends
          when (p > 0 && null stack') (lift (Left "NON_FOREST"))
          depthCheck (length stack' + 1)
          go (i + 1) (i : stack') (p : pars) ends'
    pop p i st ends = case st of
      [] -> pure ([], ends)
      (top : rest)
        | top == p -> pure (st, ends)
        | otherwise -> pop p i rest (M.insert top (i - 1) ends)

kidsOf :: [Int] -> Int -> [Int]
kidsOf pars i = [ j + 1 | (j, p) <- zip [0 ..] pars, p == i ]

-- | Single-row PrSS back-translation; NOT_PRSS / NON_FOREST when it is not one.
mnToCNF :: Expr -> C Cnf
mnToCNF e = do
  forM_ e $ \col -> do
    tick
    unless
      ( null col
          || (case col of [(_, RCnf o)] -> isOneCnf o; _ -> False)
      )
      (lift (Left "NOT_PRSS"))
  (pars, _) <- forest e
  let kids = kidsOf pars
  readIds kids 0 (kids 0)
  where
    readIds kids depth ids = do
      depthCheck depth
      let step acc [] = pure (Cnf acc)
          step acc (i : rest) = do
            tick
            expn <- readIds kids (depth + 1) (kids i)
            case acc of
              [] -> step [(expn, 1)] rest
              _ -> case last acc of
                (pe, pc) -> do
                  o <- cmpCnf pe expn
                  when (o == LT) (lift (Left "NOT_PRSS"))
                  if o == EQ
                    then step (init acc ++ [(pe, pc + 1)]) rest
                    else step (acc ++ [(expn, 1)]) rest
      step [] ids

-- ---------------------------------------------------------------------------
-- rows as terms

view :: Row -> C Expr
view (RMn e) = pure e
view (RCnf o) = do
  tick
  pure [[(p, RCnf ordOne) | (p, _) <- col] | col <- cnfToMN o]

compareRow :: Row -> Row -> C Ordering
compareRow (RCnf a) (RCnf b) = tick >> cmpCnf a b
compareRow a b = do
  ea <- view a
  eb <- view b
  compareExpr ea eb

compareExpr :: Expr -> Expr -> C Ordering
compareExpr a b = tick >> go a b
  where
    go [] [] = pure EQ
    go [] _ = pure LT
    go _ [] = pure GT
    go (ca : as) (cb : bs) = do
      o <- goCol ca cb
      case o of
        EQ -> go as bs
        _ -> pure o
    goCol [] [] = pure EQ
    goCol [] _ = pure LT
    goCol _ [] = pure GT
    goCol ((pa, xa) : is) ((pb, xb) : js) = do
      tick
      if pa /= pb
        then pure (compare pa pb)
        else do
          o <- compareRow xa xb
          case o of
            EQ -> goCol is js
            _ -> pure o

checkRow :: Row -> Int -> C ()
checkRow (RCnf o) _ = checkCnf o
checkRow (RMn e) d = checkExpr e (d + 1)

checkExpr :: Expr -> Int -> C ()
checkExpr e d = do
  tick
  depthCheck d
  columnsCheck (length e)
  forM_ (zip [0 ..] e) $ \(i, col) -> do
    forM_ (zip [0 ..] col) $ \(j, (p, x)) -> do
      tick
      when (p < 1) (lift (Left "BAD_INTEGER"))
      when (p >= i + 1) (lift (Left "ILLEGAL"))
      checkRow x (d + 1)
      when (rowIsZero x) (lift (Left "ILLEGAL"))
      when (j > 0) $ do
        let (pPrev, xPrev) = col !! (j - 1)
        when (pPrev <= p) (lift (Left "ILLEGAL"))
        o <- compareRow xPrev x
        when (o /= LT) (lift (Left "ILLEGAL"))

-- | A row that is a single-row PrSS becomes a CNF row; anything else stays a
-- nested column row.
canonical :: Expr -> C Row
canonical e
  | all smallCol e = do
      r <- tryM (mnToCNF e)
      case r of
        Right o -> pure (RCnf o)
        Left code
          | code `elem` ["NOT_PRSS", "NON_FOREST"] -> pure (RMn e)
          | otherwise -> lift (Left code)
  | otherwise = pure (RMn e)
  where
    smallCol [] = True
    smallCol [(_, RCnf o)] = isOneCnf o
    smallCol _ = False

-- ---------------------------------------------------------------------------
-- shifting (the reflection transport of the reference's actionRow)

-- | One transport frame: the maps that remember emitted and copied columns.
data Frame = Frame
  { frL :: M.Map Int Int
  , frH :: M.Map Int Int
  , frOut :: Expr
  }

-- | Actions running inside a frame; frame 0 is the outermost one.
type Act = StateT (Int, [Frame]) (Either String)

runActWith :: Act a -> C a
runActWith m = do
  o <- get
  case runStateT m (o, []) of
    Left e -> lift (Left e)
    Right (a, (o', _)) -> put o' >> pure a

liftC :: C a -> Act a
liftC m = do
  (o, fs) <- get
  case runStateT m o of
    Left e -> lift (Left e)
    Right (a, o') -> put (o', fs) >> pure a

modFrame :: Int -> (Frame -> Frame) -> Act ()
modFrame idx g = do
  (o, fs) <- get
  put
    ( o
    , case splitAt idx fs of
        (pre, fr : post) -> pre ++ (g fr : post)
        _ -> fs
    )

type CoeffMap = Int -> C Int

type CoeffAct = Int -> Act Int

stepMap :: Int -> Int -> CoeffMap
stepMap a d q = if q > a then pure (q + d) else pure q

mapCnfM :: Cnf -> CoeffMap -> C Cnf
mapCnfM (Cnf ms0) f =
  Cnf
    <$> forM ms0 (\(e, c) -> do
          tick
          e' <- mapCnfM e f
          c' <- f c
          when (c' < 1) (lift (Left "BAD_INTEGER"))
          pure (e', c'))

mapCnfA :: Cnf -> CoeffAct -> Act Cnf
mapCnfA (Cnf ms0) f =
  Cnf
    <$> forM ms0 (\(e, c) -> do
          liftC tick
          e' <- mapCnfA e f
          c' <- f c
          when (c' < 1) (lift (Left "BAD_INTEGER"))
          pure (e', c'))

-- | Two sibling subtrees are the same block when the later one is the exact
-- reflection transport of the earlier one.
sameBlockC :: Expr -> M.Map Int Int -> Int -> Int -> C Bool
sameBlockC e ends r nxt
  | endOf r - r /= endOf nxt - nxt = pure False
  | otherwise = loopK 0
  where
    n = length e
    endOf i = M.findWithDefault n i ends
    d = nxt - r
    loopK k
      | k > endOf r - r = pure True
      | otherwise =
          let ac = e !! (r + k - 1)
              bc = e !! (nxt + k - 1)
           in if length ac /= length bc
                then pure False
                else loopJ k ac bc 0
    loopJ k ac bc j
      | j >= length ac = loopK (k + 1)
      | otherwise = do
          tick
          let (pa, xa) = ac !! j
              (pb, xb) = bc !! j
          if (if pa >= r then pa + d else pa) /= pb
            then pure False
            else do
              shifted <- shiftRow xa r d
              o <- compareRow shifted xb
              if o /= EQ then pure False else loopJ k ac bc (j + 1)

actionRow :: Row -> CoeffMap -> C Row
actionRow (RCnf o) f = tick >> (RCnf <$> mapCnfM o f)
actionRow (RMn e) f = tick >> (canonical =<< actionExpr e f)

actionRowA :: Row -> CoeffAct -> Act Row
actionRowA (RCnf o) f = liftC tick >> (RCnf <$> mapCnfA o f)
actionRowA (RMn e) f = liftC tick >> (canonicalA =<< actionExprA e f)

canonicalA :: Expr -> Act Row
canonicalA = liftC . canonical

actionExpr :: Expr -> CoeffMap -> C Expr
actionExpr e f = runActWith (actionExprA e (liftC . f))

actionExprA :: Expr -> CoeffAct -> Act Expr
actionExprA e f = do
  liftC tick
  (o0, fs0) <- get
  let idx = length fs0
  put (o0, fs0 ++ [Frame M.empty M.empty []])
  (pars, ends) <- liftC (forest e)
  let kids = kidsOf pars
      roots = kids 0
      sameBlock r nxt = liftC (sameBlockC e ends r nxt)
      groupList :: [Int] -> Act [[Int]]
      groupList list = case list of
        [] -> pure []
        (first : rest) -> do
          (grp, rest') <- takeGroup first rest
          more <- groupList rest'
          pure ((first : grp) : more)
      takeGroup :: Int -> [Int] -> Act ([Int], [Int])
      takeGroup first (x : xs) = do
        ok <- sameBlock first x
        if ok
          then do
            (grp, rest') <- takeGroup first xs
            pure (x : grp, rest')
          else pure ([], x : xs)
      takeGroup _ [] = pure ([], [])
      relocAt old fresh q
        | q > old = pure (q + fresh - old)
        | otherwise = do
            (_, fs) <- get
            case M.lookup q (frH (fs !! idx)) of
              Just v -> pure v
              Nothing -> lift (Left "RELOCATION")
      renderList :: [Int] -> Int -> Act ()
      renderList list dpt = do
        liftC (depthCheck dpt)
        gs <- groupList list
        forM_ gs $ \grp -> do
          let lenG = length grp
          count <- f lenG
          when (count < lenG) (lift (Left "BAD_INTEGER"))
          forM_ grp (\node -> render node False dpt)
          forM_ [lenG .. count - 1] (\_ -> render (last grp) True dpt)
      render :: Int -> Bool -> Int -> Act ()
      render node copyRoot dpt = do
        liftC tick
        liftC (depthCheck dpt)
        (_, fs1) <- get
        let fresh = length (frOut (fs1 !! idx)) + 1
        liftC (columnsCheck fresh)
        modFrame idx (\fr -> fr {frL = M.insert node fresh (frL fr)})
        unless copyRoot (modFrame idx (\fr -> fr {frH = M.insert node fresh (frH fr)}))
        col' <- forM (e !! (node - 1)) $ \(p, x) -> do
          (_, fs2) <- get
          case M.lookup p (frL (fs2 !! idx)) of
            Nothing -> lift (Left "RELOCATION")
            Just pn
              | pn >= fresh -> lift (Left "RELOCATION")
              | otherwise -> do
                  x' <- actionRowA x (relocAt node fresh)
                  pure (pn, x')
        modFrame idx (\fr -> fr {frOut = col' : frOut fr})
        renderList (kids node) (dpt + 1)
  renderList roots 0
  (o1, fs3) <- get
  let out = case reverse fs3 of
        (fr : _) -> frOut fr
        _ -> []
  put (o1, init fs3)
  pure (reverse out)

shiftRow :: Row -> Int -> Int -> C Row
shiftRow x a d
  | d == 0 = pure x
  | otherwise = actionRow x (stepMap a d)

-- ---------------------------------------------------------------------------
-- fundamental sequence

rowFS :: Row -> Int -> C Row
rowFS (RCnf o) n = RCnf <$> fsCnf o n
rowFS (RMn e) n = canonical =<< fsRaw e n

down :: Expr -> C Expr
down e0 = do
  tick
  when (null e0 || null (last e0)) (lift (Left "DOMAIN"))
  let col = last e0
      lastIt = last col
      nextCol = init col
      a0 = fst lastIt
  lower <- rowFS (snd lastIt) (length e0 - 1)
  ok1 <-
    if rowIsZero lower
      then pure False
      else case reverse nextCol of
        [] -> pure True
        (t : _) -> (== LT) <$> compareRow (snd t) lower
  above <- filterM (\t -> (/= LT) <$> compareRow (snd t) (snd lastIt)) (e0 !! (a0 - 1))
  pure (init e0 ++ [nextCol ++ (if ok1 then [(a0, lower)] else []) ++ above])

rfl :: Expr -> Bool -> C Expr
rfl e0 omit = do
  downed <- down e0
  let l = length e0
      lastIt = last (last e0)
      a0 = fst lastIt
      d = l - a0
      endI = if omit then l - 1 else l
  columnsCheck (l + endI - a0)
  copied <- forM [a0 .. endI - 1] $ \i -> do
    tick
    forM (e0 !! i) $ \(p, x) -> do
      let p' = if p >= a0 then p + d else p
      x' <- shiftRow x a0 d
      pure (p', x')
  pure (downed ++ copied)

fsRaw :: Expr -> Int -> C Expr
fsRaw e0 n
  | null e0 = pure []
  | n == 0 = pure (init e0)
  | null (last e0) = pure (init e0)
  | otherwise = do
      out <- foldM (\acc _ -> rfl acc False) e0 [1 .. n - 1]
      rfl out True

-- ---------------------------------------------------------------------------
-- display

exprText :: Expr -> String
exprText e
  | null e = "0"
  | otherwise = concatMap colText e
  where
    colText col = "(" ++ intercalate ";" (map itemText col) ++ ")"
    itemText (p, x) = show p ++ ":" ++ rowText x
    rowText (RCnf o) = cnfText o
    rowText (RMn cols) = exprText cols

-- ---------------------------------------------------------------------------
-- parsing

skipW :: String -> Int -> Int
skipW s i
  | i < length s && isSpace (s !! i) = skipW s (i + 1)
  | otherwise = i

takeS :: String -> Int -> String -> Maybe Int
takeS s i str =
  let j = skipW s i
   in if str `isPrefixOf` drop j s then Just (j + length str) else Nothing

expectS :: String -> Int -> String -> C Int
expectS s i str = case takeS s i str of
  Just j -> pure j
  Nothing -> lift (Left "SYNTAX")

readNat :: String -> Int -> Maybe (Int, Int)
readNat s i =
  let j = skipW s i
      ds = takeWhile isDigit (drop j s)
   in if null ds then Nothing else Just (read ds, j + length ds)

-- | omega / w aliases and the multiplication sign, as in the reference reader.
normalize :: String -> String
normalize [] = []
normalize s@(c : rest)
  | c == 'ω' = 'ω' : normalize rest
  | c == '·' || c == '×' = '*' : normalize rest
  | isAlpha c =
      let (word, r) = span isAlpha s
       in if map toLower word `elem` ["w", "omega"]
            then 'ω' : normalize r
            else word ++ normalize r
  | otherwise = c : normalize rest
  where
    isAlpha ch = (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z')

finite :: Int -> Cnf
finite n = if n == 0 then ordZero else Cnf [(Cnf [], n)]

pOrdinal :: String -> Int -> C (Cnf, Int)
pOrdinal s i0 = do
  (m, i1) <- pMono s i0 True
  loop m i1
  where
    loop acc i = case takeS s i "+" of
      Nothing -> pure (acc, i)
      Just k -> do
        (m', i') <- pMono s k True
        acc' <- addCnf acc m'
        loop acc' i'

-- | Monomial reader: finite, bracketed ordinal, or omega power with coefficient.
pMono :: String -> Int -> Bool -> C (Cnf, Int)
pMono s i allowCoeff
  | Just (n, j) <- readNat s i = pure (finite n, j)
  | Just j <- takeS s i "(" = do
      (o, k) <- pOrdinal s j
      k2 <- expectS s k ")"
      pure (o, k2)
  | Just j <- takeS s i "ω" = do
      towerAt j >>= \mt -> case mt of
        Just (o, k) -> pure (o, k)
        Nothing -> do
          (exp0, k1) <- omegaExponent s j
          (coeff, k2) <- omegaCoefficient s k1 allowCoeff
          pure (if coeff == 0 then ordZero else Cnf [(exp0, coeff)], k2)
  | otherwise = lift (Left "SYNTAX")
  where
    omegaExponent sIn j0 =
      case takeS sIn j0 "^" of
            Nothing -> pure (ordOne, j0)
            Just k -> case takeS sIn k "{" of
              Just k2 -> do
                (o, k3) <- pOrdinal sIn k2
                k4 <- expectS sIn k3 "}"
                pure (o, k4)
              Nothing -> case takeS sIn k "(" of
                Just k2 -> do
                  (o, k3) <- pOrdinal sIn k2
                  k4 <- expectS sIn k3 ")"
                  pure (o, k4)
                Nothing -> pMono sIn k False
    towerAt j0 = case takeS s j0 "↑↑" of
      Just k -> towerAt' k
      Nothing -> case takeS s j0 "^^" of
        Just k -> towerAt' k
        Nothing -> pure Nothing
      where
        towerAt' k = do
          (n, k') <- case readNat s k of
            Just r -> pure r
            Nothing -> lift (Left "SYNTAX")
          o <- tower n
          pure (Just (o, k'))
    omegaCoefficient sIn k allow
      | not allow = pure (1, k)
      | otherwise = case takeS sIn k "*" of
          Just k2 -> case readNat sIn k2 of
            Just r -> pure r
            Nothing -> lift (Left "SYNTAX")
          Nothing -> case readNat sIn k of
            Just (n, k') -> pure (n, k')
            Nothing -> pure (1, k)

-- | Text of a row starts a nested column row only when it is an empty column.
emptyRowStart :: String -> Int -> Maybe Int
emptyRowStart s i = case takeS s i "(" of
  Nothing -> Nothing
  Just j -> case takeS s j ")" of
    Just k -> Just k
    Nothing -> Nothing

-- | Scan an ordinal until a top-level row terminator, balancing brackets.
scanRow :: String -> Int -> (String, Int)
scanRow s i0 = go i0 (0 :: Int) (0 :: Int)
  where
    go :: Int -> Int -> Int -> (String, Int)
    go i p b
      | i >= length s = (take (i - i0) (drop i0 s), i)
      | c == '(' = go (i + 1) (p + 1) b
      | c == ')' =
          if p == 0 && b == 0 then (take (i - i0) (drop i0 s), i) else go (i + 1) (p - 1) b
      | c == '{' = go (i + 1) p (b + 1)
      | c == '}' =
          if b > 0
            then go (i + 1) p (b - 1)
            else if p == 0 then (take (i - i0) (drop i0 s), i) else go (i + 1) p b
      | p == 0 && b == 0 && (c == ';' || c == ',') = (take (i - i0) (drop i0 s), i)
      | otherwise = go (i + 1) p b
      where
        c = if i < length s then s !! i else ' '

pRow :: String -> Int -> C (Row, Int)
pRow s i0 = do
  let i = skipW s i0
  case takeS s i "{" of
    Just j -> do
      (x, k) <- pRow s j
      k2 <- expectS s k "}"
      pure (x, k2)
    Nothing -> case emptyRowStart s i of
      Just _ -> do
        (e, k) <- pCols s i 1
        canonical e >>= \x -> pure (x, k)
      Nothing -> do
        let (txt, k) = scanRow s i
        when (null (dropWhile isSpace txt)) (lift (Left "SYNTAX"))
        o <- pOrdinalText txt
        pure (RCnf o, k)

pOrdinalText :: String -> C Cnf
pOrdinalText txt = do
  let s = normalize txt
  (o, i) <- pOrdinal s 0
  when (skipW s i < length s) (lift (Left "SYNTAX"))
  pure o

pCols :: String -> Int -> Int -> C (Expr, Int)
pCols s i0 d = do
  depthCheck d
  go i0 []
  where
    go i acc = case takeS s i "(" of
      Nothing -> pure (reverse acc, i)
      Just j -> do
        tick
        case takeS s j ")" of
          Just k -> do
            columnsCheck (length acc + 1)
            go k ([] : acc)
          Nothing -> do
            (its, k) <- items j
            k2 <- expectS s k ")"
            columnsCheck (length acc + 1)
            go k2 (its : acc)
    items i = do
      (it, j) <- oneItem i
      rest j [it]
    rest i acc = case takeS s i ";" of
      Just j -> more i j acc
      Nothing -> case takeS s i "," of
        Just j -> more i j acc
        Nothing -> pure (reverse acc, i)
    more _ j acc = do
      (it, j') <- oneItem j
      rest j' (it : acc)
    oneItem i = do
      let i0' = skipW s i
      case readNat s i0' of
        Nothing -> lift (Left "SYNTAX")
        Just (p, j) -> do
          j1 <- expectS s j ":"
          (x, k) <- pRow s j1
          pure ((p, x), k)

parseText :: String -> C Expr
parseText txt = do
  let s = dropWhile isSpace txt
  if null s || s == "0"
    then pure []
    else do
      (e, i) <- pCols s 0 1
      when (skipW s i < length s) (lift (Left "SYNTAX"))
      checkExpr e 0
      pure e

-- ---------------------------------------------------------------------------
-- the notation

expandText :: String -> Int -> String
expandText text term = case runStateT (run text term) 0 of
  Left code -> "ERR:" ++ code
  Right (out, _) -> out
  where
    run t n = do
      when (length t > maxInputLength) (lift (Left "RESOURCE_LIMIT"))
      e <- parseText t
      indexCheck n
      out <- fsRaw e n
      checkExpr out 0
      pure (exprText out)

omegaMnV11Notation :: Notation
omegaMnV11Notation =
  textNotation
    "omega-mn-ver-1-1-prototype"
    " Omega Mountain Notation ver 1.1 prototype"
    ["MN", "text"]
    expandText
    ""
