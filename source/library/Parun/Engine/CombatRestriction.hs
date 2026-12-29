{-# LANGUAGE Safe #-}

-- CR 508.1c / 509.1b / 613.11: the continuous effects that FORBID an attack or
-- a block, outside the layer system. Not all are card data: see `detained`,
-- `attackProhibited` and `blockProhibited`.
--
-- The only module that may CASE on Parun.Types.CombatRestriction.
-- Parun.Engine.Combat gets sets of ids, sets of rows and numbers, and never
-- learns which card, or which keyword, produced any of them.
module Parun.Engine.CombatRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.Detain as Detain
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.IgnoredAbility as IgnoredAbility
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Engine.RuleAbilities as RuleAbilities.Engine
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Engine.WordSwap as WordSwap
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActiveAttackProhibition as ActiveAttackProhibition
import qualified Parun.Types.ActiveEvasion as ActiveEvasion
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AloneUnless as AloneUnless
import qualified Parun.Types.AttackLimitScope as AttackLimitScope
import qualified Parun.Types.AttackLimitUnless as AttackLimitUnless
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.CantAttackPlayer as CantAttackPlayer
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.CantBlockCreatures as CantBlockCreatures
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CompanyCount as CompanyCount
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LimitUnless as LimitUnless
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- CR 508.1c: which of `candidates` an effect in force right now says CAN'T
-- ATTACK AT ALL.
--
-- An INTERSECTION over the defending players, not a union: a restriction gated
-- on the defending player (Armored Galleon) applies only to the creatures
-- attacking THAT player (CR 802.3a). `cantAttackDefender` is the per-seat
-- residue, read by Parun.Engine.Combat.attackTargetAllowed.
--
-- Detain and a stored prohibition name no defending player, so they are outside
-- the intersection.
cantAttack :: [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
cantAttack candidates gs =
  let seats = case Defender.defendingPlayers gs of
        -- No defending player: the one reading `lifted` calls Nothing, which is
        -- the answer outside combat and the answer inside one nobody defends.
        [] -> [Nothing]
        players -> fmap Just players
      barredAt seat = restricted attacking seat candidates gs
   in Set.unions
        [ case fmap barredAt seats of
            -- Unreachable: `seats` is a non-empty list by the case above. Total
            -- rather than a foldr1, since an empty one would mean no restriction
            -- reaches any creature.
            [] -> Set.empty
            first : rest -> Foldable.foldl' Set.intersection first rest,
          detained candidates gs,
          attackProhibited candidates gs,
          -- CR 508.1c: a player who can't attack with creatures (Angelic
          -- Arbiter) attacks with none of those they control, at every seat.
          Set.fromList (filter (\oid -> Foldable.any (\x -> PlayerEffect.prohibitsAttackingWithCreatures x gs) (Projection.controllerOf oid gs)) candidates)
        ]

-- CR 802.3a: which (creature, defending player) pairs a CR 508.1c restriction
-- forbids -- the per-seat residue `cantAttack`'s intersection drops. Observable
-- only where several players defend at once (CR 802.2).
--
-- ONE gather for every seat: only the gate is re-read per player.
--
-- Parun.Engine.Combat.attackTargetAllowed maps an announcement to the player
-- whose entry it must consult (CR 508.5's defending player), so a
-- planeswalker's controller answers for an attack on their planeswalker.
cantAttackDefender :: [ObjectId.ObjectId] -> [PlayerId.PlayerId] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, PlayerId.PlayerId)
cantAttackDefender candidates players gs =
  let rows = gathered gs
      forSeat player =
        Set.map
          (\oid -> (oid, player))
          (restrictedIn (filter (not . lifted (Just player) gs) rows) attacking candidates gs)
   in Set.unions (fmap forSeat players)

-- CR 508.1b-c: which of `targets` -- attackable permanents, each beside the
-- defending player it is attacked through (CR 508.5) -- an effect in force
-- right now says CAN'T BE ATTACKED. The Aetherspark's, while it is attached to
-- a creature. `cantAttackDefender`'s shape: one gather, the gate read at the
-- permanent's seat.
cantBeAttacked :: [(ObjectId.ObjectId, PlayerId.PlayerId)] -> GameState.GameState -> Set.Set ObjectId.ObjectId
cantBeAttacked targets gs =
  let rows = gathered gs
      forSeat seat =
        restrictedIn
          (filter (not . lifted (Just seat) gs) rows)
          unattackable
          (fmap fst (filter (\(_, at) -> at == seat) targets))
          gs
   in Set.unions (fmap forSeat (Set.toList (Set.fromList (fmap snd targets))))

-- CR 509.1b: which of `candidates` an effect in force right now says CAN'T
-- BLOCK.
--
-- The gate is read at the seat of the DEFENDING PLAYER declaring blocks (CR
-- 509.1a, 508.5). A regression fence: no board has a declaring defender who is
-- not also the first one.
--
-- An INTERSECTION over the attacking players, `cantAttack`'s shape: a gate
-- naming the attacking player (Goblin Goon) means the controller of the
-- attacker being blocked (CR 805.10c), so a creature it stops against one
-- teammate may still block another's. `cantBlockAttacker` is that per-attacker
-- residue.
cantBlock :: Maybe PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
cantBlock defending candidates gs =
  Set.unions
    [ let rows = gathered gs
          barredAgainst attackers = restrictedIn (filter (not . liftedAgainst attackers defending gs) rows) blocking candidates gs
       in case Turn.activePlayers gs of
            -- No attacking player: `cantAttack`'s reading with no defending one.
            [] -> barredAgainst []
            first : rest -> Foldable.foldl' (\barred player -> Set.intersection barred (barredAgainst [player])) (barredAgainst [first]) rest,
      detained candidates gs,
      blockProhibited candidates gs
    ]

-- CR 805.10c: which (blocker, attacker) pairs a CantBlock restriction forbids,
-- its gate read at the blocker's controller as the defending player and at the
-- attacker's as the attacking one -- the residue `cantBlock`'s intersection
-- drops. Goblin Goon, observable only where a team attacks together.
-- data/scenarios/team's cr-805-10c-goblin-goon-* prove it.
cantBlockAttacker :: [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, ObjectId.ObjectId)
cantBlockAttacker blockers attackers gs =
  let rows = gathered gs
      byController oids = Map.toList (Map.fromListWith (flip (<>)) (fmap (\oid -> (Projection.controllerOf oid gs, [oid])) oids))
      between (defending, theirs) (attacker, attacks) =
        Set.cartesianProduct
          (restrictedIn (filter (not . liftedAgainst (Maybe.maybeToList attacker) defending gs) rows) blocking theirs gs)
          (Set.fromList attacks)
   in Set.unions (between <$> byController blockers <*> byController attackers)

-- CR 508.1c / 611.1: the candidates a stored, resolution-generated restriction
-- forbids attacking.
--
-- A creature under one excuses a CR 508.1d requirement rather than deadlocking
-- the declaration: Parun.Engine.Combat.attackCeilingGiven's candidates are
-- already narrowed by this set. Proved by Parun.CombatSpec's
-- StoredAttackRestriction group.
--
-- Only the rows naming no AimedAt: `cantAttackPlayer` reads those (CR 802.3a).
attackProhibited :: [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
attackProhibited candidates gs =
  let unaimed = filter (Maybe.isNothing . ActiveAttackProhibition.aimedAt) (liveAttackProhibitions gs)
   in Set.fromList (Foldable.concatMap (storedSubjects candidates gs) unaimed)

-- CR 611.2a: the stored attack restrictions whose duration is UNDER WAY, which
-- is every row but one whose window begins on a later turn
-- (Parun.Engine.Expiry.begun). A row read from the moment it is stored would
-- forbid an attack the card allows: Wall of Dust's "during its controller's
-- next turn", when another player takes the creature.
-- data/scenarios/combat/cr-611-2a-the-window-follows-the-giant-to-bob-so-it-cannot-attack-on-his-turn.json
-- is the proof.
liveAttackProhibitions :: GameState.GameState -> [ActiveAttackProhibition.ActiveAttackProhibition]
liveAttackProhibitions gs =
  filter (Expiry.begun gs . ActiveAttackProhibition.expiry) (StoredEffects.attackProhibitions (GameState.stored gs))

-- Which of `candidates` a stored attack restriction covers (CR 611.2c): a Named
-- row is the id the resolution froze, and a Matching row is a class re-read
-- against the LIVE board at each declaration.
-- data/scenarios/combat/cr-802-3a-the-announcement-not-the-creature-is-what-the-row-refuses.json
-- is the proof.
--
-- CR 109.5's "you" in the Filter is the STORED controller, the source having
-- perhaps none to project by now.
storedSubjects :: [ObjectId.ObjectId] -> GameState.GameState -> ActiveAttackProhibition.ActiveAttackProhibition -> [ObjectId.ObjectId]
storedSubjects candidates gs active =
  RestrictedCreatures.covered (ActiveAttackProhibition.controller active) (ActiveAttackProhibition.source active) (ActiveAttackProhibition.affected active) candidates gs

-- CR 509.1b / 611.1: the candidates a stored, resolution-generated restriction
-- forbids blocking.
--
-- UNIONED in here rather than added to `inForce`: a row has outlived its source
-- (CR 611.2a), so it opts out of the liveness checks, the CR 612.1 word swap
-- and the CR 305.7 / CR 613.1f ability gates that every printed row passes, and
-- Parun.Types.Prohibit states no CR 509.1b "unless" to ask. A creature under one
-- is excused a CR 509.1c requirement, proved by
-- data/scenarios/combat/cr-509-1c-a-required-blocker-the-restriction-covers-may-decline-after-all.json.
blockProhibited :: [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
blockProhibited = RestrictedCreatures.prohibited Prohibition.Block

-- CR 701.35a: the detained permanents among `candidates`, which that rule
-- forbids both declarations at once.
--
-- UNIONED in here rather than added to `inForce`: a detain has outlived its
-- source (CR 611.2), so it opts out of the CR 612.1 word swap and the CR 305.7
-- / CR 613.1f ability gates.
detained :: [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
detained candidates gs = Set.fromList (filter (\x -> Detain.detained x gs) candidates)

-- What one "alone" effect demands of the declaration holding its creature:
-- how many of these OTHER creatures it must, or must not, hold.
data Company = MkCompany
  { others :: CompanyCount.CompanyCount,
    creatures :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Show)

-- CR 508.1c / CR 509.1b: whether a declaration, given as its membership test,
-- obeys this demand.
companyHolds :: (ObjectId.ObjectId -> Bool) -> Company -> Bool
companyHolds declared company = not (companyLacking declared company) && not (Foldable.any declared (companyRefused company))

-- Whether a declaration is still short of the company this demand wants.
companyLacking :: (ObjectId.ObjectId -> Bool) -> Company -> Bool
companyLacking declared company = case others company of
  CompanyCount.AtLeastOthers n -> toInteger (Set.size (Set.filter declared (creatures company))) < toInteger n
  CompanyCount.NoOthers -> False

-- The creatures this demand keeps out of its creature's declaration.
companyRefused :: Company -> Set.Set ObjectId.ObjectId
companyRefused company = case others company of
  CompanyCount.AtLeastOthers _ -> Set.empty
  CompanyCount.NoOthers -> creatures company

-- Whether the declaration's size settles this demand, given every other creature
-- the search can declare: the demand is one companion, and any of them would do.
companyBySize :: Set.Set ObjectId.ObjectId -> Company -> Bool
companyBySize declarable company = others company == CompanyCount.AtLeastOthers 1 && Set.isSubsetOf declarable (creatures company)

-- CR 508.1c together with CR 506.5: for each (creature, defending player) pair
-- an effect in force right now says can't attack without company, or with it,
-- when announced at that seat, what it demands -- one `Company` per such
-- effect.
--
-- The input to a whole declaration's check
-- (Parun.Engine.Combat.attackDeclarationAllowed), not a filter on the candidate
-- list. See `restricted` below.
--
-- Keyed by seat because a gate naming the defending player is read at the seat
-- THAT creature is announced against (CR 508.5a). Parun.CombatSpec's
-- PerDefenderWholeRestriction group is the proof.
cantAttackAlone :: [ObjectId.ObjectId] -> [PlayerId.PlayerId] -> GameState.GameState -> Map.Map (ObjectId.ObjectId, PlayerId.PlayerId) [Company]
cantAttackAlone candidates players gs =
  let rows = gathered gs
      forSeat player = Map.mapKeys (\oid -> (oid, player)) (companionsIn (filter (not . lifted (Just player) gs) rows) attackingAlone candidates candidates gs)
   in Map.unions (fmap forSeat players)

-- CR 509.1b together with CR 506.5: `cantAttackAlone` on the other declaration,
-- over the `subjects` the declaring player could block with and the `pool` the
-- whole block is drawn from (CR 805.10d's team). Mogg Flunkies; Okk. Read at
-- the declaring seat, `cantBlock`'s reason.
cantBlockAlone :: Maybe PlayerId.PlayerId -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Map.Map ObjectId.ObjectId [Company]
cantBlockAlone defending subjects pool gs = companionsIn (inForce defending gs) blockingAlone subjects pool gs

-- CR 508.1c, split by CR 802.3a: the bounds in force right now on how many
-- creatures may be declared as attackers. A bound that names no player is
-- judged against the whole declaration, and one that names a player, or a
-- permanent (CR 306.6, 310.5), against the creatures attacking it alone.
data AttackLimits = MkAttackLimits
  { -- | CR 802.3a's first sentence, keyed by the defending players whose
    -- announcements the bound counts (CR 508.5a: a gate naming the defending
    -- player is read per attacking creature, at its seat). An ungated bound
    -- counts every seat. Empty when no unscoped bound is in force. Silent
    -- Arbiter; Synthetic Tidal Palisade for the gated reading.
    whole :: Map.Map (Set.Set PlayerId.PlayerId) Natural.Natural,
    -- | CR 802.3a's second sentence, keyed by what the bound counts the
    -- attackers of. A key absent from the map is unbounded. Crawlspace; Tomik,
    -- Orzhov Lawmage.
    perTarget :: Map.Map Attacked Natural.Natural
  }
  deriving (Eq, Show)

-- | What a scoped bound counts the attackers of: a seat, or one permanent.
data Attacked
  = -- | CR 802.3a: the creatures attacking this player, not their planeswalkers
    -- or battles (Crawlspace's ruling).
    AttackedPlayer PlayerId.PlayerId
  | -- | CR 306.6 / 310.5: the creatures attacking this permanent, under either
    -- of CR 506.3's arms naming it.
    AttackedPermanent ObjectId.ObjectId
  deriving (Eq, Ord, Show)

-- | The key an announcement counts against. Exhaustive, so a fourth of CR
-- 506.3's attackable things has to decide here.
attacked :: AttackTarget.AttackTarget -> Attacked
attacked target = case target of
  AttackTarget.OfPlayer pid -> AttackedPlayer pid
  AttackTarget.OfPlaneswalker oid -> AttackedPermanent oid
  AttackTarget.OfBattle oid -> AttackedPermanent oid

-- CR 508.1c: the TIGHTEST bound in force right now on how many creatures may be
-- declared as attackers, or Nothing when nothing bounds it, scoped as CR 802.3a
-- scopes it. Bounds combine by minimum.
--
-- The SCOPE's perspective is CR 109.5's "you", the source's controller. A
-- source whose controller cannot be found names nobody rather than everybody. A
-- bound scoped to the source counts the attackers of the source itself, its
-- gate read at CR 508.5's defending player of an attack on it: the battle's
-- protector, else its controller. No printing gates that scope, so the gate
-- seat is a regression fence.
--
-- A scoped row's gate is read at the seat it names, and an unscoped row's at
-- every defending seat, the bound counting only the creatures announced at a
-- seat where the gate fails (CR 508.5a).
--
-- No CR 612.1 word swap is owed: a number and a PlayerScope are no words a
-- text-changing effect reaches, and `lifted` rewrites the gate.
attackLimit :: GameState.GameState -> AttackLimits
attackLimit gs =
  let rows = filter (reachesDeclarer (Just (TurnRegisters.activePlayer (GameState.turn gs))) gs) (gathered gs)
      tighter acc n = Just (maybe n (min n) acc)
      unscoped (_, _, restriction) = case attackingMoreThan restriction of
        Just (n, Nothing) -> Just n
        _ -> Nothing
      scopedAt player (source, _, restriction) = case attackingMoreThan restriction of
        Just (n, Just (AttackLimitScope.Players scope)) -> case Projection.controllerOf source gs of
          Nothing -> Nothing
          Just you -> if PlayerEffect.inScope player you gs scope then Just n else Nothing
        _ -> Nothing
      atSource row@(source, _, restriction) = case attackingMoreThan restriction of
        Just (n, Just AttackLimitScope.Source)
          | not (lifted (Foldable.asum [Battle.protectorOf source gs, Projection.controllerOf source gs]) gs row) -> Just (AttackedPermanent source, n)
        _ -> Nothing
      tightest select = Foldable.foldl' tighter Nothing . Maybe.mapMaybe select
      forSeat player = tightest (scopedAt player) (filter (not . lifted (Just player) gs) rows)
      defenders = Defender.defendingPlayers gs
      -- The seats whose announcements an unscoped row counts: those its gate
      -- does not lift. Empty, and so no bound at all, when it lifts everywhere.
      counted row = Set.fromList (filter (\player -> not (lifted (Just player) gs row)) defenders)
   in MkAttackLimits
        { whole =
            Map.fromListWith
              min
              (Maybe.mapMaybe (\row -> unscoped row >>= \n -> let seats = counted row in if Set.null seats then Nothing else Just (seats, n)) rows),
          perTarget =
            Map.fromListWith
              min
              (Maybe.mapMaybe (\player -> fmap ((,) (AttackedPlayer player)) (forSeat player)) defenders <> Maybe.mapMaybe atSource rows)
        }

-- CR 509.1b, the blocking counterpart. Silent Arbiter's second sentence: the
-- bounds naming no attacker, judged against the whole declaration.
blockLimit :: Maybe PlayerId.PlayerId -> GameState.GameState -> Counted
blockLimit defending gs =
  bounded
    ( \row -> case rowBounds defending gs row of
        Just (counted, Nothing) -> Just counted
        _ -> Nothing
    )
    defending
    gs

-- CR 509.1b / 611.2a: the bounds a player effect puts on how many creatures
-- `pid` blocks with (Mirri, Weatherlight Duelist), counted over `counting`:
-- Nothing where `pid` alone declares the block, else the creatures `pid`
-- controls in a team's combined one (CR 805.10d).
playerBlockLimit :: Maybe (Set.Set ObjectId.ObjectId) -> PlayerId.PlayerId -> GameState.GameState -> Counted
playerBlockLimit counting pid gs =
  foldMap (MkCounted . Map.singleton counting . boundsOf Comparison.AtMost) (PlayerEffect.blockerLimits pid gs)

-- CR 509.1b: how many creatures may block, as the interval every bound in force
-- leaves. Blocking with NONE is always admitted, whatever the interval: "can't
-- be blocked except by three or more creatures" (Phyrexian Colossus) forbids
-- one or two blockers and leaves declining to block it legal, and every "no
-- more than" already admits none.
data Bounds = MkBounds
  { -- | The fewest blockers a nonzero count may be. Phyrexian Colossus.
    fewest :: Natural.Natural,
    -- | The most there may be, or Nothing when unbounded. Charging Rhino.
    most :: Maybe Natural.Natural
  }
  deriving (Eq, Show)

-- Cumulative, CR 509.1b: a declaration must disobey none, so two bounds leave
-- only the counts both admit.
instance Semigroup Bounds where
  MkBounds a b <> MkBounds c d = MkBounds (max a c) (maybe d (\x -> Just (maybe x (min x) d)) b)

instance Monoid Bounds where
  mempty = MkBounds 0 Nothing

-- CR 509.1b: the bounds in force on how many creatures block, keyed by the
-- blockers each counts: Nothing every creature blocking, Just only those in the
-- set (Tromokratis' "all creatures defending player controls", where CR 805.10d
-- lets a teammate's creatures block beside them).
newtype Counted = MkCounted (Map.Map (Maybe (Set.Set ObjectId.ObjectId)) Bounds)
  deriving (Eq, Show)

-- Cumulative, as Bounds is: two bounds over the same blockers intersect.
instance Semigroup Counted where
  MkCounted a <> MkCounted b = MkCounted (Map.unionWith (<>) a b)

instance Monoid Counted where
  mempty = MkCounted Map.empty

-- The bounds over every creature blocking. A bound over some of them caps
-- nothing else, so this is the ceiling on the whole count.
everyBlocker :: Counted -> Bounds
everyBlocker (MkCounted m) = Map.findWithDefault mempty Nothing m

-- Whether one creature blocking alone can fall short of a bound: a floor of two
-- or more, or any floor over only some blockers (a teammate's lone blocker
-- counts none of Tromokratis', CR 805.10d).
wantsCompany :: Counted -> Bool
wantsCompany (MkCounted m) = Foldable.any (\(key, bounds) -> fewest bounds > maybe 1 (const 0) key) (Map.toList m)

-- Whether a block by `blockers` obeys every bound: none always does (CR
-- 509.1c's Example), and otherwise each bound holds over the blockers it
-- counts, so a block by a teammate alone (CR 805.10d) counts none of
-- Tromokratis' and is refused.
admits :: Counted -> Set.Set ObjectId.ObjectId -> Bool
admits (MkCounted m) blockers =
  Set.null blockers || Foldable.all (\(key, bounds) -> within bounds (Set.size (maybe blockers (Set.intersection blockers) key))) (Map.toList m)

-- A bound's comparison against its number (printed, or counted by rowBounds),
-- as an interval.
-- "Fewer than none" admits only none, which `admits` grants anyway.
boundsOf :: Comparison.Comparison -> Natural.Natural -> Bounds
boundsOf comparison n = case comparison of
  Comparison.Exactly -> MkBounds n (Just n)
  Comparison.AtLeast -> MkBounds n Nothing
  Comparison.AtMost -> MkBounds 0 (Just n)
  Comparison.LessThan -> MkBounds 0 (Just (if n == 0 then 0 else n - 1))
  Comparison.GreaterThan -> MkBounds (n + 1) Nothing

-- Whether `count` lies in the interval; `admits` grants a block by none first.
within :: Bounds -> Int -> Bool
within (MkBounds low high) count =
  toInteger count >= toInteger low && maybe True (\n -> toInteger count <= toInteger n) high

-- CR 509.1b: the bounds in force on how many creatures may block each of
-- `attackers`, keyed by attacker; one absent from the map is unbounded.
-- Charging Rhino's "can't be blocked by more than one creature", Phyrexian
-- Colossus' "except by three or more". Read through the rows `blockLimit`
-- reads, so its gate, CR 801.10 cut and CR 509.1b intersection hold here
-- unchanged; the attackers named are resolved as
-- `restrictedIn` resolves a subject, CR 612.1's rewrite included.
blockedLimits :: Maybe PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> Map.Map ObjectId.ObjectId Counted
blockedLimits defending attackers gs =
  let pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      fromRestriction row@(source, changes, _) = case rowBounds defending gs row of
        Just (bounds, Just affected) ->
          let named = if Foldable.null changes then affected else Projection.rewriteAffected changes affected
           in fmap (\attacker -> (attacker, bounds)) (filter (\attacker -> Projection.affectsOn pcs grants source attacker named gs) attackers)
        _ -> []
      -- CR 611.2a: a stored row allowing some blockers, `storedEvasions`' class.
      --
      -- Unprinted: a row allowing some of the blockers a filter describes would
      -- count only those; Parun.EffectLintSpec's "CR 509.1b no card allows some
      -- of the blockers a filter describes" keeps it out of card data.
      fromStored active
        | ActiveEvasion.allowed active == 0 = []
        | otherwise = do
            attacker <- evadingAttackers attackers gs active
            pure (attacker, MkCounted (Map.singleton Nothing (boundsOf Comparison.AtMost (ActiveEvasion.allowed active))))
   in Map.fromListWith
        (<>)
        ( Foldable.concatMap fromRestriction (filter (reachesDeclarer defending gs) (inForce defending gs))
            <> Foldable.concatMap fromStored (StoredEffects.evasions (GameState.stored gs))
        )

-- CR 611.2c: the attackers a stored evasion's class matches now, against its
-- stored controller.
evadingAttackers :: [ObjectId.ObjectId] -> GameState.GameState -> ActiveEvasion.ActiveEvasion -> [ObjectId.ObjectId]
evadingAttackers attackers gs active =
  let context = Projection.sourceContext gs (Just (ActiveEvasion.controller active)) (ActiveEvasion.source active)
   in filter (\oid -> Filter.matches context (Projection.viewOfObject oid gs) (ActiveEvasion.affected active)) attackers

-- The selectors, written out rather than a wildcard: an exhaustive case is what
-- makes a new arm a compile error at every site that would have to decide about
-- it.
attacking :: CombatRestriction.CombatRestriction -> Maybe Affected.Affected
attacking cr = case cr of
  CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless a _ _ _) -> Just a
  CombatRestriction.CantBlock {} -> Nothing
  CombatRestriction.CantBeAttacked {} -> Nothing
  CombatRestriction.CantBeBlockedBy {} -> Nothing
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

blocking :: CombatRestriction.CombatRestriction -> Maybe Affected.Affected
blocking cr = case cr of
  CombatRestriction.CantAttack {} -> Nothing
  CombatRestriction.CantBlock (AffectedUnless.MkAffectedUnless a _ _ _) -> Just a
  CombatRestriction.CantBeAttacked {} -> Nothing
  -- The Affected here names ATTACKERS, never blockers, so this selector must not
  -- see it: answering Just would take the Ring-bearer off CR 509.1a's candidate
  -- list, which is the opposite of what CR 701.54c says.
  CombatRestriction.CantBeBlockedBy {} -> Nothing
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

-- The permanents a restriction says can't be ATTACKED (CR 508.1b-c): the
-- object half of an announcement, where every selector above names its subject.
unattackable :: CombatRestriction.CombatRestriction -> Maybe Affected.Affected
unattackable cr = case cr of
  CombatRestriction.CantAttack {} -> Nothing
  CombatRestriction.CantBlock {} -> Nothing
  CombatRestriction.CantBeAttacked (AffectedUnless.MkAffectedUnless a _ _ _) -> Just a
  CombatRestriction.CantBeBlockedBy {} -> Nothing
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

-- The two "alone" selectors answer the whole record, since the company it wants
-- is half of what the sentence says.
attackingAlone :: CombatRestriction.CombatRestriction -> Maybe AloneUnless.AloneUnless
attackingAlone cr = case cr of
  CombatRestriction.CantAttack {} -> Nothing
  CombatRestriction.CantBlock {} -> Nothing
  CombatRestriction.CantBeAttacked {} -> Nothing
  CombatRestriction.CantBeBlockedBy {} -> Nothing
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone a -> Just a
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

blockingAlone :: CombatRestriction.CombatRestriction -> Maybe AloneUnless.AloneUnless
blockingAlone cr = case cr of
  CombatRestriction.CantAttack {} -> Nothing
  CombatRestriction.CantBlock {} -> Nothing
  CombatRestriction.CantBeAttacked {} -> Nothing
  CombatRestriction.CantBeBlockedBy {} -> Nothing
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone a -> Just a
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

-- The PAIRWISE selector. Its own, and not another of the ones above, because
-- what it answers is an Affected TOGETHER WITH the Filter describing the blockers
-- barred from it and the object that Filter is read from: the three are one
-- sentence, and an Affected alone would say "this creature can't be blocked" full
-- stop.
blockedBy :: CombatRestriction.CombatRestriction -> Maybe (Affected.Affected, Filter.Type.Filter Keyword.Type.Keyword, PairwiseFrame.PairwiseFrame)
blockedBy cr = case cr of
  CombatRestriction.CantAttack {} -> Nothing
  CombatRestriction.CantBlock {} -> Nothing
  CombatRestriction.CantBeAttacked {} -> Nothing
  CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy a f frame _ _ _) -> Just (a, f, frame)
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

-- `blockedBy`'s mirror: the blockers restricted and the attackers they may not
-- block.
blocksNot :: CombatRestriction.CombatRestriction -> Maybe (Affected.Affected, Filter.Type.Filter Keyword.Type.Keyword)
blocksNot cr = case cr of
  CombatRestriction.CantAttack {} -> Nothing
  CombatRestriction.CantBlock {} -> Nothing
  CombatRestriction.CantBeAttacked {} -> Nothing
  CombatRestriction.CantBeBlockedBy {} -> Nothing
  CombatRestriction.CantBlockCreatures (CantBlockCreatures.MkCantBlockCreatures a f _ _) -> Just (a, f)
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

-- The other PAIRWISE selector, one declaration over. Its own for `blockedBy`'s
-- reason: what it answers is an Affected TOGETHER WITH the players those
-- creatures may not be announced against, and an Affected alone would say "this
-- creature can't attack" full stop. CR 506.3's kinds ride along for the same
-- reason: which announcements at that seat are barred is the rest of the
-- sentence, not a second restriction.
attackingPlayer :: CombatRestriction.CombatRestriction -> Maybe (Affected.Affected, PlayerScope.PlayerScope, Set.Set AttackTargetKind.AttackTargetKind)
attackingPlayer cr = case cr of
  CombatRestriction.CantAttack {} -> Nothing
  CombatRestriction.CantBlock {} -> Nothing
  CombatRestriction.CantBeAttacked {} -> Nothing
  CombatRestriction.CantBeBlockedBy {} -> Nothing
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer (CantAttackPlayer.MkCantAttackPlayer a scope kinds _ _) -> Just (a, scope, kinds)
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

-- The bound selectors. A separate pair from the ones above rather than two more
-- of them, because what they answer is a NUMBER (on the blocking side an
-- interval of them) and no Affected can stand in for one -- which is the whole
-- reason the arms exist.
--
-- Each answers the scope beside the number: the attacking one what CR 802.3a's
-- bound counts the attackers of, the blocking one the attackers a per-attacker bound counts against.
attackingMoreThan :: CombatRestriction.CombatRestriction -> Maybe (Natural.Natural, Maybe AttackLimitScope.AttackLimitScope)
attackingMoreThan cr = case cr of
  CombatRestriction.CantAttack {} -> Nothing
  CombatRestriction.CantBlock {} -> Nothing
  CombatRestriction.CantBeAttacked {} -> Nothing
  CombatRestriction.CantBeBlockedBy {} -> Nothing
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan (AttackLimitUnless.MkAttackLimitUnless n scope _) -> Just (n, scope)
  CombatRestriction.CantBlockMoreThan {} -> Nothing

blockingBound :: CombatRestriction.CombatRestriction -> Maybe (Comparison.Comparison, Quantity.Type.Quantity, Maybe Affected.Affected, Maybe Affected.Affected)
blockingBound cr = case cr of
  CombatRestriction.CantAttack {} -> Nothing
  CombatRestriction.CantBlock {} -> Nothing
  CombatRestriction.CantBeAttacked {} -> Nothing
  CombatRestriction.CantBeBlockedBy {} -> Nothing
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan (LimitUnless.MkLimitUnless n comparison attackers counting _) -> Just (comparison, n, attackers, counting)

-- CR 509.1b: a gathered row's bound as an interval, keyed by the battlefield
-- creatures it counts, with the attackers it is counted against. The limit and
-- the creatures counted are read for the source, through the row's CR 612.1
-- text change, with `defending` as the "defending player" they may name
-- (Tromokratis; CR 805.10e under shared team turns); a negative or unanswerable
-- limit reads as 0.
rowBounds :: Maybe PlayerId.PlayerId -> GameState.GameState -> (ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], CombatRestriction.CombatRestriction) -> Maybe (Counted, Maybe Affected.Affected)
rowBounds defending gs (source, changes, restriction) = case blockingBound restriction of
  Nothing -> Nothing
  Just (comparison, quantity, attackers, counting) ->
    let rewritten = if Foldable.null changes then quantity else Projection.rewriteQuantity changes quantity
        atSeat frame = frame {Filter.defendingPlayers = Maybe.maybeToList defending}
        context = atSeat (Projection.sourceContext gs (Projection.controllerOf source gs) source)
        n = maybe 0 Integer.toNaturalSaturating (Quantity.evaluate (Projection.fullView gs) context gs source rewritten)
        countedOf affected =
          let named = if Foldable.null changes then affected else Projection.rewriteAffected changes affected
              pcs = Projection.projectAll gs
              grants = Projection.controlGrants gs
           in Set.fromList (filter (\oid -> Projection.affectsOnFramed atSeat pcs grants source oid named gs) (Map.keys pcs))
     in Just (MkCounted (Map.singleton (fmap countedOf counting) (boundsOf comparison n)), attackers)

-- CR 508.1c / CR 509.1b's second clause: the condition the creature can't
-- attack (or block) UNLESS. Read off any arm, because the clause is the same
-- sentence in both rules: which declaration a restriction forbids, in what
-- shape, and whether it is gated are all independent, and Blind-Spot Giant
-- prints one gate across two arms.
--
-- Nothing is the UNCONDITIONAL restriction (Pacifism), not a gate that fails.
gate :: CombatRestriction.CombatRestriction -> Maybe Condition.Type.Condition
gate cr = case cr of
  CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless _ c _ _) -> c
  CombatRestriction.CantBlock (AffectedUnless.MkAffectedUnless _ c _ _) -> c
  CombatRestriction.CantBeAttacked (AffectedUnless.MkAffectedUnless _ c _ _) -> c
  CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy _ _ _ c _ _) -> c
  CombatRestriction.CantBlockCreatures (CantBlockCreatures.MkCantBlockCreatures _ _ c _) -> c
  CombatRestriction.CantAttackPlayer (CantAttackPlayer.MkCantAttackPlayer _ _ _ c _) -> c
  CombatRestriction.CantAttackAlone (AloneUnless.MkAloneUnless _ _ _ c _) -> c
  CombatRestriction.CantBlockAlone (AloneUnless.MkAloneUnless _ _ _ c _) -> c
  CombatRestriction.CantAttackMoreThan (AttackLimitUnless.MkAttackLimitUnless _ _ c) -> c
  CombatRestriction.CantBlockMoreThan (LimitUnless.MkLimitUnless _ _ _ _ c) -> c

-- CR 508.1c with CR 109.5: the number a restriction's affected set compares
-- against (Ensnaring Bridge's "the number of cards in your hand"), read off any
-- arm carrying one -- the three that share Parun.Types.AffectedUnless, and
-- Parun.Types.CantBeBlockedBy (Kraken of the Straits).
amountOf :: CombatRestriction.CombatRestriction -> Maybe Quantity.Type.Quantity
amountOf cr = case cr of
  CombatRestriction.CantAttack x -> AffectedUnless.amount x
  CombatRestriction.CantBlock x -> AffectedUnless.amount x
  CombatRestriction.CantBeAttacked x -> AffectedUnless.amount x
  CombatRestriction.CantBeBlockedBy x -> CantBeBlockedBy.amount x
  CombatRestriction.CantBlockCreatures {} -> Nothing
  CombatRestriction.CantAttackPlayer {} -> Nothing
  CombatRestriction.CantAttackAlone {} -> Nothing
  CombatRestriction.CantBlockAlone {} -> Nothing
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

-- The Context an affected set (or a pairwise row's blockers) of one row is
-- matched through, with that row's amount evaluated into Filter.slotAmount for
-- the EnclosingAmount operand. Read
-- for the SOURCE, whose controller is CR 109.5's "your", through the same
-- CR 612.1 text change the affected set gets. Bind it once per row: the number
-- is one thunk shared by every candidate, and a row no candidate reaches
-- evaluates nothing.
amountFrame :: GameState.GameState -> (ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], CombatRestriction.CombatRestriction) -> Filter.Context -> Filter.Context
amountFrame gs (source, changes, restriction) = case amountOf restriction of
  Nothing -> id
  Just quantity ->
    let rewritten = if Foldable.null changes then quantity else Projection.rewriteQuantity changes quantity
        amount = Quantity.evaluate (Projection.fullView gs) (Projection.sourceContext gs (Projection.controllerOf source gs) source) gs source rewritten
     in \context -> context {Filter.slotAmount = const amount}

-- Every combat restriction some permanent on the battlefield, or some object in
-- the command zone (CR 114.4), states right now, paired with its SOURCE and
-- with CR 612.1's word swap over that source's own text. The "unless" gate is
-- NOT applied here: `inForce` applies it.
--
-- Split because a gate naming the defending player has a different answer per
-- seat (CR 802.3a), and this walk is the expensive half: one gather, one gate
-- reading per seat.
gathered :: GameState.GameState -> [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], CombatRestriction.CombatRestriction)]
gathered gs =
  let -- Hoisted out of the walk as AttackRequirement.instances hoists them, and
      -- both unforced until some permanent actually declares a restriction.
      anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.namedAbilityRemoval gs
      removedAfter = Projection.abilityRemovalAfter gs
      -- The restrictions CR 702 gives a permanent for HOLDING A KEYWORD
      -- (Parun.Engine.Keyword.mintedCombatRestrictionsOf).
      --
      -- Read off the PROJECTION, so a granted or removed keyword is seen (CR
      -- 613.1f). It has already applied both ability gates in layer order:
      -- `removed` asked here would drop a keyword a later-timestamped grant
      -- restored.
      --
      -- No CR 612.1 word swap: CR 612.2 reaches words printed on the card, not
      -- what a keyword MEANS.
      mintedRows source =
        if anyMinted
          then fmap (\restriction -> (source, [], restriction)) (Keyword.mintedCombatRestrictionsOf (Projection.keywordsOf source gs))
          else []
      -- A short-circuit: projecting every permanent on every declaration would
      -- cost every board a walk that almost no board needs. One shared thunk,
      -- so the battlefield is scanned once per read.
      --
      -- COPIABLE values are enough for the permanents (CR 707.2a). The other
      -- disjuncts are the grants that stand nowhere on the battlefield: a
      -- stored continuous effect (CR 611.2a) and a static ability functioning
      -- from another zone (CR 114.4, 113.6). Proved by Parun.ProjectionSpec's
      -- "still bars the ... blocker" boards.
      --
      -- CR 122.1b's keyword counter is on no base face, and decayed mints CR
      -- 702.147a's "can't block".
      -- data/scenarios/combat/cr-122-1b-two-decayed-counters-announced-as-x-stop-both-creatures-blocking.json
      -- proves it, through Rot-Curse Rakshasa. An ability sticker (CR 123.7) is
      -- Projection.stickerWrites.
      anyMinted =
        Foldable.any baseCouldMint (Set.toList (GameState.battlefield gs))
          || Projection.storedWrites minting gs
          || Projection.elsewhereGrants minting gs
          || Projection.stickerWrites minting gs
      minting = Projection.grantsKeywordWhere Keyword.mintsCombatRestriction
      baseCouldMint oid =
        Foldable.any (Foldable.any (Projection.grantsKeywordWhere Keyword.mintsCombatRestriction) . StaticAbility.modifications) (Projection.staticAbilitiesOf oid gs)
          || Projection.anyCopiableKeyword Keyword.mintsCombatRestriction oid gs
          || Foldable.any countedKeywordMints (Map.keys (Projection.countersOf oid gs))
          -- CR 612.6: a keyword the full text brought is on no copiable value.
          || Maybe.isJust (Projection.fullTextOf oid gs)
      -- CR 122.1b: the keyword a keyword counter grants, asked of the counters
      -- themselves rather than of the projection that turns them into layer-6
      -- grants -- this is the SHORT-CIRCUIT, and projecting the permanent is the
      -- work it exists to skip. Exhaustive rather than a wildcard, so a later
      -- kind that grants a keyword fails to compile here instead of silently
      -- granting nothing.
      countedKeywordMints kind = case kind of
        CounterKind.Keyword kw -> Keyword.mintsCombatRestriction kw
        CounterKind.PlusOnePlusOne -> False
        CounterKind.MinusOneMinusOne -> False
        CounterKind.Loyalty -> False
        CounterKind.Lore -> False
        CounterKind.Defense -> False
        CounterKind.Time -> False
        CounterKind.Age -> False
        CounterKind.Fade -> False
        CounterKind.Shield -> False
        CounterKind.Finality -> False
        CounterKind.Stun -> False
        CounterKind.Level -> False
        CounterKind.Hone -> False
        CounterKind.UnsafePowerToughness _ _ -> False
        CounterKind.Named _ -> False
      -- CR 701.60c: a suspected permanent "can't block". Read off
      -- Object.designations, so it ends when the designation does. The menace
      -- half is in Parun.Engine.Projection.designationGathered.
      --
      -- The RULES grant this ability rather than the permanent's rules text
      -- generating it, so it takes NEITHER half of `keepsAbilities` below:
      --
      -- - CR 613.1f's layer-6 removal reaches it in TIMESTAMP ORDER, the
      --   grant's timestamp being the permanent's own, so this row asks
      --   `removedAfter`. The cr-613-7 Humility scenario pair in
      --   data/scenarios/combat proves it
      --   (docs/decisions/which-timestamp-the-suspected-designations-abilities-have.md).
      -- - CR 305.7's layer-4 strip spares it, as an ability granted by another
      --   effect. Proved by data/scenarios/combat's "CR 305.7 setting a
      --   suspected land's subtype spares the ability rule 701.60c granted", on
      --   a Convincing Mirage'd Dryad Arbor.
      designationRows source = case Game.lookupObject source gs of
        Just obj
          | Set.member Designation.Suspected (Object.designations obj),
            not (removedAfter (Object.timestamp obj) source) ->
              [(source, [], CombatRestriction.CantBlock (AffectedUnless.MkAffectedUnless (Affected.Matching Filter.Type.IsSource) Nothing Nothing Nothing))]
        _ -> []
      -- The two ability losses the printed rows below check for: CR 305.7's
      -- basic-land subtype set, and CR 604.2 against a CR 613.1f layer-6 removal.
      -- Split, because the designation row above asks NEITHER -- rule 701.60c's
      -- grant is not generated from rules text, and what a layer-6 removal costs a
      -- RULES-granted ability is a timestamp question that only the printed rows
      -- can settle with a bare bit.
      keepsRulesText source = Projection.liveAfterLayers anySetter source gs
      -- The CR 613.1f half is asked per ROW, by the row's name
      -- (RuleAbilities.Engine.nameOf): a removal naming one restriction
      -- leaves the source's others standing.
      -- Parun.ActivateSpec's Synthetic Grounded Sentry group proves it.
      keepsAbilities source restriction = keepsRulesText source && not (removed (RuleAbilities.Engine.nameOf restriction) source)
      -- CR 613.1f: the restrictions a stored grant gave the permanent (Chomping
      -- Kavu's backup), whose gates Projection.grantedRuleAbilities has asked
      -- already, so no `keepsAbilities` and no CR 612.1 word swap (CR 612.3).
      -- The source is the host, per CR 113.7. data/scenarios/keyword-trigger's
      -- Chomping Kavu proves it.
      grantedRules = Projection.grantedRuleAbilities gs
      grantedRows source = fmap (\restriction -> (source, [], restriction)) (RuleAbilities.combatRestrictions (grantedRules source))
      fromPermanent source =
        designationRows source <> mintedRows source <> grantedRows source <> case RuleAbilities.combatRestrictions (Projection.ruleAbilitiesOf source gs) of
          -- Every permanent in almost every game.
          [] -> []
          restrictions ->
            -- The same two ability losses AttackRequirement.instances asks
            -- about, as `keepsAbilities` above. Why CR 613.6 cannot rescue a
            -- restriction that has started to apply is argued in
            -- BlockRequirement.instances, as is why CR 613.11 also lets the CR
            -- 305.7 gate, liveAfterLayers, read the finished projection.
            case filter (keepsAbilities source) restrictions of
              [] -> []
              kept ->
                -- CR 612.1's word swap over the source's own text, computed
                -- HERE rather than hoisted beside anySetter: readerTextChanges
                -- folds the whole continuous-effect list, and the empty case
                -- above already turned away every permanent that prints no
                -- restriction.
                let changes = Projection.readerTextChanges source gs
                 in fmap (\restriction -> (source, changes, restriction)) kept
      -- CR 114.4, 113.6p: only what Vanguard.functionsFromCommandZone admits,
      -- not the whole zone, or a commander whose card printed Silent Arbiter's
      -- bound would cap the table's attackers from the command zone.
      -- Parun.VanguardSpec's "CR 902.7 a vanguard's combat restriction
      -- functions from the command zone" proves it.
      --
      -- This branch asks no liveness gate, CR 612.1 text change or minted rows,
      -- since the pool's CR 613.1f removers and text changers reach none of
      -- these objects. The "unless" gate IS asked.
      fromCommandZone source
        | Vanguard.functionsFromCommandZone source gs =
            fmap (\restriction -> (source, [], restriction)) (RuleAbilities.combatRestrictions (Projection.ruleAbilitiesOf source gs))
        | otherwise = []
   in Foldable.concatMap fromPermanent (Set.toList (GameState.battlefield gs))
        <> Foldable.concatMap fromCommandZone (Set.toList (GameState.command gs))

-- CR 508.1c / CR 509.1b's second clause, asked of ONE row against ONE defending
-- player. A gate that HOLDS lifts the restriction, so `inForce` drops it; one
-- that does not leaves it in force, which is why an ungated restriction is
-- False here.
--
-- Evaluated once per RESTRICTION and not per candidate: CR 109.5's "you" is the
-- SOURCE's controller, and Filter.IsSource names the source, so Blind-Spot
-- Giant's "another Giant" excludes the Giant printing the sentence.
--
-- CR 612.1: the gate is REWRITTEN before it is asked, so a hacked Glacial
-- Crasher counts Islands.
--
-- CR 508.5: the gate may name the DEFENDING PLAYER, one specific player the
-- caller supplies, since the answer belongs to an attack target (CR 508.5a,
-- 802.3a). Nothing leaves the restriction in force: outside combat there is no
-- attack to make.
lifted :: Maybe PlayerId.PlayerId -> GameState.GameState -> (ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], CombatRestriction.CombatRestriction) -> Bool
lifted defending gs = liftedAgainst (Turn.activePlayers gs) defending gs

-- `lifted` with the attacking players a gate may name (CR 805.10c) the caller's
-- to say too.
liftedAgainst :: [PlayerId.PlayerId] -> Maybe PlayerId.PlayerId -> GameState.GameState -> (ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], CombatRestriction.CombatRestriction) -> Bool
liftedAgainst attackers defending gs (source, changes, restriction) = case gate restriction of
  Nothing -> False
  Just condition ->
    Condition.holds
      (Projection.fullView gs)
      (Projection.sourceContext gs (Projection.controllerOf source gs) source)
        { Filter.defendingPlayers = Maybe.maybeToList defending,
          Filter.activePlayers = attackers
        }
      gs
      source
      (if Foldable.null changes then condition else Projection.rewriteCondition changes condition)

-- The rows `gathered` found whose CR 508.1c / CR 509.1b gate does not lift them,
-- judged against the defending player the caller names. Every reader below goes
-- through this rather than through `gathered`.
inForce :: Maybe PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], CombatRestriction.CombatRestriction)]
inForce defending gs = filter (not . lifted defending gs) (gathered gs)

