{-# LANGUAGE Safe #-}

-- Instructions to objects, zones and libraries (Parun.Types.Effect) as the
-- predicates Oracle text words them with (CR 608.2c).
module Parun.Oracle.Effect.Object where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Continuous as Continuous
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Face as Face.Oracle
import qualified Parun.Oracle.Filter as Filter
import qualified Parun.Oracle.Predicate as Predicate
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Discover as Discover
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RequireBlock as RequireBlock
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSelection as TargetSelection
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

-- | "Counter [object]" (CR 701.6a). Any other counter is not spelled out
-- here.
countered :: Target.Context -> Counter.Counter -> [Predicate.Predicate]
countered context c
  | Maybe.isNothing (Counter.slot c),
    Maybe.isNothing (Counter.sources c),
    Maybe.isNothing (Counter.instead c) = do
      ref <- Target.object context Target.All (Counter.ref c)
      [Predicate.MkPredicate Nothing (Text.pack "counter " <> Target.wording ref) [] (Target.mentions ref) Nothing False]
  | otherwise = []

-- | "Copy [spell]. You may choose new targets for the copy" (CR 707.10c),
-- one copy you make, joined as Twincast, Mica, Reader of Ruins or Reality
-- Is Mine to Control prints it. Any other copy renders nothing.
copied :: Target.Context -> CopyStackObject.CopyStackObject ability -> [Predicate.Predicate]
copied context c
  | CopyStackObject.targets c == CopyTargets.ChosenByController,
    CopyStackObject.quantity c == CopyStackObject.defaultQuantity,
    CopyStackObject.copier c == CopyStackObject.defaultCopier,
    Foldable.null (CopyStackObject.exceptions c),
    Maybe.isNothing (CopyStackObject.slot c),
    Maybe.isNothing (CopyStackObject.carrier c),
    Maybe.isNothing (CopyStackObject.chapter c) = do
      ref <- Target.object context Target.All (CopyStackObject.ref c)
      joined <- [". You may", " and you may", ", and you may"]
      [Predicate.MkPredicate Nothing (Text.pack "copy " <> Target.wording ref <> Text.pack joined <> Text.pack " choose new targets for the copy") [] (Target.mentions ref) Nothing False]
  | otherwise = []

-- | "Create [tokens]" (CR 111.1). A token that IS a die (Create.die), or one
-- lent triggered abilities (Create.triggeredAbilitiesOf), or made one at a time
-- (Create.individually), or named by its creator (Create.named) has no wording yet, so it renders nothing. Several
-- kinds are one list: "create a Clue token, a Food token, and a Treasure token"
-- (Fae Offering).
created :: Target.Context -> Create.Create Card.Card Continuous.Ability -> [Predicate.Predicate]
created context c
  | Create.riders c == EntryRiders.defaultValue && Maybe.isNothing (Create.die c) && Maybe.isNothing (Create.triggeredAbilitiesOf c) && not (Create.individually c) && not (Create.named c) = do
      let kind (CreatePart.MkCreatePart quantity card) = do
            (one, many) <- Face.Oracle.token (Target.keyword context) card
            a <- Target.amounts context quantity
            let some q = case q of
                  Quantity.Literal 1 -> [Prose.article one <> Text.pack " " <> one]
                  Quantity.Literal n | n > 1 -> [Prose.cardinal n <> Text.pack " " <> many] <> (Monad.guard (Foldable.elem card (Target.made context)) *> [Prose.cardinal n <> Text.pack " of those tokens"])
                  _ -> []
            (tokens, led) <- case Target.reading a of
              Target.Stated q -> fmap (\t -> (t, [])) (some q)
              -- Free for a count: "for each" (Endless Swarm), "a number of"
              -- (Tyranid Invasion) or "X ..., where X is" (Krenko, Mob Boss).
              -- "For each" leads the sentence too (Crescent Island Temple).
              Target.ForEach n each' -> fmap (\t -> (t <> Text.pack " for each " <> each', [Text.pack "for each " <> each' <> Text.pack ", create " <> t])) (some (Quantity.Literal n))
              Target.EqualTo equal -> fmap (\t -> (t, [])) [Text.pack "a number of " <> many <> Text.pack " equal to " <> equal, Text.pack "X " <> many <> Text.pack ", where X is " <> equal]
            pure (tokens, led, Target.names a)
      kinds <- traverse kind (Create.parts c)
      (tokens, led, named) <- case kinds of
        only :| [] -> [only]
        _ -> [(Prose.listing "and" (fmap (\(t, _, _) -> t) (Foldable.toList kinds)), [], foldMap (\(_, _, n) -> n) kinds)]
      let create = Text.pack "create " <> tokens
          leading = do
            l <- led
            p <- Predicate.imperative context (Create.creator c) create creates
            Monad.guard (Predicate.implied p)
            pure (p {Predicate.verb = l})
          creates = Text.pack "creates " <> tokens
          -- "You create" too, where a trigger on another player's turn
          -- names the creator (Verdant Kraken).
          spoken = do
            (_, person) <- Target.player context (Create.creator c)
            case person of
              Target.Second -> Predicate.declarative context (Create.creator c) create creates
              Target.Third -> []
              Target.ThirdPlural -> []
      Predicate.naming named (Predicate.imperative context (Create.creator c) create creates <> leading <> spoken)
  | otherwise = []

-- | "Put [counters] on [object]" (CR 122.6). A limit on the total, a choice
-- of kinds, a named putter and further placements have no wording here, so
-- each renders nothing; Parun.Oracle.Effect words the last.
placed :: Target.Context -> PutCounters.PutCounters -> [Predicate.Predicate]
placed context p
  | Maybe.isNothing (PutCounters.totalAtMost p),
    Maybe.isNothing (PutCounters.putter p),
    Foldable.null (PutCounters.alternatives p),
    Foldable.null (PutCounters.also p) =
      ( do
          ref <- Target.object context Target.Each (PutCounters.ref p)
          a <- Target.amounts context (PutCounters.quantity p)
          let on = Text.pack " on " <> Target.wording ref
          phrase <- case Target.reading a of
            -- Free for a count: "for each" (Khabal Ghoul), "a number of"
            -- (Rhovanion Rampager) or "X ..., where X is" (Southern Air Temple).
            Target.Stated q ->
              fmap (\put -> Text.pack "put " <> put <> on) (counters (Target.keyword context) (PutCounters.kind p) q)
                -- Free: the amount of a life gain counted "for each 1 life you
                -- gained" (Cradle of Vitality).
                <> ( do
                       Quantity.InSlot s <- [q]
                       Monad.guard (s == Target.thatMuchSlot)
                       put <- counters (Target.keyword context) (PutCounters.kind p) (Quantity.Literal 1)
                       [Text.pack "put " <> put <> on <> Text.pack " for each 1 life you gained"]
                   )
            Target.ForEach n each' -> fmap (\put -> Text.pack "put " <> put <> on <> Text.pack " for each " <> each') (counters (Target.keyword context) (PutCounters.kind p) (Quantity.Literal n))
            Target.EqualTo equal -> do
              word <- Cost.counterWord (Target.keyword context) (PutCounters.kind p)
              [ Text.pack "put a number of " <> word <> Text.pack " counters" <> on <> Text.pack " equal to " <> equal,
                Text.pack "put X " <> word <> Text.pack " counters" <> on <> Text.pack ", where X is " <> equal
                ]
          Predicate.MkPredicate Nothing phrase [] (Target.mentions ref <> Target.names a) Nothing False : supported context p
      )
        -- Free: several targets chosen in a sentence of their own, then each
        -- given the counters (Nature's Panoply).
        <> ( do
               a <- Target.amounts context (PutCounters.quantity p)
               Target.Stated q <- [Target.reading a]
               let r = PutCounters.ref p
               Monad.guard (Foldable.notElem r (Target.earlier context))
               chosen <- Target.object context Target.All r
               Monad.guard (Target.number chosen == Filter.Plural && not (Text.isInfixOf (Text.pack "other") (Target.wording chosen)))
               put <- counters (Target.keyword context) (PutCounters.kind p) q
               [Predicate.MkPredicate Nothing (Text.pack "choose " <> Target.wording chosen <> Text.pack ". Put " <> put <> Text.pack " on each of them") [] (Target.mentions chosen) Nothing False]
           )
  | otherwise = []

-- | "Copy the exiled card. If you do, you may cast the copy without paying its
-- mana cost" (CR 707.12, Spellbinder): the copy of the card
-- exiled by the source's own imprint, cast free. Any other offer to cast is
-- not spelled out here.
offeredCopy :: OfferCast.OfferCast -> [Predicate.Predicate]
offeredCopy o
  | OfferCast.ref o == Just (ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile ExiledPile.OwnAbilities Nothing False False)),
    Maybe.isNothing (OfferCast.outsideTheGame o),
    OfferCast.caster o == PlayerRef.Relative PlayerRelation.You,
    OfferCast.verb o == PermissionVerb.Cast,
    -- CR 607.3: "the" exiled card is each card of the pile.
    OfferCast.repetition o == CastRepetition.AnyNumber,
    OfferCast.copied o,
    not (OfferCast.controlWhileResolving o),
    not (OfferCast.handingChoices o),
    Maybe.isNothing (OfferCast.targeting o),
    Maybe.isNothing (OfferCast.slot o),
    CastOffer.withoutPayingManaCost (OfferCast.offer o),
    not (CastOffer.transformed (OfferCast.offer o)),
    Maybe.isNothing (CastOffer.payingInstead (OfferCast.offer o)),
    Maybe.isNothing (CastOffer.payingManaValue (OfferCast.offer o)),
    Maybe.isNothing (CastOffer.restriction (OfferCast.offer o)),
    Maybe.isNothing (CastOffer.offeredBy (OfferCast.offer o)),
    Maybe.isNothing (CastOffer.faceDown (OfferCast.offer o)),
    not (CastOffer.payableFromSpent (OfferCast.offer o)),
    CastOffer.reduction (OfferCast.offer o) == 0,
    Maybe.isNothing (CastOffer.additionalMana (OfferCast.offer o)),
    Maybe.isNothing (CastOffer.x (OfferCast.offer o)),
    CastOffer.additionalModes (OfferCast.offer o) == 0,
    not (CastOffer.withoutExtraTurns (OfferCast.offer o)) =
      [Predicate.MkPredicate Nothing (Text.pack "copy the exiled card. If you do, you may cast the copy without paying its mana cost") [] [] Nothing False]
  | otherwise = []

-- | "Tap [objects]" (CR 701.26a). Any other tap is not spelled out here.
tapped :: Target.Context -> Tap.Tap -> [Predicate.Predicate]
tapped context t = case t of
  Tap.MkTap r Nothing Nothing -> acted context (Text.pack "tap ") r
  _ -> []

-- | "This creature phases out" (CR 702.26b): one object, with no duration,
-- slot or simultaneous phase-in. Free over several: "all" (Taniwha). Any other
-- phasing out is not spelled out here.
phasedOut :: Target.Context -> PhaseOut.PhaseOut -> [Predicate.Predicate]
phasedOut context p = case p of
  PhaseOut.MkPhaseOut r Nothing Nothing Nothing Nothing -> do
    determiner <- [Target.Affected, Target.All]
    who <- Target.object context determiner r
    [Predicate.MkPredicate (Just who) (Text.pack (if Target.number who == Filter.Singular then "phases out" else "phase out")) [] [] Nothing False]
  _ -> []

-- | "Sacrifice this creature" (CR 701.21a): one object, which the
-- instruction's controller sacrifices. A sweep is not spelled out here.
sacrificed :: Target.Context -> SacrificeEffect.SacrificeEffect -> [Predicate.Predicate]
sacrificed context s = case s of
  SacrificeEffect.MkSacrificeEffect r@(ObjectRef.InSlot _) Sacrificer.EffectController Nothing Nothing -> acted context (Text.pack "sacrifice ") r
  _ -> []

-- | "Untap [objects]" (CR 701.26b). Free over several: "all" or "each" (Rally
-- the Troops, Veteran Beastrider).
untapped :: Target.Context -> ObjectRef.ObjectRef -> [Predicate.Predicate]
untapped context r = do
  determiner <- [Target.All, Target.Each]
  ref <- Target.object context determiner r
  [Predicate.MkPredicate Nothing (Text.pack "untap " <> Target.wording ref) [] (Target.mentions ref) Nothing False]

-- | "Regenerate this creature" (CR 701.19a): a shield for the rest of the
-- turn, used up by the one destruction it replaces, on the source or on
-- the object a slot holds.
regenerated :: Target.Context -> Replace.Replace card Continuous.Ability effect -> [Predicate.Predicate]
regenerated context r = case r of
  Replace.MkReplace Duration.UntilEndOfTurn Uses.Once ReplacementOrigin.Other Nothing (ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching (DestructionRewrite.Regenerate Seq.Empty))) -> do
    ref <- case matching of
      Nothing -> [ObjectRef.InSlot Target.selfSlot]
      Just (Filter.Type.IsBound s) -> [ObjectRef.InSlot s]
      _ -> []
    acted context (Text.pack "regenerate ") ref
  _ -> []

