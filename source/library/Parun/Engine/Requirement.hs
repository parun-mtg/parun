{-# LANGUAGE Safe #-}

-- CR 508.1d / 509.1c: the shape both combat requirement gatherers answer in, and
-- the one thing Parun.Engine.Combat's two maximizations have in common. Neither
-- rule is about a card: both count REQUIREMENTS a declaration obeys, and this
-- module is that count and nothing else.
--
-- Parametric in the declaration's atom -- a (blocker, attacker) pair on
-- Parun.Engine.BlockRequirement's side, a (creature, attack target) pair on
-- Parun.Engine.AttackRequirement's -- because the counting argument is the same on
-- both and the atom is the only difference.
module Parun.Engine.Requirement where

import qualified Data.Foldable as Foldable
import qualified Data.Map as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural

-- CR 508.1d / 509.1c's requirements in force, instantiated against the atoms a
-- declaration is made of, in the TWO arities the printings use
-- (Parun.Types.RequirementArity).
--
-- `pairs` is one requirement per atom, weighted by how many name it -- Lure over
-- three able creatures is three requirements, and a Razorgrass Screen under a
-- Lure is two on one pair.
--
-- `groups` is one requirement over a SET of atoms, obeyed by a declaration
-- containing ANY of them -- Gaea's Protector's "this creature must be blocked if
-- able", Seeker of Slaanesh's "each opponent must attack with at least one
-- creature each combat if able". Keyed by the set, so two permanents stating the
-- same group are one shape carrying two: that is what keeps the attacking
-- maximization's cost in the number of DISTINCT groups rather than in the number
-- of permanents.
--
-- `exactly` is a group obeyed by a declaration containing EXACTLY ONE of its
-- atoms -- Nacatl War-Pride's "must be blocked by exactly one creature if able"
-- (Parun.Types.RequiredBlockers.ExactlyOne). Unlike the other two, a larger
-- declaration can obey it less. Only the blocking side states one, so the
-- attacking maximization never reads it.
--
-- `conditional` is CR 508.1d's "attacks if some condition is met" where the
-- condition is the declaration itself (War's Toll). Keyed by the TRIGGER atoms:
-- a declaration holding none of them obeys its count, and one holding any obeys
-- those its pairs name, read as `pairs` is. Gathered as every requirement the
-- entry states; 'settled' lowers it to what a declaration can obey.
-- Not monotone, so the attacking maximization branches on each key
-- (Parun.Engine.Combat.ceilingUnder); only the attacking side states one.
data Instances key = MkInstances
  { pairs :: Map.Map key Natural.Natural,
    groups :: Map.Map (Set.Set key) Natural.Natural,
    exactly :: Map.Map (Set.Set key) Natural.Natural,
    conditional :: Map.Map (Set.Set key) (Natural.Natural, Map.Map key Natural.Natural)
  }
  deriving (Eq, Ord, Show)

-- The four multisets built at once, from one gathering walk's outputs. A
-- conditional entry with no trigger atom is obeyed by every declaration, so it
-- is dropped for the empty group's reason.
--
-- An EMPTY group, of either kind, is dropped, which is the "if able" of "must
-- be blocked if able": a requirement no declaration can obey raises the maximum by nothing.
-- Dropping it changes no answer -- 'met' would never count it either -- but it
-- keeps 'vacuous' honest, so a board where nothing is able skips the search
-- entirely, the pruning posture Parun.Engine.BlockRequirement.instances takes
-- with its `able` predicate. Mutating the drop away leaves the Combat subtree
-- green, and this states why.
gather :: (Ord key) => [key] -> [Set.Set key] -> [Set.Set key] -> [(Set.Set key, Natural.Natural, [key])] -> Instances key
gather atoms sets exactSets conditionals =
  let multiset these = Map.fromListWith (+) (fmap (\set -> (set, 1)) (filter (not . Set.null) these))
   in MkInstances
        { pairs = Map.fromListWith (+) (fmap (\atom -> (atom, 1)) atoms),
          groups = multiset sets,
          exactly = multiset exactSets,
          conditional =
            Map.fromListWith
              (\(n, these) (m, those) -> (n + m, Map.unionWith (+) these those))
              ( do
                  (triggers, count, atoms') <- conditionals
                  if Set.null triggers then [] else pure (triggers, (count, Map.fromListWith (+) (fmap (\atom -> (atom, 1)) atoms')))
              )
        }

-- `required` plus one requirement on each of `atoms` heavier than all of
-- `required` together, and that weight: a maximum reaching it times the atoms
-- held, plus the old maximum, holds them all and obeys as many as before
-- (Parun.Engine.Combat's couldAttack, attackCreaturesAllowedGiven and
-- declarableBlockers). A `conditional` entry weighs the more of its credit and
-- its pairs, which a search ignoring costs can obey past a 'settled' credit.
boosted :: (Ord key) => [key] -> Instances key -> (Natural.Natural, Instances key)
boosted atoms required =
  let heavier = 1 + Foldable.sum (pairs required) + Foldable.sum (groups required) + Foldable.sum (exactly required) + Foldable.sum (fmap (\(count, these) -> max count (Foldable.sum these)) (conditional required))
   in (heavier, required {pairs = Map.unionWith (+) (Map.fromList (fmap (\atom -> (atom, heavier)) atoms)) (pairs required)})

-- Is nothing in force at all? The board almost every game is played on, and what
-- lets both maximizations skip their search entirely.
vacuous :: Instances key -> Bool
vacuous instances = Map.null (pairs instances) && Map.null (groups instances) && Map.null (exactly instances) && Map.null (conditional instances)

-- CR 508.1d / 509.1c: how many requirements this declaration obeys. Summing
-- multiplicities rather than counting keys, because both rules count
-- REQUIREMENTS: two naming one atom are both obeyed by declaring it.
met :: (Ord key) => Instances key -> Set.Set key -> Natural.Natural
met instances declaration =
  Foldable.sum (Map.filterWithKey (\atom _ -> Set.member atom declaration) (pairs instances))
    + groupsMet instances declaration
    + exactlyMet instances declaration
    + conditionalMet instances declaration

-- The `conditional` half of 'met': an entry none of whose trigger atoms is
-- declared counts whole, any other only the pairs it names that are declared.
conditionalMet :: (Ord key) => Instances key -> Set.Set key -> Natural.Natural
conditionalMet instances declaration =
  Foldable.sum
    ( fmap
        ( \(triggers, (count, these)) ->
            if Set.disjoint triggers declaration
              then count
              else Foldable.sum (Map.filterWithKey (\atom _ -> Set.member atom declaration) these)
        )
        (Map.toList (conditional instances))
    )

-- One branch of the search over `conditional`: the entries keyed by `quiet`
-- dropped, their trigger atoms being the caller's to bar and their count
-- 'met''s to credit, and every other entry's pairs folded into `pairs`.
resolved :: (Ord key) => Set.Set (Set.Set key) -> Instances key -> Instances key
resolved quiet instances =
  instances
    { pairs = Map.unionsWith (+) (pairs instances : fmap snd (Map.elems (Map.withoutKeys (conditional instances) quiet))),
      conditional = Map.empty
    }

-- Each `conditional` entry credited with `achievable` of its pairs in place of
-- the count it was gathered with.
settled :: (Map.Map key Natural.Natural -> Natural.Natural) -> Instances key -> Instances key
settled achievable instances =
  instances {conditional = fmap (\(_, these) -> (achievable these, these)) (conditional instances)}

-- The group half of 'met' alone, which is what a search that tracks the two
-- halves separately adds as it pins a witness.
groupsMet :: (Ord key) => Instances key -> Set.Set key -> Natural.Natural
groupsMet instances declaration =
  Foldable.sum (Map.filterWithKey (\set _ -> not (Set.disjoint set declaration)) (groups instances))

-- The `exactly` half of 'met': the groups holding exactly one declared atom.
exactlyMet :: (Ord key) => Instances key -> Set.Set key -> Natural.Natural
exactlyMet instances declaration =
  Foldable.sum (Map.filterWithKey (\set _ -> Set.size (Set.intersection set declaration) == 1) (exactly instances))

-- The most the `exactly` groups could still add once atoms are only ever added
-- to this declaration: those holding at most one of its atoms. A group holding
-- two is lost for good, so this bound is admissible.
exactlyLive :: (Ord key) => Instances key -> Set.Set key -> Natural.Natural
exactlyLive instances declaration =
  Foldable.sum (Map.filterWithKey (\set _ -> Set.size (Set.intersection set declaration) <= 1) (exactly instances))

-- The most the groups NOT yet obeyed could still add. An admissible bound for a
-- search that prunes on one, since obeying a group is worth its weight once
-- however many of its atoms the declaration ends up containing.
unobeyed :: (Ord key) => Instances key -> Set.Set (Set.Set key) -> Natural.Natural
unobeyed instances obeyed =
  Foldable.sum (Map.filterWithKey (\set _ -> not (Set.member set obeyed)) (groups instances))

-- The groups any of these atoms would newly obey, as the sets themselves so a
-- caller can accumulate the obeyed ones without an index.
covering :: (Ord key) => Instances key -> Set.Set (Set.Set key) -> [key] -> [(Set.Set key, Natural.Natural)]
covering instances obeyed atoms =
  Map.toList
    ( Map.filterWithKey
        (\set _ -> not (Set.member set obeyed) && Foldable.any (\atom -> Set.member atom set) atoms)
        (groups instances)
    )