-- The shared walk behind the SUBJECT-CARRYING questions above, over the
-- restrictions `select` keeps.
--
-- A set of ids and not a per-creature predicate, which would walk the
-- battlefield per candidate and make the pass quadratic (#200). `candidates` is
-- the caller's chosen-from set (CR 508.1a, 509.1a).
--
-- What the answer means depends on the reader. `cantAttack` and `cantBlock`
-- name creatures in no legal declaration, so their sets are subtracted from the
-- candidate list, which also keeps CR 508.1d's and CR 509.1c's maximizations
-- honest. `cantAttackAlone` and `cantAttackDefender` name creatures in SOME
-- legal declaration, so subtracting them would forbid declarations the rules
-- allow.
restricted :: (CombatRestriction.CombatRestriction -> Maybe Affected.Affected) -> Maybe PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
restricted select defending candidates gs = restrictedIn (inForce defending gs) select candidates gs

-- `restricted` against rows the caller has already gated, so a reader asking the
-- same board once per defending player pays for one gather rather than one each
-- (cantAttackDefender).
restrictedIn :: [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], CombatRestriction.CombatRestriction)] -> (CombatRestriction.CombatRestriction -> Maybe Affected.Affected) -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
restrictedIn rows select candidates gs =
  let -- CR 613.11 puts these effects after every layer, so the affected set is
      -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      -- read against the FULL projection -- the opposite of
      -- Projection.affects's callers inside the layer fold, which read
      -- characteristics as of their own layer.
      named frame source affected creature =
        Projection.affectsOnFramed
          frame
          pcs
          grants
          source
          creature
          affected
          gs
      -- CR 612.1 again, on the other half of the same printed sentence: the
      -- AFFECTED set is rewritten before it is asked, so a hacked "Swamps can't
      -- attack" reads Islands.
      --
      -- CR 116.2d: a creature whose CONTROLLER has paid to ignore the ability
      -- stating this restriction is not restricted by it. Asked per (row,
      -- creature), because one ability may restrict creatures several players
      -- control. Dropped HERE, at the walk every subject-carrying reader goes
      -- through, so one payment reaches CR 508.1a's and CR 509.1a's candidate
      -- lists and CR 506.5's "alone" question at once and no later gate can
      -- forget it.
      fromRestriction row@(source, changes, restriction) = case select restriction of
        Nothing -> []
        Just affected ->
          let frame = amountFrame gs row
           in filter
                (\creature -> named frame source (if Foldable.null changes then affected else Projection.rewriteAffected changes affected) creature && not (IgnoredAbility.ignoredForSubject creature source (RuleAbilities.Engine.nameOf restriction) gs))
                candidates
   in Set.fromList (Foldable.concatMap fromRestriction rows)