-- | "Regenerate enchanted creature": the same shield on the permanent a loop
-- binds as the instruction resolves. Free over several: "all" or "each"
-- (Dark Dabbling's "each other creature you control").
regeneratedEach :: Target.Context -> ForEach.ForEach (Effect.Effect card Continuous.Ability) -> [Predicate.Predicate]
regeneratedEach context f = case f of
  ForEach.MkForEach r LoopMembers.Every slot body False Nothing outcomes LoopOrder.Apnap
    | Map.null outcomes,
      [Effect.Replace (Replace.MkReplace Duration.UntilEndOfTurn Uses.Once ReplacementOrigin.Other Nothing (ReplacementEffect.DestructionR (DestructionR.MkDestructionR (Just (Filter.Type.IsBound bound)) (DestructionRewrite.Regenerate Seq.Empty))))] <- Foldable.toList body,
      bound == slot -> do
        determiner <- [Target.All, Target.Each]
        ref <- Target.object context determiner r
        [Predicate.MkPredicate Nothing (Text.pack "regenerate " <> Target.wording ref) [] (Target.mentions ref) Nothing False]
  _ -> []

-- | "Target player mills two cards" (CR 701.17a).
milled :: Target.Context -> Mill.Mill -> [Predicate.Predicate]
milled context m
  | Maybe.isNothing (Mill.tally m),
    Maybe.isNothing (Mill.slot m) = do
      n <- Target.cards (Mill.quantity m)
      let mill = Text.pack "mill " <> n
          mills = Text.pack "mills " <> n
          -- "You mill" too, where a trigger names the miller (Festerleech).
          spoken = do
            (_, person) <- Target.player context (Mill.player m)
            case person of
              Target.Second -> Predicate.declarative context (Mill.player m) mill mills
              Target.Third -> []
              Target.ThirdPlural -> []
      Predicate.imperative context (Mill.player m) mill mills <> spoken
  | otherwise = []

-- | "Empower Jace 2" (CR 701.71a). Amassing (CR 701.47a) is not spelled out
-- here.
amassed :: Target.Context -> Amass.Amass -> [Predicate.Predicate]
amassed context a = case a of
  Amass.MkAmass who q AmassKind.EmpowerJace Nothing -> do
    n <- Target.amount q
    Predicate.imperative context who (Text.pack "empower Jace " <> n) (Text.pack "empowers Jace " <> n)
  _ -> []

-- | "Discover 4" (CR 701.57a).
discovered :: Target.Context -> Discover.Discover -> [Predicate.Predicate]
discovered context (Discover.MkDiscover who q _) = do
  n <- Target.amount q
  Predicate.imperative context who (Text.pack "discover " <> n) (Text.pack "discovers " <> n)

-- | "Scry 2" (CR 701.22a).
scried :: Target.Context -> PlayerQuantity.PlayerQuantity -> [Predicate.Predicate]
scried context (PlayerQuantity.MkPlayerQuantity who q) = do
  n <- Target.amount q
  Predicate.imperative context who (Text.pack "scry " <> n) (Text.pack "scries " <> n)

-- | CR 509.1b: "Target creature can't be blocked this turn" (Zhuge Jin, Wu
-- Strategist), the restriction on the objects a slot names. The duration
-- follows the blockers ("by Walls this turn") but comes before an exception
-- (Jovens' Tools' "this turn except by Walls").
unblockable :: Target.Context -> ForbidBeingBlocked.ForbidBeingBlocked -> [Predicate.Predicate]
unblockable context f
  -- A number of blockers allowed is spelled out nowhere here.
  | ForbidBeingBlocked.allowed f /= 0 = []
  | Filter.Type.IsBound slot <- ForbidBeingBlocked.affected f,
    ForbidBeingBlocked.duration f == Duration.UntilEndOfTurn = do
      who <- Target.object context Target.Affected (ObjectRef.InSlot slot)
      let blockers = ForbidBeingBlocked.blockers f
          thisTurn = Text.pack " this turn"
      by <- Continuous.blockedBy context blockers
      let verb' = case blockers of
            Filter.Type.Not _ -> Text.pack "can't be blocked" <> thisTurn <> by
            _ -> Text.pack "can't be blocked" <> by <> thisTurn
      [Predicate.MkPredicate (Just who) verb' [] [] Nothing False]
  -- CR 509.1b: "Target artifact creature can't block this creature this turn"
  -- (Auriok Siege Sled), the same restriction read from the blocker's side.
  | Filter.Type.IsSource <- ForbidBeingBlocked.affected f,
    Filter.Type.IsBound slot <- ForbidBeingBlocked.blockers f,
    ForbidBeingBlocked.duration f == Duration.UntilEndOfTurn = do
      who <- Target.object context Target.Affected (ObjectRef.InSlot slot)
      [Predicate.MkPredicate (Just who) (Text.pack "can't block " <> Target.self context <> Text.pack " this turn") [] [] Nothing False]
  | otherwise = []

-- | CR 509.1c: "Target artifact creature blocks this creature this turn if
-- able" (Auriok Siege Sled), one creature required to block the source. Only
-- that is spelled out here.
requiredBlock :: Target.Context -> RequireBlock.RequireBlock -> [Predicate.Predicate]
requiredBlock context r = case r of
  RequireBlock.MkRequireBlock Duration.UntilEndOfTurn (RestrictedCreatures.Named ref) (Just (RestrictedCreatures.Named attacker)) RequirementArity.EachSubject -> do
    who <- Target.object context Target.Affected ref
    attacked <- Target.object context Target.Affected attacker
    -- Free: "another target creature" or "target creature" (Rimehorn Aurochs),
    -- the one a slot's filter excludes the other from.
    named <- ListUtils.nubOrd [Target.wording attacked, Text.replace (Text.pack "another target ") (Text.pack "target ") (Target.wording attacked)]
    [Predicate.MkPredicate (Just who) (Text.pack "blocks " <> named <> Text.pack " this turn if able") [] (Target.mentions attacked) Nothing False]
  _ -> []

-- | CR 122.1: "Remove all counters from all permanents" (Aether Snap), every
-- counter of any kind off the objects a ref names. Only that is spelled out
-- here.
removedCountersAmong :: Target.Context -> RemoveCountersAmong.RemoveCountersAmong -> [Predicate.Predicate]
removedCountersAmong context r = case r of
  RemoveCountersAmong.MkRemoveCountersAmong RemovalCount.All ref WhichCounters.OfAnyKind Nothing Nothing -> do
    from <- Target.object context Target.All ref
    [Predicate.MkPredicate Nothing (Text.pack "remove all counters from " <> Target.wording from) [] (Target.mentions from) Nothing False]
  _ -> []

-- | CR 122.5: "Move a +1/+1 counter from target creature onto this creature"
-- (Arcbound Fiend), counters of one kind named. Only that is spelled out here.
movedCounters :: Target.Context -> MoveCounters.MoveCounters -> [Predicate.Predicate]
movedCounters context m = case (MoveCounters.kinds m, MoveCounters.slot m, MoveCounters.becoming m) of
  (MovedKinds.Named kind quantity, Nothing, Nothing) -> do
    counter <- counters (Target.keyword context) kind quantity
    from <- Target.object context Target.Each (MoveCounters.from m)
    to <- Target.object context Target.Each (MoveCounters.to m)
    -- Free: a target other than the first is "a second" (Daghatar the Adamant).
    let second = case MoveCounters.to m of
          ObjectRef.InSlot s | Just (Filter.Type.Not (Filter.Type.IsBound _)) <- Map.lookup s (Target.slots context) >>= TargetSlot.filter -> fmap (Text.pack "a second " <>) (Maybe.maybeToList (Text.stripPrefix (Text.pack "another ") (Target.wording to)))
          _ -> []
    onto <- Target.wording to : second
    [Predicate.MkPredicate Nothing (Text.pack "move " <> counter <> Text.pack " from " <> Target.wording from <> Text.pack " onto " <> onto) [] (Target.mentions from <> Target.mentions to) Nothing False]
  _ -> []

-- | CR 509.1b: "Target creature can't block this turn" (Blinding Flare), the
-- restriction on the objects a ref names. Only that is spelled out here.
prohibited :: Target.Context -> Prohibit.Prohibit -> [Predicate.Predicate]
prohibited context p = case p of
  Prohibit.MkProhibit Prohibition.Block Duration.UntilEndOfTurn (RestrictedCreatures.Named r) -> do
    who <- Target.object context Target.All r
    [Predicate.MkPredicate (Just who) (Text.pack "can't block this turn") [] [] Nothing False]
  _ -> []

-- | CR 613.1b: "Gain control of [objects] until end of turn" (Act of Treason),
-- for the effect's controller. Only that is spelled out here.
controlled :: Target.Context -> GainControl.GainControl -> [Predicate.Predicate]
controlled context g = case g of
  GainControl.MkGainControl Duration.UntilEndOfTurn r _ (PlayerRef.Relative PlayerRelation.You) -> do
    ref <- Target.object context Target.All r
    let control = Text.pack "gain control of " <> Target.wording ref <> Text.pack " until end of turn"
    -- Free: "You gain control of that land" as a sentence of its own (Wellspring).
    stated <- [Nothing] <> (Just . fst <$> Target.player context (PlayerRef.Relative PlayerRelation.You))
    [Predicate.MkPredicate stated control [] (Target.mentions ref) Nothing False]
  _ -> []

-- | "Destroy [objects]" (CR 701.8a), the objects one instruction destroys at
-- once (CR 608.2f) listed in one sentence: "destroy that creature and this
-- creature" (Loyal Sentry). Free for two single objects, one of them the
-- source: listed, or "both creatures" (Alaborn Zealot).
-- Any other destruction is not spelled out here.
destroyed :: Target.Context -> Destroy.Destroy -> [Predicate.Predicate]
destroyed context d
  | Maybe.isJust (Destroy.slot d) || Maybe.isJust (Destroy.buried d) || Maybe.isJust (Destroy.permanents d) = []
  | otherwise = do
      refs <- case Target.object context Target.All (Destroy.ref d) of
        [] | ObjectRef.AllOf members <- Destroy.ref d -> traverse (Target.object context Target.All) (NonEmpty.toList members)
        whole -> fmap pure whole
      let many = Foldable.length refs > 1 || Foldable.any ((== Filter.Plural) . Target.number) refs
          -- Free for one object named again: "It" (Terror) or "That creature"
          -- (Nekrataal).
          again = case Target.object context {Target.earlier = [Destroy.ref d]} Target.All (Destroy.ref d) of
            [] -> [Text.pack "it"]
            anaphors -> fmap Target.wording anaphors
      regenerate <- case Destroy.regenerability d of
        Regenerability.Regenerable -> [[]]
        Regenerability.CantBeRegenerated
          | many ->
              [Text.pack "They can't be regenerated."]
                : ( do
                      [ref] <- [refs]
                      rest <- foldMap pure (Text.stripPrefix (Text.pack "all ") (Target.wording ref))
                      let (noun, excepted) = Text.breakOn (Text.pack " except for ") rest
                      Monad.guard (not (Text.null excepted))
                      [[Text.pack "Those " <> noun <> Text.pack " can't be regenerated."]]
                  )
          | otherwise -> fmap (\it -> [Prose.sentence (it <> Text.pack " can't be regenerated")]) again
      let both = case fmap Target.wording refs of
            [a, b]
              | Foldable.all ((== Filter.Singular) . Target.number) refs,
                Just noun <- Text.stripPrefix (Text.pack "that ") a,
                b == Target.self context ->
                  [Text.pack "both " <> Filter.pluralOf noun]
            _ -> []
      objects <- Prose.listing "and" (fmap Target.wording refs) : both
      [Predicate.MkPredicate Nothing (Text.pack "destroy " <> objects) regenerate (Foldable.concatMap Target.mentions refs) Nothing False]
        -- Free: a slot of any number of targets is chosen in a sentence of its
        -- own, then destroyed: "Choose any number of target creatures with
        -- equal toughness. Destroy the chosen creatures." (V.A.T.S.).
        <> ( do
               [ref] <- [refs]
               Monad.guard (Foldable.notElem (Destroy.ref d) (Target.earlier context))
               kinds <- foldMap pure (Text.stripPrefix (Text.pack "any number of target ") (Target.wording ref))
               let noun = Text.takeWhile (/= ' ') kinds
               Monad.guard (Target.number ref == Filter.Plural && noun == Text.pack "creatures")
               [Predicate.MkPredicate Nothing (Text.pack "choose " <> Target.wording ref <> Text.pack ". Destroy the chosen " <> noun) regenerate (Target.mentions ref) Nothing False]
           )

-- | "[A player] puts a card from their hand on top of their library" (CR
-- 400.3; Chittering Rats), or "you may put a creature card with mana value
-- equal to the number of charge counters on this artifact from your hand
-- onto the battlefield" (Aether Vial), whose number an earlier instruction
-- binds. One card, the chooser the one it comes from; only a plain move to
-- the top or bottom of a library or onto the battlefield is spelled out here.
putFromHand :: Target.Context -> Maybe (SlotName.SlotName, Quantity.Quantity) -> MoveToZone.MoveToZone Continuous.Ability -> [Predicate.Predicate]
putFromHand context bound m = case MoveToZone.ref m of
  ObjectRef.ChosenCardInHand c
    | HowMany.Exactly (Quantity.Literal 1) <- ChosenCardInHand.count c,
      Maybe.isNothing (ChosenCardInHand.onePer c),
      MoveToZone.riders m == EntryRiders.defaultValue,
      Maybe.isNothing (MoveToZone.origin m),
      MoveToZone.piling m == Piling.Unpiled -> do
        (who, person) <- Target.player context (ChosenCardInHand.player c)
        let (kept, measured) = case ChosenCardInHand.filter c of
              Filter.Type.And fs -> List.partition (Maybe.isNothing . measuredBy) fs
              f -> ([f], [])
            measuredBy f = case f of
              Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly (Operand.AmountInSlot slot)) -> Just slot
              _ -> Nothing
            owned = Text.pack (if person == Target.Second then "your" else "their")
        Monad.guard (Foldable.all (\f -> fmap (\(slot, _) -> Just slot == measuredBy f) bound == Just True) measured)
        phrase <- Filter.phrase (Filter.Type.And kept) (Target.keyword context)
        card <- Filter.describe Filter.Singular Target.permanent (Filter.merge phrase (Filter.noun (Text.pack "card") (Just (Text.pack "cards"))))
        counted <- case (measured, bound) of
          ([], _) -> [Text.empty]
          (_, Just (_, Quantity.ObjectCounters kind)) -> do
            word <- Cost.counterWord (Target.keyword context) kind
            [Text.pack " with mana value equal to the number of " <> word <> Text.pack " counters on " <> Target.self context]
          _ -> []
        destination <- case MoveToZone.zone m of
          Zone.Battlefield -> [Text.pack "onto the battlefield"]
          Zone.Library -> case MoveToZone.placement m of
            LibraryPlacement.Stated LibraryPosition.Top -> [Text.pack "on top of " <> owned <> Text.pack " library"]
            LibraryPlacement.Stated LibraryPosition.Bottom -> [Text.pack "on the bottom of " <> owned <> Text.pack " library"]
            _ -> []
          -- Exiling the card (CR 701.13a) says no more (Spellbinder).
          Zone.Exile -> [Text.empty]
          _ -> []
        let exiled = MoveToZone.zone m == Zone.Exile
            put verb = Text.stripEnd (verb <> Text.pack " " <> Prose.article card <> Text.pack " " <> card <> counted <> Text.pack " from " <> owned <> Text.pack " hand " <> destination)
            base = Text.pack (if exiled then "exile" else "put")
            third = Text.pack (if exiled then "exiles" else "puts")
        case person of
          Target.Second -> [Predicate.MkPredicate (Just who) (put base) [] [] Nothing True]
          Target.Third -> [Predicate.MkPredicate (Just who) (put third) [] [] Nothing False]
          Target.ThirdPlural -> [Predicate.MkPredicate (Just who) (put base) [] [] Nothing False]
  _ -> []

-- | CR 701.20a: "Reveal the top three cards of your library" (Chromescale
-- Drake), the cards remembered in a slot. Only the top of your library is
-- spelled out here.
revealedTop :: Reveal.Reveal -> [Predicate.Predicate]
revealedTop r = case r of
  Reveal.MkReveal (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal n) Nothing LibraryPosition.Top (Filter.Type.And []))) _ Nothing
    | n > 1 -> [Predicate.MkPredicate Nothing (Text.pack "reveal the top " <> Prose.cardinal n <> Text.pack " cards of your library") [] [] Nothing False]
  _ -> []

