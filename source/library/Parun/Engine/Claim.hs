{-# LANGUAGE Safe #-}

module Parun.Engine.Claim where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Claim as Claim
import qualified Parun.Types.ClaimAxis as ClaimAxis
import qualified Parun.Types.CounterClaim as CounterClaim
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DifferingValue as DifferingValue
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Selection as Selection
import qualified Parun.Types.Threshold as Threshold

-- CR 118.3's "fully", asked of several claims TOGETHER: is there some
-- assignment of distinct objects under which every one of them is met? Not
-- whether each, asked alone against the untouched board, could find enough.
--
-- PER AXIS (Parun.Types.ClaimAxis), because the resources are disjoint and a claim
-- on one can never be paid out of another -- a claim on the untapped permanents
-- cannot be met out of a graveyard, and a graveyard's cards are not made scarcer
-- by tapping. A subset spanning two axes is satisfied whenever each axis's part
-- is, so grouping first loses no case and saves the enumeration.
--
-- HALL'S CONDITION over the subsets of one axis's claims, asked as a matching
-- (`countable`), which is exactly necessary and sufficient where no claim
-- carries a selection. Every object such a claim will take is interchangeable
-- with every other object that claim will take, so all its slots share a
-- neighbourhood. A greedy pass would not do: a claim with the wider pool can eat
-- the only object a narrower one could have used, which an augmenting path
-- gives back.
--
-- A claim with a SELECTION breaks that premise: only the groups it admits serve
-- it, so another claim can take exactly the objects it needed and leave a count
-- that still fits. Hall's condition over its fewest (`objectsOf`) stays
-- NECESSARY, and is asked first; `assignable` then settles it exactly. Heritage
-- Druid tapping the only Elf whose power reaches 3 is the scenario
-- mana/cr-118-3-the-dynamo-cannot-reach-3-with-the-creature-the-druid-leaves,
-- Headless Skaab exiling the only card whose mana value reaches 3 is
-- mana/cr-118-3-cryptex-cannot-collect-the-creature-card-headless-skaab-exiles,
-- and Transmutation Font beside the only third name is
-- the Black Lotus scenario
-- transmutation-font-cannot-sacrifice-the-token-that-pays-its-mana.
--
-- What a claim needs only STAYING is spent by none, so any number share it.
satisfiable :: [Claim.Claim] -> Bool
satisfiable claims =
  let (staying, spent) = List.partition ((== ClaimAxis.Staying) . Claim.axis) claims
   in Foldable.all
        (\axisClaims -> countable (merged axisClaims) && (Foldable.all (Maybe.isNothing . Claim.selection) axisClaims || assignable axisClaims))
        (byAxis spent <> fmap pure staying)

-- Hall's condition over one axis's merged entries, asked as the matching it is
-- equivalent to: every entry takes its count of distinct objects out of its own
-- pool (`fillable`, each object held once).
countable :: [(Set.Set ObjectId.ObjectId, Natural.Type.Natural)] -> Bool
countable = fillable (const 1)

-- Whether every entry can take its count out of the resources it reaches, no
-- resource giving more than its capacity: a bipartite b-matching, grown one unit
-- at a time along an augmenting path (Ford-Fulkerson), so polynomial where
-- asking Hall's condition of every subset is exponential; see #6413. By Hall's
-- theorem (an entry of count c is c slots sharing one neighbourhood) the two
-- questions have one answer.
fillable :: (Ord r) => (r -> Natural.Type.Natural) -> [(Set.Set r, Natural.Type.Natural)] -> Bool
fillable capacity entries =
  let indexed = zip [0 :: Int ..] entries
      reachOf =
        Map.fromList
          ( do
              (index, (reach, _)) <- indexed
              pure (index, Set.filter ((> 0) . capacity) reach)
          )
      everything = Set.unions (Map.elems reachOf)
      held holders = Foldable.sum (Map.elems holders)
      move resource from to =
        Map.adjust (Map.filter (> 0) . Map.adjust (subtract 1) from . Map.insertWith (+) to 1) resource
      give resource to = Map.insertWith (Map.unionWith (+)) resource (Map.singleton to 1)
      -- An augmenting path from `index`: a resource with room, or one whose
      -- holder can itself move to another. The resources seen are threaded
      -- through every branch, so each is tried once per search.
      seek assigned index =
        let tryEach resources seen = case resources of
              [] -> (seen, Nothing)
              resource : rest
                | Set.member resource seen -> tryEach rest seen
                | otherwise ->
                    let seen' = Set.insert resource seen
                        holders = Map.findWithDefault Map.empty resource assigned
                     in if held holders < capacity resource
                          then (seen', Just (give resource index assigned))
                          else case tryHolders resource (Map.keys holders) seen' of
                            (seen'', Just grown) -> (seen'', Just grown)
                            (seen'', Nothing) -> tryEach rest seen''
            tryHolders resource holders seen = case holders of
              [] -> (seen, Nothing)
              holder : rest
                | holder == index -> tryHolders resource rest seen
                | otherwise -> case seek assigned holder seen of
                    (seen', Just grown) -> (seen', Just (move resource holder index grown))
                    (seen', Nothing) -> tryHolders resource rest seen'
         in tryEach (Set.toList (Map.findWithDefault Set.empty index reachOf))
      go assigned owed = case owed of
        [] -> True
        (_, 0) : rest -> go assigned rest
        (index, k) : rest -> case snd (seek assigned index Set.empty) of
          Nothing -> False
          Just grown -> go grown ((index, k - 1) : rest)
   in Foldable.sum (fmap snd entries) <= Foldable.sum (fmap capacity (Set.toList everything))
        && go
          Map.empty
          ( do
              (index, (_, count)) <- indexed
              pure (index, count)
          )

-- The most these entries could be worth together, each a worth, the resources
-- one taking of it needs one of, and how many times it may be taken, no
-- resource serving two. The sets of takings a matching serves are a matroid's
-- independent sets, so taking the worthiest first is exact.
heaviest :: (Ord r) => [(Natural.Type.Natural, Set.Set r, Natural.Type.Natural)] -> Natural.Type.Natural
heaviest entries =
  let go kept pending = case pending of
        [] -> 0
        (worth, pool, times) : rest ->
          let fits n = fillable (const 1) ((pool, n) : kept)
              taken = Maybe.fromMaybe 0 (Foldable.find fits (reverse [0 .. min times (Natural.length pool)]))
           in taken * worth + go (if taken > 0 then (pool, taken) : kept else kept) rest
   in go [] (List.sortOn (\(worth, _, _) -> negate (toInteger worth)) (filter (\(worth, _, _) -> worth > 0) entries))

-- `satisfiable` for counters (CR 118.3, 122.1): can every one of these claims
-- take its count, no counter going to two? Proved by data/scenarios/cost's
-- cr-118-3-doubling-cube-does-not-offer-ooze-flux-the-one-counter-workhorse-would-spend.
--
-- Unprinted: a cost taking two or more counters off ONE object the payer
-- chooses, which this would divide among several.
countersSatisfiable :: (Ord keyword) => [CounterClaim.CounterClaim keyword] -> Bool
countersSatisfiable claims =
  let capacity = Map.unionsWith max (fmap CounterClaim.carried claims)
   in fillable
        (\key -> Map.findWithDefault 0 key capacity)
        (Map.toList (Map.fromListWith (+) (fmap (\claim -> (Map.keysSet (CounterClaim.carried claim), CounterClaim.count claim)) claims)))

-- `repeats` for counters: how many times over every one of these claims, at
-- least one counter each, could be met.
counterRepeats :: (Ord keyword) => [CounterClaim.CounterClaim keyword] -> Natural.Type.Natural
counterRepeats claims =
  let bound = Foldable.sum (Map.unionsWith max (fmap CounterClaim.carried claims))
      search low high
        | low >= high = low
        | otherwise = let middle = div (low + high + 1) 2 in if countersSatisfiable (Foldable.concat (List.genericReplicate middle claims)) then search middle high else search low (middle - 1)
   in search 0 bound

-- `contested` for counters: the ones two or more of these groups could each
-- take.
countersContested :: (Ord keyword) => [[CounterClaim.CounterClaim keyword]] -> Set.Set (ObjectId.ObjectId, CounterKind.CounterKind keyword)
countersContested = wantedTwice . fmap (Set.unions . fmap (Map.keysSet . CounterClaim.carried))

-- CR 609.3: how many of these pools can each give an object of its own. Greedy,
-- which is exact: the sets of pools a matching serves are a matroid's
-- independent sets, so every maximal one is a largest.
served :: [Set.Set ObjectId.ObjectId] -> Natural.Type.Natural
served =
  Natural.length
    . Foldable.foldl'
      (\given pool -> if countable (fmap (\x -> (x, 1)) (pool : given)) then pool : given else given)
      []

-- The members of `pool` whose use for it leaves the pools still to come as
-- fully served as they can be, so taking one keeps the total at its most.
sparing :: [Set.Set ObjectId.ObjectId] -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
sparing later pool =
  let whole = served (Set.fromList pool : later)
   in filter (\oid -> served (fmap (Set.delete oid) later) + 1 == whole) pool

-- The exact question for one axis holding a claim with a selection: pick each
-- of its selections, a group of objects it admits, and ask Hall's condition of
-- the counted claims over what the selections leave.
--
-- Over CLASSES of objects rather than the objects: two objects alike to every
-- selection here (`Feature`) and in the same counted pools are interchangeable
-- to every claim here, so a selection is a number per class. Only MINIMAL
-- selections are tried -- dropping any member no longer serves -- since a
-- selection holding more leaves the other claims less. One claim's selections
-- are taken in non-increasing order, its repeats being interchangeable too.
--
-- A counted claim meeting no other pool is left to `countable`, which has
-- already asked it, for that function's reason.
assignable :: [Claim.Claim] -> Bool
assignable claims =
  let shared = wantedTwice (fmap Claim.pool claims)
      selective = do
        claim <- claims
        Just selection <- [Claim.selection claim]
        pure (selection, Claim.pool claim, Claim.count claim)
      counted =
        zip [0 :: Int ..]
          . Map.toList
          $ Map.fromListWith
            (+)
            (fmap (\claim -> (Claim.pool claim, Claim.count claim)) (filter (\claim -> Maybe.isNothing (Claim.selection claim) && not (Set.disjoint (Claim.pool claim) shared)) claims))
      featureFor oid (selection, pool, _) = if Set.member oid pool then Just (featureOf oid selection) else Nothing
      keyOf oid =
        ( fmap (featureFor oid) selective,
          Set.fromList
            ( do
                (position, (pool, _)) <- counted
                Monad.guard (Set.member oid pool)
                pure position
            )
        )
      objects = Set.unions (fmap (\(_, pool, _) -> pool) selective <> fmap (fst . snd) counted)
      classes = zip [0 :: Int ..] (Map.toList (Map.fromListWith (+) (fmap (\oid -> (keyOf oid, 1 :: Natural.Type.Natural)) (Set.toList objects))))
      initial =
        Map.fromList
          ( do
              (index, (_, n)) <- classes
              pure (index, n)
          )
      -- Each class a selection could draw on, with its feature there and how
      -- many of it remain.
      candidatesOf position remaining =
        do
          (index, ((features, _), _)) <- classes
          (at, Just feature) <- zip [0 :: Int ..] features
          Monad.guard (at == position)
          let held = Map.findWithDefault 0 index remaining
          Monad.guard (held > 0)
          pure (index, feature, held)
      countedFits remaining =
        fillable
          (\index -> Map.findWithDefault 0 index remaining)
          ( do
              (position, (_, count)) <- counted
              pure
                ( Set.fromList
                    ( do
                        (index, ((_, members), _)) <- classes
                        Monad.guard (Set.member position members)
                        pure index
                    ),
                  count
                )
          )
      go owed bound remaining = case owed of
        [] -> countedFits remaining
        (_, _, 0) : rest -> go rest Nothing remaining
        (position, selection, k) : rest ->
          Foldable.any
            (\chosen -> go ((position, selection, k - 1) : rest) (Just chosen) (Map.unionWith (-) remaining (Map.fromList chosen)))
            (filter (\chosen -> maybe True (chosen <=) bound) (selections selection (candidatesOf position remaining)))
   in go
        ( do
            (position, (selection, _, n)) <- zip [0 ..] selective
            pure (position, selection, n)
        )
        Nothing
        initial

-- What one object is to one selection: what it adds towards a total, or the
-- values it holds.
data Feature
  = Amount Integer
  | Apart (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue))
  | Sharing (Set.Set DifferingValue.DifferingValue)
  | Types (Set.Set CardType.CardType)
  deriving (Eq, Ord)

-- One pool object's feature to this selection.
featureOf :: ObjectId.ObjectId -> Selection.Selection -> Feature
featureOf oid selection = case selection of
  Selection.Reaching threshold -> Amount (Map.findWithDefault 0 oid (Threshold.amounts threshold))
  Selection.KeptApart _ values -> Apart (Map.findWithDefault Set.empty oid values)
  Selection.SharingOne _ types -> Sharing (Map.findWithDefault Set.empty oid types)
  Selection.Covering _ types -> Types (Map.findWithDefault Set.empty oid types)

-- Every minimal selection out of these classes, each an index, its feature and
-- how many it holds, as a number per class.
selections :: Selection.Selection -> [(Int, Feature, Natural.Type.Natural)] -> [[(Int, Natural.Type.Natural)]]
selections selection candidates = case selection of
  Selection.Reaching threshold ->
    reaching
      (Threshold.total threshold)
      ( List.sortOn
          (\(_, amount, _) -> negate amount)
          ( do
              (index, Amount amount, held) <- candidates
              Monad.guard (amount > 0)
              pure (index, amount, held)
          )
      )
  Selection.KeptApart n _ ->
    apart
      n
      ( do
          (index, Apart values, held) <- candidates
          pure (index, values, held)
      )
  -- One value at a time; two values can admit the same group, counted once.
  Selection.SharingOne n _ ->
    let typed = do
          (index, Sharing types, held) <- candidates
          pure (index, types, held)
     in Set.toList
          ( Set.fromList
              ( do
                  value <- Set.toList (Set.unions (fmap (\(_, types, _) -> types) typed))
                  apart
                    n
                    (fmap (\(index, _, held) -> (index, Set.empty :: Set.Set (), held)) (filter (\(_, types, _) -> Set.member value types) typed))
              )
          )
  Selection.Covering n _ ->
    covering
      n
      Set.empty
      ( do
          (index, Types types, _) <- candidates
          pure (index, types)
      )

-- Every minimal way to hold `need` card types between objects of these classes,
-- `have` held already (CR 205.2a): as a number per class. A minimal group's every
-- member alone holds some type, so each class gives at most one, and only one
-- adding a type; a group that is not minimal may be among the answers.
covering :: Natural.Type.Natural -> Set.Set CardType.CardType -> [(Int, Set.Set CardType.CardType)] -> [[(Int, Natural.Type.Natural)]]
covering need have candidates
  | Natural.length have >= need = [[]]
  | otherwise = case candidates of
      [] -> []
      (index, types) : rest ->
        (Monad.guard (not (Set.isSubsetOf types have)) *> fmap ((index, 1) :) (covering need (Set.union have types) rest))
          <> covering need have rest

-- Every way to take `need` objects out of these classes, no two sharing a
-- value (CR 201.2b). A class holding a value gives at most one, since its
-- members share it; a class holding none, any number.
apart :: (Ord v) => Natural.Type.Natural -> [(Int, Set.Set v, Natural.Type.Natural)] -> [[(Int, Natural.Type.Natural)]]
apart need candidates
  | need == 0 = [[]]
  | otherwise = case candidates of
      [] -> []
      (index, values, held) : rest ->
        let most = min need (if Set.null values then held else min held 1)
            compatible = filter (\(_, others, _) -> Set.disjoint values others) rest
         in ( do
                k <- reverse [1 .. most]
                more <- apart (need - k) compatible
                pure ((index, k) : more)
            )
              <> apart need rest

-- Every MINIMAL way to reach `need` out of these classes, each an index, its
-- amount and how many it holds, the largest amount first: as a number per
-- class. Minimal because the last class taken is the one that reaches it, and
-- it holds the smallest amount taken.
reaching :: Integer -> [(Int, Integer, Natural.Type.Natural)] -> [[(Int, Natural.Type.Natural)]]
reaching need candidates
  | need <= 0 = [[]]
  | otherwise = case candidates of
      [] -> []
      (index, amount, held) : rest
        | Foldable.sum (fmap (\(_, a, n) -> a * toInteger n) candidates) < need -> []
        | otherwise ->
            let enough = div (need + amount - 1) amount
                finishing = Monad.guard (enough <= toInteger held) *> [[(index, Integer.toNaturalSaturating enough)]]
                partial = do
                  taken <- [0 .. min (toInteger held) (enough - 1)]
                  completion <- reaching (need - taken * amount) rest
                  pure (if taken > 0 then (index, Integer.toNaturalSaturating taken) : completion else completion)
             in finishing <> partial

-- What appears in two or more of these pools -- what makes a pool
-- meet another one. Counted rather than compared pairwise, so this is linear in
-- the pools' total size where the pairwise question is quadratic.
wantedTwice :: (Ord a) => [Set.Set a] -> Set.Set a
wantedTwice pools =
  Map.keysSet
    . Map.filter (> (1 :: Natural.Type.Natural))
    $ Map.fromListWith
      (+)
      ( do
          pool <- pools
          each <- Set.toList pool
          pure (each, 1)
      )

-- The same question asked of whole CLAIMS rather than of one axis's merged
-- pools, and asked GROUPWISE: the groups are one per mana source plus the claims
-- of the cost being paid, and the answer is the objects two or more DIFFERENT
-- groups could each take, keyed by the axis they take them on. A group's own two
-- claims naming one object is not contention, since nothing chooses between
-- them.
--
-- Parun.Engine.Mana.payableResolutionsGiven is the reader: a source whose claims
-- meet no other group's is worth taking as many times as it can be, so it offers
-- one option instead of one per repeat.
contested :: [[Claim.Claim]] -> Set.Set (ClaimAxis.ClaimAxis, ObjectId.ObjectId)
contested groups =
  Map.keysSet
    . Map.filter (> (1 :: Natural.Type.Natural))
    $ Map.fromListWith
      (+)
      ( do
          group <- groups
          key <-
            Set.toList
              ( Set.fromList
                  ( do
                      claim <- group
                      oid <- Set.toList (Claim.pool claim)
                      pure (Claim.axis claim, oid)
                  )
              )
          pure (key, 1)
      )

-- The objects `contested` marked, closed under pools: every object on an axis
-- that some one of these claims' pools on that axis shares with an object
-- already in. A claim drawing on the result draws only on it, so the claims
-- that do are one subset for Hall's condition, its union no larger than this.
--
-- Parun.Engine.Mana.payableResolutionsGiven's relaxation is the reader: on a
-- board CR 118.3 admits, those claims take at most this many objects per axis.
contendedReach :: Set.Set (ClaimAxis.ClaimAxis, ObjectId.ObjectId) -> [Claim.Claim] -> Set.Set (ClaimAxis.ClaimAxis, ObjectId.ObjectId)
contendedReach marked claims =
  let keysOf claim = Set.map ((,) (Claim.axis claim)) (Claim.pool claim)
      pools = fmap keysOf (Set.toList (Set.fromList claims))
      grow reached =
        let next = Set.unions (reached : filter (not . Set.disjoint reached) pools)
         in if Set.size next == Set.size reached then reached else grow next
   in grow marked

-- Whether any of these claims draws on an object `contested` above marked.
contends :: Set.Set (ClaimAxis.ClaimAxis, ObjectId.ObjectId) -> [Claim.Claim] -> Bool
contends marked = Foldable.any (\claim -> Foldable.any (\oid -> Set.member (Claim.axis claim, oid) marked) (Claim.pool claim))

-- How many times over could every one of these claims be met, given that each
-- repetition asks for one more of each? The pools are the same objects every
-- time, so the answer is the largest n for which `countable` holds of every
-- axis's entries taken n times over -- and 1 when nothing is claimed at all,
-- since a claimless payment is limited by something this module cannot see. A
-- claim with a selection is counted at its fewest (`objectsOf`), which
-- OVERSTATES its repeats; Parun.Engine.Cost.uncountedCeiling caps them.
repeats :: [Claim.Claim] -> Natural.Type.Natural
repeats claims =
  let axes = filter (Foldable.any ((> 0) . snd)) (fmap merged (byAxis claims))
      timesOver n = Foldable.all (countable . fmap (fmap (n *))) axes
      -- No entry claiming one or more can be met more times than there are
      -- objects, so the largest n holding lies in [0, bound].
      bound = Natural.length (Set.unions (fmap fst (Foldable.concat axes)))
      search low high
        | low >= high = low
        | otherwise = let middle = div (low + high + 1) 2 in if timesOver middle then search middle high else search low (middle - 1)
   in if Foldable.null axes then 1 else search 0 bound

-- The same claims made `n` times over, which is what one source activated `n`
-- times contends for. Exact rather than an approximation: `merged` adds the
-- counts of claims sharing a pool, so n copies of a claim and one claim of n
-- times the count are the same question, and `assignable` takes a selective
-- claim's count as that many selections.
scale :: Natural.Type.Natural -> [Claim.Claim] -> [Claim.Claim]
scale n = fmap (\claim -> claim {Claim.count = n * Claim.count claim})

-- How many objects a claim takes at the least: its count, or with a selection
-- that many selections of the fewest objects one can hold.
objectsOf :: Claim.Claim -> Natural.Type.Natural
objectsOf claim = case Claim.selection claim of
  Nothing -> Claim.count claim
  Just (Selection.Reaching threshold) ->
    Claim.count claim
      * max 1 (fewestReaching (Threshold.total threshold) (fmap (\oid -> Map.findWithDefault 0 oid (Threshold.amounts threshold)) (Set.toList (Claim.pool claim))))
  Just (Selection.KeptApart n _) -> Claim.count claim * n
  Just (Selection.SharingOne n _) -> Claim.count claim * n
  Just (Selection.Covering n types) -> Claim.count claim * max 1 (fewestCovering n (Map.elems types))

-- The fewest of these amounts reaching `threshold` together: the largest first,
-- until they do. Every amount, where they never do.
fewestReaching :: Integer -> [Integer] -> Natural.Type.Natural
fewestReaching threshold amounts =
  let go reached picked = case picked of
        [] -> 0
        amount : rest
          | reached >= threshold -> 0
          | otherwise -> 1 + go (reached + amount) rest
   in go 0 (List.sortBy (flip compare) (filter (> 0) amounts))

-- The fewest of these objects holding `need` card types together (CR 205.2a),
-- one object more at a time over the unions so many reach. As many as reach
-- every union, where none holds enough.
fewestCovering :: Natural.Type.Natural -> [Set.Set CardType.CardType] -> Natural.Type.Natural
fewestCovering need held =
  let go picked unions =
        let grown = Set.fromList (Set.union <$> Set.toList unions <*> (Set.empty : held))
         in if Foldable.any ((>= need) . Natural.length) unions || grown == unions
              then picked
              else go (picked + 1) grown
   in go 0 (Set.singleton Set.empty)

-- A claim's threshold, where its selection is one.
thresholdOf :: Claim.Claim -> Maybe Threshold.Threshold
thresholdOf claim = case Claim.selection claim of
  Just (Selection.Reaching threshold) -> Just threshold
  _ -> Nothing

-- Whether a claim's selection reads its objects' values (CR 201.2b, 205.2a, 205.3m)
-- rather than an amount.
readsValues :: Claim.Claim -> Bool
readsValues claim = case Claim.selection claim of
  Just (Selection.KeptApart _ _) -> True
  Just (Selection.SharingOne _ _) -> True
  Just (Selection.Covering _ _) -> True
  Just (Selection.Reaching _) -> False
  Nothing -> False

-- The claim with one object written out of its pool and its selection.
without :: ObjectId.ObjectId -> Claim.Claim -> Claim.Claim
without oid claim =
  let dropping selection = case selection of
        Selection.Reaching threshold -> Selection.Reaching threshold {Threshold.amounts = Map.delete oid (Threshold.amounts threshold)}
        Selection.KeptApart n values -> Selection.KeptApart n (Map.delete oid values)
        Selection.SharingOne n types -> Selection.SharingOne n (Map.delete oid types)
        Selection.Covering n types -> Selection.Covering n (Map.delete oid types)
   in claim
        { Claim.pool = Set.delete oid (Claim.pool claim),
          Claim.selection = fmap dropping (Claim.selection claim)
        }

-- The claims grouped by the axis they draw on.
byAxis :: [Claim.Claim] -> [[Claim.Claim]]
byAxis claims = Map.elems (Map.fromListWith (flip (<>)) (fmap (\claim -> (Claim.axis claim, [claim])) claims))

-- One axis's claims merged into the pools they draw on: one entry per DISTINCT
-- pool with everything claimed from it added up, at `objectsOf`.
--
-- Merging equal pools before the enumeration is exact and not a prune. A subset
-- violating Hall's condition stays violating when the claims sharing a pool with
-- one of its members join it -- same union, no smaller a demand -- so the merged
-- subsets already cover every violation, and each of them is a real subset of
-- the claims. What it buys is the size of the enumeration: it is exponential in
-- the number of distinct pools rather than in the number of activations, so a
-- source repeatable ten times still asks about one pool.
merged :: [Claim.Claim] -> [(Set.Set ObjectId.ObjectId, Natural.Type.Natural)]
merged claims = Map.toList (Map.fromListWith (+) (fmap (\claim -> (Claim.pool claim, objectsOf claim)) claims))