-- The "alone" readers' walk: each of `subjects` a row `select` keeps restricts,
-- mapped to the company that row wants -- the members of `pool` other than the
-- creature itself that the row's `alongside` matches, every one of them when it
-- has none (CR 506.5's "alone").
--
-- THE FILTER'S CONTEXT IS THE RESTRICTED CREATURE'S: Okk's "a creature with
-- greater power" compares against that creature, not necessarily the source.
companionsIn :: [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], CombatRestriction.CombatRestriction)] -> (CombatRestriction.CombatRestriction -> Maybe AloneUnless.AloneUnless) -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Map.Map ObjectId.ObjectId [Company]
companionsIn rows select subjects pool gs =
  let fromRow row@(_, changes, restriction) = case select restriction of
        Nothing -> []
        Just aloneUnless ->
          let wanted = fmap (if Foldable.null changes then id else WordSwap.rewrite changes) (AloneUnless.alongside aloneUnless)
              company creature =
                MkCompany
                  (AloneUnless.others aloneUnless)
                  ( Set.fromList
                      ( filter
                          (\other -> other /= creature && Maybe.maybe True (Filter.matches (Projection.pairwiseContext gs creature) (Projection.viewOfObject other gs)) wanted)
                          pool
                      )
                  )
           in fmap (\creature -> (creature, [company creature])) (Set.toList (restrictedIn [row] (fmap AloneUnless.affected . select) subjects gs))
   in Map.fromListWith (flip (<>)) (Foldable.concatMap fromRow rows)