-- | CR 701.20a: "Put all artifact cards revealed this way into your hand and
-- the rest into your graveyard" (Chromescale Drake), the cards a reveal
-- remembered split in one sentence by a filter and the remainder (CR 608.2c).
-- Only a plain move to your hand or graveyard is spelled out here.
revealedSplit :: Target.Context -> MoveToZone.MoveToZone Continuous.Ability -> MoveToZone.MoveToZone Continuous.Ability -> [Text.Text]
revealedSplit context first second = do
  ObjectRef.EachCardFromAmong e <- [MoveToZone.ref first]
  ObjectRef.InSlot rest <- [MoveToZone.ref second]
  Monad.guard (rest == EachCardFromAmong.slot e)
  Monad.guard (Foldable.all (\m -> MoveToZone.riders m == EntryRiders.defaultValue && Maybe.isNothing (MoveToZone.origin m) && Maybe.isNothing (MoveToZone.duration m) && MoveToZone.piling m == Piling.Unpiled) [first, second])
  let zoneOf zone = case zone of
        Zone.Hand -> [Text.pack "your hand"]
        Zone.Graveyard -> [Text.pack "your graveyard"]
        _ -> []
  here <- zoneOf (MoveToZone.zone first)
  there <- zoneOf (MoveToZone.zone second)
  phrase <- Filter.phrase (EachCardFromAmong.filter e) (Target.keyword context)
  cards <- Filter.describe Filter.Plural Target.permanent (Filter.merge phrase (Filter.noun (Text.pack "card") (Just (Text.pack "cards"))))
  [Prose.sentence (Text.pack "put all " <> cards <> Text.pack " revealed this way into " <> here <> Text.pack " and the rest into " <> there)]