-- The permanents that `source`'s ability named `name` restricts right now,
-- whose controllers Parun.Engine.Ignore offers the ignore to.
--
-- The ignore is NOT applied here: CR 116.2d forbids no repeat, so the offer has
-- to stand after it has been taken. `restrictedIn` is the filtered reading.
--
-- EVERY subject-naming arm, through `subjectOf`: one payment lifts whatever
-- that ability states.
namedSubjects :: ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> [ObjectId.ObjectId]
namedSubjects source name gs =
  let pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      candidates = Set.toList (GameState.battlefield gs)
      fromRestriction row@(rowSource, changes, restriction) = case subjectOf restriction of
        Just affected
          | rowSource == source,
            RuleAbilities.Engine.nameOf restriction == Just name ->
              let frame = amountFrame gs row
               in filter
                    (\candidate -> Projection.affectsOnFramed frame pcs grants source candidate (if Foldable.null changes then affected else Projection.rewriteAffected changes affected) gs)
                    candidates
        _ -> []
      -- CR 508.5a: a gate naming the defending player is read per seat, so a row
      -- restricts its subjects when it is in force at ANY defending seat -- some
      -- announcement it forbids. No defending player is `lifted`'s Nothing. No
      -- card in data/cards both grants the ignore and gates on the defending
      -- player, so no test observes the per-seat reading.
      seats = case Defender.defendingPlayers gs of
        [] -> [Nothing]
        players -> fmap Just players
      live row = Foldable.any (\seat -> not (lifted seat gs row)) seats
   in Foldable.concatMap fromRestriction (filter live (gathered gs))

-- The union of the subject-naming selectors above -- what CR 116.2d's offer
-- reads, where each declaration's reader takes one of them. The two BOUNDING
-- arms carry no name (Parun.Engine.RuleAbilities.nameOf), so no offer could
-- reach a creature through them.
subjectOf :: CombatRestriction.CombatRestriction -> Maybe Affected.Affected
subjectOf cr = case cr of
  CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless a _ _ _) -> Just a
  CombatRestriction.CantBlock (AffectedUnless.MkAffectedUnless a _ _ _) -> Just a
  -- Names what is ATTACKED, not a creature restricted, so no offer reaches it.
  CombatRestriction.CantBeAttacked {} -> Nothing
  CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy a _ _ _ _ _) -> Just a
  CombatRestriction.CantBlockCreatures (CantBlockCreatures.MkCantBlockCreatures a _ _ _) -> Just a
  CombatRestriction.CantAttackPlayer (CantAttackPlayer.MkCantAttackPlayer a _ _ _ _) -> Just a
  CombatRestriction.CantAttackAlone (AloneUnless.MkAloneUnless a _ _ _ _) -> Just a
  CombatRestriction.CantBlockAlone (AloneUnless.MkAloneUnless a _ _ _ _) -> Just a
  CombatRestriction.CantAttackMoreThan {} -> Nothing
  CombatRestriction.CantBlockMoreThan {} -> Nothing