-- | "Return [objects] to their owners' hands", listed in one sentence (Peel from
-- Reality).
returned :: Target.Context -> [ObjectRef.ObjectRef] -> [Predicate.Predicate]
returned context objects = do
  refs <- traverse (Target.object context Target.All) objects
  [Predicate.MkPredicate Nothing (Text.pack "return " <> Prose.listing "and" (fmap Target.wording refs) <> Text.pack " to their owners' hands") [] (Foldable.concatMap Target.mentions refs) Nothing False]

-- | "[Return/Exile/Put] [objects] [to/into/on] [zone]": a zone change (CR
-- 400.7) as Oracle text words it by where the objects go. A card returns to a
-- hand, and to the battlefield only from your graveyard; any other move is
-- "put", and exiling is its own verb (CR 701.13a). A move with riders other
-- than entering tapped, a move "until" something happens (CR 610.3), or a
-- move onto the battlefield from anywhere else is not spelled out here.
moved :: Target.Context -> MoveToZone.MoveToZone Continuous.Ability -> [Predicate.Predicate]
moved context m
  | Maybe.isJust (MoveToZone.duration m) = []
  | ObjectRef.ChosenCardInHand _ <- MoveToZone.ref m = putFromHand context Nothing m
  | otherwise = do
      let ref = MoveToZone.ref m
          itself = case ref of
            ObjectRef.InSlot s -> s == Target.selfSlot || Map.lookup s (Target.bound context) == Just (Target.self context)
            _ -> False
          graveyard
            | itself && MoveToZone.origin m == Just Zone.Graveyard = Just PlayerRelation.You
            | ObjectRef.InSlot s <- ref, Foldable.elem s (Target.owned context) = Just PlayerRelation.You
            | otherwise = graveyardOf context ref
          yours = graveyard == Just PlayerRelation.You
          riders = MoveToZone.riders m
          plain = riders == EntryRiders.defaultValue
      (who, number) <- case ref of
        -- Free for a description: "all", agreeing in the plural (Evacuation),
        -- or "each", in the singular (Denizen of the Deep).
        ObjectRef.EachMatching _ -> do
          everything <- Target.object context Target.All ref
          single <- Target.object context Target.Each ref
          [(everything, Target.number everything), (single, Filter.Singular)]
        _ -> fmap (\r -> (r, Target.number r)) (Target.object context Target.All ref)
      from <- case MoveToZone.origin m of
        Nothing -> [Text.empty]
        Just Zone.Graveyard
          | itself -> [Text.pack " from your graveyard"]
          -- Free: a card named before says where it is again (Stitch
          -- Together's "Return that card from your graveyard").
          | Maybe.isJust graveyard -> Text.empty : (Monad.guard (yours && not (Text.isInfixOf (Text.pack " from ") (Target.wording who))) *> [Text.pack " from your graveyard"])
        _ -> []
      let what = Target.wording who <> from
      phrase <- case MoveToZone.zone m of
        Zone.Hand | plain -> do
          zone <- owner graveyard number (Text.pack "hand")
          let everyGraveyard = case ref of
                ObjectRef.EachCardInGraveyard e -> EachCardInGraveyard.graveyards e == ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)
                _ -> False
              graveyards = Text.pack " from graveyards"
              -- "Each player returns all creature cards from their graveyard to their hand" (Empty the Catacombs).
              eachPlayer :: [Text.Text]
              eachPlayer = do
                Monad.guard (everyGraveyard && Text.isSuffixOf graveyards what)
                pure (Text.pack "each player returns " <> Text.replace graveyards (Text.pack " from their graveyard") what <> Text.pack " to their hand")
              -- CR 400.3: "return this card to your hand" (Michelangelo, on the Scene).
              thisCard = case ref of
                ObjectRef.InSlot s | s == Target.becameSlot, Map.lookup s (Target.bound context) == Just (Text.pack "~") -> [Text.pack "return ~ to your hand"]
                _ -> []
          Text.pack "return " <> what <> Text.pack " to " <> zone : eachPlayer <> thisCard
        Zone.Battlefield
          | yours,
            plain || riders == EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped} ->
              [Text.pack "return " <> what <> Text.pack " to the battlefield" <> (if plain then Text.empty else Text.pack " tapped")]
        Zone.Exile | plain -> [Text.pack "exile " <> what]
        Zone.Graveyard
          | plain,
            Maybe.isNothing graveyard -> do
              zone <- owner Nothing number (Text.pack "graveyard")
              [Text.pack "put " <> what <> Text.pack " into " <> zone]
        Zone.Library | plain -> do
          zone <- owner graveyard number (Text.pack "library")
          case MoveToZone.placement m of
            LibraryPlacement.Stated LibraryPosition.Top -> [Text.pack "put " <> what <> Text.pack " on top of " <> zone]
            LibraryPlacement.Stated LibraryPosition.Bottom -> [Text.pack "put " <> what <> Text.pack " on the bottom of " <> zone]
            LibraryPlacement.EndChosenBy (Just (PlayerRef.Relative PlayerRelation.You)) -> [Text.pack "put " <> what <> Text.pack " on your choice of the top or bottom of " <> zone]
            LibraryPlacement.Beneath (Quantity.Literal n) -> do
              place <- Prose.ordinal (n + 1)
              [Text.pack "put " <> what <> Text.pack " into " <> zone <> Text.pack " " <> place <> Text.pack " from the top"]
            _ -> []
        _ -> []
      [Predicate.MkPredicate Nothing phrase [] (Target.mentions who) Nothing False]