-- CR 509.1b's PAIRWISE restrictions: which (blocker, attacker) pairs an effect
-- in force right now forbids.
--
-- PAIRS, because the restriction is about a blocker RELATIVE TO an attacker.
-- Computed ONCE per declaration pass: a per-pair predicate would walk the
-- battlefield inside Parun.Engine.Combat.bestBlockDeclaration's search (#200).
--
-- THE FILTER'S CONTEXT IS THE ROW'S FRAME (Parun.Types.PairwiseFrame).
-- Attacker: the attacker and its controller, so CR 701.54c compares the blocker
-- with the Ring-bearer's power. Source: the permanent stating the row and its
-- controller (CR 109.5), so Champion of Lambholt compares every blocker with
-- its own power whether or not it attacks. data/scenarios's
-- champion-of-lambholt-bars-blockers-weaker-than-itself-while-not-attacking
-- proves the second.
cantBeBlockedBy :: Set.Set (ObjectId.ObjectId, ObjectId.ObjectId) -> Maybe PlayerId.PlayerId -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, ObjectId.ObjectId)
cantBeBlockedBy reaching defending blockers attackers gs =
  let -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      named amounted source affected creature =
        Projection.affectsOnFramed
          amounted
          pcs
          grants
          source
          creature
          affected
          gs
      -- CR 612.1: the attackers the sentence names and the blockers it
      -- describes are both words on the SOURCE's card, so one text change
      -- reaches both.
      --
      -- CR 109.5: the row's amount (Kraken of the Straits' Islands you control)
      -- is read for the source and framed into both halves, as `restrictedIn`
      -- frames it into the affected set. data/scenarios's
      -- kraken-of-the-straits-bars-blockers-weaker-than-your-island-count is
      -- the proof.
      fromRestriction row@(source, changes, restriction) = case blockedBy restriction of
        Nothing -> []
        Just (affected, criterion, frame) ->
          let subject = if Foldable.null changes then affected else Projection.rewriteAffected changes affected
              wanted = if Foldable.null changes then criterion else WordSwap.rewrite changes criterion
              amounted = amountFrame gs row
              stating = Projection.sourceContext gs (Projection.controllerOf source gs) source
              -- Lazy in the power and toughness, which a filter naming no
              -- source-power or source-toughness atom never forces.
              -- CR 123.6: the carrier of rule 702.16f's minted row IS the
              -- attacker (Affected.Matching Filter.IsSource), so the stickers
              -- come off the same object the power does.
              context attacker = case frame of
                PairwiseFrame.Counterpart ->
                  (Projection.pairwiseContext gs attacker)
                    { Filter.carrierStickers = Game.stickersOn attacker gs
                    }
                PairwiseFrame.Source -> stating
              matched attacker blocker = Filter.matches (amounted (context attacker)) (blockerView reaching blocker attacker gs) wanted
              barred attacker = fmap (\blocker -> (blocker, attacker)) (filter (matched attacker) blockers)
              -- CR 116.2d: the ATTACKERS are what the sentence restricts, so it
              -- is their controller whose payment lifts it. A regression fence:
              -- no printing states this arm and grants an ignore.
              unignored attacker = not (IgnoredAbility.ignoredForSubject attacker source (RuleAbilities.Engine.nameOf restriction) gs)
           in Foldable.concatMap barred (filter (\attacker -> named amounted source subject attacker && unignored attacker) attackers)
   in Set.fromList (Foldable.concatMap fromRestriction (inForce defending gs))