-- | Whose graveyard the cards the reference names are in, if they are in one
-- player's graveyard: yours, or an opponent's.
graveyardOf :: Target.Context -> ObjectRef.ObjectRef -> Maybe PlayerRelation.PlayerRelation
graveyardOf context ref =
  let whose scope = case scope of
        ZoneScope.Scoped (PlayerScope.Related relation)
          | Foldable.elem relation [PlayerRelation.You, PlayerRelation.Opponent] -> Just relation
        _ -> Nothing
   in case ref of
        ObjectRef.InSlot s -> case fmap TargetSlot.pool (Map.lookup s (Target.slots context)) of
          Just (Pool.CardsInGraveyard scope) -> whose scope
          _ -> Nothing
        ObjectRef.EachCardInGraveyard e -> whose (EachCardInGraveyard.graveyards e)
        _ -> Nothing

-- | A zone of the given objects' owners (CR 400.3): "your hand" for cards from
-- your graveyard, "their hand" for several from an opponent's, and otherwise
-- "its owner's hand" or, for several, "their owners' hands" or "their owner's
-- hand". Free for several: Evacuation's or Retract's. Free for one from an
-- opponent's graveyard: "its owner's hand" or "their hand" (Forcemage
-- Advocate).
owner :: Maybe PlayerRelation.PlayerRelation -> Filter.Number -> Text.Text -> [Text.Text]
owner graveyard number zone = case (graveyard, number) of
  (Just PlayerRelation.You, _) -> [Text.pack "your " <> zone]
  (Just PlayerRelation.Opponent, Filter.Plural) -> [Text.pack "their " <> zone]
  (Just PlayerRelation.Opponent, Filter.Singular) -> [Text.pack "its owner's " <> zone, Text.pack "their " <> zone]
  (_, Filter.Singular) -> [Text.pack "its owner's " <> zone]
  (_, Filter.Plural) -> [Text.pack "their owners' " <> Filter.pluralOf zone, Text.pack "their owner's " <> zone]

-- | "a +1/+1 counter", "two -1/-1 counters", "a flying counter" (CR 122.1).
counters :: (Keyword.Keyword -> [Text.Text]) -> CounterKind.CounterKind Keyword.Keyword -> Quantity.Quantity -> [Text.Text]
counters named kind q = do
  word <- Cost.counterWord named kind
  case q of
    Quantity.Literal 1 -> [Prose.article word <> Text.pack " " <> word <> Text.pack " counter"]
    Quantity.Literal n | n > 1 -> [Prose.cardinal n <> Text.pack " " <> word <> Text.pack " counters"]
    Quantity.InSlot s | s == Target.xSlot -> [Text.pack "X " <> word <> Text.pack " counters"]
    Quantity.InSlot s | s == Target.thatMuchSlot -> [Text.pack "that many " <> word <> Text.pack " counters"]
    _ -> []

-- | "Support N" (CR 701.41a), the rules' name for putting a +1/+1 counter on
-- each of up to N other target creatures, or on a spell up to N target
-- creatures; this tool lets a paragraph break only a spell's instructions
-- ('Target.breaks').
-- Free: the instruction (Travel Preparations) or its name (Lead by Example).
supported :: Target.Context -> PutCounters.PutCounters -> [Predicate.Predicate]
supported context p = case PutCounters.ref p of
  ObjectRef.InSlot s
    | PutCounters.kind p == CounterKind.PlusOnePlusOne,
      PutCounters.quantity p == Quantity.Literal 1,
      Just slot <- Map.lookup s (Target.slots context),
      TargetSlot.pool slot == Pool.Creatures,
      SlotCount.Printed (TargetCount.MkTargetCount 0 (Just n)) <- TargetSlot.count slot,
      TargetSlot.filter slot == (if Foldable.elem (Text.pack "\n") (Target.breaks context) then Nothing else Just (Filter.Type.Not Filter.Type.IsSource)),
      Maybe.isNothing (TargetSlot.chooser slot),
      Maybe.isNothing (TargetSlot.perPlayer slot),
      Maybe.isNothing (TargetSlot.together slot),
      Maybe.isNothing (TargetSlot.amount slot),
      Maybe.isNothing (TargetSlot.total slot),
      Maybe.isNothing (TargetSlot.divided slot),
      TargetSlot.selection slot == TargetSelection.ByChoice ->
        [Predicate.MkPredicate Nothing (Text.pack ("support " <> show n)) [] [s] Nothing False]
  _ -> []