-- CR 509.1b's pairwise restrictions from BOTH sides: every (blocker, attacker)
-- pair `cantBeBlockedBy`, `cantBlockCreatures` or `storedEvasions` forbids.
--
-- A gate naming the defending player is read per ATTACKER, at the player it is
-- attacking (CR 508.5 / 805.10e), not at the blocker's controller: the two
-- differ once a teammate's creature blocks under the shared team turns option
-- (CR 805.10d), or once a block is switched.
-- data/scenarios/combat/cr-508-5-a-blocker-general-jarkeld-switches-onto-graxiplon-reads-its-gate-at-carol-whom-it.json
-- and
-- cr-805-10e-a-teammate-s-block-reads-graxiplon-s-gate-at-dave-whom-it-attacks.json
-- are the proof.
--
-- `reaching` is the pairs a permission lets block as though the blocker had
-- reach (Parun.Engine.RulePermission.blockWaived): CR 609.4 reads the blocker
-- with reach for that pair's restrictions too. data/scenarios's
-- dragon-hunter-blocks-a-dragon-past-sidar-kondo is the proof.
barredBlocks :: Set.Set (ObjectId.ObjectId, ObjectId.ObjectId) -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, ObjectId.ObjectId)
barredBlocks reaching blockers attackers gs =
  let seatOf attacker = Defender.playerOfAttacker Projection.viewWithLastKnownAnywhere attacker gs
      bySeat = Map.fromListWith (flip (<>)) (fmap (\attacker -> (seatOf attacker, [attacker])) attackers)
      atSeat (seat, theirs) = Set.union (cantBeBlockedBy reaching seat blockers theirs gs) (cantBlockCreatures reaching seat blockers theirs gs)
   in Set.unions (cantBlockAttacker blockers attackers gs : storedEvasions reaching blockers attackers gs : fmap atSeat (Map.toList bySeat))

-- CR 609.4: the blocker's view, with reach for a pair in `reaching`.
blockerView :: Set.Set (ObjectId.ObjectId, ObjectId.ObjectId) -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Filter.View
blockerView reaching blocker attacker gs =
  let view = Projection.viewOfObject blocker gs
   in if Set.member (blocker, attacker) reaching
        then view {Filter.keywords = withReach (Filter.keywords view)}
        else view

-- CR 609.4: a keyword map as though it had reach.
withReach :: Map.Map Keyword.Type.Keyword Natural.Natural -> Map.Map Keyword.Type.Keyword Natural.Natural
withReach = Map.insertWith max Keyword.Type.Reach 1

-- CR 509.1b / 611.2c: every (blocker, attacker) pair a stored,
-- resolution-generated "can't be blocked" forbids -- Veiling Oddity's
-- "creatures can't be blocked this turn". Every blocker the row's blocker
-- filter matches is barred from an attacker its class matches, both re-read
-- against the LIVE board here, so a creature that entered after the effect
-- began is inside it: `storedSubjects`'s Matching arm and for its reasons, CR
-- 109.5's "you" the STORED controller among them. data/scenarios/combat's
-- Veiling Oddity scenarios are the proof.
--
-- Unioned beside the printed rows, for `blockProhibited`'s reasons.
--
-- PAIRWISE, `cantBeBlockedBy`'s shape: the row's blocker filter is matched in
-- the ATTACKER's context (Projection.pairwiseContext), so Space Beleren's "only
-- by creatures in the same sector" compares each blocker with the attacker it
-- would block.
-- data/scenarios/space-sculptor/cr-702-158e-the-plus-1-lets-a-creature-be-blocked-only-from-its-own-sector.json
-- is the proof. Tadeas, Juniper Ascendant's "greater power" is greater than
-- that attacker's as blockers are declared
-- (docs/decisions/when-tadeass-greater-power-is-compared.md). A row allowing
-- some blockers bars no pair: `blockedLimits` reads it.
storedEvasions :: Set.Set (ObjectId.ObjectId, ObjectId.ObjectId) -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, ObjectId.ObjectId)
storedEvasions reaching blockers attackers gs =
  let evading active =
        let barredFrom attacker = filter (\blocker -> Filter.matches (Projection.pairwiseContext gs attacker) (blockerView reaching blocker attacker gs) (ActiveEvasion.blockers active)) blockers
         in do
              attacker <- evadingAttackers attackers gs active
              blocker <- barredFrom attacker
              pure (blocker, attacker)
   in Set.fromList (Foldable.concatMap evading (filter ((== 0) . ActiveEvasion.allowed) (StoredEffects.evasions (GameState.stored gs))))