-- | An instruction doing one thing to objects: "Tap target creature",
-- "Untap all creatures you control", "Sacrifice this creature".
acted :: Target.Context -> Text.Text -> ObjectRef.ObjectRef -> [Predicate.Predicate]
acted context word r = do
  ref <- Target.object context Target.All r
  [Predicate.MkPredicate Nothing (word <> Target.wording ref) [] (Target.mentions ref) Nothing False]

-- | "Search your library for a card, put that card into your hand, then
-- shuffle" (CR 701.23a): your search of your own library for one card of a
-- description, and where the card goes, after which the search shuffles
-- unless the card stays (Parun.Types.SearchDestination). Free: which of "that
-- card", "the card" and "it" names the card found. Several descriptions
-- searched for at once (CR 701.23h) are listed, one card each, and "them" put
-- into your hand or onto the battlefield tapped (Krosan Verge). Any other
-- search is not spelled out here.
searched :: Target.Context -> Search.Search -> [Predicate.Predicate]
searched context s =
  let you = PlayerRef.Relative PlayerRelation.You
      plain =
        Search.searcher s == you
          && Search.owner s == you
          && Search.zones s == Set.singleton Zone.Library
          && not (Search.outsideTheGame s)
          && not (Search.upTo s)
          && Map.null (Search.counters s)
          && Maybe.isNothing (Search.under s)
          && Maybe.isNothing (Search.subject s)
          && Maybe.isNothing (Search.slot s)
          && Maybe.isNothing (Search.handSlot s)
          && Maybe.isNothing (Search.librarySlot s)
          && Set.null (Search.differentIn s)
          && not (Search.exactly s)
          && not (Search.andOr s)
          && Maybe.isNothing (Search.portion s)
          && Search.selection s == CardSelection.ByChoice
          && Maybe.isNothing (Search.total s)
          && Maybe.isNothing (Search.sharing s)
      card f =
        described f <> case f of
          -- Free: "card" after each description, with an article on the later
          -- ones (Mystical Teachings) or without (Final Frontier).
          Filter.Type.Or fs@(_ : _ : _) -> do
            (first, rest) <- Maybe.mapMaybe List.uncons (traverse described fs)
            articled <- [False, True]
            [Prose.listing "or" (first : fmap (\d -> if articled then Prose.article d <> Text.pack " " <> d else d) rest)]
          _ -> []
      described f = do
        p <- Filter.phrase f (Target.keyword context)
        Filter.describe Filter.Singular Target.card (Filter.merge p (Filter.MkPhrase [] [Target.card] []))
   in case Foldable.toList (Search.descriptions s) of
        []
          | plain,
            Search.quantity s == Just (Quantity.Literal 1) -> do
              one <- card (Search.filter s)
              let onto = [Text.pack "put that card onto the battlefield", Text.pack "put it onto the battlefield"]
                  revealed = [Text.pack "reveal it", Text.pack "reveal that card"]
                  onTop = [Text.pack "that card", Text.pack "the card", Text.pack "it"]
              gone <- case Search.destination s of
                SearchDestination.Hand -> [Text.pack ", put that card into your hand, then shuffle", Text.pack ", put it into your hand, then shuffle"]
                SearchDestination.RevealThenHand -> fmap (\r -> Text.pack ", " <> r <> Text.pack ", put it into your hand, then shuffle") revealed
                -- Free besides: "and" and a sentence of its own for the shuffle
                -- (Spoils of Victory), commas (Nature's Lore), or "shuffle your
                -- library" (Perhaps You've Met My Cohort).
                SearchDestination.Battlefield -> fmap (\o -> Text.pack ", " <> o <> Text.pack ", then shuffle") onto <> [Text.pack " and put that card onto the battlefield. Then shuffle", Text.pack ", put it onto the battlefield, then shuffle your library"]
                SearchDestination.BattlefieldTapped -> fmap (\o -> Text.pack ", " <> o <> Text.pack " tapped, then shuffle") onto
                SearchDestination.Top 0 -> fmap (\c -> Text.pack ", then shuffle and put " <> c <> Text.pack " on top") onTop
                SearchDestination.Top beneath -> do
                  place <- Prose.ordinal (toInteger beneath + 1)
                  fmap (\c -> Text.pack ", then shuffle and put " <> c <> Text.pack " " <> place <> Text.pack " from the top") onTop
                SearchDestination.RevealThenTop -> fmap (\c -> Text.pack ", reveal it, then shuffle and put " <> c <> Text.pack " on top") onTop
                _ -> []
              [Predicate.MkPredicate Nothing (Text.pack "search your library for " <> Prose.article one <> Text.pack " " <> one <> gone) [] [] Nothing False]
        descriptions@(_ : _ : _)
          | plain,
            Search.filter s == Filter.Type.And [],
            Search.quantity s == Just (Quantity.Literal (List.genericLength descriptions)) -> do
              ones <- traverse card descriptions
              gone <- case Search.destination s of
                SearchDestination.RevealThenHand -> [Text.pack ". Reveal those cards, put them into your hand, then shuffle", Text.pack ", reveal them, put them into your hand, then shuffle"]
                SearchDestination.BattlefieldTapped -> [Text.pack ", put them onto the battlefield tapped, then shuffle"]
                _ -> []
              [Predicate.MkPredicate Nothing (Text.pack "search your library for " <> Prose.listing "and" (fmap (\one -> Prose.article one <> Text.pack " " <> one) ones) <> gone) [] [] Nothing False]
        _ -> []