-- CR 509.1b: which (blocker, attacker) pairs a restriction written from the
-- BLOCKER's side forbids -- Brassclaw Orcs' "can't block creatures with power 2
-- or greater", the Spirit token's "can't block ... non-Spirit creatures".
-- `cantBeBlockedBy`'s walk with the sides swapped: the Filter is matched
-- against each attacker in the blocker's context, so Spitfire Handler's
-- "greater than this creature's power" compares against the blocker.
cantBlockCreatures :: Set.Set (ObjectId.ObjectId, ObjectId.ObjectId) -> Maybe PlayerId.PlayerId -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, ObjectId.ObjectId)
cantBlockCreatures reaching defending blockers attackers gs =
  let pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      named source affected creature = Projection.affectsOn pcs grants source creature affected gs
      -- CR 609.4: `named` with the blocker projected with reach, `blockerView`'s
      -- reading for the affected set (Sidar Kondo of Jamuraa's "without flying
      -- or reach").
      namedReaching source affected creature = Projection.affectsOn (Map.adjust (\pc -> pc {PC.keywords = withReach (PC.keywords pc)}) creature pcs) grants source creature affected gs
      fromRestriction (source, changes, restriction) = case blocksNot restriction of
        Nothing -> []
        Just (affected, criterion) ->
          let subject = if Foldable.null changes then affected else Projection.rewriteAffected changes affected
              wanted = if Foldable.null changes then criterion else WordSwap.rewrite changes criterion
              context = Projection.pairwiseContext gs
              matched blocker attacker = Filter.matches (context blocker) (Projection.viewOfObject attacker gs) wanted
              -- Asked once per blocker each way, lazily: a board with no
              -- permission in force never projects a blocker with reach.
              barred blocker =
                let plain = named source subject blocker
                    lent = namedReaching source subject blocker
                    applies attacker = if Set.member (blocker, attacker) reaching then lent else plain
                 in fmap (\attacker -> (blocker, attacker)) (filter (\attacker -> applies attacker && matched blocker attacker) attackers)
              -- CR 116.2d, `cantBeBlockedBy`'s filter with the BLOCKERS as the
              -- subject; a regression fence for its reason.
              unignored blocker = not (IgnoredAbility.ignoredForSubject blocker source (RuleAbilities.Engine.nameOf restriction) gs)
           in Foldable.concatMap barred (filter unignored blockers)
   in Set.fromList (Foldable.concatMap fromRestriction (inForce defending gs))

-- CR 508.1c through CR 802.3a: which (creature, player, kind) rows an effect in
-- force right now forbids -- the announcements a creature may not make against
-- those players (CR 508.1b).
--
-- CR 506.3's kind is the third component because one printed sentence can name
-- several; Parun.Engine.Game.attackTargetKind turns an announcement back into
-- one.
--
-- The SCOPE's perspective is CR 109.5's "you", the source's controller, not the
-- attacker's as in `cantBeBlockedBy`. A source whose controller cannot be found
-- names nobody rather than everybody.
--
-- No CR 612.1 word swap is owed on the scope: a PlayerScope prints no word a
-- text-changing effect reaches. The affected set is rewritten.
--
-- The STORED rows naming an AimedAt are unioned in here. A row has outlived its
-- source (CR 611.2a), so it opts out of the liveness checks and the word swap,
-- and its scope is read against the controller the resolution stored (CR
-- 109.5).
cantAttackPlayer :: [ObjectId.ObjectId] -> [PlayerId.PlayerId] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, PlayerId.PlayerId, AttackTargetKind.AttackTargetKind)
cantAttackPlayer candidates players gs =
  let rows = gathered gs
      stored active = case ActiveAttackProhibition.aimedAt active of
        Nothing -> []
        Just (AimedAt.MkAimedAt aimed kinds Nothing) -> do
          creature <- storedSubjects candidates gs active
          pid <- filter (storedAimsAt gs active aimed) players
          kind <- Set.toList kinds
          pure (creature, pid, kind)
        -- Some of a seat's permanents only, `cantAttackPermanent`'s.
        Just (AimedAt.MkAimedAt _ _ (Just _)) -> []
      -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      named source affected creature =
        Projection.affectsOn
          pcs
          grants
          source
          creature
          affected
          gs
      fromRestriction player (source, changes, restriction) = case attackingPlayer restriction of
        Nothing -> []
        Just (affected, scope, kinds) ->
          let subject = if Foldable.null changes then affected else Projection.rewriteAffected changes affected
              barred = case Projection.controllerOf source gs of
                Nothing -> []
                Just you -> filter (\pid -> PlayerEffect.inScopeWithin (Just source) (Just you) pid you gs scope) [player]
              -- CR 116.2d, `cantBeBlockedBy`'s filter on the other pairwise
              -- arm and a regression fence for the same reason.
              unignored creature = not (IgnoredAbility.ignoredForSubject creature source (RuleAbilities.Engine.nameOf restriction) gs)
           in do
                creature <- filter (\creature -> named source subject creature && unignored creature) candidates
                pid <- barred
                kind <- Set.toList kinds
                pure (creature, pid, kind)
      -- CR 508.5 through CR 802.3a: this arm's own gate is read at the seat the
      -- row names, which is the player being attacked and so the defending player
      -- of that announcement. One gather, one gate reading per seat,
      -- cantAttackDefender's shape: Arboria's "that player", whose scenarios
      -- in data/scenarios/arboria prove it.
      forSeat player = Foldable.concatMap (fromRestriction player) (filter (not . lifted (Just player) gs) rows)
   in Set.fromList (Foldable.concatMap forSeat players <> Foldable.concatMap stored (liveAttackProhibitions gs))

-- CR 508.1c: which (creature, permanent) announcements a stored row naming an
-- AimedAt permanents filter forbids, Jace, Multiverse Architect's "creatures
-- they control can't attack Jaces you control". `cantAttackPlayer`'s stored half
-- keyed by the permanent, since the row bars some of a seat's planeswalkers and
-- not others. Each of `permanents` comes with its defending player (CR 508.5)
-- and its CR 506.3 kind; the filter is read live against the stored controller
-- (CR 611.2c, CR 109.5), as `storedSubjects` reads the affected class.
cantAttackPermanent :: [ObjectId.ObjectId] -> [(ObjectId.ObjectId, PlayerId.PlayerId, AttackTargetKind.AttackTargetKind)] -> GameState.GameState -> Set.Set (ObjectId.ObjectId, ObjectId.ObjectId)
cantAttackPermanent candidates permanents gs =
  let fromRow active = case ActiveAttackProhibition.aimedAt active of
        Just (AimedAt.MkAimedAt aimed kinds (Just f)) ->
          let context = Projection.sourceContext gs (Just (ActiveAttackProhibition.controller active)) (ActiveAttackProhibition.source active)
              barred (oid, pid, kind) = Set.member kind kinds && storedAimsAt gs active aimed pid && Filter.matches context (Projection.viewOfObject oid gs) f
              subjects = storedSubjects candidates gs active
           in do
                (oid, _, _) <- filter barred permanents
                creature <- subjects
                pure (creature, oid)
        _ -> []
   in Set.fromList (Foldable.concatMap fromRow (liveAttackProhibitions gs))

-- Whether a stored row's AimedPlayers names this seat: CR 109.5 read against the
-- controller the resolution stored.
storedAimsAt :: GameState.GameState -> ActiveAttackProhibition.ActiveAttackProhibition -> AimedPlayers.AimedPlayers -> PlayerId.PlayerId -> Bool
storedAimsAt gs active aimed pid = case aimed of
  AimedPlayers.Scoped scope -> PlayerEffect.inScope pid (ActiveAttackProhibition.controller active) gs scope
  AimedPlayers.BoundPlayer bound -> pid == bound
  -- Baked as the row is stored, so an unbaked slot names nobody.
  AimedPlayers.EachInSlot _ -> False

-- The walk behind `blockLimit`, over the restrictions `select` keeps. An
-- INTERSECTION, because CR 509.1b's restrictions are cumulative; mempty where
-- none is in force.
--
-- `select` sees the whole row, so rowBounds can read a counted bound through
-- the row's CR 612.1 text change; the gate was already rewritten and asked in
-- `inForce`.
bounded :: ((ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], CombatRestriction.CombatRestriction) -> Maybe Counted) -> Maybe PlayerId.PlayerId -> GameState.GameState -> Counted
bounded select defending gs =
  mconcat (Maybe.mapMaybe select (filter (reachesDeclarer defending gs) (inForce defending gs)))

-- CR 801.10: a bound constrains the declaring player's own creatures, so it is
-- in force only when that player is within the range of influence of the
-- source's controller. A source with no controller, or no declarer named, cuts
-- nothing. Parun.RangeOfInfluenceSpec's "CR 801.10 a limit on attackers or
-- blockers does not bind a player outside its controller's range" proves both.
--
-- CR 801.18: nor does a planar card's bound (Plane.exemptFromRange). A
-- regression fence: the declarer is always in the planar controller's range (CR
-- 901.6, 801.3).
reachesDeclarer :: Maybe PlayerId.PlayerId -> GameState.GameState -> (ObjectId.ObjectId, a, b) -> Bool
reachesDeclarer declarer gs (source, _, _) = case declarer of
  Just pid
    | not (Map.null (RangeOfInfluence.unwrap (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))))) && not (Plane.exemptFromRange source gs) ->
        Foldable.all (\you -> Game.inRangeOf you pid gs) (Projection.controllerOf source gs)
  _ -> True
