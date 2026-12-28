{-# LANGUAGE Safe #-}

-- CR 613.10 / 613.11: the continuous effects that affect PLAYERS and the RULES
-- OF THE GAME rather than the characteristics of objects. A sibling TIER to the
-- CR 613 layer system, not a layer in it: CR 613.1 makes the seven layers a
-- machine for computing object characteristics and nothing else, and
-- 613.10/613.11 both apply AFTER that machine has run.
--
-- The dependency is therefore ONE-WAY, and that is what keeps it well founded:
-- this module reads the layer machine's finished answers, while
-- Parun.Engine.Projection is untouched by this module.
--
-- This module is the only module that may case on Parun.Types.PlayerEffect and
-- Parun.Types.PlayerScope for what an effect MEANS -- the standing
-- Parun.Engine.Resolve has over Effect,
-- Parun.Engine.Projection over Modification, Parun.Engine.Event.Core over
-- TriggerCondition and Parun.Engine.Expiry over Expiry. Every consumer asks a
-- TYPED QUESTION and never sees a constructor.
--
-- Parun.Types.AffectedPlayers is the one type here that Resolve also cases on,
-- and by that same standing: it is an Effect payload, and only a resolution can
-- answer the slot its Named arm holds. This module reads the BAKED value.
--
-- The one other module that cases on PlayerEffect is Parun.Engine.Children,
-- through playerEffectChildren, and it asks nothing about meaning: the
-- structural walks' traversal, which CR 612.1's word swap
-- (Parun.Engine.Projection.Rewrite.rewritePlayerEffect) and
-- Parun.Engine.Interchangeable.Mentions both run.
module Parun.Engine.PlayerEffect where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Functor
import qualified Data.Functor.Identity as Functor
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.CostAdjustments as CostAdjustments.Engine
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.IgnoredAbility as IgnoredAbility
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ManaFilter as ManaFilter
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationScope as ActivationScope
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AlternativeKeywordCost as AlternativeKeywordCost
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.BearersTrigger as BearersTrigger
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CantSearchLibraries as CantSearchLibraries
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastsCounted as CastsCounted
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CostedSpecialAction as CostedSpecialAction
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DrawReveal as DrawReveal
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntriesTrigger as EntriesTrigger
import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.ExtraVotes as ExtraVotes
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.ForbiddenAct as ForbiddenAct
import qualified Parun.Types.ForbiddenCausing as ForbiddenCausing
import qualified Parun.Types.ForbiddenPayment as ForbiddenPayment
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HandedChoice as HandedChoice
import qualified Parun.Types.HexproofExemption as HexproofExemption
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCostChange as KeywordCostChange
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordRiderGrant as KeywordRiderGrant
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LimitedAct as LimitedAct
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoyaltyClause as LoyaltyClause
import qualified Parun.Types.LoyaltyGrant as LoyaltyGrant
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.PerTarget as PerTarget
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlotFromZone as PlotFromZone
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RiderClause as RiderClause
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendScope as SpendScope
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StateBasedAction as StateBasedAction
import qualified Parun.Types.StatedFlip as StatedFlip
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Superlative as Superlative
import qualified Parun.Types.TapForMana as TapForMana
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Untargetable as Untargetable
import qualified Parun.Types.VariableChoice as VariableChoice
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePermission as ZonePermission

-- CR 109.5: "you" on an object is its controller, and for a static ability the
-- CURRENT controller. `pid` is the player being asked about; `controller` is the
-- player the scope is anchored to. The argument order is (asked-about, anchor)
-- and the two are never interchangeable.
--
-- The anchor is CR 109.5's "you" for every caller but one: protectedFromTargeting
-- below passes the PROTECTED player, because CR 702.11c's "your opponents" are
-- the opponents of whoever has hexproof rather than of the effect's controller.
-- The parameter is named for the common case.
--
-- The board comes in because two arms' membership is a fact about it rather than
-- about the two players: PlayerScope.Superlative reads who leads,
-- and PlayerScope.Related Opponent reads CR 808.1's teams. Each is computed inside the
-- arm that asks, so a scope that names neither pays nothing.
inScope :: PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> PlayerScope.PlayerScope -> Bool
inScope pid controller = inScopeWithin Nothing (Just controller) pid controller

-- inScope with the range a Superlative ranks over named: @reach@ is
-- Plane.rangePerspective's, the anchor's own but for a planar source (CR
-- 801.18), whose printed rows rank the whole table. And with the @source@ a
-- NamedBySource reads, which only a printed row has.
inScopeWithin :: Maybe ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> PlayerScope.PlayerScope -> Bool
inScopeWithin source reach pid controller gs scope = case scope of
  -- PlayerRelation.holds, the judge every player-naming position shares: CR
  -- 102.3's opponents are every player not on the controller's team, and
  -- AnyPlayer includes the controller (Thalia's ruling: "including your own").
  -- CR 901.12c: a planar row's "you" is the planar team (Plane.readsYouAsTeam).
  PlayerScope.Related relation -> PlayerRelation.holds (Game.teams gs) (if Foldable.any (\x -> Plane.readsYouAsTeam x gs) source then PlayerRelation.asPlanarTeam relation else relation) controller pid
  PlayerScope.Superlative leading -> maybe False (Foldable.elem pid) (leaders source reach (Just controller) gs leading)
  PlayerScope.InRole role -> Foldable.elem pid (Turn.roleHolders role gs)
  PlayerScope.NamedBySource which -> Foldable.any (\oid -> Set.member pid (SourceContext.sourcePlayersOf Projection.viewWithLastKnownAnywhere which oid gs)) source
  PlayerScope.AttackedYou during kinds -> Game.attacked gs during kinds pid controller

-- The same question over a CARRIER's affected set rather than over a bare scope:
-- is `pid` one of the players this row applies to? inScope for the Scoped arm,
-- and an equality for the seat CR 601.2c chose and Parun.Engine.Resolve baked
-- (an inequality, beside the controller's, for AllBut).
--
-- The stored carrier is asked through this. The printed one, which only ever
-- holds a Scoped (a static ability has no target slot to have named a seat),
-- asks inScope and the range itself in printedRows, since CR 801.18 lifts the
-- range cut for a planar source.
--
-- CR 801.10: a row reaches only players within its controller's range of
-- influence, which is cut here rather than in inScope, whose other readers ask
-- about a relation between two players and not about an effect's reach.
applies :: PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> AffectedPlayers.AffectedPlayers PlayerId.PlayerId -> Bool
applies pid controller gs affected =
  Game.inRangeOf controller pid gs && case affected of
    AffectedPlayers.Scoped scope -> inScope pid controller gs scope
    AffectedPlayers.Named seat -> pid == seat
    AffectedPlayers.AllBut seat -> pid /= seat && pid /= controller

-- PlayerScope.Superlative's players: Players.superlative over the players
-- @reach@'s range holds (CR 801.11: an ability gets no information from outside
-- its controller's range) in the superlative's relation to @perspective@ --
-- undeterminable without one but for the whole table -- reading the PROJECTED
-- controller (CR 613.1b layer 2). A player controlling nothing still has a row, so on an empty board Damping
-- Engine's strict lead names nobody rather than an arbitrary seat.
-- data/scenarios/special-action/cr-801-11-damping-engine-*.json proves the range.
-- A chosen number is @source@'s current choice (CR 608.2d), none without one.
leaders :: Maybe ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> GameState.GameState -> Superlative.Superlative -> Maybe [PlayerId.PlayerId]
leaders source reach perspective gs leading =
  let grants = Projection.controlGrants gs
      chosen = Maybe.fromMaybe Map.empty (source >>= \oid -> Game.currentChoice Chosen.NumberBy oid gs)
      compare' compared = Players.superlative (\oid -> Projection.controllerOfGiven grants oid gs) (\oid -> Just (Projection.viewOfObject oid gs)) chosen compared gs leading
   in fmap compare' (Players.relatedAmong (Players.table reach gs) perspective gs (Superlative.among leading))

-- The same scope as a SET rather than as a membership test -- CR 400.1's
-- per-player zones asked in the direction a zone fold needs it
-- (Parun.Engine.Target.graveyardRecipients), and the offer a resolving "choose
-- a player" makes (CR 608.2d). A relation is Parun.Engine.Players.relatedAmong's:
-- the players still in the game (CR 102.1) within @reach@'s range (CR 801.5a /
-- 801.10), so no scope names a departed seat or one out of reach. @reach@ is
-- the perspective's own but for a planar source (CR 801.18,
-- Plane.rangePerspective).
--
-- Nothing is an ABSENT perspective, which is CR 109.5's "you" with nobody to be
-- -- the vacuous posture every player-referencing Filter atom takes. AnyPlayer
-- is answerable anyway, because it never asks the perspective a question: "target
-- card in a graveyard" names the whole table whoever is reading it.
-- Superlative over the whole table is answerable for that same reason, one arm
-- further on: its membership is a fact about the board. A NamedBySource reads
-- @source@, inScopeWithin's, and is undeterminable without one.
playersInScope :: Maybe ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> GameState.GameState -> PlayerScope.PlayerScope -> Maybe [PlayerId.PlayerId]
playersInScope source reach perspective gs scope = case scope of
  PlayerScope.Related relation -> Players.relatedAmong (Players.table reach gs) perspective gs relation
  PlayerScope.Superlative leading -> leaders source reach perspective gs leading
  PlayerScope.InRole role -> Just (filter (\x -> Foldable.elem x (Turn.roleHolders role gs)) (Players.table reach gs))
  -- CR 508.5: Drana, the Last Bloodchief's "defending player" is the one it
  -- attacks. Proved by the scenario
  -- drana-the-last-bloodchief-asks-only-the-player-it-attacks.
  PlayerScope.NamedBySource which -> fmap (\oid -> filter (\pid -> Set.member pid (SourceContext.sourcePlayersOf Projection.viewWithLastKnownAnywhere which oid gs)) (Players.table reach gs)) source
  PlayerScope.AttackedYou during kinds -> fmap (\you -> filter (\pid -> Game.attacked gs during kinds pid you) (Players.table reach gs)) perspective

-- CR 707.2a: the player abilities this permanent's copiable rules text gives it
-- -- its copy snapshot's when it has one, its printed face's otherwise. The
-- Parun.Engine.Projection.View.staticAbilitiesOf of this axis, and written here rather
-- than beside it so that Parun.Engine.Projection goes on never seeing
-- Parun.Types.PlayerEffect; the one accessor both share is
-- Projection.copiableSnapshotOf, which is also where CR 709.5's copied halves
-- are forked out for every reader at once. Read off
-- Projection.carriedOrFaceOf, for CR 612.5, as staticAbilitiesOf is. CR 612.6's
-- full text is the other way the list changes hands, read off Projection.fullTextOf as
-- Projection.ruleAbilitiesOf reads it; Parun.ProjectionSpec's "CR 612.6 the
-- Shapeshifter as Gnat Miser cuts bob's maximum hand size" proves it.
playerAbilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> [PlayerStaticAbility.PlayerStaticAbility]
playerAbilitiesOf carrier gs =
  let carried = Projection.carriedOrFaceOf carrier gs
   in case Projection.fullTextGiven carried carrier gs of
        Just pc -> PC.playerAbilities pc
        Nothing -> case carried of
          Right snapshot -> PC.playerAbilities snapshot
          -- CR 709.5: a copy of a Room reads the copied card's halves against its OWN
          -- designations, which Game.faceOf already does, so it lands here --
          -- Projection.copiableSnapshotOf answering Nothing is what puts it here, the
          -- fork being made once for all six readers rather than per reader.
          Left printed -> foldMap Face.playerAbilities printed

-- One object's rows, each ability stamped and read through `changes`,
-- CR 612.1's word swap over the text it is printed in -- none for a
-- granted one (CR 612.3). `controller` is the row's "you".
rowsOf :: GameState.GameState -> [(TextWord.TextWord, TextWord.TextWord)] -> ObjectId.ObjectId -> PlayerId.PlayerId -> [(Timestamp.Timestamp, PlayerStaticAbility.PlayerStaticAbility)] -> [(Timestamp.Timestamp, RowSource.RowSource, Maybe AbilityName.AbilityName, PlayerId.PlayerId -> Bool, PlayerEffect.PlayerEffect)]
rowsOf gs changes oid controller stamped =
  let readAs = if Foldable.null changes then id else Projection.rewritePlayerEffect changes
      -- The "as long as" clause (CR 611.3a), the same gate
      -- Projection.gatherStatic applies to the object-facing
      -- carrier, and asked here for the player-facing one.
      --
      -- The VIEW is the FINISHED projection, not a bounded one:
      -- CR 613.10 and CR 613.11 apply a player effect after the
      -- seven layers have run, so there is no layer to bound
      -- against -- the answer Projection.abilitiesGiven takes for
      -- CR 702.178a's max speed gate, and for that same reason.
      --
      -- The PERSPECTIVE is the permanent's controller and the
      -- source is the permanent, so CR 109.5's "you" inside the
      -- clause is the Class controller rather than the taxed
      -- player -- which is the whole content of "during YOUR
      -- turn". The taxed player is PlayerRef.Candidate instead,
      -- substituted per affected player (Condition.forCandidate):
      -- Angelic Arbiter's "each opponent who cast a spell this
      -- turn" asks each opponent about themselves. The same player
      -- is the Context's recipient, so Ethersworn Canonist's "each
      -- player who has cast a nonartifact spell" counts their own
      -- casts through Filter.HeldByRecipient.
      --
      -- The clause takes the same CR 612.1 word swap the effect
      -- beside it does, since one ability's two halves cannot
      -- disagree about what a word means.
      lives ability pid = case PlayerStaticAbility.condition ability of
        Nothing -> True
        Just c ->
          Condition.holds
            (Projection.fullView gs)
            ((Projection.sourceContext gs (Just controller) oid) {Filter.recipient = Just pid})
            gs
            oid
            (Condition.forCandidate pid (if Foldable.null changes then c else Projection.rewriteCondition changes c))
      -- CR 801.10: within the controller's range of influence, unless
      -- the source is a planar card (CR 801.18, Plane.exemptFromRange).
      -- Parun.RangeOfInfluenceSpec's "CR 801.10 a player ability does
      -- not reach a player outside its controller's range" proves the
      -- cut, and data/scenarios/planechase/cr-801-18-a-face-up-plane-s-player-ability-reaches-a-player-outside-the-planar-range.json
      -- the exemption.
      reaches ability pid =
        (Plane.exemptFromRange oid gs || Game.inRangeOf controller pid gs)
          && inScopeWithin (Just oid) (Plane.rangePerspective oid controller gs) pid controller gs (PlayerStaticAbility.scope ability)
          && lives ability pid
   in fmap (\(stamp, ability) -> (stamp, (liveSource (Just oid)) {RowSource.controller = Just controller}, PlayerStaticAbility.name ability, reaches ability, readAs (PlayerStaticAbility.effect ability))) stamped

-- One printedRows row: (timestamp, source, ability name, reaches, effect).
type PrintedRow = (Timestamp.Timestamp, RowSource.RowSource, Maybe AbilityName.AbilityName, PlayerId.PlayerId -> Bool, PlayerEffect.PlayerEffect)

-- CR 613.7a: the PRINTED carrier's rows -- printed as opposed to CR 611.2c's
-- stored one, the list itself being the COPIABLE one above -- one per player
-- ability on one battlefield permanent, or command-zone object whose abilities
-- function there, that still has it, as (timestamp, source, ability name,
-- reaches, effect) -- the shape `applying` below sorts, filters and strips.
-- `reaches` answers whether the row applies to a given player: its scope, CR
-- 801.10's range, and its condition asked about that player.
--
-- Top-level and shared rather than local to that function, because a second
-- question needs the same walk and needs it read DIFFERENTLY: `applying` drops
-- the rows CR 116.2d's ignore suppresses, while affectedBy below must not (see
-- its comment). Sharing the walk is what keeps CR 604.2's two ability losses and
-- CR 612.1's word swap from being restated in a second place and drifting.
--
-- UNSORTED and UNFILTERED. Both are `applying`'s job, and neither reader may
-- assume the other's.
printedRows :: GameState.GameState -> [PrintedRow]
printedRows gs =
  let -- Hoisted out of the walk exactly as Projection.gather hoists it: an
      -- inlined call would recompute the whole game's LandSubtype Replace list once
      -- per permanent.
      anySetter = Projection.anySetsLandSubtype gs
      -- Hoisted for the same reason, and a thunk until a permanent that actually
      -- has a player ability forces it -- so the ordinary board pays nothing for
      -- the CR 604.2 question below.
      removed = Projection.namedAbilityRemoval gs
      fromPermanent oid = case filter (functionsIn oid gs) (playerAbilitiesOf oid gs) of
        -- The overwhelming majority of permanents: no ability, so no
        -- controller projection and no CR 305.7 check is paid for.
        [] -> []
        -- CR 613.7a: a permanent's static ability produces its continuous effect
        -- with the PERMANENT's timestamp, so the row's order comes off the object
        -- rather than being minted here. Looked up INSIDE this branch and not
        -- beside the walk: the `[]` case above has already turned away every
        -- permanent that prints no player ability, so the ordinary board pays for
        -- no lookup at all. Nothing is unreachable rather than a guess -- the
        -- id came off the battlefield -- and is written only because
        -- lookupObject's type is honest about ids that do not.
        abilities -> case (Game.lookupObject oid gs, Projection.controllerOf oid gs) of
          (Nothing, _) -> []
          (_, Nothing) -> []
          (Just object, Just controller) ->
            -- TWO ability losses, exactly the pair Projection.gather asks about
            -- for a permanent's static abilities.
            --
            -- CR 305.7: a land whose subtype has been SET to a basic type
            -- loses its rules-text abilities, this one included (Blood Moon on
            -- Reliquary Tower).
            --
            -- CR 604.2: a static ability's continuous effect is active only
            -- while the permanent remains on the battlefield and has the
            -- ability, so a CR 613.1f layer-6 removal takes this one with it
            -- (Humility on Thalia). CR 613.6's rescue for an effect that has
            -- already STARTED to apply cannot reach it: CR 613.10/613.11 apply
            -- a player effect AFTER the seven layers have run, so it never
            -- started to apply before layer 6 and the cut is unconditional.
            -- Asked per ability, by its name, so a removal naming one
            -- leaves the others (Parun.ActivateSpec's Synthetic Hushed
            -- Warden group).
            --
            -- That same "after the layers" placement is why the CR 305.7 gate
            -- is liveAfterLayers: the projection is finished here, so its record
            -- of the strip is read rather than base characteristics, and a
            -- permanent animated into a land at layer 4 is reached (Ashaya on
            -- Thalia, under Blood Moon).
            let kept = filter (\ability -> not (removed (PlayerStaticAbility.name ability) oid)) abilities
             in if Projection.liveAfterLayers anySetter oid gs && not (Foldable.null kept)
                  then
                    -- CR 612.1's word swap over the permanent's own text, computed
                    -- HERE rather than hoisted beside anySetter above, exactly as
                    -- Parun.Engine.CombatRestriction.restricted computes it:
                    -- readerTextChanges folds the whole continuous-effect list,
                    -- and the empty case above has already turned away every
                    -- permanent that prints no player ability, so the fold runs
                    -- once per ability-bearing permanent instead of once per
                    -- permanent on the battlefield.
                    let changes = Projection.readerTextChanges oid gs
                        stamped = fmap ((,) (Projection.staticTimestampOf oid object gs)) kept
                     in rowsOf gs changes oid controller stamped
                  else []
      -- CR 613.1f / 613.10 / 613.11: the player abilities layer 6 GRANTED a permanent
      -- (Nerd Rage's "You have no maximum hand size"), read off the finished
      -- projection because only the fold knows who a static ability's grant
      -- reaches. The ability is the RECEIVER's (CR 113.7), so its "you" is the
      -- receiver's controller, and its timestamp is the later of the
      -- receiver's and the granting effect's (CR 613.7a) -- the receiver's own,
      -- since a text-box exchange leaves a grant where it is (CR 612.3).
      -- None of the printed gates above applies: the
      -- fold's own removal already took any grant a later removal reaches (CR
      -- 613.7), CR 305.7 strips only a land's rules text, and CR 612.3 keeps a
      -- text change out of a granted ability. One whole-board projection, and
      -- only on a board where something grants a player ability.
      -- Parun.PlayerEffectSpec's NerdRage group proves it.
      pcs = Projection.projectAll gs
      grantedFrom oid = case PC.grantedPlayerAbilities (Projection.projectGiven pcs oid gs) of
        [] -> []
        abilities -> case (Game.lookupObject oid gs, Projection.controllerOf oid gs) of
          (Just object, Just controller) -> rowsOf gs [] oid controller (fmap (Bifunctor.first (max (Object.timestamp object))) abilities)
          _ -> []
      -- CR 614.17a / 614.12a: nothing entering affects a player yet. Proved by
      -- the scenario
      -- player-effect/cr-614-17d-platinum-emperion-entering-beside-temple-garden-lets-its-life-be-paid.
      onBattlefield = Projection.establishedSources gs
      -- CR 113.6p / 901.7: an object whose abilities function from the command
      -- zone -- a face-up plane or phenomenon, an emblem, a vanguard --
      -- contributes its player abilities from there. Parun.PlanechaseSpec's "CR
      -- 901.7 a face-up plane's player ability affects the game" proves it.
      -- CR 113.6b: so does any other command-zone object, for an ability
      -- stating that zone; functionsIn keeps which.
      inCommand = Set.toList (GameState.command gs)
      -- CR 113.6b: a spell whose ability states the stack (Kaervek's Torch);
      -- functionsIn keeps which. Its kaervek-s-torch-* scenarios prove it.
      onStack = filter (\oid -> Game.isSpell oid gs) (Game.allStacks gs)
   in Foldable.concatMap fromPermanent (onBattlefield <> inCommand <> onStack)
        <> (if Projection.grantsPlayerAbilityAnywhere gs then Foldable.concatMap grantedFrom onBattlefield else [])

-- CR 113.6 / 113.6p: whether an ability stating no zone functions on this
-- object -- a battlefield permanent, or a command-zone object whose abilities
-- function there.
printedCarrier :: ObjectId.ObjectId -> GameState.GameState -> Bool
printedCarrier oid gs = Set.member oid (GameState.battlefield gs) || commandCarrier oid gs

-- CR 113.6p: printedCarrier's command-zone half -- a face-up plane or
-- phenomenon, an emblem, a vanguard.
commandCarrier :: ObjectId.ObjectId -> GameState.GameState -> Bool
commandCarrier oid gs = Set.member oid (GameState.command gs) && Vanguard.functionsFromCommandZone oid gs

-- CR 113.6 / 113.6b: whether this ability of this object functions where the
-- object is -- its stated zones, or printedCarrier's default where it states
-- none. The Ur-Sphinx scenarios prove the command-zone arm; Goreclaw's
-- command-zone scenario proves the default leaves a commander's ability inert.
functionsIn :: ObjectId.ObjectId -> GameState.GameState -> PlayerStaticAbility.PlayerStaticAbility -> Bool
functionsIn oid gs ability =
  let zones = PlayerStaticAbility.functionsFrom ability
   in if Set.null zones
        then printedCarrier oid gs
        else Foldable.any (\x -> Set.member x zones) (Game.zoneOf oid gs)

-- CR 113.6m / 602.2b: an activated ability's own "this ability costs less to
-- activate" rider on an object printedRows does not walk (Razorlash
-- Transmogrant in its owner's graveyard). The rider is part of the ability it
-- names, and CR 601.2f applies it wherever that ability is activated; only a
-- row naming its own source qualifies, since the object's other player
-- abilities function only where functionsIn says (CR 113.6). The activator is the
-- row's "you". The Razorlash Transmogrant scenarios prove it.
ownActivationRows :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)]
ownActivationRows pid oid gs =
  let ownRider ability = case PlayerStaticAbility.effect ability of
        PlayerEffect.ModifyCost modifier -> case CostModifier.subject modifier of
          CostSubject.Activations _ -> CostModifier.matching modifier == Filter.Type.IsSource
          _ -> False
        _ -> False
   in case Game.lookupObject oid gs of
        Nothing -> []
        Just object ->
          fmap (\(_, source, _, _, effect) -> (source, effect)) (filter (\(_, _, _, reaches, _) -> reaches pid) (rowsOf gs [] oid pid (fmap ((,) (Object.timestamp object)) (filter (\ability -> ownRider ability && not (functionsIn oid gs ability)) (playerAbilitiesOf oid gs)))))

-- The printed WHO: is `pid` a player whose game the permanent `oid` is changing
-- right now? CR 116.2d says only "a player"; every printed producer offers the
-- action to exactly the players its static ability affects, whether that is
-- "any player" over an AnyPlayer scope (Leonin Arbiter) or the one player a
-- narrower scope reaches (Damping Engine's "that player").
--
-- Asked over printedRows and NOT over `applying`, and the difference is the whole
-- reason that walk is shared: `applying` has already dropped the rows this
-- player's own ignore suppresses, so asking it would make the offer disappear the
-- moment it was taken. CR 116.2d forbids no repeat -- paying again spends the cost
-- again and changes nothing else -- and the Damping Engine scenarios under
-- data/scenarios/special-action/ rely on the offer standing.
--
-- The SOURCE **and** the ability's name, which is CR 116.2d's own grain -- "the
-- effect from that ability". A permanent's other abilities do not make the offer:
-- a player the named ability is not changing the game for is offered nothing,
-- however much the rest of the permanent is doing to them. Damping Engine's one
-- sentence declares two rows carrying one name, so either of them affecting this
-- player offers the action and taking it suppresses both.
affectedBy :: PlayerId.PlayerId -> ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> Bool
affectedBy pid oid name gs =
  let affected (_, source, abilityName, reaches, _) =
        RowSource.object source == Just oid && abilityName == Just name && reaches pid
   in Foldable.any affected (printedRows gs)

-- CR 604.2: every player effect applying to `pid` right now. Gathered LIVE from
-- the battlefield on every read and never captured, the same posture
-- Projection.gather takes for staticAbilities -- which is why Rule of Law
-- leaving the battlefield lifts its restriction with nothing to unwind.
--
-- A Scoped set is resolved DYNAMICALLY (see Parun.Types.PlayerScope): CR 611.2c
-- lets a rules-modifying effect reach objects that were not affected when it
-- began, so no OBJECT set is ever frozen on this axis. A Named seat is fixed, and
-- by CR 601.2c rather than by that rule -- the target was chosen as the spell was
-- cast.
--
-- No consumer sees more of a printed row than the (source, effect) pair returned
-- here. printedRows above is read raw only by affectedBy and anyCastFromRow, and
-- Parun.Engine.Snapshot takes it once for a whole enumeration (applyingGiven).
--
-- Returned in TIMESTAMP ORDER, which is what CR 613.10 and CR 613.11 both
-- require. Sorted at this one gather rather than at each consumer, so an ordered
-- reader cannot be written that forgets to sort: the printed carrier's stamp is
-- its permanent's (CR 613.7a) and the stored carrier's is the one CR 613.7b gave
-- it as it began, and the two interleave here rather than the whole battlefield
-- preceding the whole store.
--
-- STABLE, which is what settles the one tie parun's stamps can produce: two player
-- abilities printed on ONE permanent share that permanent's timestamp, and CR
-- 613.7's "in timestamp order" says nothing about their relative order because no
-- rule can distinguish them -- so they keep the order the card wrote them in. No
-- other tie exists, since Game.freshTimestamp hands out each stamp once.
--
-- The order changes no answer for a cost adjustment, and CR 613.11 is why: it
-- excepts cost effects from timestamp order and defers to CR 601.2f, which
-- Parun.Engine.CostAdjustments.applyAdjustments implements itself by applying every increase
-- before any reduction. Every other consumer here folds order-independently -- a
-- disjunction of prohibitions (CR 101.2) or a sum of grants (CR 305.2) -- which
-- leaves maximumHandSize below as the axis's one ordered fold.
--
-- The SOURCE rides out alongside the effect, and only because CR 601.3a's
-- quality-bearing prohibitions read it: Null Chamber's "the chosen names" are
-- ObjectChoices.names on the permanent that printed the ability, the same
-- direction Modification.ChosenColor reads a colour. A stored CR 611.2c effect
-- carries one too -- ActivePlayerEffect.source is the object that resolved -- and
-- it is what makes Filter.IsSource answerable for Lava Burst's self-naming
-- clause, which was vacuously False while this walk hardcoded Nothing. A stored
-- row's source also carries the choices baked as it began (storedSource), which
-- contextFor below reads in place of the object's.
applying :: PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)]
applying pid gs = applyingGiven (printedRows gs) pid gs

-- `applying` for each player still in the game, over one walk of the rows.
applyingEach :: GameState.GameState -> [(PlayerId.PlayerId, [(RowSource.RowSource, PlayerEffect.PlayerEffect)])]
applyingEach gs =
  let printed = printedRows gs
   in fmap (\pid -> (pid, applyingGiven printed pid gs)) (Game.stillPlaying gs)

-- `applying` over printedRows already taken of this same `gs`.
applyingGiven :: [PrintedRow] -> PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)]
applyingGiven printed pid gs =
  let -- CR 611.2c: the stored carrier. Its controller is read off the record and
      -- never re-derived -- see Parun.Types.ActivePlayerEffect -- while its scope is
      -- resolved live, exactly as the printed carrier's is.
      --
      -- Neither gate above touches it, because it is not an ability for CR 613.1f
      -- to remove: CR 611.2a gives a resolved spell's continuous effect a duration
      -- of its own. Humility cannot take back a Silence that has already resolved.
      --
      -- No CR 612.1 rewrite either, and for the same reason read the other way: a
      -- text-changing effect changes the words printed on an OBJECT, and this
      -- carrier has none behind it. The words a stored effect holds were fixed by
      -- the spell that made it, whose own text a swap reaches while it is still on
      -- the stack (Parun.Engine.Projection.Rewrite.rewriteEffect).
      --
      -- The SOURCE is the object that resolved (ActivePlayerEffect.source), so a
      -- stored effect answers Filter.IsSource about itself -- which is what Lava
      -- Burst's "if Lava Burst would deal damage" needs and what a hardcoded
      -- Nothing here made vacuously False.
      storedOne active =
        ( ActivePlayerEffect.timestamp active,
          storedSource active,
          -- CR 611.2a: a resolved spell's continuous effect is not an ability, so
          -- there is no printed name for CR 116.2d's ignore to have named -- which
          -- is the same reason `notIgnored` below is applied to the printed
          -- carrier alone.
          Nothing,
          \who -> applies who (ActivePlayerEffect.controller active) gs (ActivePlayerEffect.scope active),
          ActivePlayerEffect.effect active
        )
      stored = fmap storedOne (filter (standing gs) (StoredEffects.playerEffects (GameState.stored gs)))
      -- CR 116.2d: a player who has paid to ignore a permanent's static ability
      -- sees no row that ability produced -- "the effect from that ability",
      -- matched by the name its face gives it, so a permanent's OTHER abilities
      -- keep applying. Filtered HERE, at the one gather every consumer reads
      -- through, so the ignore reaches all of that ability's readers at once and
      -- cannot be forgotten by a later gate.
      --
      -- An UNNAMED row can never be suppressed, which is exact: a face that names
      -- no ability grants no ignore either (Parun.AbilitySlotLintSpec joins the
      -- two), so there is nothing that could have been paid for.
      --
      -- Only the PRINTED carrier can be ignored, which is exact rather than a
      -- shortcut: CR 116.2d's subject is "effects from static abilities", and a
      -- stored effect came from a resolution instead (Silence). Applied to
      -- `printed` alone rather than to the concatenation, and that placement is
      -- load-bearing now that a stored row names its source: an activated
      -- ability of a permanent stores rows under that permanent's own id, which
      -- a shared filter would suppress on a rule the ability is not subject to.
      notIgnored (_, source, name, _, _) = not (Foldable.any (\s -> IgnoredAbility.ignoredBy pid s name gs) (RowSource.object source))
      applyingScope (_, _, _, reaches, _) = reaches pid
      effectOf (_, source, _, _, effect) = (source, effect)
      stampOf (timestamp, _, _, _, _) = timestamp
   in fmap effectOf (List.sortOn stampOf (filter applyingScope (filter notIgnored printed <> stored)))

-- CR 611.2a: a stored row whose window has not begun applies to nobody yet --
-- Sphinx's Decree's "during that player's next turn" (Expiry.begun).
-- CR 611.2b: nor does one whose duration has ended though the sweep at the
-- next settle has yet to drop it, as inside one instruction. Parun.VisibilitySpec's
-- "CR 611.2b Temporal Aperture's reveal ends as its card leaves the top,
-- inside one instruction" proves it.
standing :: GameState.GameState -> ActivePlayerEffect.ActivePlayerEffect -> Bool
standing gs active = Expiry.begun gs (ActivePlayerEffect.expiry active) && not (Expiry.endsAt gs Expiry.Settle (ActivePlayerEffect.source active) (ActivePlayerEffect.expiry active))

-- A printed row's source: its choices are read off the object live (CR 611.3a).
liveSource :: Maybe ObjectId.ObjectId -> RowSource.RowSource
liveSource source = RowSource.MkRowSource source Nothing Nothing Map.empty Nothing Nothing

-- A stored row's source, carrying the choices baked as it began (CR 608.2h).
storedSource :: ActivePlayerEffect.ActivePlayerEffect -> RowSource.RowSource
storedSource active = RowSource.MkRowSource (Just (ActivePlayerEffect.source active)) (Just (ActivePlayerEffect.choices active)) (ActivePlayerEffect.ability active) (ActivePlayerEffect.slots active) (Just (ActivePlayerEffect.controller active)) (Just (ActivePlayerEffect.began active))

-- CR 601.2i: how many spells matching `criterion` this player has cast this
-- turn, each judged as it was cast (CR 608.2i). The whole log is exactly "this
-- turn" because Engine.handoffTurn clears it at the handoff. Rule of Law's and
-- Phyrexian Censor's rulings demand precisely this: the whole turn, including
-- spells cast before the source was on the battlefield, and a spell later
-- countered.
--
-- Given an event group, only the casts logged in it or later count: Irencrag
-- Feat's "one more" counts only the casts after it resolved, whatever was cast
-- before (its ruling, 2019-10-04). A group, not a position in the log: in Grand
-- Melee the log merges every running turn's, and a turn that closes takes its
-- casts out of it (Turn.runningRegisters).
castsMatchingThisTurn :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> Maybe EventGroup.EventGroup -> GameState.GameState -> Natural.Type.Natural
castsMatchingThisTurn pid source criterion since gs =
  let counted logged = maybe True (<= LoggedEvent.group logged) since
   in Natural.length (filter (castMatching pid source criterion gs) (Foldable.toList (Game.castsInLog (Seq.filter counted (Turn.eventsThisTurn gs)))))

-- The event group a cast limit counts from, Nothing for the whole turn.
--
-- Unprinted: a FromNow no resolution baked, which counts the whole turn.
-- Parun.CardSpec's "no card counts a cast limit from now outside a resolution"
-- keeps it out of card data.
countedSince :: CastsCounted.CastsCounted -> Maybe EventGroup.EventGroup
countedSince counted = case counted of
  CastsCounted.EachTurn -> Nothing
  CastsCounted.FromNow -> Nothing
  CastsCounted.Since group -> Just group

-- CR 601.3 / Irencrag Feat's ruling (2019-10-04): a cast limit counted from
-- now begins counting as the effect begins, after every event already logged.
startCastCount :: GameState.GameState -> PlayerEffect.PlayerEffect -> PlayerEffect.PlayerEffect
startCastCount gs effect = case effect of
  PlayerEffect.CantCastMoreThan criterion limit CastsCounted.FromNow ->
    PlayerEffect.CantCastMoreThan criterion limit (CastsCounted.Since (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)))
  _ -> effect

-- CR 601.2i: did `pid` cast this spell, and did it match `criterion` as it was
-- cast? castsMatchingThisTurn above and nthCast below count with it.
castMatching :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> SpellWasCast.SpellWasCast -> Bool
castMatching pid source criterion gs cast =
  let context = contextFor (Just pid) source gs
   in SpellWasCast.player cast == pid
        && maybe False (\view -> Filter.matches context view criterion) (Count.snapshotView (Projection.viewWithLastKnownAnywhere gs) context gs (EventShape.SpellCast CastWindow.ThisTurn) (GameEvent.SpellCast cast))

-- CR 601.3: a player can begin to cast a spell only if no rule or effect
-- prohibits it. The prohibit half. Cast.permitsCastWhileSearching is not the
-- general allow half of CR 601.3 -- it is only the Panglacial Wurm timing
-- exception, one specific instance of "allows".
--
-- CR 101.2 is why this folds as a DISJUNCTION: a "can't" effect takes precedence
-- over anything allowing or directing. One applicable prohibition is enough and
-- nothing outvotes it.
--
-- Takes the SPELL as the proposal shows it: CR 709.3a evaluates only the chosen
-- half to see if it can be cast, so a split card is asked this question once
-- per half. One prohibition is quality-free -- "can't cast spells"; CR
-- 601.3a's quality-bearing shape is a
-- Filter over the spell's characteristics (Null Chamber's "spells with the
-- chosen names" is Filter.HasChosenName, Damping Engine's "artifact, creature,
-- or enchantment spells"), asked of the proposal's projection in
-- castBanContext, the same direction spellCostAdjustments reads Thalia's tax.
-- `gs` must therefore be Cast.asProposed-stamped for the half and facing being
-- asked about: CR 709.3b leaves the view one half's name, which is why naming
-- "Wax" stops Wax and leaves Wane castable, and a face-down proposal carries CR
-- 708.2a's empty name rather than the card's.
--
-- CR 601.3a's LOOKAHEAD rides on the Filter arm, in choiceCouldEscape below: a
-- prohibition that names the spell as it stands is ignored when a choice still to
-- be made during the proposal could take it out of the class. X is the one such
-- choice searched for there, and Void Winnower against Molten Disaster is what
-- observes it. `variable` says whether X is a choice at all for the candidate
-- being asked about: CR 107.3b fixes it at 0 for a cost that pays neither the
-- mana cost nor an alternative cost including X, so the caller -- which judges
-- each of CR 601.2b's candidates on its own (Cast.candidateAllowed) -- hands in
-- the candidate's answer, or CR 107.3c's defined values, which no cost moves.
--
-- CR 702.103b's bestow is the other one, and it does not come through this
-- function at all: Parun.Engine.Cast.castable asks this predicate once per
-- CANDIDATE, each time against the board that candidate's own announcement
-- produces (Cast.proposedFor), which is what CR 702.103d asks for and is why
-- Aether Storm stops Nyxborn Rollicker's printed cast and not its bestowed one.
--
-- The two choices CR 601.2b names as preceding the announcement -- "choosing to
-- cast a spell with flashback from a graveyard or choosing to cast a creature
-- with morph face down" -- need no search, because each is its own Action here:
-- the offer is per (half, facing) pair and this predicate is asked once per pair
-- on that pair's own proposal. CR 708.2a's empty name is what a morph cast
-- brings, which is why a Null Chamber naming the card stops its face-up cast and
-- not its face-down one -- the scenario
-- data/scenarios/face-down/cr-708-4-a-prohibition-naming-the-card-stops-the-face-up-cast-and-not-the-morph-one.json.
prohibitsCasting :: PlayerId.PlayerId -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> Bool
prohibitsCasting pid oid variable gs =
  let prohibits (source, effect) = case effect of
        PlayerEffect.CantCastSpells -> True
        PlayerEffect.CantActivateAbilities {} -> False
        -- The Filter names the spell asked about and the spells counted alike,
        -- so a Phyrexian spell under Phyrexian Censor is neither stopped nor
        -- counted.
        --
        -- Unprinted: a cast limit whose Filter reads a quality an announcement
        -- moves, which would need CantCastMatching's CR 601.3a lookahead and
        -- prohibitsAtManaValue's CR 601.2e arm. Parun.CardSpec's "no card's
        -- cast limit reads a quality its announcement could move" keeps it out
        -- of card data.
        PlayerEffect.CantCastMoreThan criterion limit counted ->
          matchesObjectFor pid source criterion oid gs && castsMatchingThisTurn pid source criterion (countedSince counted) gs >= limit
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        -- CR 305.2 raises how many LANDS may be played, and a land is never
        -- cast (CR 305.1), so this grant reaches nothing here.
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        -- CR 702.18a / 702.11c restrict TARGETING, not casting: a player with
        -- shroud may cast anything, and Parun.Engine.Target.targetable is where
        -- the restriction lands (CR 601.2c).
        PlayerEffect.CantBeTargetedBy {} -> False
        -- CR 601.3b ALLOWS, and this is the prohibit half: a permission is not a
        -- prohibition, and CR 101.2 would let a prohibition outvote it anyway.
        -- mayCastAsThoughItHadFlash below is where it is read.
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        -- CR 701.6a is about a spell or ability ALREADY on the stack, and CR
        -- 601.3 is about beginning to cast one: an uncounterable spell is not a
        -- spell anyone is more or less allowed to cast.
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        -- CR 615.12 edits what CR 615.1's shields do to a damage event, and CR
        -- 614.9's redirections likewise. Nobody is more or less allowed to cast
        -- a spell for either.
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        -- CR 601.3a's other quality shape: a Filter over the spell's own
        -- characteristics rather than over its name, read off the proposal's
        -- projection so Damping Engine's "artifact, creature, or enchantment
        -- spells" reaches the face a morph proposal actually shows.
        --
        -- And CR 601.3a's LOOKAHEAD on top of it, which is a question only a
        -- quality-bearing prohibition can be asked: the spell is in the class
        -- right now, and the player may begin casting it anyway if a choice they
        -- have not yet made could take it out.
        --
        -- The quality can be the ZONE the cast is from (Filter.IsInZone): both
        -- callers ask this before CR 601.2a's move, so the object the view is
        -- taken of still lies where the cast would take it from.
        --
        -- CR 109.5's "you" is the CASTER and not the card's controller, which it
        -- has none of in a hand -- see castBanContext below, and see #2169 for what
        -- observes the difference.
        PlayerEffect.CantCastMatching criterion amount ->
          not (choiceCouldEscape (castBanContext pid source amount oid gs) criterion oid variable gs)
        PlayerEffect.PutTappedAsYouCascade _ -> False
        -- CR 307.5 / Teferi, Mage of Zhalfir: outside that rule's moment this
        -- player casts nothing. Turn.sorcerySpeedWindow is CR 307.5's three
        -- conjuncts and the window CR 307.1 already shares, so there is one copy
        -- rather than a fourth that could drift.
        --
        -- HERE and not in Cast.timingOk, and the choice is load-bearing rather
        -- than stylistic. That disjunction is asked by `castable` alone;
        -- `castableWhenOffered` deliberately omits it, because CR 608.2g's cast
        -- and Panglacial Wurm's mid-search cast are the rules' own window being
        -- excepted -- and keeps CR 601.3's PROHIBIT limb, which is the limb this
        -- clause is. A timingOk conjunct would therefore let an opponent's
        -- mid-search Wurm out from under Teferi, which CR 101.2 forbids.
        -- Parun.CastSpec's "CR 307.5 the offered path: an opponent's mid-search
        -- cast is refused too" is the case that holds it here.
        --
        -- Both call sites ask this BEFORE CR 601.2a moves the card to the stack,
        -- which is what keeps the empty-stack conjunct honest: were it asked
        -- after the move, the spell itself would make the window False and the
        -- clause would prohibit every cast.
        PlayerEffect.CastOnlyAtSorcerySpeed -> not (Turn.sorcerySpeedWindow pid gs)
        PlayerEffect.MayForetellDuringAnyTurn -> False
        -- CR 305.1: a land is played and never cast, so the play-side
        -- prohibition stops nothing here, however its Filter reads.
        -- Parun.Engine.Action.playableLands is the gate that reads it.
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        -- CR 601.3's other half: this arm ALLOWS a cast the rules would refuse,
        -- and no permission prohibits anything. mayCastFromGraveyard below is
        -- where it is read.
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any prohibits (applying pid gs)

-- CR 602.5 / 101.2 / Sen Triplets: does an effect stop this player activating
-- an ability with these facts? The activation-side twin of prohibitsCasting
-- above, and its own question rather than a widening of that one: CR 602.2a
-- makes an activated ability neither a spell (CR 112.1) nor a special action
-- (CR 116.1), so nothing on the cast axis reaches it and Silence stops no
-- activation.
--
-- A row's criteria are asked of the facts by Filter.abilityMeets, the one
-- reading a cost adjustment shares: Kang the Conqueror's "power-up abilities",
-- Yuriko, Blade of the Mighty's "abilities that aren't mana abilities", The
-- Immortal Sun's "loyalty abilities". The caller states the CR 605.1a kind, as
-- ActivationProhibition.prohibitedGiven is told.
--
-- Given the rows the caller has already gathered, which is what lets
-- Parun.Engine.Cost.manaActivationsGiven ask it inside its own hoisted sweep
-- (#1073); `prohibitsActivating` is the wrapper for a caller holding no list.
--
-- A row's source Filter narrows by the ability's SOURCE, read as the zone
-- shows it (Grand Abolisher's "abilities of artifacts, creatures, or
-- enchantments", whose ruling of 2011-09-22 leaves a cycling card in hand
-- alone -- the card's Filter names the battlefield).
prohibitsActivatingGiven :: AbilityFacts.AbilityFacts -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Bool
prohibitsActivatingGiven facts srcId gs effects =
  let bars (row, effect) = case effect of
        PlayerEffect.CantActivateAbilities sources criteria ->
          Filter.abilityMeets criteria facts
            && matchesObjectFrom row sources srcId gs
        _ -> False
   in Foldable.any bars effects

prohibitsActivating :: AbilityFacts.AbilityFacts -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsActivating facts srcId pid gs = prohibitsActivatingGiven facts srcId gs (applying pid gs)

-- CR 305.1: does any effect prohibit `pid` from PLAYING this land?
-- The play-side twin of prohibitsCasting above, and a separate question rather
-- than a widening of it: CR 305.1 makes playing a land a special action that
-- never uses the stack, so a land is never a spell and none of the cast-side
-- prohibitions reaches it (Silence stops no land).
--
-- Takes the OBJECT, for the reason prohibitsCasting above does: CantPlayLands
-- narrows by a quality a Filter states (City in a Bottle's "a name originally
-- printed in the Arabian Nights expansion", Null Chamber's chosen names), and
-- that is a question about the card rather than about the player.
-- `gs` is the board the play is proposed on, Parun.Engine.Cast.asPlayed's: a
-- modal double-faced card shows the land face being played (CR 712.9).
--
-- A DISJUNCTION for CR 101.2's reason. `effects` is `pid`'s `applying` list
-- on `gs`.
prohibitsPlayingLand :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
prohibitsPlayingLand effects pid oid gs =
  let prohibits (source, effect) = case effect of
        -- CR 305.1 in the direction CantCastMatching below takes: Teferi's
        -- clause narrows when this player may CAST, and playing a land is never
        -- casting. CR 305.1's own window happens to be the same three conjuncts,
        -- but Action.legalActions is what asks that of a land play, and an
        -- effect that moved it would have to say so.
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        -- CR 101.2's quality-bearing prohibition, the play-side twin of
        -- CantCastMatching below: City in a Bottle's list of names, and Damping
        -- Engine's `And []`, which every land matches.
        --
        -- No CR 601.3a lookahead beside it, where the cast side has one: a land
        -- play announces no choice that could move a characteristic, CR 305.1
        -- being a special action with no proposal to make. A play-as-copy's
        -- random card is no choice either, and Cast.playAsCopyCandidates asks
        -- this of each candidate.
        PlayerEffect.CantPlayLands criterion -> matchesObjectFor pid source criterion oid gs
        -- A permission, prohibiting nothing.
        PlayerEffect.PlayAsCopy _ -> False
        -- CR 305.1 once more: a permission naming the zone a SPELL may be cast
        -- from stops no land play, which is why Yawgmoth's Will's "you may play
        -- lands ... from your graveyard" is the arm below rather than this one.
        PlayerEffect.CastFrom _ -> False
        -- And the play-side permission allows rather than prohibits, so it is
        -- False here for the reason every permission is: this question is only
        -- ever "does something stop THIS land". mayPlayLandsFrom below is where
        -- the grant is read.
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        -- CR 305.1 again, in the other direction: a prohibition on CASTING says
        -- nothing about a special action, so Silence and Rule of Law leave a
        -- land play alone. CR 305.2's and CR 305.3's limits are the closed
        -- half's and are asked by Action.legalActions -- the first as a count
        -- (landPlaysAllowed below is only its left-hand side), the second as
        -- part of Turn.sorcerySpeedWindow. Neither is a question about WHICH
        -- land, which is all this one asks.
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        -- CR 305.2 raises HOW MANY lands may be played, never WHICH: a grant is
        -- no permission for a land this rule stops. landPlaysAllowed below is
        -- the gate that reads it.
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        -- CR 305.1 again: a land is never cast, so a permission about the timing
        -- of a CAST has nothing to widen here either.
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        -- CR 305.1 again: a land is never put on the stack, so nothing about
        -- countering reaches a land play.
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        -- CR 305.1 once more: Damping Engine's own cast half stops no land play,
        -- however its Filter reads -- which is exactly why its one printed
        -- sentence declares two abilities.
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        -- CR 118.9's alternative cost says what a SPELL pays, and a land is
        -- never cast (CR 305.1) -- so this permission neither allows nor
        -- prohibits a land play, whatever its Filter reads.
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any prohibits effects

-- CR 614.1a, 701.23f: how many of a library's top cards `pid` searches instead
-- of the library, or Nothing where no effect replaces the search (Aven
-- Mindcensor). The LEAST of several: each replacement narrows what the one
-- before left, so the order CR 616.1 would ask after changes nothing.
searchPortion :: PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Type.Natural
searchPortion pid gs =
  let portion effect = case effect of
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries count -> Just count
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana _ _ -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
      portions = Maybe.mapMaybe (portion . snd) (applying pid gs)
   in if Foldable.null portions then Nothing else Just (Foldable.minimum portions)

-- CR 701.23: does any effect prohibit `pid` from searching `owner`'s library,
-- where the search is caused by a spell or ability `causeController` controls?
--
-- Three players and not one, because a printed prohibition narrows on both of
-- the other two axes: Leonin Arbiter says "libraries" and stops the searcher
-- whoever owns the library and whatever caused the look, while Ashiok, Dream
-- Render reaches only an opponent's own library and only a search that
-- opponent's own spell or ability caused. Both narrowings are read from the
-- PROHIBITED player, which is NOT CR 109.5's "you" -- that rule would make them
-- Ashiok's controller. See Parun.Types.CantSearchLibraries.
--
-- The cause is the CONTROLLER of the object being followed (CR 405.4), which
-- Parun.Engine.Resolve holds while it follows the instruction.
--
-- A DISJUNCTION for CR 101.2's reason.
prohibitsSearching :: PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsSearching pid owner causeController gs =
  let prohibits effect = case effect of
        PlayerEffect.CantSearchLibraries narrowing ->
          inScope owner pid gs (CantSearchLibraries.library narrowing)
            && inScope causeController pid gs (CantSearchLibraries.cause narrowing)
        -- CR 701.23f: a narrowed search is still a search (searchPortion).
        PlayerEffect.SearchesTopOfLibraries _ -> False
        -- CR 702.16 states no clause about searching, its consequences being
        -- targeting, enchanting, equipping, blocking and damage.
        PlayerEffect.HasProtectionFrom _ -> False
        -- Opposition Agent's two rows say who decides a search and where its
        -- finds go, never that it may not happen.
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        -- Every other arm is about casting, playing, targeting, countering,
        -- paying, keeping mana, gaining or losing life, or how a coin flip came
        -- out. CR 701.23's search is
        -- an action a player takes
        -- while FOLLOWING an instruction that has already resolved, so none of
        -- them reaches it -- Silence stops the spell, never the search a
        -- resolved one performs.
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any (prohibits . snd) (applying pid gs)

-- CR 724.2 / 724.1a: who controls `pid` while they search their own library
-- (Opposition Agent) -- CR 109.5's "you" of the latest such row, which in
-- `applying`'s timestamp order is the last one created -- and that row's
-- timestamp, its permanent's (CR 613.7a), which is what orders it against
-- other control effects.
searchingController :: PlayerId.PlayerId -> GameState.GameState -> Maybe (PlayerId.PlayerId, Timestamp.Timestamp)
searchingController pid gs =
  Maybe.listToMaybe
    ( reverse
        ( do
            (source, PlayerEffect.ControlledWhileSearching) <- applying pid gs
            Just oid <- [RowSource.object source]
            Just you <- [Projection.controllerOf oid gs]
            Just o <- [Game.lookupObject oid gs]
            pure (you, Object.timestamp o)
        )
    )

-- CR 508.1a / 509.1a / 701.38a / 613.11: the row changing how `pid` declares
-- attackers or blockers or votes, among those `wanted` keeps -- handing the
-- choice on (Master Warcraft, Odric, Master Tactician, Invasion Plans, Illusion
-- of Choice) or making the blockers from piles (Camouflage) -- the latest, CR
-- 613.11's timestamp order making the last one created the one that applies. Nothing where none does.
-- Parun.Engine.Combat.rowChooser asks who that leaves choosing.
choiceRow :: (PlayerEffect.PlayerEffect -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> Maybe (RowSource.RowSource, PlayerEffect.PlayerEffect)
choiceRow wanted pid gs = Maybe.listToMaybe (reverse (filter (wanted . snd) (applying pid gs)))

-- CR 508.1a / 509.1a / 701.38a: whether this effect hands that choice on, and to
-- whom: Nothing for CR 109.5's "you" of the row, else the role's holder.
handedBy :: HandedChoice.HandedChoice -> PlayerEffect.PlayerEffect -> Maybe (Maybe PlayerRole.PlayerRole)
handedBy choice effect = case effect of
  PlayerEffect.YouChoose chooser handed | handed == choice -> Just chooser
  _ -> Nothing

-- CR 701.23 / Opposition Agent: the objects whose rows have `pid` exile each
-- card they find while searching their own library, in timestamp order. Each is
-- a replacement of where the finds go, so where there are several the affected
-- cards' owner chooses one (CR 616.1) -- the searcher, or whoever controls them.
exilersWhileSearching :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
exilersWhileSearching pid gs =
  do
    (source, PlayerEffect.ExilesFoundWhileSearching) <- applying pid gs
    Just oid <- [RowSource.object source]
    pure oid

-- CR 101.2 with CR 122.1: does an effect in force right now say that `pid` CAN'T
-- GET counters of `kind`? Solemnity's first sentence and Melira, Sylvok
-- Outcast's first.
--
-- The PLAYER twin of Parun.Engine.CounterRestriction.prohibited, and asked at the
-- same point in the same story: Parun.Engine.Event.Propose.putPlayerCounters, ahead of
-- CR 616.1's loop (CR 614.17c).
--
-- A DISJUNCTION for CR 101.2's reason: one effect saying it can't happen beats
-- every rule and effect that allows or directs it, so a second row permitting
-- nothing cannot undo the first.
prohibitsCounters :: PlayerId.PlayerId -> PlayerCounterKind.PlayerCounterKind -> GameState.GameState -> Bool
prohibitsCounters pid kind gs =
  let prohibits effect = case effect of
        -- Nothing is Solemnity's "counters", every kind; Just is Melira's "poison
        -- counters" and refuses that kind alone.
        PlayerEffect.CantGetCounters named -> Maybe.maybe True (== kind) named
        -- Every other arm is about casting, playing, targeting, countering,
        -- searching, paying, keeping mana, gaining or losing life, rule 702
        -- protection or how a coin flip came out. CR 122.1's counters are placed by an effect that has
        -- already resolved, by a rule or by a cost, so none of them reaches one -- Silence
        -- stops the spell, never the counters a resolved one puts on a player.
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in -- CR 810.10c: a teammate who can't get poison counters stops the team,
      -- since the team shares them (Game.counterSharers).
      Foldable.any (\member -> Foldable.any (prohibits . snd) (applying member gs)) (Game.counterSharers kind pid gs)

-- CR 726 / 101.2: is `pid` forbidden from becoming the monarch? CR 726.4 asks the
-- question in the rulebook's own words -- "the next player in turn order who can
-- become the monarch" -- and CR 726.1 and CR 726.3 ask it nowhere, which is why
-- the ordinary crowning route needs CR 101.2 to read this at all: those two rules
-- ALLOW a crowning, and a "can't" outranks them.
--
-- Takes no source and no route, unlike the two casting prohibitions above taking
-- a name: the restriction Jared Carthalion prints is on the PLAYER, and rule 726
-- gives the designation no parts for a narrowing to name.
prohibitsBecomingMonarch :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsBecomingMonarch = forbids (== ForbiddenAct.BecomeMonarch)

-- CR 704.5i / 704.5j: does the state-based action not apply to `oid`, a
-- permanent `pid` controls (Sanctum Lurker, Hall of Echoes, Spider-Verse)? A
-- DISJUNCTION: one applicable row whose filter `oid` matches exempts it. The
-- printed rows are taken before `pid`, so a check asking about every legend on
-- the board walks them once.
stateBasedActionDoesntApplyTo :: StateBasedAction.StateBasedAction -> GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> Bool
stateBasedActionDoesntApplyTo action gs =
  let printed = printedRows gs
   in \pid oid -> Foldable.any (exemptsFrom action oid gs) (applyingGiven printed pid gs)

-- Does this row exempt `oid` from the state-based action?
exemptsFrom :: StateBasedAction.StateBasedAction -> ObjectId.ObjectId -> GameState.GameState -> (RowSource.RowSource, PlayerEffect.PlayerEffect) -> Bool
exemptsFrom action oid gs =
  let exempts (source, effect) = case effect of
        PlayerEffect.StateBasedActionDoesntApply exempted matching -> exempted == action && matchesObjectFrom source matching oid gs
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in exempts

-- | CR 500.1: are the phases of `pid`'s turn reversed right now (Topsy Turvy)?
-- Each row applying to them reverses the order once more, so an even number
-- cancel out (Topsy Turvy's ruling). Parun.Engine.Engine.newTurn is the reader.
phasesReversed :: PlayerId.PlayerId -> GameState.GameState -> Bool
phasesReversed pid gs = odd (Foldable.length (filter ((== PlayerEffect.PhasesReversed) . snd) (applying pid gs)))

-- | CR 901.9b: is `pid`'s planar die roll showing `face` a chaos roll? The
-- chaos symbol is, and so is a blank while a row makes blank rolls chaos rolls
-- (Chaotic Aether). Parun.Engine.Planechase.roll is the reader.
isChaosRoll :: PlayerId.PlayerId -> PlanarDieFace.PlanarDieFace -> GameState.GameState -> Bool
isChaosRoll pid face gs = case face of
  PlanarDieFace.Chaos -> True
  PlanarDieFace.Blank -> Foldable.any ((== PlayerEffect.BlankPlanarDieRollsAreChaos) . snd) (applying pid gs)
  PlanarDieFace.Planeswalker -> False

-- | CR 504.1 / 613.11: how many cards nonactive `pid` draws during this draw
-- step beside the active players' turn-based draws, one per row whose relation
-- to `pid` an active player stands in (Teferi, Who Slows the Sunset's emblem).
-- Parun.Engine.Engine's draw step is the reader.
drawStepDraws :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
drawStepDraws pid gs =
  Natural.length
    ( do
        (_, PlayerEffect.DrawsDuringDrawSteps relation) <- applying pid gs
        Monad.guard (Foldable.any (PlayerRelation.holds (Game.teams gs) relation pid) (Turn.activePlayers gs))
        pure relation
    )

-- | CR 101.4: do static abilities reverse the turn order right now (Topsy
-- Turvy)? Its sentence names no player, so each row counts once however many
-- seats it reaches, and reverses the order once more, an even number cancelling
-- out. 'sampleTurnOrder' is the reader.
turnOrderReversedByStatic :: GameState.GameState -> Bool
turnOrderReversedByStatic gs =
  let sources =
        Set.fromList
          ( do
              pid <- Game.stillPlaying gs
              (source, PlayerEffect.TurnOrderReversed) <- applying pid gs
              pure source
          )
   in odd (Set.size sources)

-- | CR 101.4 / 611.3a: 'turnOrderReversedByStatic', sampled into
-- Bookkeeping.turnOrderReversedByStatic for Parun.Engine.Turn.turnOrder, which
-- sits below the gather of static abilities. Nothing announces a static ability
-- starting or stopping to apply, so the settle before priority and each
-- instruction of a resolution (Parun.Engine.Resolve.Effect.applyEffectWith)
-- sample it.
sampleTurnOrder :: GameState.GameState -> GameState.GameState
sampleTurnOrder gs =
  gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.turnOrderReversedByStatic = turnOrderReversedByStatic gs}}

-- CR 701.32 / 904.9 / 101.2: may no scheme be set in motion right now (All in
-- Good Time)? The printed sentence names no player, so it is gathered from
-- every still-playing seat, `unpreventable`'s posture: "some player has it
-- applying" is "it applies". Parun.Engine.Archenemy.setInMotion is the reader.
schemesCantBeSetInMotion :: GameState.GameState -> Bool
schemesCantBeSetInMotion gs =
  let prohibits effect = case effect of
        PlayerEffect.CantSetSchemesInMotion -> True
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any (Foldable.any (prohibits . snd) . snd) (applyingEach gs)

-- CR 603.6a / 603.2d / 613.11 / 101.2: how the effects applying to `pid`
-- change the triggering of `pid`'s abilities of `bearer` that `entrant`
-- entering causes to trigger, one entry per effect admitting it. `gs` is the
-- game immediately after the entry, so the entrant and the bearer are read as it exists on the battlefield and an
-- effect's source entering beside it, or being it, counts (Hushwing Gryff's and
-- Yarok, the Desecrated's rulings).
entryTriggerings :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> [EntryTriggering.EntryTriggering]
entryTriggerings pid entrant bearer gs = moveTriggerings TriggeringMove.Entering pid [entrant] (bearer, gs) gs gs

-- CR 603.6a / 603.2d / 603.6c / 700.4 / 508.3 / 119.9 / 601.2i / 707.10 / 708.8 / 510.2 / 120.3 / 613.11 / 101.2: how the effects
-- applying to `pid` in `effects` change the triggering of `pid`'s abilities of
-- the bearer that `subjects` making `move`, `pid` gaining life, or `pid`
-- casting or copying `subjects`, cause to trigger, one entry per effect admitting any of them (Windcrag Siege's "a
-- creature attacking", once however many attackers caused it), with each
-- subject read off `board`, and the ability's bearer off the board paired with
-- it. CR 109.5's "you" in either filter is `pid`, not the object's controller (Traveling Chocobo's "a
-- land or Bird you control", The Masamune's "an emblem you own").
moveTriggerings :: TriggeringMove.TriggeringMove -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> (ObjectId.ObjectId, GameState.GameState) -> GameState.GameState -> GameState.GameState -> [EntryTriggering.EntryTriggering]
moveTriggerings move pid subjects (bearer, atBearer) effects board =
  let triggering (source, effect) = case effect of
        PlayerEffect.EntriesTrigger entries ->
          if EntriesTrigger.move entries == move && admitsSubjects source entries && matchesObjectFor pid source (EntriesTrigger.bearers entries) bearer atBearer
            then Just (EntriesTrigger.triggering entries)
            else Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
      -- CR 119.9 / 121.1: a life gain or a draw is no permanent's, so no
      -- entrant is read.
      --
      -- Unprinted: a life gain's or a draw's doubler naming an entrant;
      -- Parun.CardSpec's "no card names an entrant for a life gain or a draw"
      -- keeps it out of card data.
      admitsSubjects source entries = case move of
        TriggeringMove.Entering -> anySubject source entries
        TriggeringMove.Dying -> anySubject source entries
        TriggeringMove.Leaving -> anySubject source entries
        TriggeringMove.Attacking -> anySubject source entries
        TriggeringMove.GainingLife -> True
        TriggeringMove.CastingOrCopying -> anySubject source entries
        TriggeringMove.Drawing -> True
        TriggeringMove.TurningFaceUp -> anySubject source entries
        TriggeringMove.DealingCombatDamageToPlayer -> anySubject source entries
        TriggeringMove.BeingDealtDamage -> anySubject source entries
      anySubject source entries = Foldable.any (\subject -> matchesObjectFor pid source (EntriesTrigger.entrants entries) subject board) subjects
   in Maybe.mapMaybe triggering (applying pid effects)

-- CR 603.6a / 613.11: does an effect keep `entrant` entering from triggering
-- `pid`'s abilities of `bearer` (Hushwing Gryff)? Parun.Engine.Event.Match.entryTriggers is
-- the reader.
silencesEntry :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
silencesEntry pid entrant bearer gs = Foldable.elem EntryTriggering.NoTrigger (entryTriggerings pid entrant bearer gs)

-- CR 700.4 / 613.11: does an effect applying to `pid` in `effects` keep
-- `dying` dying from triggering `pid`'s abilities of `bearer`, read off
-- `effects` (Hushbringer)? `before` is
-- the game immediately before the death, so the permanent is read as it last
-- existed on the battlefield (Hushbringer's ruling on an animated land).
-- Parun.Engine.Event.Match.deathTriggers is the reader.
silencesDeath :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> Bool
silencesDeath pid dying bearer effects before = Foldable.elem EntryTriggering.NoTrigger (moveTriggerings TriggeringMove.Dying pid [dying] (bearer, effects) effects before)

-- CR 603.2d: how many additional times each of `pid`'s abilities of the bearer
-- that `subjects` making `move` cause to trigger triggers, one per effect in
-- `effects` (Yarok, the Desecrated's and Teysa Karlov's rulings on two), with
-- each subject read off `board` and the bearer off the board paired with it.
-- Parun.Engine.Event.Match.additionalMoveTriggers, additionalAttackTriggers
-- and additionalPlayerTriggers are the readers.
additionalMoveTriggers :: TriggeringMove.TriggeringMove -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> (ObjectId.ObjectId, GameState.GameState) -> GameState.GameState -> GameState.GameState -> Natural.Type.Natural
additionalMoveTriggers move pid subjects bearer effects board = List.genericLength (filter (== EntryTriggering.AnAdditionalTime) (moveTriggerings move pid subjects bearer effects board))

-- CR 603.2d / 613.11 / 101.2: how the effects applying to `pid` change the
-- triggering of `ability`, `pid`'s triggered ability of `bearer`, whatever its
-- event, one entry per effect admitting it (Roaming Throne's ruling on two
-- Thrones), asked of the game `gs` as the ability triggers: a Sanctum of All's
-- "while you control six or more Shrines" is the row's own condition (Event.Match
-- picks the board). CR 109.5's "you" in the bearers is the row's controller.
-- An ability is admitted by the keyword that minted it (TriggeredAbility.keyword),
-- so Nowhere to Run's "ward abilities" reach rule 702.21a's and no printed twin.
bearerTriggerings :: PlayerId.PlayerId -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility card ability -> GameState.GameState -> [EntryTriggering.EntryTriggering]
bearerTriggerings pid bearer ability gs =
  let triggering (source, effect) = case effect of
        PlayerEffect.BearersTrigger rule ->
          if matchesObjectFrom source (BearersTrigger.bearers rule) bearer gs && Foldable.all (\designator -> Foldable.any (Keyword.designates designator) (TriggeredAbility.keyword ability)) (BearersTrigger.abilities rule)
            then Just (BearersTrigger.triggering rule)
            else Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe triggering (applying pid gs)

-- CR 603.2d: how many additional times `ability`, `pid`'s triggered ability of
-- `bearer`, triggers, one per effect (`bearerTriggerings`).
additionalTriggers :: PlayerId.PlayerId -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility card ability -> GameState.GameState -> Natural.Type.Natural
additionalTriggers pid bearer ability gs = List.genericLength (filter (== EntryTriggering.AnAdditionalTime) (bearerTriggerings pid bearer ability gs))

-- CR 613.11 / 101.2: does an effect keep `ability`, `pid`'s triggered ability
-- of `bearer`, from triggering at all (Nowhere to Run)? Parun.Engine.Event.Match.bearerTriggers
-- is the reader, for the event scan alone: rule 702.21a's ward, the one
-- ability a row names (grep, 2026-11-15), is no state trigger.
silencesTriggers :: PlayerId.PlayerId -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility card ability -> GameState.GameState -> Bool
silencesTriggers pid bearer ability gs = Foldable.elem EntryTriggering.NoTrigger (bearerTriggerings pid bearer ability gs)

-- CR 508.1c / 101.2: is `pid` forbidden from attacking with creatures at all? A
-- restriction on the PLAYER (Angelic Arbiter), read by
-- Parun.Engine.CombatRestriction.cantAttack for every creature that player
-- controls. A DISJUNCTION for CR 101.2's reason.
prohibitsAttackingWithCreatures :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsAttackingWithCreatures pid gs = Foldable.any (Maybe.isNothing . snd) (attackBans pid gs)

-- CR 508.1c / 611.2c: for each effect letting `pid` attack only one neighbor and
-- the planeswalkers they control (Teyo, Geometric Tactician), the player that is
-- now: Nothing where nobody is. Every one binds, so two naming different players
-- leave nobody to attack (Teyo's ruling, 2023-07-28), as when one ability
-- resolves twice: each effect keeps the direction chosen as it resolved (CR
-- 608.2h, 611.2d). A nearest opponent out of the effect's controller's range
-- is nobody (docs/decisions/whether-a-neighbor-out-of-range-is-passed-over.md).
-- Parun.Engine.Combat.barredAnnouncements reads it.
soleAttackable :: PlayerId.PlayerId -> GameState.GameState -> [Maybe PlayerId.PlayerId]
soleAttackable pid gs =
  let seen source x = Foldable.elem x (Players.table (RowSource.controller source) gs)
      nearest (source, except) = fmap (\neighbor -> Monad.mfilter (seen source) (Filter.neighborOf (Game.teams gs) (Game.stillPlayingInOrder gs) neighbor pid)) except
   in Maybe.mapMaybe nearest (attackBans pid gs)

-- CR 508.1c: every effect over `pid` forbidding attacks with creatures, as its
-- source and the neighbor it excepts.
attackBans :: PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, Maybe Neighbor.Neighbor)]
attackBans pid gs =
  let banOf effect = case effect of
        PlayerEffect.CantAttackWithCreatures except -> Just except
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe (traverse banOf) (applying pid gs)

-- CR 508.1h / 509.1d / 611.2a: the costs to attack (Forbidding Spirit) and to
-- block (War Cadence) installed over `pid`, each with its row's source.
-- Parun.Engine.AttackCost.costsOn reads the Lefts, judging each scope against
-- `pid` as the protected player; Parun.Engine.BlockCost.costsOn the Rights.
combatCostsOver :: PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, Either AttackCost.AttackCost BlockCost.BlockCost)]
combatCostsOver pid gs =
  let costOf (source, effect) = case effect of
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack cost -> Just (source, Left cost)
        PlayerEffect.CostToBlock cost -> Just (source, Right cost)
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe costOf (applying pid gs)

-- Does this OBJECT match a player effect's Filter? Shared by the four questions
-- that carry one -- CR 601.2f's cost adjustments in both of their moments, CR
-- 601.3b's timing permission and CR 701.6a's countering prohibition -- so that
-- "which objects does this effect name?" has one reading.
--
-- Named for the OBJECT rather than for a spell, because that is the whole of what
-- it can answer and reading it as "does this spell match" is what made #90 a
-- rules trap: Thalia's `Not (HasCardType Creature)` is true of a noncreature
-- PERMANENT, so an activation cost routed through the spell gathering below would
-- be taxed. WHICH objects an effect is asked about is the constructor's to say
-- (see spellCostAdjustments and activationCostAdjustments), never this function's.
--
-- Evaluated against the PROJECTED view (Projection.viewOfObject) -- a card type
-- is CR 613.1d layer 4 and a colour is CR 613.1e layer 5 -- never a printed
-- characteristic. The perspective is the row's controller (CR 109.5). Runs
-- through the identity-blind Filter.matches: this module never learns which
-- card produced the Filter.
--
-- A SPELL is what two of the four callers can ever hand it, a battlefield
-- PERMANENT what activationCostAdjustments does, and cantBeCountered reaches CR
-- 113.9's abilities on the stack besides. Nothing here needs a case for any of
-- them: an ability has no card, so the view carries no card type and no colour,
-- and every atom naming a quality is simply false of it while `And []` stays
-- true.
--
-- The SOURCE is the row's own, threaded from `applying` by every caller and
-- never Nothing by default -- which is what makes CR 303.4b's IsHostOfSource
-- answerable here at all. It was a literal Nothing until this function grew the
-- argument, so Oppressive Rays' "activated abilities of ENCHANTED CREATURE"
-- matched nothing whatever the board held; see #1242. A stored CR 611.2c row
-- names one too (ActivePlayerEffect.source), so Filter.IsSource and
-- Filter.IsHostOfSource are answerable under a stored row rather than vacuously
-- False -- which is what Lava Burst's self-naming redirection clause needs.
-- CR 303.4b's atom still answers False for the usual stored row, but by the
-- BOARD rather than by fiat: an instant's source is in a graveyard enchanting
-- nothing by the time the row is read, and its host is a live lookup
-- (Parun.Engine.SourceContext) that finds none.
--
-- The source's HOST comes off the board here rather than riding in the row:
-- reading it live is what CR 611.3a asks for, so an Aura moved to another
-- creature taxes the new one from that moment.
matchesObjectFrom :: RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Bool
matchesObjectFrom src filter_ oid gs =
  Filter.matches (contextFrom src oid gs) (Projection.viewOfObject oid gs) filter_

-- matchesObjectFrom with CR 109.5's "you" NAMED rather than read off the object.
--
-- A card being cast has no controller yet (CR 108.4), so its "you" is the
-- player who would control the spell, the caster, and not its owner: the two
-- part for a card in another player's hand, graveyard or library (Sen
-- Triplets), which Filter.HeldBy Holder.CastFromPile You turns away.
matchesObjectFor :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Bool
matchesObjectFor you src filter_ oid gs =
  Filter.matches (contextFor (Just you) src gs) (Projection.viewOfObject oid gs) filter_

-- The Context matchesObjectFrom matches in: CR 109.5's "you" is the row's
-- controller, and the matched object's own only for a source naming none
-- (liveSource). The Training Grounds scenarios under data/scenarios/activate
-- prove it.
contextFrom :: RowSource.RowSource -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context
contextFrom src oid gs = contextFor (Foldable.asum [RowSource.controller src, Projection.controllerOf oid gs]) src gs

-- contextFrom with the perspective supplied.
--
-- A printed row's CR 607.2d choices come from Projection.framedBy, read
-- through CR 608.2h's last known information. A stored row's are its own
-- instead, baked as it began (RowSource.choices): CR 608.2h determines them
-- once, so Cheering Fanatic naming a second card leaves the first row's alone
-- (the Cheering Fanatic scenario under data/scenarios/cost proves it).
--
-- The baked colour and subtype are a fence, not a proven behaviour: CR 614.1c's
-- as-enters choice (Parun.Engine.Event's EntryRewrite arms) is the only writer of
-- either, so no source changes them under a stored row today.
--
-- A stored row's bound slots frame it as an ActiveReplacement's do
-- (Parun.Engine.Replacement), so a Filter.IsBound in the row names what its
-- resolution captured or Parun.Engine.Cast.bindUser bound.
--
-- CR 801.11: what the row sees is cut to its controller's range of influence,
-- whoever `you` is (Filter.ranger): Cornered Market's, not the caster's. The
-- scenario
-- cr-801-11-cornered-market-sees-only-permanents-within-its-controllers-range-of-influence
-- proves it.
contextFor :: Maybe PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> Filter.Context
contextFor you row gs =
  let src = RowSource.object row
      frame s = Projection.framedWith (Maybe.fromMaybe (SourceContext.choicesOf (Game.acquisitionOf s gs) s gs) (RowSource.choices row)) s gs
      bound = RowSource.slots row
      slotted = if Map.null bound then id else Projection.framedBySlots gs (fmap (Set.map Recipient.ToObject) bound)
   in slotted (maybe id frame src ((Filter.contextIn gs you src) {Filter.ranger = RowSource.controller row}))

-- CR 601.3a's LOOKAHEAD: could a choice still to be made during this spell's
-- proposal leave the criterion not naming it? A True here is the rule's "the
-- player may begin to cast the spell, ignoring the effect", so prohibitsCasting
-- negates it. The spell as it stands is one of the views asked, except under
-- CR 107.3c's defined X, where it is no view the cast can reach.
--
-- ONE choice is SEARCHED for here, and X is that choice. CR 202.3e gives a
-- variable a contribution of zero off the stack, so a card's mana value in hand
-- is fixed while the spell's is not, and Void Winnower's "spells with even mana
-- values" lands on opposite sides of the two for an {X}{R}{R} card (Molten
-- Disaster).
--
-- The other choices that move a characteristic a Filter can read are each ASKED
-- with their own answers rather than searched for, and every one of them is an
-- announcement parun has already made by the time this runs: flashback from a
-- graveyard and a face-down morph are their own Action (CR 601.2b's two named
-- pre-announcement choices), and CR 702.103b's bestow -- which really does rewrite
-- a card type and a subtype at CR 601.2b -- is judged one candidate at a time by
-- Parun.Engine.Cast.castable, against the board CR 702.103d says to judge it on
-- (Cast.proposedFor). A colour and a supertype are fixed by the half and the
-- facing and move at no step of the announcement.
--
-- The other proposal choices reach nothing: CR 601.2b's modes, CR 601.2c's
-- targets and CR 601.2h's cost payments change no characteristic of the spell
-- this criterion can read.
--
-- Over the PRINTED MANA COST's variables, which is exactly where CR 202.3 reads
-- a mana value from -- an X in an additional cost buys the caster nothing here,
-- because it is not in the mana cost at all.
--
-- And only where X is the caster's to announce: CR 107.3b leaves 0 as the only
-- legal X for a spell cast while paying neither its mana cost nor an alternative
-- cost including X, so under that candidate there is no choice to search and
-- the printed mana value is the one the prohibition judges. Parun.PlayerEffectSpec's
-- "CR 107.3b a free cast fixes X at 0, so the {X} spell is refused as even" is
-- the proof, off Omniscience.
--
-- Sampled by reachableManaValues below. Lenience to BEGIN only: CR 601.2e
-- judges the announced X, which prohibitsAtManaValue below asks.
--
-- Against the SAME context the match was made in (castBanContext), and it has
-- to be: this asks whether that match could flip, so a context that answered an
-- atom differently would be asking about a different criterion -- the caster's
-- perspective and the ban's amount included.
--
-- A ban on the one mana value its source's chosen number names needs no
-- threshold: reachableXs samples three or more, and at most one is banned
-- (Sanctum Prelate).
--
-- Unprinted: a ban whose amount or chosen number bounds the mana value from
-- above ("less than the number of ..."), or which bans every mana value but the
-- chosen one, which X could escape past a bound reachableManaValues
-- does not sample to. Parun.FilterPositionLintSpec's "CR 601.3a no player
-- effect compares a mana value against anything but a literal" keeps it out of
-- card data.
choiceCouldEscape :: Filter.Context -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> Bool
choiceCouldEscape context criterion oid variable gs = not (Foldable.all (\view -> Filter.matches context view criterion) (proposedViews (Projection.viewOfObject oid gs) criterion oid variable gs))

-- CR 601.3a / 601.3b: the views of `oid` the choices its proposal has still to
-- make can leave it with on the stack, from `view` (the object's, or a half's
-- for an offer, CR 709.3a), enough of them to see every verdict `criterion`
-- gives: the view as it stands, and that view at each mana value an
-- announced X reaches (reachableManaValues). CR 107.3c's defined X replaces
-- both: the spell is cast at one of those values and never at its X of 0 off
-- the stack (CR 202.3e), so Spoils of War is judged at them alone:
-- data/scenarios/spoils-of-war-under-omniscience-escapes-a-ban-on-its-in-hand-mana-value.json
-- and spoils-of-war-is-not-offered-when-its-defined-x-leaves-it-banned.json are
-- the proofs. Empty only for a defined X with nobody to choose, which no cast
-- reaches.
proposedViews :: Filter.View -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> [Filter.View]
proposedViews view criterion oid variable gs =
  let variables = variablesIn oid gs
      at mv = view {Filter.manaValue = Just mv}
   in case (Filter.manaValue view, variable) of
        (Just base, VariableChoice.Announced) -> view : fmap at (reachableManaValues criterion variables base)
        (Just base, VariableChoice.Defined xs) -> fmap (\x -> at (base + variables * toInteger x)) (Set.toAscList xs)
        _ -> [view]

-- CR 202.3e: the mana values a spell whose mana cost prints `variables` X's can
-- have once X is announced, from `base`, its mana value off the stack --
-- enough of them to see every verdict `criterion` can give. Empty when nothing
-- varies.
--
-- FINITE by Filter.manaValueThresholds' argument: two steps past the greatest
-- literal the criterion compares against, nothing but parity is left to change,
-- so `climb + 2` samples have seen every verdict. proposedViews above is its
-- reader.
reachableManaValues :: Filter.Type.Filter Keyword.Type.Keyword -> Integer -> Integer -> [Integer]
reachableManaValues criterion variables base = fmap (\x -> base + variables * x) (reachableXs criterion variables base)

-- The values of X reachableManaValues samples, ascending from 0; Cast's gate
-- asks a permission's at each (Cast.wayAdmits).
reachableXs :: Filter.Type.Filter Keyword.Type.Keyword -> Integer -> Integer -> [Integer]
reachableXs criterion variables base
  | variables <= 0 = []
  | otherwise =
      let limit = 2 + Foldable.maximum (0 : Filter.manaValueThresholds criterion)
          climb = if limit <= base then 0 else div (limit - base + variables - 1) variables
       in [0 .. climb + 2]

-- How many variables the object's mana cost prints -- CR 107.3's {X}, counted
-- rather than tested, because a cost printing the symbol twice moves the mana
-- value in steps of two as X climbs, and a step of two never changes its parity.
--
-- The MANA COST FACES (CR 202.3b), which are the faces the mana value itself is
-- read from, so the count and the base it steps from come off the same faces --
-- all of them, since CR 202.3c reads a melded permanent's cost off two cards and
-- an {X} on either would move the sum.
variablesIn :: ObjectId.ObjectId -> GameState.GameState -> Integer
variablesIn oid gs = Foldable.sum (fmap (maybe 0 Quantity.variablesOf . Face.manaCost) (Game.manaCostFacesOf oid gs))

-- CR 601.2e: the legality check choiceCouldEscape's lenience defers to. Once X
-- is announced the spell's mana value is fixed (CR 202.3e), so a quality-bearing
-- prohibition is asked again at `manaValue`, against the proposal's view of
-- `oid` otherwise. Only CantCastMatching, the one prohibition reading a quality X
-- moves; prohibitsCasting judged the rest at the proposal. The scenario
-- cast-permission/cr-601-2e-an-announced-x-that-leaves-the-spell-even-takes-the-cast-back
-- is the proof, off Void Winnower.
prohibitsAtManaValue :: PlayerId.PlayerId -> ObjectId.ObjectId -> Integer -> GameState.GameState -> Bool
prohibitsAtManaValue pid oid manaValue gs =
  let view = (Projection.viewOfObject oid gs) {Filter.manaValue = Just manaValue}
      prohibits (source, effect) = case effect of
        PlayerEffect.CantCastMatching criterion amount -> Filter.matches (castBanContext pid source amount oid gs) view criterion
        _ -> False
   in Foldable.any prohibits (applying pid gs)

-- CR 109.5: the "you" of a CastFrom row's filter, its source's controller, or
-- the caster for a row with no source.
permissionHolder :: PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> GameState.GameState -> PlayerId.PlayerId
permissionHolder pid source gs = Maybe.fromMaybe pid (source >>= \sid -> Projection.controllerOf sid gs)

-- CR 601.3: the Context a CastFrom row's `matching` is matched against, for
-- castPermissionsFrom and admitsUnder alike: matchesObjectFor's, at the
-- holder's "you", with the grant's `amount` framed in (Maralen, Fae Ascendant).
-- The player the row applies to is the Context's recipient, as `printedRows`
-- makes it for a condition: Uba Mask's "cards they exiled" is
-- Filter.HeldByRecipient Owner.
permissionContext :: PlayerId.PlayerId -> RowSource.RowSource -> CastFromZone.CastFromZone -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context
permissionContext pid source grant oid gs =
  amountFramed (targetPerspective pid source gs) source (CastFromZone.amount grant) oid gs ((contextFor (Just (permissionHolder pid (RowSource.object source) gs)) source gs) {Filter.recipient = Just pid})

-- CR 601.2e / 601.3: prohibitsAtManaValue's permission-side twin. Does the CR
-- 601.3 permission a cast is made under admit `oid` at one of the views
-- `variable` leaves it (proposedViews)? Judged as castPermissionsFrom judged it,
-- with only the X narrowed, by Cast.wayAdmits: to a candidate's own (CR
-- 107.3b's 0 through Fist of Suns), or to one value as `Defined` (the X
-- announced, CR 601.2e, or one the gate asks). Nothing, a cast needing no
-- permission, always does. Parun.CastPermissionSpec's "CR 601.2e Serra Paragon
-- admits Protean Hydra at X = 2 and not at X = 3" is the proof.
--
-- The permission names only its source and grant, so the rows under that pair
-- are looked up again for their RowSource, which carries a stored row's baked
-- choices (CR 608.2h); any of them admitting it is enough. A pair no row answers
-- to any more falls back to the source read live. A fence: no card in the pool
-- stores a cast permission that reads a choice.
--
-- The grant's `amount` is framed in here as at the gate, also a fence: Maralen,
-- Fae Ascendant's cast is free, so CR 107.3b announces no X to re-ask about,
-- and the gate already judged a defined X's values (castPermissionsFrom).
admitsUnder :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> ObjectId.ObjectId -> GameState.GameState -> Bool
admitsUnder variable pid permission oid gs = case permission of
  Nothing -> True
  Just (sid, grant) ->
    let admits source = grantMatches variable pid source grant oid gs
        rows = do
          (source, PlayerEffect.CastFrom granted) <- applying pid gs
          Monad.guard (RowSource.object source == Just sid)
          Monad.guard (granted == grant)
          pure source
     in if Foldable.null rows then admits (liveSource (Just sid)) else Foldable.any admits rows

-- CR 601.3: does a CastFrom row's `matching`, read from `source`, name `oid`
-- in one of the views `variable` leaves it (proposedViews)? castPermissionsFrom
-- and admitsUnder both ask it.
grantMatches :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> RowSource.RowSource -> CastFromZone.CastFromZone -> ObjectId.ObjectId -> GameState.GameState -> Bool
grantMatches variable pid source grant oid gs = Foldable.any (\view -> Filter.matches (permissionContext pid source grant oid gs) view (CastFromZone.matching grant)) (proposedViews (Projection.viewOfObject oid gs) (CastFromZone.matching grant) oid variable gs)

-- CR 613.11 / 601.2f: the cost increases, the cost reductions and the additional
-- non-mana components that apply to `pid` CASTING `oid` -- `modifierAdjustments`
-- over the rows whose subject is CostSubject.Spells and whose criterion matches
-- the spell. activationCostAdjustments below is the other subject.
--
-- matchesObjectFor is called only for a ModifyCost row, so a board with no
-- Thalia and no Medallion runs no projections at all.
--
-- `targets` is CR 601.2c's announcement, which `whichTargets` and `perTarget`
-- read; empty for a caller standing before CR 601.2c. `gs` has the spell on the
-- stack, a gate's caller handing in Game.asSpell's board, so its caster controls
-- it (CR 112.2) and no count of a graveyard holds it (CR 601.2a).
spellCostAdjustments :: Set.Set Recipient.Recipient -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
spellCostAdjustments targets pid oid gs =
  let peers = Projection.fullView gs
   in modifierAdjustments
        (spellCostRows pid oid gs)
        (\source wanted -> perTargetCount peers targets pid source gs wanted)
        (perEachCount pid oid gs)

-- CR 118.7 / 116.2: the cost increases, reductions and additional components
-- that apply to `pid` paying the cost of this special action with `oid` --
-- `modifierAdjustments` over the rows whose subject is
-- CostSubject.SpecialActions of that action and whose criterion matches the
-- object: the Room whose door is unlocked (Inquisitive Glimmer), the card being
-- plotted (Doc Aurlock, Grizzled Genius). A special action has no targets and
-- no ordinal, Parun.Codec.CostModifier refusing both, so neither is asked.
specialActionCostAdjustments :: CostedSpecialAction.CostedSpecialAction -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
specialActionCostAdjustments action pid oid gs =
  let reaches source modifier =
        CostModifier.subject modifier == CostSubject.SpecialActions action
          && matchesObjectFor pid source (CostModifier.matching modifier) oid gs
   in modifierAdjustments
        ( do
            (source, PlayerEffect.ModifyCost modifier) <- applying pid gs
            Monad.guard (reaches source modifier)
            pure (source, modifier)
        )
        (\_ _ -> 0)
        (perEachCount pid oid gs)

-- CR 601.2f: the adjustments that apply to the cost `family`'s keyword offers
-- `pid` casting `oid` -- `modifierAdjustments` over the rows whose subject is
-- CostSubject.KeywordCosts of that family (Memory Crystal's buyback costs).
-- Parun.Codec.CostModifier refuses a target and an ordinal, so neither is asked.
keywordCostAdjustments :: KeywordFamily.KeywordFamily -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
keywordCostAdjustments family pid = keywordCostAdjustmentsGiven (applying pid) family pid

-- keywordCostAdjustments, and an activation's too (CR 602.2b), given the effect
-- list: activationCostAdjustmentsGiven's contract.
keywordCostAdjustmentsGiven :: (GameState.GameState -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)]) -> KeywordFamily.KeywordFamily -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
keywordCostAdjustmentsGiven effects family pid oid gs =
  let reaches source modifier =
        CostModifier.subject modifier == CostSubject.KeywordCosts family
          && matchesObjectFor pid source (CostModifier.matching modifier) oid gs
   in modifierAdjustments
        ( do
            (source, PlayerEffect.ModifyCost modifier) <- effects gs
            Monad.guard (reaches source modifier)
            pure (source, modifier)
        )
        (\_ _ -> 0)
        (perEachCount pid oid gs)

-- CR 601.2f: those adjustments as a change to the cost `keyword` offers, for a
-- payment pricing it within a cost holding `beside` generic mana of its own.
-- Parun.Codec.CostModifier admits generic mana alone.
keywordCostChange :: (GameState.GameState -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)]) -> Maybe Keyword.Type.Keyword -> Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> KeywordCostChange.KeywordCostChange
keywordCostChange effects keyword beside pid oid gs = case Keyword.familyOf =<< keyword of
  Nothing -> KeywordCostChange.none
  Just family ->
    let adjustments = keywordCostAdjustmentsGiven effects family pid oid gs
        generic amounts = Foldable.sum (fmap CostAdjustments.Engine.genericIn amounts)
     in KeywordCostChange.MkKeywordCostChange
          { KeywordCostChange.more = generic (CostAdjustments.increases adjustments),
            KeywordCostChange.less = generic (fmap AppliedReduction.amount (CostAdjustments.reductions adjustments)),
            KeywordCostChange.beside = beside
          }

-- CR 601.2f, once for every subject (CR 602.2b): the adjustments the given
-- modifiers make, every one of them already known to reach the payment.
-- `counted` answers `perTarget`, the distinct announced targets matching, each
-- weighed by its own count (perTargetTimes), which repeats the change, and,
-- each weighed once, `whichTargets`: with `leastTargets` or more matching the
-- change applies, once however many do (Kopala, Warden of Waves' ruling). `each`
-- answers `perEach` (perEachCount), which repeats it again.
--
-- A repeated increase or reduction is its amount REPEATED rather than multiplied, as
-- Parun.Engine.Cost.selfReductions repeats Thrasta's, so a typed amount needs no
-- arithmetic; a repeated addition is its components repeated. Each reduction
-- keeps its OWN floor and colour confinement (Parun.Types.AppliedReduction),
-- which Parun.Engine.CostAdjustments.applyAdjustments applies as that reduction lands.
--
-- Additions are CONCATENATED rather than resolved between, because two effects
-- each adding a cost both add it, and each keeps its SCALE for
-- Parun.Engine.Cost.plusComponents to cash against the cost being adjusted.
modifierAdjustments :: [(RowSource.RowSource, CostModifier.CostModifier)] -> (RowSource.RowSource -> PerTarget.PerTarget -> Natural.Type.Natural) -> (RowSource.RowSource -> CountedAgainst.CountedAgainst -> Quantity.Type.Quantity -> Natural.Type.Natural) -> CostAdjustments.CostAdjustments
modifierAdjustments rows counted each =
  let aims source modifier = maybe True (\wanted -> counted source PerTarget.MkPerTarget {PerTarget.matching = wanted, PerTarget.each = Nothing} >= CostModifier.leastTargets modifier) (CostModifier.whichTargets modifier)
      applying' =
        fmap (\(source, modifier) -> (source, modifier, maybe 1 (counted source) (CostModifier.perTarget modifier) * maybe 1 (each source (CostModifier.countedAgainst modifier)) (CostModifier.perEach modifier))) (filter (uncurry aims) rows)
   in CostAdjustments.MkCostAdjustments
        { CostAdjustments.increases = do
            (_, modifier, times) <- applying'
            CostChange.Increase amount <- [CostModifier.change modifier]
            pure (ManaCost.MkManaCost (Foldable.concat (List.genericReplicate times (ManaCost.unwrap amount)))),
          CostAdjustments.reductions =
            do
              (_, modifier, times) <- applying'
              CostChange.Reduce reduction <- [CostModifier.change modifier]
              pure (reduction {AppliedReduction.amount = ManaCost.MkManaCost (Foldable.concat (List.genericReplicate times (ManaCost.unwrap (AppliedReduction.amount reduction))))}),
          -- A spell's own PRINTED additional costs are NOT among these: those are
          -- card text and arrive through Parun.Engine.Cost.plus at CR 601.2b. What
          -- is gathered here is CR 118.8's other half, a cost applied from
          -- another effect.
          -- An OPTIONAL addition is not owed, so it is not among them either:
          -- spellOptionalAdditions offers it at CR 601.2b.
          CostAdjustments.components =
            do
              (_, modifier, times) <- applying'
              CostChange.Add addition <- [CostModifier.change modifier]
              Monad.guard (Maybe.isNothing (CostAddition.optional addition))
              component <- Foldable.concat (List.genericReplicate times (CostAddition.components addition))
              pure (CostAddition.scale addition, component),
          -- Never repeated: Parun.Codec.CostModifier refuses a floor per
          -- target or per each.
          CostAdjustments.floors =
            do
              (_, modifier, _) <- applying'
              CostChange.AtLeast floor_ <- [CostModifier.change modifier]
              pure floor_,
          -- keywordCostChange's, which the two gathers holding a keyword's cost
          -- lay on.
          CostAdjustments.keywordCost = KeywordCostChange.none
        }

-- CR 613.11 / 601.2f: the ModifyCost rows that reach `pid` casting `oid` --
-- subject CostSubject.Spells and criterion matching the spell.
spellCostRows :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, CostModifier.CostModifier)]
spellCostRows pid oid gs =
  let reaches source modifier = case CostModifier.subject modifier of
        -- Then Shadow in the Warp's "first" or Uthros Psionicist's "second",
        -- asked with the same criterion.
        CostSubject.Spells ->
          matchesObjectFor pid source (CostModifier.matching modifier) oid gs
            && maybe True (nthCast pid source (CostModifier.matching modifier) (CostModifier.whichTargets modifier) oid gs) (CostModifier.onlyNth modifier)
        -- Oppressive Rays, turned away by the SUBJECT and not by its Filter
        -- -- the mirror of what keeps Thalia off an activation cost in
        -- activationCostAdjustmentsGiven below (#90).
        CostSubject.Activations _ -> False
        CostSubject.SpecialActions _ -> False
        -- Memory Crystal's and Catalyst Stone's, which reach the keyword's cost
        -- alone (keywordCostAdjustments, keywordCostChange).
        CostSubject.KeywordCosts _ -> False
   in do
        (source, PlayerEffect.ModifyCost modifier) <- applying pid gs
        Monad.guard (reaches source modifier)
        pure (source, modifier)

-- CR 601.2f: the criteria of the changes `effects` make to a spell's cost,
-- whether or not the spell meets them yet: its mana value may, once X is
-- announced (Parun.Engine.Cost.priceXs).
spellCostCriteria :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> [Filter.Type.Filter Keyword.Type.Keyword]
spellCostCriteria effects = do
  (_, PlayerEffect.ModifyCost modifier) <- effects
  Monad.guard (CostModifier.subject modifier == CostSubject.Spells)
  pure (CostModifier.matching modifier)

-- CR 118.8a / 601.2b: the optional additional costs effects offer `pid`
-- casting `oid`, one per row, each with the reduction paying it brings
-- (Defiler of Dreams), judged of the spell on the stack (Game.asSpell) as
-- spellCostAdjustments is: a fence, no such row asking who controls it.
-- Asked before CR 601.2c, so no target is read: a fence too,
-- Parun.Codec.CostModifier's additionCheck refusing an optional addition that
-- is per target or per each.
spellOptionalAdditions :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(CostAddition.CostAddition, AppliedReduction.AppliedReduction)]
spellOptionalAdditions pid oid gs =
  do
    (_, modifier) <- spellCostRows pid oid (Game.asSpell pid oid gs)
    CostChange.Add addition <- [CostModifier.change modifier]
    Just reduction <- [CostAddition.optional addition]
    pure (addition, reduction)

-- Whether a cost change applying to `pid` casting `oid` reads the spell's
-- targets (`whichTargets` or `perTarget`), so a gate standing before CR 601.2c
-- has to search the aimings (Parun.Engine.Cost.readsTargets). Judged of the
-- spell on the stack (Game.asSpell), as spellCostAdjustments is: a fence, no such
-- row in data/cards/ asking who controls the spell.
spellCostReadsTargets :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
spellCostReadsTargets pid oid gs =
  let onStack = Game.asSpell pid oid gs
      readsTargets (source, effect) = case effect of
        PlayerEffect.ModifyCost modifier ->
          CostModifier.subject modifier == CostSubject.Spells
            && (Maybe.isJust (CostModifier.whichTargets modifier) || Maybe.isJust (CostModifier.perTarget modifier))
            && matchesObjectFor pid source (CostModifier.matching modifier) oid onStack
        _ -> False
   in Foldable.any readsTargets (applying pid onStack)

-- CR 601.2c / 601.2f: how many times a per-target cost change applies -- the
-- DISTINCT objects and players among the announced `targets` that `wanted`
-- matches, against each one's own view with the effect's source framing it and
-- `targetPerspective`'s "you". Distinct, not per instance of the word: CR
-- 601.2c's "the chosen objects and/or players each become a target", and Hinata,
-- Dawn-Crowned's ruling counts a creature chosen for two words once. So
-- Filter.View's `targetCount`, which counts instances, is not this. Merging by
-- referent is a fence: the announcement's union already merges a recipient named
-- twice, and no test names one object under two of CR 115.4's tags.
perTargetCount :: Count.ViewOf -> Set.Set Recipient.Recipient -> PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> PerTarget.PerTarget -> Natural.Type.Natural
perTargetCount peers targets pid source gs perTarget =
  let referent r = (Recipient.objectOf r, Recipient.playerOf r)
      matching = Set.map referent (Set.filter (perTargetMatches peers pid source gs (PerTarget.matching perTarget)) targets)
   in Foldable.sum (fmap (perTargetTimes peers pid source gs perTarget . fst) (Set.toList matching))

-- CR 601.2f: how many times ONE matching target repeats a per-target change --
-- once, or its `each` read against that target with perEachCount's context
-- (Warrior's Blades' "for each +1/+1 counter on the creature it targets"). A
-- player target has no object to read, so a count gives it no times: a fence,
-- since no `each` in data/cards/ admits a player. `peers` is perTargetMatches'.
perTargetTimes :: Count.ViewOf -> PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> PerTarget.PerTarget -> Maybe ObjectId.ObjectId -> Natural.Type.Natural
perTargetTimes peers pid source gs perTarget target = case PerTarget.each perTarget of
  Nothing -> 1
  Just quantity ->
    let context = contextFor (Just (targetPerspective pid source gs)) source gs
     in maybe 0 Integer.toNaturalSaturating (target >>= \oid -> Quantity.evaluate peers context gs oid quantity)

-- CR 118.9: does a free-cast grant cover this card? Its filter is matched as
-- matchesObjectFor matches, `pid` its "you", with its `amount` framed in
-- (Omnipresence's "the number of creatures you control"), and its ordinal asked
-- of nthCast with the filter as criterion (Weftwalking's "the first spell"), as
-- flashFirst asks Radagast of Rhosgobel's.
--
-- CR 107.3c / 202.3e: a defined X (`variable`) is judged at the values it
-- can take, any one enough, as castPermissionsFrom judges it
-- (docs/decisions/whether-a-cast-permission-judges-a-defined-x-at-the-spells-mana-value.md);
-- an announced X is CR 107.3b's 0 under a free cast, the view as it stands.
-- The scenario spoils-of-war-under-fires-of-invention-is-judged-at-its-defined-x
-- and its -control prove it. Parun.Engine.Cast.grantAdmits re-asks it at the
-- X announced.
freeCastAdmits :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> RowSource.RowSource -> FreeCast.FreeCast -> ObjectId.ObjectId -> GameState.GameState -> Bool
freeCastAdmits variable pid source grant oid gs =
  let views = case variable of
        VariableChoice.Defined _ -> proposedViews (Projection.viewOfObject oid gs) (FreeCast.spells grant) oid variable gs
        VariableChoice.Announced -> [Projection.viewOfObject oid gs]
        VariableChoice.FixedAtZero -> [Projection.viewOfObject oid gs]
   in Foldable.any (\view -> Filter.matches (amountFramed (targetPerspective pid source gs) source (FreeCast.amount grant) oid gs (contextFor (Just pid) source gs)) view (FreeCast.spells grant)) views
        && maybe True (nthCast pid source (FreeCast.spells grant) Nothing oid gs) (FreeCast.onlyNth grant)

-- CR 118.9: the budget a cast paying `grant`'s cost spends -- Just Nothing for
-- an unlimited grant, Just its key while a use is left, and Nothing once it is
-- spent. Once each turn is TurnRegisters.freeCastsUsedThisTurn under the
-- granting object, unspentPermission's reading of the same PermissionLimit; a
-- once-per-effect one has no stored row to drop, so no use (Parun.EffectLintSpec's
-- OncePerEffect lint keeps a card from writing one).
freeCastBudget :: PlayerId.PlayerId -> RowSource.RowSource -> FreeCast.FreeCast -> GameState.GameState -> Maybe (Maybe (ObjectId.ObjectId, FreeCast.FreeCast))
freeCastBudget pid source grant gs =
  let spent sid = Set.member (Game.acquisitionOf sid gs, grant) (Map.findWithDefault Set.empty sid (Turn.keyedThisTurn Set.union TurnRegisters.freeCastsUsedThisTurn gs))
      budgeted usable = case RowSource.object source of
        Just sid | usable && not (spent sid) -> Just (Just (sid, grant))
        _ -> Nothing
   in case FreeCast.limit grant of
        PermissionLimit.Unlimited -> Just Nothing
        PermissionLimit.OnceEachTurn -> budgeted True
        PermissionLimit.OnceEachOfYourTurns -> budgeted (Turn.isActive gs pid)
        PermissionLimit.OncePerEffect -> Nothing

-- CR 118.9: record the budget a cast's chosen candidate spends
-- (CandidateCost.spends), cleared at the turn handoff
-- (Parun.Engine.Engine.closeTurn, which Warped Space's once-each-turn scenario
-- proves); spendCastPermission's per-turn arm.
spendFreeCast :: Maybe (ObjectId.ObjectId, FreeCast.FreeCast) -> GameState.GameState -> GameState.GameState
spendFreeCast spent gs = case spent of
  Nothing -> gs
  Just (sid, grant) ->
    gs
      { GameState.turn =
          (GameState.turn gs)
            { TurnRegisters.freeCastsUsedThisTurn = Map.insertWith Set.union sid (Set.singleton (Game.acquisitionOf sid gs, grant)) (TurnRegisters.freeCastsUsedThisTurn (GameState.turn gs))
            }
      }

-- CR 109.5: a row's `amount` evaluated into Filter.slotAmount for the
-- EnclosingAmount operand: read against the row's SOURCE with `you` as "you",
-- against the card where the row names no source. A grant's (FreeCast's and
-- CastFromZone's) reads with targetPerspective's "you", perEachCount's posture;
-- a cast ban's with the caster's (castBanContext).
amountFramed :: PlayerId.PlayerId -> RowSource.RowSource -> Maybe Quantity.Type.Quantity -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context -> Filter.Context
amountFramed you source amount oid gs context = case amount of
  Nothing -> context
  Just quantity ->
    let against = Maybe.fromMaybe oid (RowSource.object source)
        perspective = contextFor (Just you) source gs
     in context {Filter.slotAmount = const (Quantity.evaluate (Projection.fullView gs) perspective gs against quantity)}

-- CR 601.3a / 109.5: the Context a CantCastMatching row judges `oid` in, for
-- prohibitsCasting and prohibitsAtManaValue alike: the caster `pid` is "you",
-- of the Filter and of the `amount` beside it, so Lavinia, Azorius Renegade's
-- "the number of lands that player controls" counts the caster's lands.
-- The cast-prohibition scenarios naming Lavinia are the proof.
castBanContext :: PlayerId.PlayerId -> RowSource.RowSource -> Maybe Quantity.Type.Quantity -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context
castBanContext pid source amount oid gs = amountFramed pid source amount oid gs (contextFor (Just pid) source gs)

-- CR 601.2f: how many times a `perEach` cost change applies -- its Quantity read
-- as the total is determined. ChangeSource reads it against the row's SOURCE
-- (CR 113.7, Animar, Soul of Elements' "for each +1/+1 counter on Animar") with
-- `targetPerspective`'s "you" (Henzie "Toolbox" Torre's "you've cast your
-- commander"), against the object paying where the row names no source.
-- PaidFor reads it against the spell or activation source `oid`, with the
-- paying player `pid` as "you" (CR 109.5): Hum of the Radix's "for each artifact
-- its controller controls", which Parun.CostSpec proves on a board where the
-- two perspectives part. Still framed by the row's source, so its choices
-- reach the count (CR 607.2d): Seal of the Guildpact's "for each of the chosen
-- colors it is", which Parun.CostSpec proves. A negative or undeterminable
-- count applies the change no times, Cost.selfReductions' floor.
perEachCount :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> RowSource.RowSource -> CountedAgainst.CountedAgainst -> Quantity.Type.Quantity -> Natural.Type.Natural
perEachCount pid oid gs source countedAgainst quantity =
  let (context, against) = case countedAgainst of
        CountedAgainst.ChangeSource -> (contextFor (Just (targetPerspective pid source gs)) source gs, Maybe.fromMaybe oid (RowSource.object source))
        CountedAgainst.PaidFor -> (contextFor (Just pid) source gs, oid)
   in maybe 0 Integer.toNaturalSaturating (Quantity.evaluate (Projection.fullView gs) context gs against quantity)

-- Does one announced target count towards a per-target change? perTargetCount's
-- question of a single recipient. `peers` is the caller's one
-- Projection.fullView of `gs`, so asking many targets gathers once; bind the
-- partial application outside the loop to share the context too.
perTargetMatches :: Count.ViewOf -> PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Recipient.Recipient -> Bool
perTargetMatches peers pid source gs wanted =
  let context = contextFor (Just (targetPerspective pid source gs)) source gs
   in maybe False (\view -> Filter.matches context view wanted) . Count.viewOfRecipient peers gs

-- CR 109.5: the "you" a cost modifier's TARGET criteria are read with -- the
-- row's controller, which is Kopala, Warden of Waves' "a Merfolk
-- you control" under a row scoped to that controller's opponents. Not the
-- target's own controller, which would make Professor Hojo's "a creature you
-- control" true of every creature, and not the paying player, who is Kopala's
-- opponent. Parun.CostSpec's kopalaSpec on three seats proves it.
--
-- perEachCount reads a ChangeSource count with the same "you".
--
-- A source naming no controller (liveSource) falls back to its object's, then
-- to the paying player.
targetPerspective :: PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> PlayerId.PlayerId
targetPerspective pid source gs = Maybe.fromMaybe pid (Foldable.asum [RowSource.controller source, RowSource.object source >>= \oid -> Projection.controllerOf oid gs])

-- Every question a cost change in force for `pid` asks of ONE target, answered:
-- its `whichTargets` as 0 or 1 and its `perTarget` as the times the target
-- repeats the change, -1 where it does not match (modifierAdjustments'
-- `counted`). These are the only
-- reads the gathered adjustments make of CR 601.2c's targets, so two targets
-- answering alike are interchangeable to them (Parun.Engine.Cost.aimingSignature).
-- Asked of every such change in force rather than only those reaching the cost
-- at hand: an extra question only splits targets further, which stays exact.
--
-- `effects` are `applying pid gs` and `peers` Projection.fullView of `gs`, both
-- the caller's. Bind the partial application outside a loop over targets, or
-- each target frames every row again.
targetQuestions :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Count.ViewOf -> PlayerId.PlayerId -> GameState.GameState -> Recipient.Recipient -> [Integer]
targetQuestions effects peers pid gs =
  let ask (source, effect) = case effect of
        PlayerEffect.ModifyCost modifier ->
          let matches wanted =
                let meets = perTargetMatches peers pid source gs wanted
                 in case CostModifier.subject modifier of
                      CostSubject.Spells -> meets
                      -- An activation's criterion reads objects alone
                      -- (activationCostAdjustments).
                      CostSubject.Activations _ -> \r -> Maybe.isJust (Recipient.objectOf r) && meets r
                      -- Refused a target criterion (Parun.Codec.CostModifier).
                      CostSubject.SpecialActions _ -> const False
                      CostSubject.KeywordCosts _ -> const False
              weighed perTarget =
                let counted = matches (PerTarget.matching perTarget)
                    times = perTargetTimes peers pid source gs perTarget
                 in \r -> if counted r then toInteger (times (Recipient.objectOf r)) else -1
           in fmap (\wanted -> toInteger . fromEnum . matches wanted) (Maybe.maybeToList (CostModifier.whichTargets modifier)) <> fmap weighed (Maybe.maybeToList (CostModifier.perTarget modifier))
        _ -> []
      questions = Foldable.concatMap ask effects
   in \r -> fmap (\question -> question r) questions

-- Professor Hojo's "the FIRST activated ability you activate during your turn"
-- and Kíli the Resourceful's "the first equip ability you activate each turn":
-- in a turn the scope admits, are there exactly one fewer than the ordinal
-- activations by `pid` earlier this turn matching the criteria? Reduced or
-- not, and whether or not the effect asking existed yet (Tezzeret, Betrayer of
-- Flesh's ruling). Asked of TurnRegisters.activationsThisTurn's snapshots rather than the live board
-- (Count.pastView), with the criteria Parun.Types.CostModifier carries
-- (Count.activationMeets); `source` is the asking effect's own permanent, which
-- Filter.IsSource reads.
nthActivation :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ActivationCriteria.ActivationCriteria Keyword.Type.Keyword -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> GameState.GameState -> TurnOrdinal.TurnOrdinal -> Bool
nthActivation pid source criterion criteria aimedAt gs (TurnOrdinal.MkTurnOrdinal scope n) =
  let admits past =
        PastActivation.activator past == pid
          && Filter.matches (contextFor (Just (targetPerspective pid source gs)) source gs) (Count.pastView (PastActivation.source past)) criterion
          && Count.activationMeets criteria past
          && aimedAtSome pid source gs aimedAt (PastActivation.targets past)
   in Turn.turnScopeAdmits (Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) (contextFor (Just pid) source gs) gs) gs scope (TurnRegisters.activePlayer (GameState.turn gs)) pid
        && countIs n admits (Foldable.toList (Turn.activationsThisTurn gs))

-- Is this a reduction reaching only the nth activation of a turn (Tezzeret,
-- Betrayer of Flesh)?
reducesNthActivation :: PlayerEffect.PlayerEffect -> Bool
reducesNthActivation effect =
  let isActivations subject = case subject of
        CostSubject.Activations _ -> True
        CostSubject.Spells -> False
        CostSubject.SpecialActions _ -> False
        CostSubject.KeywordCosts _ -> False
      isReduction change = case change of
        CostChange.Reduce _ -> True
        CostChange.Increase _ -> False
        CostChange.Add _ -> False
        CostChange.AtLeast _ -> False
   in case effect of
        PlayerEffect.ModifyCost modifier -> Maybe.isJust (CostModifier.onlyNth modifier) && isActivations (CostModifier.subject modifier) && isReduction (CostModifier.change modifier)
        _ -> False

-- The rows of `effects`, and the ones only `srcId` itself has, making such a
-- change to what activating some mana ability of `srcId` costs (CR 601.2f,
-- 602.2b). Asked of the source alone, whatever else the row asks of the ability,
-- so it may name one that changes nothing.
manaActivationChangers :: (CostChange.CostChange -> Bool) -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [RowSource.RowSource]
manaActivationChangers wanted effects pid srcId gs = do
  (source, PlayerEffect.ModifyCost modifier) <- effects <> ownActivationRows pid srcId gs
  CostSubject.Activations criteria <- [CostModifier.subject modifier]
  Monad.guard (wanted (CostModifier.change modifier) && ActivationCriteria.whichKind criteria /= Just AbilityKind.NonManaAbility)
  Monad.guard (matchesObjectFrom source (CostModifier.matching modifier) srcId gs)
  pure source

-- Could activating an ability of `srcId` be the activation some reduction
-- among `effects` counts to its nth, and so not leave it for a mana ability
-- paying for it (CR 602.2b)? Asked of the source alone, whatever the reduction
-- asks of the ability, which only understates what a payment can make. One
-- counting targets counts no mana ability (CR 605.1a).
countsTowardNth :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> GameState.GameState -> ObjectId.ObjectId -> Bool
countsTowardNth effects gs srcId =
  let counts (source, effect) = case effect of
        PlayerEffect.ModifyCost modifier -> reducesNthActivation effect && Maybe.isNothing (CostModifier.whichTargets modifier) && matchesObjectFrom source (CostModifier.matching modifier) srcId gs
        _ -> False
   in Foldable.any counts effects

-- CR 601.2c, asked of an earlier activation's or cast's recorded targets: does
-- one match `aimedAt` (CostModifier.whichTargets), read from the perspective a
-- current target is (`targetPerspective`)? True where nothing is asked.
aimedAtSome :: PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> [ObjectSnapshot.ObjectSnapshot] -> Bool
aimedAtSome pid source gs aimedAt targets =
  let context = contextFor (Just (targetPerspective pid source gs)) source gs
   in maybe True (\f -> Foldable.any (\snapshot -> Filter.matches context (Count.pastView snapshot) f) targets) aimedAt

-- Whether the matching ones earlier this turn, plus the one being begun, are
-- the ordinal: one for "first", so none earlier. Zero matches nothing.
countIs :: Natural.Type.Natural -> (a -> Bool) -> [a] -> Bool
countIs n admits earlier = Natural.length (filter admits earlier) + 1 == n

-- Shadow in the Warp's "the FIRST creature spell you cast each turn" and Uthros
-- Psionicist's "the SECOND spell", nthActivation's twin over CR 601.2i's casts:
-- in a turn the scope admits, did `pid` cast exactly one fewer than the ordinal
-- spells matching `criterion`, and aimed at something `aimedAt` matches (Head of
-- the Class's "that targets a creature"), earlier this turn? Reduced or not,
-- and whether or not the effect asking existed yet (Shadow in the Warp's and
-- Uthros Psionicist's rulings).
-- Asked of the casts the log holds before `oid`'s own (Game.castsBefore), or of
-- all of them while `oid` is still being cast, since CR 601.2f runs before CR
-- 601.2i files it. Each past cast is matched as cast (Count.snapshotView), with
-- its caster as CR 109.5's "you".
nthCast :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> ObjectId.ObjectId -> GameState.GameState -> TurnOrdinal.TurnOrdinal -> Bool
nthCast pid source criterion aimedAt oid gs (TurnOrdinal.MkTurnOrdinal scope n) =
  let context = contextFor (Just pid) source gs
      earlier = Maybe.fromMaybe (Foldable.toList (Game.castsInLog (Turn.eventsThisTurn gs))) (Game.castsBefore oid gs)
   in Turn.turnScopeAdmits (Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) context gs) gs scope (TurnRegisters.activePlayer (GameState.turn gs)) pid
        && countIs n (\cast -> castMatching pid source criterion gs cast && aimedAtSome pid source gs aimedAt (SpellWasCast.targets cast)) earlier

-- CR 118.9 through CR 602.2b: the costs `pid` may pay RATHER THAN the stated
-- cost of an ability of `srcId` stamped `stamp` -- Kíli the Resourceful's {0}
-- for "the equip cost of the first equip ability you activate each turn", Heart
-- of Kiran's loyalty counter for its own crew cost. Offered at CR 601.2b by
-- Parun.Engine.Activatable.costsFor; CR 118.9d's increases and reductions then
-- apply to whichever is chosen. `effects` is `applying pid gs`, which an
-- enumeration takes once for every ability (#6483).
alternativeActivationCosts :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe Keyword.Type.Keyword -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
alternativeActivationCosts effects pid srcId stamp gs =
  let admitted (source, AlternativeKeywordCost.MkAlternativeKeywordCost granted criterion onlyFirst amount) =
        if maybe True (nthActivation pid source criterion ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Just granted, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Nothing, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False} Nothing gs . firstOf) onlyFirst
          then Just amount
          else Nothing
   in Maybe.mapMaybe admitted (alternativeKeywordRows effects pid srcId stamp gs)

-- CR 118.12 and Thick-Skinned Goblin's ruling: the costs `pid` may pay rather
-- than the cost a resolving ability that `stamp` TRIGGERED offers, its source
-- being `srcId` -- "you may pay {0} rather than pay the echo cost for
-- permanents you control" (CR 702.30a). Offered beside the stated cost by
-- Parun.Engine.Resolve.Common.gateOptionsFor.
--
-- Unprinted: an ordinal on such a row, which counts activations and so is never
-- offered here. Parun.CardSpec's "no card writes an ordinal alternative to a
-- triggered keyword's cost" keeps it out of card data.
alternativeTriggerCosts :: PlayerId.PlayerId -> ObjectId.ObjectId -> Keyword.Type.Keyword -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
alternativeTriggerCosts pid srcId stamp gs =
  fmap (AlternativeKeywordCost.cost . snd) (filter (Maybe.isNothing . AlternativeKeywordCost.onlyFirst . snd) (alternativeKeywordRows (applying pid gs) pid srcId (Just stamp) gs))

-- The AlternativeKeywordCost rows among `effects` reaching an ability of
-- `srcId` stamped `stamp`: the keyword designated, and the criterion matched
-- against `srcId` with CR 109.5's "you" the player `pid` the rows apply to, not
-- `srcId`'s controller: Thick-Skinned Goblin's "permanents you control" refuses
-- an echo whose permanent an opponent took in response (the scenario
-- thick-skinned-goblin-offers-no-zero-for-the-echo-of-a-permanent-an-opponent-took-in-response).
-- A `srcId` no longer on the battlefield matches no "permanent": see
-- docs/decisions/thick-skinned-goblin-and-an-echo-whose-permanent-is-gone.md.
alternativeKeywordRows :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe Keyword.Type.Keyword -> GameState.GameState -> [(RowSource.RowSource, AlternativeKeywordCost.AlternativeKeywordCost)]
alternativeKeywordRows effects pid srcId stamp gs =
  let reaching (source, effect) = case effect of
        PlayerEffect.AlternativeKeywordCost row
          | Foldable.any (Keyword.designates (AlternativeKeywordCost.grantedBy row)) stamp && matchesObjectFor pid source (AlternativeKeywordCost.criterion row) srcId gs -> Just (source, row)
        _ -> Nothing
   in Maybe.mapMaybe reaching effects

-- CR 613.11 / 601.2f through CR 602.2b: the cost increases, reductions and
-- additional components that apply to `pid` ACTIVATING an ability of `srcId`
-- -- `modifierAdjustments` over the rows whose subject is
-- CostSubject.Activations, the sibling of spellCostAdjustments above.
--
-- The criterion is matched against `srcId`, the ability's SOURCE PERMANENT
-- (Heartstone's "activated abilities of creatures"), projected rather than
-- printed (an animated Vehicle's abilities are a creature's). `facts` are the
-- facts about the ABILITY that Parun.Types.ActivationCriteria asks: its
-- rule-702 keyword (Fluctuator's "cycling abilities"), its name (Sanctum of
-- Tranquil Light's "this ability"), CR 605.1a's classification (Zirda's "that
-- aren't mana abilities"), CR 606.2's (Carth the Lion's "loyalty abilities")
-- and CR 107.5's tap symbol. The caller answers them, because only the
-- caller has the ability -- Parun.Engine.Cost.manaActivationAdjustmentsGiven is
-- the mana window and says so. Each is compared and never inspected further: a
-- rulebook citation or classification, never what the ability does.
--
-- `targets` arrives from a different MOMENT: CR 601.2c's announced targets,
-- which `whichTargets` and `perTarget` read (Dwarven Mauler, Kopala). A caller
-- that has not reached CR 601.2c hands the empty set -- see
-- Parun.Engine.Activate.activateAbility, which gathers once before the targets
-- exist and again after -- and a caller that has to MEASURE the cost before
-- that moment searches the aimings (Parun.Engine.Activatable.aimingSomewhere).
activationCostAdjustments :: Set.Set ObjectId.ObjectId -> AbilityFacts.AbilityFacts -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
activationCostAdjustments targets facts pid srcId gs = activationCostAdjustmentsGiven (applying pid gs) pid targets facts srcId gs

-- The same gather given the effect list the CALLER has already taken, which is
-- the half a per-permanent loop wants: `applying` is a walk of everything in
-- play asking each what player abilities it prints, and it does not depend on
-- which permanent's ability is being adjusted -- so a caller that asks this per
-- ROUTE of per PERMANENT takes an identical one every time (#1073's shape,
-- Parun.Engine.Cost.manaActivationsGiven the caller).
--
-- IT MUST BE `applying pid gs`'s OWN ANSWER for the same pid and the same
-- board. Nothing in the type says so, and the wrapper above is what a caller
-- with no list of its own uses. The per-object half it lacks,
-- ownActivationRows, is added here.
--
-- The rows arrive PAIRED WITH THEIR SOURCE and not stripped to bare effects,
-- because CR 303.4b's "enchanted" is a fact about the row's own permanent: the
-- criterion is matched through matchesObjectFrom, which needs it.
activationCostAdjustmentsGiven :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> Set.Set ObjectId.ObjectId -> AbilityFacts.AbilityFacts -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
activationCostAdjustmentsGiven effects pid targets facts srcId gs =
  let -- CR 601.2c's chosen targets: Dwarven Mauler's "equip abilities you
      -- activate THAT TARGET THIS CREATURE", Kopala's "that target a Merfolk you
      -- control". False on an empty set -- an ability that targets nothing is
      -- not an ability that targets this creature.
      --
      -- Asked against the TARGET's projection with the modifier's own permanent
      -- as Parun.Engine.Filter's source, which is what makes Filter.IsSource read
      -- "this creature" here, and with `targetPerspective`'s "you".
      matchingTargets source wanted = filter (perTargetMatches peers pid source gs wanted . Recipient.ToObject) (Set.toList targets)
      peers = Projection.fullView gs
      -- CR 602.1b: an instruction of the source's own ability misses one another
      -- object lent it, whatever name or keyword they share; the lent one's
      -- comes under the lender's name (Projection.lentCostRows). The scenario
      -- agatha-s-soul-cauldron-lends-a-drain-its-holder-s-own-drain-does-not-cheapen
      -- proves it.
      lentByAnother criteria =
        not (Foldable.any Binding.isAcquired (ActivationCriteria.whichAbility criteria))
          && Foldable.any (/= srcId) (Binding.acquiredSource =<< AbilityFacts.name facts)
      -- The source filter, then the facts about the ABILITY being activated
      -- that no source filter can answer (Filter.abilityMeets). Then Professor
      -- Hojo's "first", asked with the same criteria.
      reaches source modifier = case CostModifier.subject modifier of
        CostSubject.Activations criteria ->
          let criterion = CostModifier.matching modifier
           in matchesObjectFrom source criterion srcId gs
                && Filter.abilityMeets criteria facts
                && not (Filter.ofThisAbility criteria && lentByAnother criteria)
                && maybe True (nthActivation pid source criterion criteria (CostModifier.whichTargets modifier) gs) (CostModifier.onlyNth modifier)
        -- Thalia and Sapphire Medallion, turned away by the SUBJECT and not by
        -- their Filters, which is what keeps a noncreature permanent's activated
        -- ability untaxed (#90).
        CostSubject.Spells -> False
        CostSubject.SpecialActions _ -> False
        CostSubject.KeywordCosts _ -> False
      gathered =
        modifierAdjustments
          ( do
              (source, PlayerEffect.ModifyCost modifier) <- effects <> ownActivationRows pid srcId gs
              Monad.guard (reaches source modifier)
              pure (source, modifier)
          )
          (\source perTarget -> Foldable.sum (fmap (perTargetTimes peers pid source gs perTarget . Just) (matchingTargets source (PerTarget.matching perTarget))))
          (perEachCount pid srcId gs)
      -- CR 702.193a/b: power-up's own reduction by "this permanent's mana cost",
      -- the rule's and not an effect's, so it is asked of the ability's stamp
      -- rather than gathered off a row. Read off the projection, so a copy
      -- reduces by the mana cost it copied (CR 707.2); CR 107.3g's {X} is 0.
      -- data/scenarios/activate/cr-702-193a-whole-card-hulk-powers-up-once-for-3-and-is-refused-the-second-time.json proves it.
      ruleReduction
        | Foldable.any Keyword.reducesByManaCostOnEntry (AbilityFacts.keyword facts) && matchesObjectFrom (liveSource (Just srcId)) (Filter.Type.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Battlefield, EnteredZone.from = Set.empty, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}) srcId gs =
            fmap (\manaCost -> AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost (filter (/= ManaSymbol.Variable) (ManaCost.unwrap manaCost))) 0 Nothing) (Maybe.maybeToList (PC.manaCost (Projection.project srcId gs)))
        | otherwise = []
   in gathered
        { CostAdjustments.reductions = ruleReduction <> CostAdjustments.reductions gathered,
          -- Auriok Steelshaper's equip costs. The cost adjusted is the one paid
          -- alone, an alternative one (Kíli the Resourceful's {0}) included.
          CostAdjustments.keywordCost = keywordCostChange (const effects) (AbilityFacts.keyword facts) 0 pid srcId gs
        }

-- CR 601.3b: may `pid` begin to cast `oid` as though it had flash (Vedalken
-- Orrery)? By CR 702.8a that means "any time you could cast an instant", which CR
-- 117.1a's first sentence makes "any time they have priority" -- so a True here
-- is the whole of the widening, and Parun.Engine.Cast.timingOk needs no second
-- window to compare against.
--
-- The typed question Cast.timingOk asks BESIDE Cast.instantSpeed rather than
-- inside it, and that is the point of the constructor. Flash is a permission a
-- CARD carries about casting ITSELF, so folding this into instantSpeed -- let
-- alone into the CR 307.1 window under it (Turn.sorcerySpeedWindow) -- would make
-- an equip ability on the same board instant-speed, which CR 307.5 does not say.
-- Parun.PlayerEffectSpec's Vedalken Orrery group proves both halves on one board:
-- the creature spell is castable on the opponent's turn, and the Equipment's CR
-- 307.5 equip ability is still not offered.
--
-- A DISJUNCTION, and for the opposite of CR 101.2's reason: this is a permission,
-- and two permissions naming different spells are not in conflict, so one
-- applicable effect is enough and no list of them can outvote another. CR
-- 613.11's timestamp order has nothing to order here.
--
-- matchesObject is called only from inside the arm that already matched, so a
-- board with no such effect on it runs no projections at all -- the posture
-- costAdjustments takes above.
--
-- CR 601.3b's SECOND SENTENCE rides the same arm, in choiceCouldApply below: the
-- criterion is asked of the spell as it stands AND of what a choice still to be
-- made during the proposal could make of it.
--
-- Takes the OBJECT and not the half being proposed, and reaches the half through
-- the STATE instead: Parun.Engine.Cast.castable asks this of an
-- asProposed-stamped state, so Projection.viewOfObject shows the chosen half
-- rather than CR 709.4's combined view. The posture spellCostAdjustments takes,
-- through the same matchesObject. `effects` is `pid`'s `applying` list on `gs`.
mayCastAsThoughItHadFlash :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayCastAsThoughItHadFlash effects pid oid gs = Foldable.any (grantReaches castFlashGrant pid oid gs) effects

-- CR 601.1a / 601.3b: may `pid` PLAY `oid` as though it had flash -- the
-- widened window Parun.Engine.Action.landTimingOk reads beside
-- Cast.flashOn for CR 116.2a's land-play window, exactly as
-- mayCastAsThoughItHadFlash above is what Cast.timingOk reads beside
-- Cast.instantSpeed for a cast.
--
-- Reads ONLY MayPlayAsThoughItHadFlash, and not CastAsThoughItHadFlash beside
-- it: CR 601.3b's own rule is about beginning to CAST (Vedalken Orrery), and a
-- land is never cast (CR 305.1), so a cast-scoped grant moves no land-play
-- window. mayCastAsThoughItHadFlash above is the one place a play-scoped grant
-- widens a CAST; this is the one place it widens a land PLAY, and neither
-- folds into the other. `effects` is `pid`'s `applying` list on `gs`.
mayPlayAsThoughItHadFlash :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayPlayAsThoughItHadFlash effects pid oid gs = Foldable.any (grantReaches landPlayFlashGrant pid oid gs) effects

-- CR 116.2h / 702.143a: may `pid` foretell on any player's turn (Cosmos
-- Charger), past the rule's "during their turn"?
mayForetellDuringAnyTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
mayForetellDuringAnyTurn pid gs = Foldable.any ((== PlayerEffect.MayForetellDuringAnyTurn) . snd) (applying pid gs)

-- CR 305.1 / 707.2: the play-as-copy permissions (Dakkon Blackblade Avatar)
-- under which `pid` may play `oid` from their own hand, the card matched as
-- the hand shows it from each permission's source, which is named with it.
-- Unprinted: a stored row of one, with no object to name; none is offered.
-- `effects` is `pid`'s `applying` list on `gs`.
playAsCopyPermissions :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(ObjectId.ObjectId, PlayAsCopy.PlayAsCopy)]
playAsCopyPermissions effects pid oid gs
  | Foldable.notElem oid (Game.zoneMembers Zone.Hand pid gs) = []
  | otherwise = do
      (source, PlayerEffect.PlayAsCopy permission) <- effects
      Monad.guard (matchesObjectFrom source (PlayAsCopy.cards permission) oid gs)
      Just src <- [RowSource.object source]
      pure (src, permission)

-- CR 602.5: the clauses of its rider that grants let `pid` activate an ability
-- under this rule-702 keyword of `srcId` past -- Leonin Shikari's "equip
-- abilities" any time they could cast an instant, Birgi's boast twice, Wonder
-- Man's power-up an additional time, Elvish Refueler's exhaust as though it
-- hadn't been. The keyword is compared against
-- Parun.Types.ActivatedAbility.keyword, as prohibitsActivating above is, so
-- reconfigure -- no equip ability, per Forge Anew's ruling -- is not reached.
-- The criterion is asked of the permanent from the effect's source, as
-- loyaltyGrants' is.
keywordRiderGrants :: Maybe Keyword.Type.Keyword -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [RiderClause.RiderClause]
keywordRiderGrants stamp pid srcId gs = keywordRiderGrantsGiven (applying pid gs) stamp srcId gs

-- The same grants given `applying pid gs`'s own answer, which CR 605.3a's mana
-- window (Parun.Engine.Cost.manaActivationsOn) has already gathered.
keywordRiderGrantsGiven :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> [RiderClause.RiderClause]
keywordRiderGrantsGiven effects stamp srcId gs =
  do
    (source, PlayerEffect.KeywordRiderGrant grant) <- effects
    Monad.guard (Foldable.any (Keyword.designates (KeywordRiderGrant.abilities grant)) stamp)
    Monad.guard (matchesObjectFrom source (KeywordRiderGrant.permanents grant) srcId gs)
    pure (KeywordRiderGrant.relaxes grant)

-- CR 606.3: the clauses of the rule that grants let `pid` relax for the
-- loyalty abilities of `srcId`, one per grant -- The Wandering Emperor's window,
-- each The Chain Veil resolution a row of its own. The criterion is asked of the
-- permanent, from the effect's source, so `IsSource` is "her loyalty
-- abilities". Each comes with the row it is from and the one ability it covers,
-- if it names one, as the ability that made the row means the name
-- (Binding.nameAsRead).
loyaltyGrants :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, Maybe AbilityName.AbilityName, LoyaltyClause.LoyaltyClause)]
loyaltyGrants pid srcId gs =
  do
    (source, PlayerEffect.LoyaltyGrant grant) <- applying pid gs
    Monad.guard (matchesObjectFrom source (LoyaltyGrant.permanents grant) srcId gs)
    pure (source, fmap (Binding.nameAsRead (RowSource.ability source)) (LoyaltyGrant.ability grant), LoyaltyGrant.relaxes grant)

-- CR 116.2c: the life the player may pay for mana now, each beside an object the effect
-- came from, one per distinct price and mana: two Channels offer one action, since
-- taking it through either leaves the same board. The object is only ever
-- ManaAdded.source, read by AbilityAddsMana's filter, and every producer is a
-- sorcery named Channel, so no such filter tells the two apart.
-- `effects` is the player's `applying` list.
lifeForMana :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> [(ObjectId.ObjectId, Natural.Type.Natural, ManaType.ManaType)]
lifeForMana effects =
  ListUtils.nubOrdOn
    (\(_, life, mana) -> (life, mana))
    ( do
        (source, PlayerEffect.MayPayLifeForMana life mana) <- effects
        oid <- Maybe.maybeToList (RowSource.object source)
        pure (oid, life, mana)
    )

-- CR 107.4f / 119.4: the colors whose mana symbols in a cost the player may pay
-- 2 life for rather than that mana (K'rrik, Son of Yawgmoth). `effects` is the
-- player's `applying` list.
lifeForSymbols :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Set.Set Color.Color
lifeForSymbols effects = Set.fromList $ do
  (_, PlayerEffect.MayPayLifeForSymbol color) <- effects
  pure color

-- CR 119.4b: `lifeForSymbols`' answer toward one payment, none where an effect
-- says `pid` can't pay life for it.
lifeForSymbolsOf :: Set.Set Color.Color -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> GameState.GameState -> Set.Set Color.Color
lifeForSymbolsOf colors subject pid gs =
  if Set.null colors || prohibitsPayingLife subject pid gs then Set.empty else colors

-- CR 602.2's exception granted by an effect rather than printed on the object
-- (Piracy): the CR 106.6 restriction of each grant letting `pid` tap `oid` for
-- mana though they don't control it, empty where none reaches it. `effects` is
-- the player's `applying` list on `gs`. Partially applied, so a sweep over
-- every permanent shares one filter of it.
tapForManaGrants :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> GameState.GameState -> ObjectId.ObjectId -> [Maybe ManaRestriction.ManaRestriction]
tapForManaGrants effects gs =
  let grants = do
        (source, PlayerEffect.MayTapForMana grant) <- effects
        pure (source, grant)
   in \oid -> fmap (\(_, grant) -> TapForMana.restriction grant) (filter (\(source, grant) -> matchesObjectFrom source (TapForMana.permanents grant) oid gs) grants)

-- One row of `applying`, asked whether the grant `grantOf` reads off it reaches
-- `oid`: CR 601.3b's first sentence through matchesObjectFor, and its second --
-- what a choice still to be made during the proposal could make of the card --
-- through choiceCouldApply. Then Radagast of Rhosgobel's "first" (flashFirst).
grantReaches :: (PlayerEffect.PlayerEffect -> Maybe FlashGrant) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> (RowSource.RowSource, PlayerEffect.PlayerEffect) -> Bool
grantReaches grantOf pid oid gs (source, effect) =
  maybe False (\(criterion, first) -> (matchesObjectFor pid source criterion oid gs || choiceCouldApply pid source criterion oid gs) && flashFirst pid source criterion oid gs first) (grantOf effect)

-- A grant on the "as though it had flash" axis: the criterion the spell or card
-- must meet, and PlayerEffect.CastAsThoughItHadFlash's scope, Nothing for every
-- matching one.
type FlashGrant = (Filter.Type.Filter Keyword.Type.Keyword, Maybe TurnScope.TurnScope)

-- Radagast of Rhosgobel's "the first creature spell you cast each turn": nthCast
-- asked with the grant's own criterion, as spellCostAdjustments asks Shadow in the
-- Warp's, so the two halves of Radagast's sentence read one tally. True without a
-- scope.
flashFirst :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Maybe TurnScope.TurnScope -> Bool
flashFirst pid source criterion oid gs = maybe True (nthCast pid source criterion Nothing oid gs . firstOf)

-- A scope's "first" as an ordinal, for the limits that print no other.
firstOf :: TurnScope.TurnScope -> TurnOrdinal.TurnOrdinal
firstOf scope = TurnOrdinal.MkTurnOrdinal {TurnOrdinal.scope = scope, TurnOrdinal.ordinal = 1}

-- CR 601.1a / 601.3b: the criterion a grant on the "as though it had flash"
-- axis applies to a LAND PLAY, or Nothing. Only the play-scoped grant (Scout's
-- Warning) reaches a land: CR 601.3b's own rule is about beginning to CAST
-- (Vedalken Orrery), and a land is never cast (CR 305.1). Exhaustive, so a new
-- PlayerEffect is named here by -Werror; castFlashGrant below leans on that.
landPlayFlashGrant :: PlayerEffect.PlayerEffect -> Maybe FlashGrant
landPlayFlashGrant effect = case effect of
  PlayerEffect.MayPlayAsThoughItHadFlash criterion -> Just (criterion, Nothing)
  PlayerEffect.KeywordRiderGrant _ -> Nothing
  PlayerEffect.LoyaltyGrant _ -> Nothing
  PlayerEffect.MayTapForMana _ -> Nothing
  PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
  PlayerEffect.CantCastSpells -> Nothing
  PlayerEffect.CantActivateAbilities {} -> Nothing
  PlayerEffect.CantCastMoreThan {} -> Nothing
  PlayerEffect.ModifyCost {} -> Nothing
  PlayerEffect.AlternativeKeywordCost {} -> Nothing
  PlayerEffect.PlayAdditionalLands _ -> Nothing
  PlayerEffect.NoMaximumHandSize -> Nothing
  PlayerEffect.SetMaximumHandSize _ -> Nothing
  PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
  PlayerEffect.IncreaseDevotion _ -> Nothing
  PlayerEffect.ReduceMaximumHandSize _ -> Nothing
  PlayerEffect.DontLoseUnspentMana {} -> Nothing
  PlayerEffect.LoseLifeForUnspentMana -> Nothing
  PlayerEffect.MayPayLifeForMana {} -> Nothing
  PlayerEffect.MayPayLifeForSymbol _ -> Nothing
  PlayerEffect.SpendManaAsThough _ -> Nothing
  PlayerEffect.CantBeTargetedBy {} -> Nothing
  PlayerEffect.CantBeCountered _ -> Nothing
  PlayerEffect.SpellsYouCast _ _ -> Nothing
  PlayerEffect.AdaptIgnoringCounters _ -> Nothing
  PlayerEffect.RestrictTargeting _ -> Nothing
  PlayerEffect.TargetPastHexproof _ -> Nothing
  PlayerEffect.DamageCantBePrevented _ -> Nothing
  PlayerEffect.DamageCantBeRedirected _ -> Nothing
  PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
  PlayerEffect.CantSearchLibraries _ -> Nothing
  PlayerEffect.SearchesTopOfLibraries _ -> Nothing
  PlayerEffect.HasProtectionFrom _ -> Nothing
  PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
  PlayerEffect.CantSetSchemesInMotion -> Nothing
  PlayerEffect.PhasesReversed -> Nothing
  PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
  PlayerEffect.DrawsFromBottom -> Nothing
  PlayerEffect.TurnOrderReversed -> Nothing
  PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
  PlayerEffect.EntriesTrigger _ -> Nothing
  PlayerEffect.BearersTrigger _ -> Nothing
  PlayerEffect.ControlledWhileSearching -> Nothing
  PlayerEffect.BlocksFromPiles -> Nothing
  PlayerEffect.YouChoose _ _ -> Nothing
  PlayerEffect.ExilesFoundWhileSearching -> Nothing
  PlayerEffect.CantAttackWithCreatures _ -> Nothing
  PlayerEffect.CostToAttack _ -> Nothing
  PlayerEffect.CostToBlock _ -> Nothing
  PlayerEffect.CantCastMatching {} -> Nothing
  PlayerEffect.PutTappedAsYouCascade _ -> Nothing
  PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
  PlayerEffect.MayForetellDuringAnyTurn -> Nothing
  PlayerEffect.CantPlayLands _ -> Nothing
  PlayerEffect.PlayAsCopy _ -> Nothing
  PlayerEffect.CastFrom _ -> Nothing
  PlayerEffect.PlayLandsFrom _ -> Nothing
  PlayerEffect.PlotFrom _ -> Nothing
  PlayerEffect.PayRatherThanManaCost _ -> Nothing
  PlayerEffect.CantGetCounters _ -> Nothing
  PlayerEffect.StateCoinFlip _ -> Nothing
  PlayerEffect.ModifyDieRoll _ -> Nothing
  PlayerEffect.AdditionalVotes _ -> Nothing
  PlayerEffect.AdditionalSurveilCards _ -> Nothing
  PlayerEffect.Cant _ -> Nothing
  PlayerEffect.RevealsDraw _ -> Nothing
  PlayerEffect.Precluded _ -> Nothing
  PlayerEffect.Shows _ -> Nothing

-- The same axis for a CAST: the cast-scoped grant, and -- CR 601.1a, casting
-- being one way to play a card -- every grant landPlayFlashGrant admits. The
-- fallthrough is to that EXHAUSTIVE function, so a new constructor still owes an
-- arm.
castFlashGrant :: PlayerEffect.PlayerEffect -> Maybe FlashGrant
castFlashGrant effect = case effect of
  PlayerEffect.CastAsThoughItHadFlash criterion first -> Just (criterion, first)
  _ -> landPlayFlashGrant effect

-- CR 601.3b's LOOKAHEAD, asked of a permission that does NOT name the spell as it
-- stands: could a choice still to be made during this spell's proposal cause the
-- criterion to start naming it? A True here is the rule's "that player may begin
-- to cast that spell as though it had flash", so mayCastAsThoughItHadFlash above
-- takes it as a disjunct. CR 601.3a's twin, choiceCouldEscape above, is the same
-- question asked of a prohibition and answered in the other direction.
--
-- THREE choices can do it in parun. Bestow is one: CR 702.103b makes a
-- spell cast bestowed an Aura enchantment with enchant creature, which is a card
-- type and a subtype a criterion can read, and rule 601.3b's own example is that
-- card in that hand. announcedReadings stamps it onto a state that is only
-- read, since the player has not chosen anything yet.
--
-- X is the other, CR 202.3e's: the card in hand counts X as zero, so a
-- permission naming a mana value it lacks may still name the spell, sampled as
-- choiceCouldEscape samples it. Parun.CastPermissionSpec's "CR 601.3b Untimely
-- Aluren lets Protean Hydra begin on the opponent's turn" is the proof;
-- Cast.flashRefusedAt judges the X announced.
--
-- Prototype is the third: CR 719.3a/b and 601.3e judge a prototyped spell by its
-- inset cost, and so its colour and mana value. The hypothetical stamps
-- Object.prototyped onto a state that is only read, which is how
-- Projection.View.withPrototype is asked, and only for a card whose projected
-- keywords offer rule 702.160a's choice: Filter.IsPrototyped
-- reads the stamp itself, so ungated it would name any card. Parun.CastPermissionSpec's "CR 601.3b / 719.3b Yeva lets Rust
-- Goliath begin prototyped on the opponent's turn" is the proof.
--
-- A HYPOTHETICAL here where CR 601.3a's prohibition side takes the stamp instead,
-- and the difference is which question the caller is asking. Parun.Engine.Cast
-- offers one action per (half, facing) pair and asks THIS gate once for it, since
-- rule 601.3b's permission is about when the proposal may begin rather than about
-- any one candidate; the prohibition is asked per candidate, so it can afford to
-- name the board each announcement would produce.
--
-- Morph reaches this and needs none of it: CR 708.4 makes a face-down cast a
-- proposal of its own, so Cast.castableSpells offers it as a separate action and
-- Cast.asProposed has already stamped the facing by the time this is asked. The
-- face-down spell's own characteristics are what the criterion above matches,
-- which is why the choice space this searches holds only the choices made DURING
-- one proposal.
--
-- Asks only whether the choice EXISTS, not whether its cost is payable, which is
-- choiceCouldEscape's posture toward X: the rule lets the player BEGIN.
-- Cast.castable's own affordability conjunct is what refuses a card no cost of
-- which can be paid, and Cast.windowedCandidates withholds a cost whose own
-- choice leaves the permission not naming the spell (flashNamesCandidate).
--
-- Read off the PROJECTION's keywords, which is where Cost.costsFor reads the same
-- ability from and for its CR 613.1 reason: a bestow granted where the card lies
-- offers rule 702.103a's choice as much as a printed one does.
choiceCouldApply :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Bool
choiceCouldApply pid src criterion oid gs =
  xCouldApply pid src criterion oid VariableChoice.Announced gs
    || Foldable.any (matchesObjectFor pid src criterion oid) (announcedReadings (Projection.project oid gs) oid gs)

-- CR 601.3e: the boards a cast of `oid` is judged on where announcing it gives
-- the spell other characteristics than the card's: bestowed (CR 702.103d) and
-- prototyped (CR 719.3a), each only where its projection has the keyword. A
-- lookahead's boards, for choiceCouldApply above, couldCastFrom below and
-- Parun.Engine.Cast.cardGatesOk: Parun.Engine.Cast.proposedFor writes the same
-- stamps for the candidate that makes the choice. The scenarios
-- danitha-new-benalia-s-light-casts-a-hopeful-eidolon-bestowed-from-the-graveyard
-- and madame-web-casts-a-hopeful-eidolon-bestowed-from-the-top-of-the-library
-- prove the bestowed one. `here` is the card's Projection.project on `gs`.
announcedReadings :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [GameState.GameState]
announcedReadings here oid gs =
  (Monad.guard (not (Foldable.null (Keyword.bestowCosts (Map.keysSet (PC.keywords here))))) *> [Game.stampBestowed oid gs])
    <> prototypedReading here oid gs

-- CR 601.3e / 719.3a: the board a cast of `oid` as a prototyped spell is judged
-- on, where its projection has prototype (CR 702.160a); none otherwise. `here`
-- is the card's Projection.project on `gs`.
prototypedReading :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [GameState.GameState]
prototypedReading here oid gs =
  Monad.guard (not (Foldable.null (Keyword.prototypes (Map.keysSet (PC.keywords here))))) *> [Projection.stampPrototyped oid gs]

-- choiceCouldApply's X half: does `criterion` name `oid` in some view its
-- proposal can leave (proposedViews; CR 107.3b fixes X at 0 under FixedAtZero)?
xCouldApply :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> Bool
xCouldApply pid src criterion oid variable gs = Foldable.any (\view -> Filter.matches (contextFor (Just pid) src gs) view criterion) (proposedViews (Projection.viewOfObject oid gs) criterion oid variable gs)

-- CR 601.3b asked of ONE candidate, on the board its own choice produces
-- (Cast.proposedFor): does a cast-scoped flash grant name the spell that
-- candidate makes, searching only its X (proposedViews)? The choice the
-- candidate stands for has been made, so bestow is not searched again.
-- Parun.Engine.Cast.windowedCandidates is the caller.
flashNamesCandidate :: PlayerId.PlayerId -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> Bool
flashNamesCandidate pid oid variable gs =
  let names (source, effect) = maybe False (\(criterion, first) -> xCouldApply pid source criterion oid variable gs && flashFirst pid source criterion oid gs first) (castFlashGrant effect)
   in Foldable.any names (applying pid gs)

-- CR 601.2e / 601.3b: does a grant on castFlashGrant's axis applying to `pid`
-- name `oid` at `manaValue`? mayCastAsThoughItHadFlash with the mana value
-- replaced and no lookahead, since the choices it searched have been made.
-- Parun.Engine.Cast.flashRefusedAt is the one caller.
mayCastAsThoughItHadFlashAt :: PlayerId.PlayerId -> ObjectId.ObjectId -> Integer -> GameState.GameState -> Bool
mayCastAsThoughItHadFlashAt pid oid manaValue gs =
  let view = (Projection.viewOfObject oid gs) {Filter.manaValue = Just manaValue}
      admits (source, effect) = maybe False (\(criterion, first) -> Filter.matches (contextFor (Just pid) source gs) view criterion && flashFirst pid source criterion oid gs first) (castFlashGrant effect)
   in Foldable.any admits (applying pid gs)

-- CR 400.1: whose copies of a zone a reference inside a permission applying to
-- `pid` names. The perspective is the AFFECTED player and not the row's
-- controller, which is what makes PlayerRef.Relative You read as "your graveyard"
-- for whoever the permission reached: Yawgmoth's Will affects its controller
-- alone, and a grant to the whole table would mean each player's own pile.
--
-- Parun.Engine.Players.named's reading over no bindings, judged from the
-- permitted player over every player still in the game. The slot-reading arms name nobody, their bindings being gone by the time a
-- stored row is read (Parun.Engine.Resolve bakes them while they are still
-- there), and so do the excluding arms -- a permission is the direction where
-- widening on an unanswerable reference reads WEAKER than printed. Candidate
-- names nobody, no fold running here. A permission naming nobody opens
-- nothing.
zoneOwners :: PlayerId.PlayerId -> PlayerRef.PlayerRef -> GameState.GameState -> [PlayerId.PlayerId]
zoneOwners pid ref gs =
  Maybe.fromMaybe [] $
    Players.named
      Players.MkReads
        { Players.perspective = Just pid,
          Players.bound = False,
          Players.slotPlayers = const Nothing,
          Players.slotObject = const Nothing,
          Players.slotObjects = const Nothing,
          Players.controllerOf = \x -> Projection.controllerOf x gs,
          Players.ownerOf = fmap Object.owner . (\x -> Game.lookupObject x gs),
          Players.viewOf = \x -> Just (Projection.viewOfObject x gs),
          Players.acquisitionOf = \x -> Game.acquisitionOf x gs,
          Players.roster = Game.stillPlaying gs,
          Players.reaches = const True,
          Players.sourceObject = Nothing
        }
      gs
      ref

-- Does this permission's zone reference name the zone `oid` lies in, and the
-- player whose copy of it that is?
--
-- CR 400.1 gives each player their own copy of such a zone and CR 400.3 keeps a
-- card in its owner's, so the object's owner is the seat
-- compared -- and the comparison is this function's rather than
-- Parun.Engine.Cast.zoneCandidates', which offers every player's copy; see #2169.
--
-- A graveyard reference naming `pid`'s own also opens a card inGraveyardAsYours
-- counts as there (CR 609.4a): Yawgmoth's Will beside Shaman's Trance. Trance
-- opens every such card itself, so only a budget, cost or rider on the other row
-- tells the two apart: the scenario
-- maestros-ascendancy-leaves-an-opponent-s-card-cast-under-trance-in-its-graveyard
-- casts under Maestros Ascendancy's.
opensZoneOf :: PlayerId.PlayerId -> Zone.Zone -> ObjectId.ObjectId -> InZone.InZone -> GameState.GameState -> Bool
opensZoneOf pid zone oid inZone gs =
  ownedZoneOpens pid zone oid inZone gs
    || ( zone == Zone.Graveyard
           && InZone.zone inZone == zone
           && Foldable.elem pid (zoneOwners pid (InZone.player inZone) gs)
           && inGraveyardAsYours pid oid gs
       )

-- opensZoneOf without CR 609.4a's widening: the owner alone is compared.
ownedZoneOpens :: PlayerId.PlayerId -> Zone.Zone -> ObjectId.ObjectId -> InZone.InZone -> GameState.GameState -> Bool
ownedZoneOpens pid zone oid inZone gs =
  InZone.zone inZone == zone
    && maybe False (\obj -> Foldable.elem (Object.owner obj) (zoneOwners pid (InZone.player inZone) gs)) (Game.lookupObject oid gs)

-- CR 609.4 / 609.4a: is `oid`, a card in a graveyard, in `pid`'s graveyard for
-- `pid` playing or casting it? In its owner's always, and in `pid`'s too where a
-- CastFrom row applying to `pid` opens its graveyard "as though those cards were
-- in your graveyard" and covers it (Shaman's Trance), so a permission reading
-- "your graveyard" -- flashback's (CR 702.34a), Yawgmoth's Will's -- reaches it.
-- Read for the play or cast alone (CR 609.4): an ability activated from a
-- graveyard, or a count of "your graveyard", still asks the owner.
-- data/scenarios/cast-permission/shamans-trance-casts-an-opponent-s-flashback-card-for-its-flashback-cost.json
-- proves it.
inGraveyardAsYours :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
inGraveyardAsYours pid oid gs =
  let covers (source, effect) = case castFromGrantOf effect of
        Nothing -> False
        Just grant ->
          CastFromZone.asThoughYours grant
            && Foldable.any (\inZone -> ownedZoneOpens pid Zone.Graveyard oid inZone gs) (CastFromZone.from grant)
            && Filter.matches (permissionContext pid source grant oid gs) (Projection.viewOfObject oid gs) (CastFromZone.matching grant)
   in case Game.lookupObject oid gs of
        Nothing -> False
        Just obj ->
          Object.zone obj == Zone.Graveyard
            && (Object.owner obj == pid || Foldable.any covers (applying pid gs))

-- CR 601.3: may `pid` cast `oid` from this zone because an EFFECT says so?
--
-- The typed question Parun.Engine.Cast.permittedFrom asks beside the
-- object-scoped Parun.Types.CastingPermission.CastFrom it already read,
-- so that module never sees a PlayerEffect constructor and neither permission is
-- expressed in terms of the other. One card carrying flashback and one player
-- holding Yawgmoth's Will's grant are two rules (CR 702.34a, CR 601.3) reaching
-- the same gate.
--
-- Asks WHOSE copy, which the candidate list used to answer: zoneCandidates offers
-- every player's hand and graveyard so that a permission can name somebody else's
-- (Sen Triplets), and the owner conjunct moved here with it; see #2169. Yawgmoth's
-- Will writes PlayerRef.Relative You and reaches no other graveyard for it, but
-- for one opensZoneOf's CR 609.4a widening counts as `pid`'s.
--
-- Says nothing about the TOP of a library, which stays Parun.Engine.Cast.pileCandidates'
-- half of the question: that hands this the top card alone, so a permission worded
-- "from the top of your library" (Garruk's Horde) comes out of the two together. The
-- object-scoped Parun.Types.CastingPermission.CastFromLibraryWhileSearching is
-- emphatically NOT read here -- Panglacial Wurm's permission is scoped to a
-- search in progress (Parun.Engine.Cast.castableWhileSearching), and reading it
-- here would let it be cast off the top at any time.
--
-- A DISJUNCTION, for the reason Parun.Types.PlayerEffect.CastFrom gives: one
-- applicable permission is enough, so CR 613.11's timestamp order has nothing to
-- order.
--
-- matchesObject is called only from inside the arm that already matched, so a
-- board with no such effect on it runs no projections at all -- the posture
-- mayCastAsThoughItHadFlash takes above.
--
-- Takes the OBJECT and not the half being proposed, and reaches the half through
-- the STATE, exactly as mayCastAsThoughItHadFlash does above: the callers stamp
-- the proposal through Parun.Engine.Cast.asProposed first, so the same
-- matchesObject reads the chosen half rather than CR 709.4's combined view.
mayCastFrom :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> Zone.Zone -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayCastFrom variable pid zone oid gs = not (Foldable.null (castPermissionsFrom variable pid (CastOrigin.FromZone zone) oid gs))

-- CR 400.11: the objects granting a CastFrom row applying to `pid` that opens
-- their cards outside the game (The Holodeck), for
-- Parun.Engine.Event.Outside.offerOutside.
outsideGrants :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
outsideGrants pid gs =
  do
    (source, effect) <- applying pid gs
    Just grant <- [castFromGrantOf effect]
    Monad.guard (CastFromZone.outsideTheGame grant)
    Just sid <- [RowSource.object source]
    pure sid

-- CR 601.3e: mayCastFrom on the card as printed or as an announcement could
-- make it (announcedReadings), for a gate asked before the candidate is chosen.
-- Parun.Engine.Cast.candidateInZone asks each candidate exactly, on its own
-- board.
couldCastFrom :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> Zone.Zone -> ObjectId.ObjectId -> GameState.GameState -> Bool
couldCastFrom variable pid zone oid gs = Foldable.any (mayCastFrom variable pid zone oid) (gs : announcedReadings (Projection.project oid gs) oid gs)

-- The CR 601.3 CastFrom grant a player effect is, if it is one: the one
-- exhaustive list castPermissionsFrom and anyCastFromRow read.
castFromGrantOf :: PlayerEffect.PlayerEffect -> Maybe CastFromZone.CastFromZone
castFromGrantOf effect = case effect of
  PlayerEffect.CastFrom grant -> Just grant
  -- The other CR 601.3 permission on this axis names a TIME, and this
  -- question is about a ZONE.
  PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
  PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
  PlayerEffect.KeywordRiderGrant _ -> Nothing
  PlayerEffect.LoyaltyGrant _ -> Nothing
  PlayerEffect.MayTapForMana _ -> Nothing
  PlayerEffect.PlayAdditionalLands _ -> Nothing
  PlayerEffect.CantCastSpells -> Nothing
  PlayerEffect.CantActivateAbilities {} -> Nothing
  PlayerEffect.CantCastMoreThan {} -> Nothing
  PlayerEffect.ModifyCost {} -> Nothing
  PlayerEffect.AlternativeKeywordCost {} -> Nothing
  PlayerEffect.NoMaximumHandSize -> Nothing
  PlayerEffect.SetMaximumHandSize _ -> Nothing
  PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
  PlayerEffect.IncreaseDevotion _ -> Nothing
  PlayerEffect.ReduceMaximumHandSize _ -> Nothing
  PlayerEffect.DontLoseUnspentMana {} -> Nothing
  PlayerEffect.LoseLifeForUnspentMana -> Nothing
  PlayerEffect.MayPayLifeForMana {} -> Nothing
  PlayerEffect.MayPayLifeForSymbol _ -> Nothing
  PlayerEffect.SpendManaAsThough _ -> Nothing
  PlayerEffect.CantBeTargetedBy {} -> Nothing
  PlayerEffect.CantBeCountered _ -> Nothing
  PlayerEffect.SpellsYouCast _ _ -> Nothing
  PlayerEffect.AdaptIgnoringCounters _ -> Nothing
  PlayerEffect.RestrictTargeting _ -> Nothing
  PlayerEffect.TargetPastHexproof _ -> Nothing
  PlayerEffect.DamageCantBePrevented _ -> Nothing
  PlayerEffect.DamageCantBeRedirected _ -> Nothing
  PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
  PlayerEffect.CantSearchLibraries _ -> Nothing
  PlayerEffect.SearchesTopOfLibraries _ -> Nothing
  PlayerEffect.HasProtectionFrom _ -> Nothing
  PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
  PlayerEffect.CantSetSchemesInMotion -> Nothing
  PlayerEffect.PhasesReversed -> Nothing
  PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
  PlayerEffect.DrawsFromBottom -> Nothing
  PlayerEffect.TurnOrderReversed -> Nothing
  PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
  PlayerEffect.EntriesTrigger _ -> Nothing
  PlayerEffect.BearersTrigger _ -> Nothing
  PlayerEffect.ControlledWhileSearching -> Nothing
  PlayerEffect.BlocksFromPiles -> Nothing
  PlayerEffect.YouChoose _ _ -> Nothing
  PlayerEffect.ExilesFoundWhileSearching -> Nothing
  PlayerEffect.CantAttackWithCreatures _ -> Nothing
  PlayerEffect.CostToAttack _ -> Nothing
  PlayerEffect.CostToBlock _ -> Nothing
  -- A PROHIBITION, and CR 601.3 asks the two halves separately:
  -- prohibitsCasting above is where Damping Engine and Silence are read.
  PlayerEffect.CantCastMatching {} -> Nothing
  PlayerEffect.PutTappedAsYouCascade _ -> Nothing
  PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
  PlayerEffect.MayForetellDuringAnyTurn -> Nothing
  PlayerEffect.CantPlayLands _ -> Nothing
  PlayerEffect.PlayAsCopy _ -> Nothing
  -- The play-side twin can name the same ZONE and still answers nothing
  -- here: CR 305.1 makes playing a land a special action, so a grant to
  -- play lands from a graveyard permits no cast (Crucible of Worlds lets
  -- nobody cast anything).
  PlayerEffect.PlayLandsFrom _ -> Nothing
  PlayerEffect.PlotFrom _ -> Nothing
  -- A COST and not a permission at all: Omniscience says what a spell
  -- pays, never where it may be cast from, so it opens no zone.
  -- ratherThanManaCost below is its one reader, and CR
  -- 601.3's permission is still owed separately.
  PlayerEffect.PayRatherThanManaCost _ -> Nothing
  PlayerEffect.CantGetCounters _ -> Nothing
  PlayerEffect.StateCoinFlip _ -> Nothing
  PlayerEffect.ModifyDieRoll _ -> Nothing
  PlayerEffect.AdditionalVotes _ -> Nothing
  PlayerEffect.AdditionalSurveilCards _ -> Nothing
  PlayerEffect.Cant _ -> Nothing
  PlayerEffect.RevealsDraw _ -> Nothing
  PlayerEffect.Precluded _ -> Nothing
  PlayerEffect.Shows _ -> Nothing

-- Is a CR 601.3 CastFrom row printed or stored anywhere, whoever it reaches and
-- whether or not its "as long as" clause holds (CR 611.3a)? A superset of every
-- `applying` list's rows, for a gate that must know none can open a zone.
-- `printed` is printedRows of `gs`.
anyCastFromRow :: [PrintedRow] -> GameState.GameState -> Bool
anyCastFromRow printed gs =
  Foldable.any (\(_, _, _, _, effect) -> Maybe.isJust (castFromGrantOf effect)) printed
    || Foldable.any (Maybe.isJust . castFromGrantOf . ActivePlayerEffect.effect) (StoredEffects.playerEffects (GameState.stored gs))

-- The permissions mayCastFrom answers off: every CR 601.3 CastFrom row applying
-- to `pid` that opens `origin` for `oid` and has a use left, paired with the object
-- that granted it, in `applying`'s timestamp order.
--
-- CR 601.3 / 202.3e: a row's `matching` is asked of the views `variable` leaves
-- the spell (proposedViews), any one enough: Glarb, Calamity's Augur's ruling
-- has the caster choose an X that makes the spell's mana value 4 or greater,
-- and Spoils of War is judged at its defined X alone (CR 107.3c), per
-- docs/decisions/whether-a-cast-permission-judges-a-defined-x-at-the-spells-mana-value.md.
-- CR 601.2e re-asks the X announced (admitsUnder). The scenario
-- spoils-of-war-on-top-under-glarb-is-cast-where-its-defined-x-reaches-mana-value-4
-- and its -control prove it.
--
-- A row whose limit is spent is ABSENT rather than flagged, which is what makes
-- one function serve both the gate and the spend: castPermissionOptions below
-- reads this same list, so the permission the cast is offered under and the one
-- it consumes cannot disagree.
castPermissionsFrom :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> CastOrigin.CastOrigin -> ObjectId.ObjectId -> GameState.GameState -> [(Maybe ObjectId.ObjectId, CastFromZone.CastFromZone)]
castPermissionsFrom variable pid origin oid gs =
  let opens grant = case origin of
        CastOrigin.FromZone zone -> Foldable.any (\inZone -> opensZoneOf pid zone oid inZone gs) (CastFromZone.from grant)
        -- CR 400.11: a card outside the game is offered as the object
        -- Parun.Engine.Event.Outside.offerOutside stands in for it, owned by `from`'s
        -- player, or by the holder where it names no zone (CR 400.11a: Wish's
        -- "a card you own").
        CastOrigin.OutsideTheGame ->
          CastFromZone.outsideTheGame grant
            && Map.member oid (GameState.outsideFinds gs)
            && maybe False (\obj -> Foldable.elem (Object.owner obj) (outsideOwners (CastFromZone.from grant))) (Game.lookupObject oid gs)
      outsideOwners = maybe [pid] (\inZone -> zoneOwners pid (InZone.player inZone) gs)
      allows (source, grant) =
        opens grant
          && inPool source (CastFromZone.pool grant)
          && grantMatches variable pid source grant oid gs
          && unspentPermission pid source grant gs
      grantOf (source, effect) = fmap ((,) source) (castFromGrantOf effect)
      -- CR 109.5: the Filter's "you" is the granting ability's controller, not
      -- the card's -- an exiled card's is its owner (CR 108.4a), which would
      -- make Dawnhand Dissident's "cards you own" true of every card.
      inPool source pool = case pool of
        PermissionPool.EveryCard -> True
        PermissionPool.InExiledPile pile -> inExiledPile source pile oid gs
        -- CR 113.8 / 109.5: what a spell or ability the row's "you"
        -- controlled exiled, any source's, as ExileLink.controller recorded it.
        -- data/scenarios/evelyn-the-covetous-plays-what-its-controller-s-earlier-evelyn-exiled.json
        -- and data/scenarios/evelyn-the-covetous-refuses-what-an-opponent-s-evelyn-exiled.json
        -- prove both directions.
        PermissionPool.ExiledByYou ->
          (ExileLink.controller =<< Map.lookup oid (GameState.exiledWith gs)) == Just (permissionHolder pid (RowSource.object source) gs)
        -- CR 404.1: the graveyard's top card on THIS board, so the card under
        -- one just cast becomes castable once that spell leaves the pile.
        -- data/scenarios/bosium-strip-casts-only-the-top-graveyard-instant-or-sorcery-and-exiles-it.json
        -- proves it. A card CR 609.4a opens in another player's graveyard
        -- is on top where it tops its owner's pile, per
        -- docs/decisions/whose-top-card-bosium-strip-reads-in-a-graveyard-shamans-trance-opens.md.
        PermissionPool.TopCard -> case origin of
          CastOrigin.FromZone zone -> maybe False (\obj -> Game.topOf zone (Object.owner obj) gs == Just oid) (Game.lookupObject oid gs)
          CastOrigin.OutsideTheGame -> False
   in fmap (Bifunctor.first RowSource.object) (filter allows (Maybe.mapMaybe grantOf (applying pid gs)))

-- | CR 607.2a: is this card in the pile a row's ability reads? The linked set is
-- the cards GameState.exiledWith files against the row's very source object,
-- under the row's ability's pair (CR 607.5, Binding.isLinkedExile).
-- data/scenarios/urianger-augurelt-s-play-arcanum-skips-what-an-acquired-ability-exiled.json
-- and data/scenarios/patchwork-crawler-s-acquired-play-arcanum-plays-only-what-its-pair-exiled.json
-- prove both directions.
inExiledPile :: RowSource.RowSource -> ExiledPile.ExiledPile -> ObjectId.ObjectId -> GameState.GameState -> Bool
inExiledPile source pile oid gs = case (RowSource.object source, Map.lookup oid (GameState.exiledWith gs)) of
  (Just sid, Just filed) | Just link <- Game.linkSeenBy sid gs filed -> Binding.isLinkedExile (RowSource.ability source) (maybe (Game.acquisitionFor (RowSource.ability source) sid gs) SourceChoices.acquisition (RowSource.choices source)) pile sid link
  _ -> False

-- CR 601.3: has this permission a use left? Unlimited always; a
-- once-each-turn one only while TurnRegisters.castPermissionsUsedThisTurn does not
-- already record it under the object that granted it, and a once-each-of-your-
-- turns one only on `pid`'s own turn as well, its team's under CR 805.4a.
--
-- A once-per-effect one always while its row stands, since spendCastPermission
-- drops the row with its use -- a STORED row, RowSource.choices' Just; a printed
-- row has nothing to drop, so it has no use (PermissionLimit.OncePerEffect).
--
-- A row carrying NO source answers True and is never spent. Unreachable rather
-- than a policy: `applying` stamps every printed row with its permanent and
-- every stored one with ActivePlayerEffect.source, so the Maybe has no inhabitant
-- here.
unspentPermission :: PlayerId.PlayerId -> RowSource.RowSource -> CastFromZone.CastFromZone -> GameState.GameState -> Bool
unspentPermission pid source grant gs =
  let unspent = case RowSource.object source of
        Nothing -> True
        Just sid -> Set.notMember (Game.acquisitionOf sid gs, grant) (Map.findWithDefault Set.empty sid (Turn.keyedThisTurn Set.union TurnRegisters.castPermissionsUsedThisTurn gs))
   in case CastFromZone.limit grant of
        PermissionLimit.Unlimited -> True
        PermissionLimit.OnceEachTurn -> unspent
        PermissionLimit.OnceEachOfYourTurns -> Turn.isActive gs pid && unspent
        PermissionLimit.OncePerEffect -> Maybe.isJust (RowSource.choices source)

-- CR 601.3 / 400.7h: the ways a cast of `oid` out of `origin` can be made, for
-- Parun.Engine.Cast.choosePlayPermission. Asked of the PRE-MOVE state by
-- Parun.Engine.Cast.castSpellWith, so the permissions offered are the ones the
-- gate read, and spent only once the announcement has succeeded, so a rejected
-- or reversed cast (CR 601.2e, CR 734.1) spends nothing.
--
-- Open without any of them where something else is CR 601.3's "rule or effect"
-- allowing the cast: the rules for a card in its owner's hand, and a permission
-- an exiled or graveyard card carries for itself (`open`;
-- Parun.Engine.Cast.castWays), a granted PlayFromGraveyard or bare graveyard
-- CastFrom included
-- (mayPlayFromOwnGraveyard). A cast an effect offers during resolution is not
-- asked here at all (CR 608.2g; Parun.Engine.Cast.castSpellWith). A keyword's
-- permission is not weighed here: it offers its own CR 601.2b candidate
-- (escape, flashback), so the candidate the cast chose says whether it was made
-- under it -- Parun.Engine.Cast.castProposed asks nothing then, and
-- Parun.CastPermissionSpec's "CR 702.138a an escaped Chimera takes neither Serra
-- Paragon's use nor its rider" proves it.
--
-- `own` is a permission the card carries for itself that adds a cost or entry
-- counters of its own, or names the keyword cast for, and so is a way like a
-- player's
-- (Parun.Engine.Cast.ownGraveyardWays).
--
-- `differs` is permissionOptions'.
castPermissionOptions :: VariableChoice.VariableChoice -> (ObjectId.ObjectId -> Bool) -> Bool -> Bool -> [(Maybe ObjectId.ObjectId, CastFromZone.CastFromZone)] -> PlayerId.PlayerId -> CastOrigin.CastOrigin -> ObjectId.ObjectId -> GameState.GameState -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
castPermissionOptions variable linked open differs own pid origin oid gs =
  let owner = fmap Object.owner (Game.lookupObject oid gs)
      exiles relation = PlayerRelation.holdsFor (Game.teams gs) relation (Just pid) owner
   in permissionOptions linked exiles (open || (origin == CastOrigin.FromZone Zone.Hand && owner == Just pid)) differs (castPermissionsFrom variable pid origin oid gs <> own)

-- CR 601.3 / 305.1: the ways a play admitted by `usable` can be made, one per
-- distinguishable outcome -- Nothing, where `open` says the play needs none of
-- them, then each permission, the unlimited ones before the budgeted ones and
-- each group in timestamp order. Two ways are ONE where they spend the same
-- budget, are linked to the same source's rider or trigger (`linked` answers
-- whether a source has one for this play, CR 607.2h,
-- Parun.Engine.Event.Leave.permissionLinked), add the same costs (CR
-- 118.8), take off the same reduction (CR 601.2f), offer the same alternative
-- cost (CR 118.9), let mana be spent alike (CR 118.14) and give the same entry
-- counters and tap state (CR 614.1d) and creature types (CR 205.1b), and an exile rider (CR
-- 614.1a) to both or neither -- `exiles` answers whether a rider's relation
-- reaches the card's owner from the player (CR 400.3), so Jaya Ballard's
-- emblem and The Great Work are one way for the caster's own card -- and the
-- first is kept:
-- a riderless, costless unlimited permission beside an open zone changes
-- nothing.
-- So the head spends nothing wherever something admits the play for free.
--
-- `differs` says the play needing none of them is made under a permission the
-- card holds that spends a budget of its own (Parun.Types.PlayBudget) or gives
-- the play something: a way apart from every unlimited permission, and after
-- them. Locke, Treasure Hunter's ruling (2025-06-06) and the scenarios
-- locke-treasure-hunter-s-one-spell-is-not-spent-by-a-knight-cast-under-haakon
-- and jorn-god-of-winter-cast-under-yawgmoths-will-enters-untapped-beside-kaldring.
--
-- Every budgeted permission is a way of its own, two copies of one card
-- included: whose use is spent shows once the other leaves the battlefield.
--
-- The tap state is a regression fence: the one permission in data/cards/
-- giving it (Edgar, Master Machinist) is budgeted, so its budget tells it apart.
permissionOptions :: (ObjectId.ObjectId -> Bool) -> (PlayerRelation.PlayerRelation -> Bool) -> Bool -> Bool -> [(Maybe ObjectId.ObjectId, CastFromZone.CastFromZone)] -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
permissionOptions linked exiles open differs usable =
  let rows = do
        (Just sid, grant) <- usable
        pure (sid, grant)
      (unlimited, limited) = List.partition ((== PermissionLimit.Unlimited) . CastFromZone.limit . snd) rows
      free = do
        Monad.guard open
        [Nothing]
      key option = (differs && Maybe.isNothing option, permissionSpent option, option >>= \(sid, _) -> if linked sid then Just sid else Nothing, permissionCosts option, permissionReductions option, permissionAlternative option, permissionSpending option, option >>= CastFromZone.entersWith . snd, fmap (CastFromZone.spellEnters . snd) option == Just TapState.Tapped, Foldable.any exiles (option >>= CastFromZone.exiledInstead . snd), foldMap (CastFromZone.creatureTypes . snd) option)
   in ListUtils.nubOrdOn
        key
        ( if differs
            then fmap Just unlimited <> free <> fmap Just limited
            else free <> fmap Just (unlimited <> limited)
        )

-- CR 118.8: the additional costs a cast made under `option` pays on top of its
-- other costs -- none for a cast made under no permission.
permissionCosts :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> [CostComponent.CostComponent Keyword.Type.Keyword]
permissionCosts = foldMap (CastFromZone.additionalCosts . snd)

-- CR 601.2f: the reduction a spell cast under `option` takes -- Urianger
-- Augurelt's "spells you cast this way cost {2} less", generic mana, in
-- Parun.Types.CandidateCost's `reductions` shape -- and none for a cast made
-- under no permission.
permissionReductions :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> [AppliedReduction.AppliedReduction]
permissionReductions option =
  do
    Just (_, grant) <- [option]
    let n = CastFromZone.reduction grant
    Monad.guard (n > 0)
    pure (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic n]) 0 Nothing)

-- CR 118.9: the alternative cost a spell cast under `option` may pay rather
-- than its mana cost -- none for a cast made under no permission.
permissionAlternative :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Maybe PermissionCost.PermissionCost
permissionAlternative option = CastFromZone.alternativeCost . snd =<< option

-- CR 118.14: how mana may be spent on a spell cast under `option`, as produced
-- for a cast made under no permission.
permissionSpending :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> ManaSpending.ManaSpending
permissionSpending = maybe ManaSpending.AsProduced (CastFromZone.spending . snd)

-- The budget a play made under `option` spends: a limited permission's, and
-- nothing for an unlimited one or for none.
permissionSpent :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)
permissionSpent option = case option of
  Just (_, grant) | CastFromZone.limit grant /= PermissionLimit.Unlimited -> option
  _ -> Nothing

-- Spend the permission permissionSpent named, once the play `pid` was asked
-- about has happened -- `consume`'s twin one axis over. A per-turn budget is
-- recorded, and cleared at the turn handoff (Parun.Engine.Engine.beginTurnOf)
-- rather than by any reader.
--
-- CR 611.2a: a once-per-effect budget is its stored row, so the play drops ONE
-- row -- the oldest that source stored carrying this permission for `pid`, the
-- rows of two resolutions differing in nothing a play can tell apart -- and a
-- second resolution's row still stands.
spendCastPermission :: PlayerId.PlayerId -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> GameState.GameState -> GameState.GameState
spendCastPermission pid spent gs = case spent of
  Nothing -> gs
  Just (sid, grant)
    | CastFromZone.limit grant == PermissionLimit.OncePerEffect ->
        let rows = StoredEffects.playerEffects (GameState.stored gs)
            carries active =
              ActivePlayerEffect.source active == sid
                && castFromGrantOf (ActivePlayerEffect.effect active) == Just grant
                && Expiry.begun gs (ActivePlayerEffect.expiry active)
                && applies pid (ActivePlayerEffect.controller active) gs (ActivePlayerEffect.scope active)
         in case List.sortOn ActivePlayerEffect.timestamp (filter carries rows) of
              [] -> gs
              oldest : _ -> gs {GameState.stored = (GameState.stored gs) {StoredEffects.playerEffects = List.delete oldest rows}}
    | otherwise ->
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.castPermissionsUsedThisTurn = Map.insertWith Set.union sid (Set.singleton (Game.acquisitionOf sid gs, grant)) (TurnRegisters.castPermissionsUsedThisTurn (GameState.turn gs))
                }
          }

-- CR 305.1 / 601.3: the Play-verb permissions (Parun.Types.PermissionVerb) that
-- let `pid` play the land `oid` out of `origin` -- castPermissionsFrom's rows
-- narrowed to the ones that name a land play, so the budget the two sides spend
-- is one key.
landPermissionsFrom :: PlayerId.PlayerId -> CastOrigin.CastOrigin -> ObjectId.ObjectId -> GameState.GameState -> [(Maybe ObjectId.ObjectId, CastFromZone.CastFromZone)]
landPermissionsFrom pid origin oid gs = filter (\(_, grant) -> CastFromZone.verb grant == PermissionVerb.Play) (castPermissionsFrom VariableChoice.Announced pid origin oid gs)

-- The (zone, owner) piles some Play-verb permission opens to `pid`, for
-- Parun.Engine.Action.playableLands to draw candidates from; which of their
-- lands it admits is landPermissionsFrom's per-card answer.
-- `effects` is `pid`'s `applying` list on `gs`.
playPermissionPiles :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [(Zone.Zone, PlayerId.PlayerId)]
playPermissionPiles effects pid gs =
  do
    (_, PlayerEffect.CastFrom grant) <- effects
    Monad.guard (CastFromZone.verb grant == PermissionVerb.Play)
    Just inZone <- [CastFromZone.from grant]
    owner <- zoneOwners pid (InZone.player inZone) gs
    pure (InZone.zone inZone, owner)

-- CR 305.1 / 400.7i: the ways a play of the land `oid` can be made, asked of
-- the PRE-MOVE state for castPermissionOptions' reason. Open without any
-- Play-verb permission where landPlayOpen says so or the card holds a
-- permission of its own (`held`; Parun.Engine.Cast.playLandAs) -- so a
-- once-each-turn permission (Serra Paragon) standing beside either is a
-- choice, not a spend. `differs` is permissionOptions'. The scenario
-- a-forest-tablet-of-discovery-milled-leaves-muldrotha-s-land-play proves the
-- held one.
landPermissionOptions :: (ObjectId.ObjectId -> Bool) -> Bool -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
landPermissionOptions linked held differs pid oid gs = case Game.lookupObject oid gs of
  Nothing -> []
  Just obj -> permissionOptions linked (\relation -> PlayerRelation.holds (Game.teams gs) relation pid (Object.owner obj)) (held || landPlayOpen pid oid gs) differs (landPermissionsFrom pid (Game.castOrigin (Game.zoneOf oid gs)) oid gs)

-- CR 305.1: may `pid` play the land `oid` at no cost under neither a Play-verb
-- permission nor one the card holds? It is in their hand, a PlayLandsFrom
-- grant (Crucible of Worlds) opens its pile, or its own costless mayhem or
-- granted permission admits it (mayPlayByMayhem, mayPlayFromOwnGraveyard).
landPlayOpen :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
landPlayOpen pid oid gs = case (Game.lookupObject oid gs, Game.castOrigin (Game.zoneOf oid gs)) of
  (Nothing, _) -> False
  -- CR 400.11: a card outside the game is admitted by a Play-verb permission
  -- alone (Parun.Types.CastFromZone's outsideTheGame).
  (_, CastOrigin.OutsideTheGame) -> False
  (Just obj, CastOrigin.FromZone zone) -> (zone == Zone.Hand && Object.owner obj == pid) || Foldable.elem (zone, Object.owner obj) (playLandPiles (applying pid gs) pid gs) || mayPlayByMayhem pid oid gs || mayPlayFromOwnGraveyard Map.empty PermissionVerb.Play pid oid gs

-- CR 702.187c: may `pid` play `oid` out of their graveyard under the card's own
-- costless mayhem? It is in `pid`'s graveyard (rule 702.187c's "your
-- graveyard"), has the keyword there (CR 702.187a, read off the projection, so
-- a granted instance counts), and `pid` discarded this card this turn
-- (Game.discardedThisTurn) -- CR 400.7 makes a card that left the graveyard and
-- came back a new object with no discard behind it. Read live at the moment of the play, as the mayhem cast's
-- own clause is (Parun.Engine.Cost.candidateCostsGiven).
--
-- A per-CARD permission read off the card, so Parun.Engine.Action.playableLands
-- asks it of each graveyard member rather than opening the pile.
mayPlayByMayhem :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayPlayByMayhem pid oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj ->
    Object.zone obj == Zone.Graveyard
      && Object.owner obj == pid
      -- The turn's log before the projection, which gathers the whole board
      -- for every card in the graveyard (#4698).
      && Game.discardedThisTurn (Just pid) oid gs
      && Keyword.hasCostlessMayhem (Map.keysSet (Projection.keywordsOf oid gs))

-- CR 601.3 / 305.1: may `pid` `verb` `oid` out of their graveyard (CR 609.4a's
-- inGraveyardAsYours) under a costless permission the card has there, stating
-- no family, cost or counters:
-- CastingPermission.PlayFromGraveyard (Kethis, the Hidden Hand's grant) for
-- either verb, a bare graveyard CastFrom (Skaab Ruinator) for Cast alone, while
-- its condition holds (Gravecrawler, permissionHolds). Read
-- through the projection (CR 613.1f), so Yixlid Jailer's "lose all abilities"
-- takes it away, and never through Cost.permissionsOf, whose bare
-- graveyard CastFrom is a keyword's priced one. A per-CARD permission, as
-- mayPlayByMayhem is. Read out of a Projection.projectOffBoard map of the same
-- state where the caller holds one (#6472), afresh otherwise.
mayPlayFromOwnGraveyard :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PermissionVerb.PermissionVerb -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayPlayFromOwnGraveyard offBoard verb pid oid gs =
  let admits permission = case permission of
        CastingPermission.PlayFromGraveyard -> True
        CastingPermission.CastFrom own -> own {ZonePermission.condition = Nothing} == ZonePermission.plain Zone.Graveyard && verb == PermissionVerb.Cast && permissionHolds pid oid gs permission
        CastingPermission.CastFromLibraryWhileSearching -> False
        CastingPermission.CastAsThoughItHadFlash {} -> False
   in inGraveyardAsYours pid oid gs
        && Foldable.any admits (PC.castingPermissions (Projection.projectEachGiven offBoard oid gs))

-- CR 601.3 / 109.5: does a casting permission's condition hold for `pid`
-- casting the card, its would-be controller and so its "you"? Shaman's Trance
-- lets a player other than the owner attempt it (CR 609.4a). True for a
-- permission stating none. Cost.permissionsOf and mayPlayFromOwnGraveyard ask
-- it, so no gate, price or way sees a permission whose condition fails. The
-- scenarios undead-sprinter-*, gravecrawler-* and
-- glimpse-the-cosmos-cast-under-trance-* prove it.
permissionHolds :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CastingPermission.CastingPermission -> Bool
permissionHolds pid oid gs permission = case permission of
  CastingPermission.CastFrom own -> case ZonePermission.condition own of
    Nothing -> True
    Just condition -> case Game.lookupObject oid gs of
      Nothing -> False
      Just _ -> Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (Just pid) oid) gs oid condition
  CastingPermission.PlayFromGraveyard -> True
  CastingPermission.CastFromLibraryWhileSearching -> True
  CastingPermission.CastAsThoughItHadFlash {} -> True

-- CR 702.170f: the (zone, owner) piles some PlotFrom grant opens to `pid`, for
-- Parun.Engine.Plot to draw candidates from, playPermissionPiles' shape; which of
-- their cards it covers is mayPlotFrom's per-card answer.
-- `effects` is `pid`'s `applying` list on `gs`.
plotPiles :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [(Zone.Zone, PlayerId.PlayerId)]
plotPiles effects pid gs =
  do
    (_, PlayerEffect.PlotFrom grant) <- effects
    let inZone = PlotFromZone.from grant
    owner <- zoneOwners pid (InZone.player inZone) gs
    pure (InZone.zone inZone, owner)

-- CR 702.170f: does some PlotFrom grant let plot function for `oid` in `zone`
-- for `pid`? The zone and its owner are opensZoneOf's, the criterion
-- matchesObjectFrom's, castPermissionsFrom's two conjuncts; the narrowing to a
-- library's top card is the caller's (Parun.Engine.Cast.pileCandidates).
mayPlotFrom :: PlayerId.PlayerId -> Zone.Zone -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayPlotFrom pid zone oid gs =
  Foldable.or
    ( do
        (source, PlayerEffect.PlotFrom grant) <- applying pid gs
        pure
          ( opensZoneOf pid zone oid (PlotFromZone.from grant) gs
              && matchesObjectFrom source (PlotFromZone.matching grant) oid gs
          )
    )

-- CR 601.3c: does some row apply an alternative cost that lends flash to the
-- cast paying it (Primal Prayers)? Whether it reaches the card proposed is
-- ratherThanManaCost's.
appliesFlashCost :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Bool
appliesFlashCost effects = Foldable.or $ do
  (_, PlayerEffect.PayRatherThanManaCost grant) <- effects
  pure (FreeCast.asThoughFlash grant)

-- CR 118.9 / Omniscience, Dream Halls, Leyline of Mutation, Kentaro, the Smiling
-- Cat: what may `pid` pay rather than `oid`'s mana cost, because an EFFECT
-- applies that alternative cost to it? One price and list of components per
-- distinct cost, {0} and empty for "without paying its mana cost", each with the
-- budget it spends (freeCastBudget) and whether paying it lends flash (CR
-- 601.3c).
--
-- The typed question Parun.Engine.Cost.candidateCostsFor asks wherever it
-- offers the printed cost, so that module never sees a PlayerEffect
-- constructor. NOT a permission and so not asked beside the two above: what
-- this adds is one more CR 601.2b candidate each. Answering where CR 601.3
-- forbids the cast anyway changes nothing, because Parun.Engine.Cast.castable
-- demands a permission alongside an affordable candidate.
--
-- A DISJUNCTION, for mayCastFromGraveyard's reason: an alternative cost is
-- OFFERED rather than imposed (CR 118.9b), so two effects offering the same
-- {0} give the player the same one choice -- hence the nub, which keeps two
-- budgets apart as permissionOptions does -- and CR 613.11's
-- timestamp order has nothing to order. CR 118.9a's "only one alternative cost" is not this
-- function's to enforce -- it is CR 601.2b's announcement picking one candidate
-- from the list.
--
-- Takes the OBJECT and reaches the half through the STATE, exactly as the one
-- above does: the caller has stamped the proposal through
-- Parun.Engine.Cast.asProposed, so matchesObject reads the half being cast.
--
-- A grant's `from` is the GRANTEE's zone: Omniscience's "from YOUR hand" says
-- nothing of alice's cast from bob's hand under Sen Triplets (see #2169), so
-- the card's owner is asked beside its zone. `variable` is the cast's
-- Cost.castChoice, which freeCastAdmits judges a defined X by.
ratherThanManaCost :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(PermissionCost.PermissionCost, [CostComponent.CostComponent Keyword.Type.Keyword], Maybe (ObjectId.ObjectId, FreeCast.FreeCast), Bool)]
ratherThanManaCost variable pid oid gs =
  let inTheirOwn zone = Game.zoneOf oid gs == Just zone && fmap Object.owner (Game.lookupObject oid gs) == Just pid
      allows (source, effect) = case effect of
        PlayerEffect.PayRatherThanManaCost grant -> do
          budget <- freeCastBudget pid source grant gs
          if Foldable.all inTheirOwn (FreeCast.from grant) && freeCastAdmits variable pid source grant oid gs then Just (FreeCast.price grant, FreeCast.instead grant, budget, FreeCast.asThoughFlash grant) else Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        -- The CR 601.3 permissions, which say WHERE a spell may be cast from and
        -- WHEN. Neither states a cost, which is the whole reason this arm is its
        -- own: Yawgmoth's Will's cast pays the card's printed cost.
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        -- CR 118.7's increases and reductions, which change what a cost COMES
        -- TO; this arm supplies a different cost to start from (CR 118.9c). The
        -- two compose at Parun.Engine.Cost.total, which is handed whichever
        -- candidate CR 601.2b settled on -- so a reduction applied to {0} still
        -- floors at {0} and neither reader knows of the other.
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        -- The PROHIBITIONS, read at their own gate (prohibitsCasting above): CR
        -- 101.2 makes a "can't" beat any cost this offers, and folding them here
        -- would let a permission outvote one.
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
   in ListUtils.nubOrd (Maybe.mapMaybe allows (applying pid gs))

-- CR 305.1: which piles may `pid` play a land from because an EFFECT says so?
-- Crucible of Worlds' whole sentence, the play half of Yawgmoth's Will's first
-- one, and Sen Triplets' "you may play lands ... from that player's hand".
--
-- The PLAY-side sibling of mayCastFrom above, and read at a different gate for
-- the reason CR 305.1 gives: playing a land is a special action that never uses
-- the stack, so Parun.Engine.Action.playableLands asks this where
-- Parun.Engine.Cast.permittedFrom asks that one. Neither permission implies the
-- other, and Yawgmoth's Will declares both arms because its sentence says both.
--
-- A LIST of (zone, owner) piles rather than a Bool about one, which is the shape
-- the caller wants once a grant can name somebody else's hand: the cast side is
-- handed a candidate and asks about it, and this side has to produce the
-- candidates. Duplicates are left in -- the caller reads members off each pile,
-- and Parun.Engine.Action.playableLands nubs the ids it ends up with.
--
-- Asks nothing about WHICH land, where the cast side takes an ObjectId: the arm
-- carries no Filter (see the type), so a grant opens a named pile or none of it.
-- How much of a pile that is stays the ZONE's answer -- a named library is its
-- top card (Parun.Engine.Cast.pileCandidates) -- and never this list's.
-- `effects` is `pid`'s `applying` list on `gs`.
playLandPiles :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [(Zone.Zone, PlayerId.PlayerId)]
playLandPiles effects pid gs =
  let piles effect = case effect of
        PlayerEffect.PlayLandsFrom inZone -> fmap ((,) (InZone.zone inZone)) (zoneOwners pid (InZone.player inZone) gs)
        -- The cast-side twin, which can name the same zone. A Cast-verb grant
        -- reaches no land play (CR 305.1: a land is never cast), and a Play-verb
        -- one narrows by card and spends a budget, so playPermissionPiles and
        -- landPermissionsFrom answer for it rather than this unfiltered list.
        PlayerEffect.CastFrom _ -> []
        -- CR 702.170f's plot is a special action of its own and plays nothing.
        PlayerEffect.PlotFrom _ -> []
        -- CR 305.2's COUNT, which says nothing about a zone. The two compose in
        -- Parun.Engine.Action.legalActions -- that one bounds how many plays,
        -- this one widens where they may come from -- without either knowing of
        -- the other.
        PlayerEffect.PlayAdditionalLands _ -> []
        PlayerEffect.CastAsThoughItHadFlash {} -> []
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> []
        PlayerEffect.KeywordRiderGrant _ -> []
        PlayerEffect.LoyaltyGrant _ -> []
        PlayerEffect.MayTapForMana _ -> []
        PlayerEffect.CantCastSpells -> []
        PlayerEffect.CantActivateAbilities {} -> []
        PlayerEffect.CantCastMoreThan {} -> []
        PlayerEffect.ModifyCost {} -> []
        PlayerEffect.AlternativeKeywordCost {} -> []
        PlayerEffect.NoMaximumHandSize -> []
        PlayerEffect.SetMaximumHandSize _ -> []
        PlayerEffect.IncreaseMaximumHandSize _ -> []
        PlayerEffect.IncreaseDevotion _ -> []
        PlayerEffect.ReduceMaximumHandSize _ -> []
        PlayerEffect.DontLoseUnspentMana {} -> []
        PlayerEffect.LoseLifeForUnspentMana -> []
        PlayerEffect.MayPayLifeForMana {} -> []
        PlayerEffect.MayPayLifeForSymbol _ -> []
        PlayerEffect.SpendManaAsThough _ -> []
        PlayerEffect.CantBeTargetedBy {} -> []
        PlayerEffect.CantBeCountered _ -> []
        PlayerEffect.SpellsYouCast _ _ -> []
        PlayerEffect.AdaptIgnoringCounters _ -> []
        PlayerEffect.RestrictTargeting _ -> []
        PlayerEffect.TargetPastHexproof _ -> []
        PlayerEffect.DamageCantBePrevented _ -> []
        PlayerEffect.DamageCantBeRedirected _ -> []
        PlayerEffect.DamageAsThoughSourceHad {} -> []
        PlayerEffect.CantSearchLibraries _ -> []
        PlayerEffect.SearchesTopOfLibraries _ -> []
        PlayerEffect.HasProtectionFrom _ -> []
        PlayerEffect.StateBasedActionDoesntApply _ _ -> []
        PlayerEffect.CantSetSchemesInMotion -> []
        PlayerEffect.PhasesReversed -> []
        PlayerEffect.BlankPlanarDieRollsAreChaos -> []
        PlayerEffect.DrawsFromBottom -> []
        PlayerEffect.TurnOrderReversed -> []
        PlayerEffect.DrawsDuringDrawSteps _ -> []
        PlayerEffect.EntriesTrigger _ -> []
        PlayerEffect.BearersTrigger _ -> []
        PlayerEffect.ControlledWhileSearching -> []
        PlayerEffect.BlocksFromPiles -> []
        PlayerEffect.YouChoose _ _ -> []
        PlayerEffect.ExilesFoundWhileSearching -> []
        PlayerEffect.CantAttackWithCreatures _ -> []
        PlayerEffect.CostToAttack _ -> []
        PlayerEffect.CostToBlock _ -> []
        -- The PROHIBITIONS, which prohibitsPlayingLand above is what reads: CR
        -- 101.2 makes a "can't" beat this permission, and the two are folded at
        -- separate gates so that neither can outvote the other by accident.
        PlayerEffect.CantCastMatching {} -> []
        PlayerEffect.PutTappedAsYouCascade _ -> []
        PlayerEffect.CastOnlyAtSorcerySpeed -> []
        PlayerEffect.MayForetellDuringAnyTurn -> []
        PlayerEffect.CantPlayLands _ -> []
        PlayerEffect.PlayAsCopy _ -> []
        -- A cost, not a zone: CR 118.9's grant says what a spell PAYS and
        -- widens no pile a land may be played from.
        PlayerEffect.PayRatherThanManaCost _ -> []
        PlayerEffect.CantGetCounters _ -> []
        PlayerEffect.StateCoinFlip _ -> []
        PlayerEffect.ModifyDieRoll _ -> []
        PlayerEffect.AdditionalVotes _ -> []
        PlayerEffect.AdditionalSurveilCards _ -> []
        PlayerEffect.Cant _ -> []
        PlayerEffect.RevealsDraw _ -> []
        PlayerEffect.Precluded _ -> []
        PlayerEffect.Shows _ -> []
   in Foldable.concatMap (piles . snd) effects

-- CR 702.18a / 702.11c: is `pid` protected from being the target of a spell or
-- ability controlled by `caster`?
--
-- The typed question Parun.Engine.Target.targetable asks for its
-- Recipient.ToPlayer arm, so that module never sees a PlayerEffect constructor.
-- It answers the PLAYER halves of shroud and hexproof; the permanent halves are
-- keywords and stay where the other keyword reads are.
--
-- The scope is read against `pid`, the PROTECTED player: CR 702.11c's "you" is
-- the player who has hexproof, and "your opponents" are theirs. That is a
-- DIFFERENT anchor from the one PlayerStaticAbility.scope uses (the effect's
-- controller), which is why the two player arguments here read (caster,
-- protected) and inScope's read (asked-about, controller). See
-- Parun.Types.PlayerEffect.CantBeTargetedBy for where the two would come apart.
--
-- A Nothing caster is a question with no CR 109.5 "you" in it. Hexproof does not
-- stop it -- nobody's opponent -- while shroud stops it anyway, because
-- AnyPlayer never asks the caster a question. That is exactly the carve-out
-- playersInScope above already makes for the same constructor, and it is the
-- rules answer too: CR 702.18a names no player at all.
--
-- MEMBERSHIP, never a tally: CR 702.18b and CR 702.11h make multiple instances
-- redundant for the player half as well as the permanent half.
--
-- Takes the gathered rows rather than gathering them, where every other question
-- here takes a PlayerId: Parun.Engine.Target.targetable asks this and
-- protectedFromGiven below about the SAME player in one breath, and `applying`
-- forces Projection.abilityRemoval, a whole-board gather, the moment any
-- permanent carries a player ability. One walk for two questions is why there is
-- no PlayerId-taking wrapper beside this -- nothing would call it.
--
-- `pastHexproof` is CR 702.11e's exemption for the caster (Detection Tower,
-- hexproofExemptions): it lifts CR 702.11c's scope, Related Opponent, and leaves
-- shroud's.
--
-- A quality (CR 702.11d) is asked of the aiming object, `source` and its view,
-- as Target.targetable's `stops` asks it for a permanent; CR 109.5's "you" is
-- again the protected player. Each row is its own ability (CR 702.11f).
--
-- A row naming a kind (Peace Talks' "spells or activated abilities", one row
-- each) stops only an aiming object of that kind, CR 115.1's road.
protectedFromTargeting :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Bool -> StackObjectKind.StackObjectKind -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.View -> PlayerId.PlayerId -> GameState.GameState -> Bool
protectedFromTargeting rows pastHexproof kind caster source sourceView pid gs =
  let hasQuality = maybe True (Filter.matches (Filter.contextIn gs (Just pid) (Just source)) sourceView)
      stops effect = case effect of
        PlayerEffect.CantBeTargetedBy (PlayerScope.Related PlayerRelation.Opponent) _ _ | pastHexproof -> False
        PlayerEffect.CantBeTargetedBy _ quality _ | not (hasQuality quality) -> False
        PlayerEffect.CantBeTargetedBy _ _ (Just stopped) | stopped /= kind -> False
        PlayerEffect.CantBeTargetedBy scope _ _ -> case caster of
          Just who -> inScope who pid gs scope
          Nothing -> case scope of
            PlayerScope.Related relation -> PlayerRelation.holdsFor (Game.teams gs) relation (Just pid) Nothing
            -- Unlike AnyPlayer, this one does ask the caster a question -- "is
            -- the caster the player controlling the most permanents?" -- and a
            -- sourceless spell or ability is nobody, so it is not that player.
            PlayerScope.Superlative _ -> False
            -- A role is a question about the caster too, and nobody holds it.
            PlayerScope.InRole _ -> False
            -- No source names a sourceless caster.
            PlayerScope.NamedBySource _ -> False
            -- Nor attacked anyone.
            PlayerScope.AttackedYou {} -> False
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        -- CR 701.6a grants no targeting immunity: Parun.Types.Counterability
        -- says the same about CR 113.6g, and a Cancel at a spell Spider-Punk
        -- protects still targets it legally and still resolves.
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any (stops . snd) rows

-- CR 702.16b / 702.16c: does `pid` have protection from the object `oid` -- is
-- `oid` a source with a quality one of that player's protection abilities
-- states?
--
-- The typed question Parun.Engine.Target.targetable, Parun.Engine.Attach and
-- Parun.Engine.Sba ask, so none of those modules sees a PlayerEffect constructor.
-- It answers the PLAYER half of rule 702.16; the permanent half is a keyword and
-- stays where the other keyword reads are (Parun.Engine.Filter.protectionQuality,
-- Parun.Engine.Keyword.mintedAttachRestrictionsFor).
--
-- ONE predicate for both consequences rather than one per rule, because rule
-- 702.16 states one relation -- has protection from this object -- and rules
-- 702.16b and 702.16c each read it and then say what it forbids. Which
-- consequence follows is the caller's, exactly as it is for the keyword.
--
-- MEMBERSHIP, never a tally: CR 702.16m makes multiple instances of protection
-- from the same quality redundant for the player case as much as the permanent
-- one.
protectedFrom :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Bool
protectedFrom oid pid gs = protectedFromGiven (applying pid gs) Nothing (Projection.viewOfObject oid gs) gs

-- protectedFrom against an already-gathered row list and the source's view, for
-- protectedFromTargetingGiven's reason above; Parun.Engine.Target.targetable's
-- view answers a gone source from its last known information (CR 608.2b).
-- `aimer` is Filter.aimingController: Just the controller of the spell or ability
-- aiming at the player, for rule 702.16k's targeting clause, and Nothing at the
-- Aura bar. The cast-prohibition
-- scenario "an opponent's ability still can't target the protected player once
-- she steals its source in response" proves it.
protectedFromGiven :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Maybe (Maybe PlayerId.PlayerId) -> Filter.View -> GameState.GameState -> Bool
protectedFromGiven rows aimer view gs =
  let stops (source, effect) = case effect of
        -- CR 702.16a's quality, matched against the object's projected view.
        -- Runed Halo's chosen name is Filter.HasChosenName, answered off the
        -- row's source (contextFor). CR 702.16j's "protection from everything"
        -- is the empty conjunction, which matches every source.
        --
        -- CR 109.5's "you" is the CARRIER's controller, as at rule 702.16e's
        -- shield (Parun.Engine.Replacement's fromProtectedPlayer), not the matched
        -- object's: Absolute Virtue's "each of your opponents" names the
        -- protected player's opponents, which the aiming spell's own controller
        -- would make nobody. The cr-702-16i scenarios under
        -- data/scenarios/cast-prohibition prove the targeting and Aura halves.
        PlayerEffect.HasProtectionFrom quality ->
          Filter.matches
            ((contextFor (RowSource.object source >>= (\x -> Projection.controllerOf x gs)) source gs) {Filter.aimingController = aimer})
            view
            quality
        -- CR 702.18a and CR 702.11c are a different immunity, and a narrower
        -- one: they stop TARGETING alone, where rule 702.16 also bars an Aura
        -- and, by rule 702.16e, prevents damage. Read at their own gate
        -- (protectedFromTargeting above).
        PlayerEffect.CantBeTargetedBy {} -> False
        -- Every other arm is about casting, playing, countering, searching,
        -- paying, keeping mana, gaining or losing life, or how a coin flip came
        -- out. None of them says
        -- anything about which objects may reach this player.
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any stops rows

-- CR 702.16e's damage half, as the (protected player, carrier, quality) rows
-- Parun.Engine.Replacement.collect mints a CR 615.1 shield from: "any damage that
-- would be dealt by sources that have the stated quality to a permanent or player
-- with protection is prevented."
--
-- The third consequence of the one relation protectedFrom above answers, and the
-- only one this module cannot answer itself: the other two are gates a caller
-- asks (Parun.Engine.Target.targetable, Parun.Engine.Sba.fallsOff), where a
-- prevention is a replacement effect that has to exist as a row before an event
-- is proposed. So this returns the CARRIER and leaves the row to that module,
-- which is where every other prevention shield is built.
--
-- The QUALITY as the row wrote it, never the set of things it currently matches:
-- for Runed Halo that quality is Filter.HasChosenName, which the shield's
-- Context answers off the carrier, so CR 201.4's names stay a LIVE read
-- at the damage event (CR 702.16e) rather than a set frozen when the row
-- was gathered. A STORED row hands over the choices it baked as it began (CR
-- 608.2h) for that Context to use instead; the Synthetic Name Ward scenario
-- under data/scenarios/cast-prohibition proves it. A card-stated quality needs
-- the same treatment for CR 613's sake and gets it for free, being a Filter
-- either way.
--
-- A row with no carrier makes no row here, which costs nothing today -- both
-- carriers on this axis name their source (see `applying`) -- and is the honest
-- answer rather than a shield from nowhere.
--
-- ONE ROW PER (player, carrier), which is CR 702.16m's redundancy arriving for
-- free on the far side: two carriers naming one card give the player two
-- PreventAll rows, and the second has nothing left to prevent.
--
-- A walk per SEAT, which is what `applying` is, rather than one gather over the
-- axis: CR 116.2d's ignore and every scope in Parun.Types.PlayerScope are asked
-- about a particular player, so a single-pass version would restate both.
protectionCarriers :: GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId, Maybe SourceChoices.SourceChoices, Filter.Type.Filter Keyword.Type.Keyword)]
protectionCarriers gs =
  let carrier pid (source, effect) = case effect of
        -- The quality the CARD states, handed on as written: the shield's source
        -- side is this Filter, so the three consequences of rule 702.16 read one
        -- quality (protectedFromGiven above is the other two).
        PlayerEffect.HasProtectionFrom quality -> fmap (\oid -> (pid, oid, RowSource.choices source, quality)) (RowSource.object source)
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Foldable.concatMap (\(pid, rows) -> Maybe.mapMaybe (carrier pid) rows) (applyingEach gs)

-- CR 305.2: the number of lands a player may normally play during their turn.
-- The base of landPlaysAllowed below, named for the same reason
-- defaultMaximumHandSize is: the rule states a number, and a bare literal in the
-- gate would not say which rule it came from.
defaultLandPlays :: Natural.Type.Natural
defaultLandPlays = 1

-- CR 305.2 / 305.2a: how many lands `pid` may play this turn -- the LEFT-hand
-- side of CR 305.2a's comparison, whose right-hand side is
-- GameState.landsPlayed. Parun.Engine.Action.legalActions compares them, so that
-- module never learns which effect raised the number.
--
-- A SUM over every applicable grant, added to CR 305.2's normal one. CR 305.2
-- says continuous effects "may increase this number", and an increase composes:
-- Exploration beside Azusa is one plus one plus two. Nothing makes them
-- redundant -- CR 702.18b and CR 702.11h say so for a KEYWORD, and CR 305.2
-- states no such rule -- so this is a tally and not a membership test, which is
-- the opposite posture from protectedFromTargeting above.
--
-- Each grant's count is read against its source, maximumHandSize's posture; a
-- stored row's was fixed as it began (overResolutionQuantities), so Nahiri's
-- Lithoforming's X outlives its slot.
--
-- Nothing is the number raised without bound (Naya's "any number"), which
-- absorbs every other grant.
--
-- Read LIVE through `applying`, like every other question in this module, so an
-- Exploration destroyed after the extra land was played simply stops being found
-- (CR 604.2) -- and the already-played count outliving the grant is exactly CR
-- 305.2b, which then permits no further play.
-- `effects` is `pid`'s `applying` list on `gs`.
landPlaysAllowed :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Type.Natural
landPlaysAllowed effects pid gs =
  let grantOf effect = case effect of
        PlayerEffect.PlayAdditionalLands extra -> Just extra
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
      grantFrom (source, effect) = (,) source <$> grantOf effect
      add total (source, allowance) = case allowance of
        LandAllowance.Additional extra -> fmap (+ rowQuantity pid source extra gs) total
        LandAllowance.AnyNumber -> Nothing
   in Foldable.foldl' add (Just defaultLandPlays) (Maybe.mapMaybe grantFrom effects)

-- A row's Quantity read against its source object, from its controller's seat
-- (or `pid`'s, targetPerspective's fallback); 0 without a source object.
rowQuantity :: PlayerId.PlayerId -> RowSource.RowSource -> Quantity.Type.Quantity -> GameState.GameState -> Natural.Type.Natural
rowQuantity pid source quantity gs =
  let valueAt oid = Quantity.evaluate (Projection.fullView gs) (contextFor (Just (targetPerspective pid source gs)) source gs) gs oid quantity
   in maybe 0 Integer.toNaturalSaturating (RowSource.object source >>= valueAt)

-- CR 701.38a: the one vote every seat casts, before rule 701.38d's extras.
defaultVotes :: Natural.Type.Natural
defaultVotes = 1

-- CR 701.38d: how many ballots `pid` casts in one vote unasked -- rule
-- 701.38a's own one, plus every vote an effect gives them (Brago's
-- Representative). The votes a player MAY cast (Ballot Broker) are
-- `offeredExtras`'s, asked one grant at a time. Rule 701.38d puts them all "at
-- the same time the player would otherwise have voted", which is
-- Resolve.Effect's business; this answers only how many.
--
-- A SUM over every applicable grant, landPlaysAllowed's posture and for its
-- reason: rule 701.38d says an effect gives "multiple votes" and states no rule
-- making two such effects redundant, so two Representatives are three votes.
--
-- Read LIVE through `applying`, like every other question in this module. The
-- vote itself reads it ONCE, off the board the vote begins on, since nothing
-- happens between two seats' ballots that could change it.
votesAllowed :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
votesAllowed pid gs =
  let grantOf effect = case effect of
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands {} -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize {} -> Nothing
        PlayerEffect.IncreaseMaximumHandSize {} -> Nothing
        PlayerEffect.IncreaseDevotion {} -> Nothing
        PlayerEffect.ReduceMaximumHandSize {} -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough {} -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.HasProtectionFrom {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash {} -> Nothing
        PlayerEffect.KeywordRiderGrant {} -> Nothing
        PlayerEffect.LoyaltyGrant {} -> Nothing
        PlayerEffect.MayTapForMana {} -> Nothing
        PlayerEffect.CantBeCountered {} -> Nothing
        PlayerEffect.SpellsYouCast {} -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting {} -> Nothing
        PlayerEffect.TargetPastHexproof {} -> Nothing
        PlayerEffect.DamageCantBePrevented {} -> Nothing
        PlayerEffect.DamageCantBeRedirected {} -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries {} -> Nothing
        PlayerEffect.SearchesTopOfLibraries {} -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade {} -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands {} -> Nothing
        PlayerEffect.PlayAsCopy {} -> Nothing
        PlayerEffect.CastFrom {} -> Nothing
        PlayerEffect.PlayLandsFrom {} -> Nothing
        PlayerEffect.PlotFrom {} -> Nothing
        PlayerEffect.PayRatherThanManaCost {} -> Nothing
        PlayerEffect.CantGetCounters {} -> Nothing
        PlayerEffect.StateCoinFlip {} -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes (ExtraVotes.Mandatory extra) -> Just extra
        PlayerEffect.AdditionalVotes (ExtraVotes.Optional _) -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in defaultVotes + Foldable.sum (Maybe.mapMaybe (grantOf . snd) (applying pid gs))

-- CR 701.25b / 701.38d: the "may" grants `pid` takes up or declines one at a
-- time, each its source and the grant -- Enhanced Surveillance's cards beyond a
-- surveil's own N, Ballot Broker's vote beyond rule 701.38a's one. One per
-- grant, so each "may" is asked on its own: Enhanced Surveillance's ruling
-- (2018-10-05) has both of two copies apply, making the extra cards four. Every
-- row's source is an object, so the Maybe dropped here drops nothing.
offeredExtras :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, PlayerEffect.PlayerEffect)]
offeredExtras pid gs =
  let offered effect = case effect of
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        PlayerEffect.PlayAdditionalLands {} -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize {} -> False
        PlayerEffect.IncreaseMaximumHandSize {} -> False
        PlayerEffect.IncreaseDevotion {} -> False
        PlayerEffect.ReduceMaximumHandSize {} -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough {} -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        PlayerEffect.HasProtectionFrom {} -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash {} -> False
        PlayerEffect.KeywordRiderGrant {} -> False
        PlayerEffect.LoyaltyGrant {} -> False
        PlayerEffect.MayTapForMana {} -> False
        PlayerEffect.CantBeCountered {} -> False
        PlayerEffect.SpellsYouCast {} -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting {} -> False
        PlayerEffect.TargetPastHexproof {} -> False
        PlayerEffect.DamageCantBePrevented {} -> False
        PlayerEffect.DamageCantBeRedirected {} -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries {} -> False
        PlayerEffect.SearchesTopOfLibraries {} -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade {} -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands {} -> False
        PlayerEffect.PlayAsCopy {} -> False
        PlayerEffect.CastFrom {} -> False
        PlayerEffect.PlayLandsFrom {} -> False
        PlayerEffect.PlotFrom {} -> False
        PlayerEffect.PayRatherThanManaCost {} -> False
        PlayerEffect.CantGetCounters {} -> False
        PlayerEffect.StateCoinFlip {} -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes (ExtraVotes.Mandatory _) -> False
        PlayerEffect.AdditionalVotes (ExtraVotes.Optional _) -> True
        PlayerEffect.AdditionalSurveilCards _ -> True
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
      rowOf (source, effect) = case RowSource.object source of
        Just oid | offered effect -> Just (oid, effect)
        _ -> Nothing
   in Maybe.mapMaybe rowOf (applying pid gs)

-- CR 702.85b: the "as you cascade" actions `pid` may take, each its row's
-- source and the Filter of the exiled card it may put onto the battlefield
-- tapped (Averna, the Chaos Bloom). One per row, in timestamp order, each asked
-- on its own.
cascadeActions :: PlayerId.PlayerId -> GameState.GameState -> [(Maybe ObjectId.ObjectId, Filter.Type.Filter Keyword.Type.Keyword)]
cascadeActions pid gs =
  let grantOf effect = case effect of
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands {} -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize {} -> Nothing
        PlayerEffect.IncreaseMaximumHandSize {} -> Nothing
        PlayerEffect.IncreaseDevotion {} -> Nothing
        PlayerEffect.ReduceMaximumHandSize {} -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough {} -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.HasProtectionFrom {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash {} -> Nothing
        PlayerEffect.KeywordRiderGrant {} -> Nothing
        PlayerEffect.LoyaltyGrant {} -> Nothing
        PlayerEffect.MayTapForMana {} -> Nothing
        PlayerEffect.CantBeCountered {} -> Nothing
        PlayerEffect.SpellsYouCast {} -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting {} -> Nothing
        PlayerEffect.TargetPastHexproof {} -> Nothing
        PlayerEffect.DamageCantBePrevented {} -> Nothing
        PlayerEffect.DamageCantBeRedirected {} -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries {} -> Nothing
        PlayerEffect.SearchesTopOfLibraries {} -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade criterion -> Just criterion
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands {} -> Nothing
        PlayerEffect.PlayAsCopy {} -> Nothing
        PlayerEffect.CastFrom {} -> Nothing
        PlayerEffect.PlayLandsFrom {} -> Nothing
        PlayerEffect.PlotFrom {} -> Nothing
        PlayerEffect.PayRatherThanManaCost {} -> Nothing
        PlayerEffect.CantGetCounters {} -> Nothing
        PlayerEffect.StateCoinFlip {} -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe (\(source, effect) -> fmap ((,) (RowSource.object source)) (grantOf effect)) (applying pid gs)

-- CR 603.11 / 121.9: the draw-time reveals that apply to `pid`'s @nth@ draw of
-- a turn -- Rowen's first, Booby Trap's every one -- each with the object whose
-- static ability states it -- the object RevealCause.AsDrawnUnder names, so only
-- that object's trigger fires (CR 607.2h). One per row, in timestamp order:
-- God-Eternal Kefnet's ruling (2019-05-03) reveals the card once for each of two
-- Kefnets. Every row's source is an object (`offeredExtras`), so the Maybe
-- dropped here drops nothing.
drawReveals :: PlayerId.PlayerId -> Natural.Type.Natural -> GameState.GameState -> [(ObjectId.ObjectId, DrawReveal.DrawReveal)]
drawReveals pid nth gs =
  let revealOf effect = case effect of
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands {} -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize {} -> Nothing
        PlayerEffect.IncreaseMaximumHandSize {} -> Nothing
        PlayerEffect.IncreaseDevotion {} -> Nothing
        PlayerEffect.ReduceMaximumHandSize {} -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough {} -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.HasProtectionFrom {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash {} -> Nothing
        PlayerEffect.KeywordRiderGrant {} -> Nothing
        PlayerEffect.LoyaltyGrant {} -> Nothing
        PlayerEffect.MayTapForMana {} -> Nothing
        PlayerEffect.CantBeCountered {} -> Nothing
        PlayerEffect.SpellsYouCast {} -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting {} -> Nothing
        PlayerEffect.TargetPastHexproof {} -> Nothing
        PlayerEffect.DamageCantBePrevented {} -> Nothing
        PlayerEffect.DamageCantBeRedirected {} -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries {} -> Nothing
        PlayerEffect.SearchesTopOfLibraries {} -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands {} -> Nothing
        PlayerEffect.PlayAsCopy {} -> Nothing
        PlayerEffect.CastFrom {} -> Nothing
        PlayerEffect.PlayLandsFrom {} -> Nothing
        PlayerEffect.PlotFrom {} -> Nothing
        PlayerEffect.PayRatherThanManaCost {} -> Nothing
        PlayerEffect.CantGetCounters {} -> Nothing
        PlayerEffect.StateCoinFlip {} -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw reveal -> Just reveal
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
      revealing reveal = case DrawReveal.nth reveal of
        Nothing -> True
        Just ordinal -> ordinal == nth
      rowOf (source, effect) = (,) <$> RowSource.object source <*> (revealOf effect >>= \reveal -> if revealing reveal then Just reveal else Nothing)
   in Maybe.mapMaybe rowOf (applying pid gs)

-- CR 401.5 / 400.2 / 406.3 / 708.5: the grants showing this player's hidden cards,
-- each naming whom it shows them to, beside its row (CR 109.5's controller,
-- and the frame its `matching` Filter is read in). Read by
-- Parun.Engine.Shown and Parun.Engine.Visibility.revealedTop, over printedRows taken of
-- this same `gs`.
shownGrantsGiven :: [PrintedRow] -> PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, Shows.Shows)]
shownGrantsGiven printed pid gs =
  let grantOf effect = case effect of
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands {} -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize {} -> Nothing
        PlayerEffect.IncreaseMaximumHandSize {} -> Nothing
        PlayerEffect.IncreaseDevotion {} -> Nothing
        PlayerEffect.ReduceMaximumHandSize {} -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough {} -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.HasProtectionFrom {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash {} -> Nothing
        PlayerEffect.KeywordRiderGrant {} -> Nothing
        PlayerEffect.LoyaltyGrant {} -> Nothing
        PlayerEffect.MayTapForMana {} -> Nothing
        PlayerEffect.CantBeCountered {} -> Nothing
        PlayerEffect.SpellsYouCast {} -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting {} -> Nothing
        PlayerEffect.TargetPastHexproof {} -> Nothing
        PlayerEffect.DamageCantBePrevented {} -> Nothing
        PlayerEffect.DamageCantBeRedirected {} -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries {} -> Nothing
        PlayerEffect.SearchesTopOfLibraries {} -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade {} -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands {} -> Nothing
        PlayerEffect.PlayAsCopy {} -> Nothing
        PlayerEffect.CastFrom {} -> Nothing
        PlayerEffect.PlayLandsFrom {} -> Nothing
        PlayerEffect.PlotFrom {} -> Nothing
        PlayerEffect.PayRatherThanManaCost {} -> Nothing
        PlayerEffect.CantGetCounters {} -> Nothing
        PlayerEffect.StateCoinFlip {} -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows grant -> Just grant
   in Maybe.mapMaybe (\(source, effect) -> (,) source <$> grantOf effect) (applyingGiven printed pid gs)

-- CR 402.2: a player's maximum hand size, normally seven cards. NOT CR 103.5's
-- starting hand size, which is a different seven (Mulligan.openingHand) that
-- this constant deliberately does not share -- the rules keep them apart, and
-- Reliquary Tower changes only one of them.
defaultMaximumHandSize :: Natural.Type.Natural
defaultMaximumHandSize = 7

-- CR 402.2 / 613.11: this player's maximum hand size. Nothing IS "no maximum
-- hand size" (Reliquary Tower) -- never a sentinel, and never a very large
-- number.
--
-- The axis's ONE ordered fold, and the only reader here that could be: CR 613.11
-- applies these effects in timestamp order, and a removal and a set DISAGREE, so
-- the last one applied wins and nothing outvotes it (Reliquary Tower's own ruling
-- names the pair -- a Tower that entered after The Ten Rings leaves the controller
-- with no maximum, and the reverse order leaves them with ten). Every other
-- question in this module folds order-independently, which is why `applying`
-- sorts once for all of them rather than each sorting for itself.
--
-- The fold's SEED and not one more effect applied to a seven: CR 902.5b makes CR
-- 313.6's hand modifier part of what the maximum hand size IS, where CR 613.11's
-- effects are applied to that number afterwards. A vanguard whose modifier is -1
-- beside a Minamo Scrollkeeper leaves a maximum of seven, and beside a Reliquary
-- Tower leaves none at all -- the removal has a number to remove either way.
--
-- A left fold from CR 402.2's seven rather than a search for the newest effect:
-- "applied in timestamp order" is a sequence of edits to one value, and reading
-- only the last one would be a different rule for the two ADJUSTING arms, which
-- compose with what they find instead of replacing it (Minamo Scrollkeeper's
-- "increased by one", Gnat Miser's "reduced by one").
--
-- Those two adjust the Maybe rather than reaching past it, which is the whole of
-- how they meet a removal: fmap over Nothing is Nothing, so an adjustment applied
-- after Reliquary Tower has nothing to adjust and the player still has no maximum
-- (Reliquary Tower's own ruling). Applied after a set, it adjusts the number that
-- was set.
--
-- CR 107.1b is the reduction's floor: the calculation determining a maximum hand
-- size cannot yield a negative number, and no exception in that rule is a hand
-- size. Written as a comparison rather than as Natural subtraction, which would
-- throw rather than floor. A set's quantity takes the same floor, and reads 0
-- where it cannot be determined, perEachCount's posture.
--
-- A set's quantity is read live against the row's source, with the row's
-- controller as CR 109.5's "you" (CR 611.3a): Winter, Misanthropic Guide's
-- count of card types in ITS controller's graveyard, which
-- data/scenarios/winter-misanthropic-guide-*.json prove. Every row carries a
-- source object (printedRows, storedSource), so reading 0 without one is a
-- fence. A stored row is read live too, where CR 608.2h would fix the number as
-- it began: Scryfall o:"maximum hand size is equal to", 2026-11-15, finds only
-- static abilities (Midnight Oil, Winter).
maximumHandSize :: PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Type.Natural
maximumHandSize pid gs =
  let apply current (source, effect) = case effect of
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize limit -> Just (rowQuantity pid source limit gs)
        PlayerEffect.IncreaseMaximumHandSize extra -> fmap (extra +) current
        PlayerEffect.ReduceMaximumHandSize fewer -> fmap (\limit -> if fewer >= limit then 0 else limit - fewer) current
        PlayerEffect.IncreaseDevotion _ -> current
        PlayerEffect.CantCastSpells -> current
        PlayerEffect.CantActivateAbilities {} -> current
        PlayerEffect.CantCastMoreThan {} -> current
        PlayerEffect.ModifyCost {} -> current
        PlayerEffect.AlternativeKeywordCost {} -> current
        PlayerEffect.PlayAdditionalLands _ -> current
        PlayerEffect.DontLoseUnspentMana {} -> current
        PlayerEffect.LoseLifeForUnspentMana -> current
        PlayerEffect.MayPayLifeForMana {} -> current
        PlayerEffect.MayPayLifeForSymbol _ -> current
        PlayerEffect.SpendManaAsThough _ -> current
        PlayerEffect.CantBeTargetedBy {} -> current
        PlayerEffect.CastAsThoughItHadFlash {} -> current
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> current
        PlayerEffect.KeywordRiderGrant _ -> current
        PlayerEffect.LoyaltyGrant _ -> current
        PlayerEffect.MayTapForMana _ -> current
        PlayerEffect.CantBeCountered _ -> current
        PlayerEffect.SpellsYouCast _ _ -> current
        PlayerEffect.AdaptIgnoringCounters _ -> current
        PlayerEffect.RestrictTargeting _ -> current
        PlayerEffect.TargetPastHexproof _ -> current
        PlayerEffect.DamageCantBePrevented _ -> current
        PlayerEffect.DamageCantBeRedirected _ -> current
        PlayerEffect.DamageAsThoughSourceHad {} -> current
        PlayerEffect.CantSearchLibraries _ -> current
        PlayerEffect.SearchesTopOfLibraries _ -> current
        PlayerEffect.HasProtectionFrom _ -> current
        PlayerEffect.StateBasedActionDoesntApply _ _ -> current
        PlayerEffect.CantSetSchemesInMotion -> current
        PlayerEffect.PhasesReversed -> current
        PlayerEffect.BlankPlanarDieRollsAreChaos -> current
        PlayerEffect.DrawsFromBottom -> current
        PlayerEffect.TurnOrderReversed -> current
        PlayerEffect.DrawsDuringDrawSteps _ -> current
        PlayerEffect.EntriesTrigger _ -> current
        PlayerEffect.BearersTrigger _ -> current
        PlayerEffect.ControlledWhileSearching -> current
        PlayerEffect.BlocksFromPiles -> current
        PlayerEffect.YouChoose _ _ -> current
        PlayerEffect.ExilesFoundWhileSearching -> current
        PlayerEffect.CantAttackWithCreatures _ -> current
        PlayerEffect.CostToAttack _ -> current
        PlayerEffect.CostToBlock _ -> current
        PlayerEffect.CantCastMatching {} -> current
        PlayerEffect.PutTappedAsYouCascade _ -> current
        PlayerEffect.CastOnlyAtSorcerySpeed -> current
        PlayerEffect.MayForetellDuringAnyTurn -> current
        PlayerEffect.CantPlayLands _ -> current
        PlayerEffect.PlayAsCopy _ -> current
        PlayerEffect.CastFrom _ -> current
        PlayerEffect.PlayLandsFrom _ -> current
        PlayerEffect.PlotFrom _ -> current
        PlayerEffect.PayRatherThanManaCost _ -> current
        PlayerEffect.CantGetCounters _ -> current
        PlayerEffect.StateCoinFlip _ -> current
        PlayerEffect.ModifyDieRoll _ -> current
        PlayerEffect.AdditionalVotes _ -> current
        PlayerEffect.AdditionalSurveilCards _ -> current
        PlayerEffect.Cant _ -> current
        PlayerEffect.RevealsDraw _ -> current
        PlayerEffect.Precluded _ -> current
        PlayerEffect.Shows _ -> current
   in Foldable.foldl' apply (Just (Vanguard.handSize defaultMaximumHandSize pid gs)) (applying pid gs)

-- CR 500.5 / 106.4 / 613.11: which of the unspent mana in this player's pool do
-- they keep as a step or phase ends (Upwelling, Omnath Locus of Mana)? The typed
-- question Parun.Engine.Mana.emptiedManaPools asks, so the turn-based action of CR
-- 703.4q never learns which effect answered it.
--
-- A PER-UNIT predicate rather than a Bool about the whole pool, because CR 106.4
-- says the player loses "this mana" and a card may name only some of it: Omnath,
-- Locus of Mana
-- keeps green and drops the rest of the same pool. The pid and the state are
-- taken FIRST so a caller sweeping a pool resolves the applicable effects once
-- and asks the units afterwards.
--
-- A DISJUNCTION over the applicable effects: two retention effects that name
-- different mana are not in conflict, so a unit either effect keeps is kept, and
-- an empty list keeps nothing. CR 613.11's timestamp order has nothing to order
-- here -- unlike a cost adjustment, no answer depends on which ran first.
--
-- Read LIVE through `applying`, like every other question here, so an Upwelling
-- destroyed earlier in the step is simply not found and the pools empty with
-- nothing to unwind (CR 604.2).
--
-- NOT the whole of what the pool keeps, and deliberately not. A card that keeps
-- only the mana it just added (Shizuko, Caller of Autumn) says different things
-- about two manas of one pool, which no player-axis filter can express, so its
-- retention rides the UNIT instead (Parun.Types.ManaRetention).
-- Parun.Engine.Mana.emptiedManaPools takes the disjunction of the two carriers.
--
-- Only the rows naming NO type. One that names a type keeps nothing as it is:
-- it replaces the loss (lostManaBecomes below), so there must be a loss first.
keepsUnspentMana :: PlayerId.PlayerId -> GameState.GameState -> ManaUnit.ManaUnit -> Bool
keepsUnspentMana pid gs =
  let named = Maybe.mapMaybe (\row -> case row of (_, names, Nothing) -> Just names; (_, _, Just _) -> Nothing) (unspentManaRows pid gs)
   in \unit -> Foldable.any (\names -> names unit) named

-- CR 614.1a / Ozai, the Phoenix King: the types a unit of mana this player would
-- lose becomes instead, each with the object whose effect says so, none where
-- the loss stands. Asked wherever a player loses unspent mana, CR 500.5's sweep
-- or an effect's (Mana Short), the sentence naming no occasion.
--
-- One entry per TYPE, in timestamp order: two effects naming one type are
-- indistinguishable, and two naming different types are CR 616.1's choice,
-- which the caller asks (Parun.Engine.Mana.chooseLossReplacements).
lostManaBecomes :: PlayerId.PlayerId -> GameState.GameState -> ManaUnit.ManaUnit -> [(ManaType.ManaType, Maybe ObjectId.ObjectId)]
lostManaBecomes pid gs =
  let rows = Maybe.mapMaybe (\row -> case row of (source, names, Just becomes) -> Just (names, (becomes, RowSource.object source)); (_, _, Nothing) -> Nothing) (unspentManaRows pid gs)
   in \unit -> ListUtils.nubOrdOn fst (fmap snd (filter (\row -> fst row unit) rows))

-- The applicable PlayerEffect.DontLoseUnspentMana rows, THE read both questions
-- above share.
unspentManaRows :: PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, ManaUnit.ManaUnit -> Bool, Maybe ManaType.ManaType)]
unspentManaRows pid gs =
  let keeps effect = case effect of
        PlayerEffect.DontLoseUnspentMana f becomes -> Just (f, becomes)
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe (\(source, effect) -> fmap (\(f, becomes) -> (source, ManaFilter.matches f, becomes)) (keeps effect)) (applying pid gs)

-- CR 500.5 / 119.3 / Yurlok of Scorch Thrash: does this player lose life for the
-- unspent mana rule 500.5's sweep is about to take? The typed question
-- Parun.Engine.Mana.emptyManaPools asks beside the keepsUnspentMana its sweep
-- asks, so the
-- turn-based action of CR 703.4q never learns which effect answered it.
--
-- A BOOL about the whole pool, where its neighbour is a per-unit predicate, and
-- why the carrier takes no payload: the printed sentence charges for "that much"
-- and names no mana, so there is nothing to ask a unit and nothing to narrow by.
-- HOW MUCH is what the sweep removed, which the caller alone knows.
--
-- A DISJUNCTION, which is the card's own ruling -- "multiple Yurloks on the
-- battlefield won't cause additional life loss" -- so a second applicable effect
-- changes no answer and CR 613.11's timestamp order has nothing to order.
--
-- Read LIVE through `applying`, so a Yurlok that left the battlefield during the
-- step charges nobody (CR 604.2).
losesLifeForUnspentMana :: PlayerId.PlayerId -> GameState.GameState -> Bool
losesLifeForUnspentMana pid gs =
  let charges effect = case effect of
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost _ -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> True
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any (charges . snd) (applying pid gs)

-- CR 119.7: does an effect say this player can't gain life? The typed question
-- Parun.Engine.Event.Propose.resolveLifeGain asks at CR 614.1's funnel, so that module
-- never sees a PlayerEffect constructor.
--
-- A STATIC RESTRICTION rather than a replacement, which is why the answer is
-- consulted AHEAD of the proposal: CR 119.7's last clause says a replacement
-- effect that would replace the gain "won't do anything", and a row ordered and
-- spent by CR 616.1 could not produce that.
--
-- CR 810.9g: asked of every player sharing this one's life total
-- (Game.lifeSharers), since a teammate who can't gain life stops the team.
prohibitsGainingLife :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsGainingLife pid gs = Foldable.any (\member -> forbids (== ForbiddenAct.GainLife) member gs) (Game.lifeSharers pid gs)

-- CR 101.2 / 614.17: does an effect say `pid` can't perform an act `reaches`
-- names? The one reading of PlayerEffect.Cant, behind prohibitsGainingLife,
-- prohibitsLosingLife, prohibitsMore, prohibitsPayingLife and
-- prohibitsBecomingMonarch, which say who else is asked.
--
-- A DISJUNCTION, CR 101.2's posture: one applicable "can't" outranks every
-- permission, so a second changes no answer and CR 613.11's timestamp order has
-- nothing to order. Read LIVE through `applying` (CR 604.2).
forbids :: (ForbiddenAct.ForbiddenAct -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> Bool
forbids reaches pid live =
  let -- CR 614.17a: with what left in the event an entry under way is in.
      gs = Game.entryBoard live
      prohibits effect = case effect of
        PlayerEffect.Cant forbidden -> reaches forbidden
        -- Every other arm is about casting, playing, targeting, countering,
        -- searching, paying, keeping mana, rule 702 protection or how a coin
        -- flip came out, and forbids no act of CR 119.4b's, 119.7's, 119.8's,
        -- 121.3's or 726.1's -- LoseLifeForUnspentMana included, which CHARGES life rather
        -- than saying anything about whether a charge may land.
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost _ -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any (prohibits . snd) (applying pid gs)

-- CR 119.8: does an effect say this player can't lose life for this cause?
-- prohibitsGainingLife one direction over, read by
-- Parun.Engine.Event.Core.resolveLifeLoss ahead of its proposal and by
-- Event.canPayLife, which rule 119.8's last sentence makes refuse every amount
-- but CR 119.4b's 0.
--
-- CR 120.3a is what makes this reach DAMAGE: damage dealt to a player causes
-- that player to lose life, and it is the RESULT that this stops. The damage is
-- still dealt, so a lifelink gain, a wither counter and an infect poison counter
-- all still happen -- Parun.DamageSpec's Platinum Emperion case is the proof.
--
-- CR 810.9h: asked of every player sharing this one's life total, the
-- prohibitsGainingLife reading; data/scenarios/team/cr-810-9h-* prove it. One
-- cause's effect (Archon of Coronation's "damage doesn't cause you to lose
-- life") does not say the player can't lose life, so it is asked of this player
-- alone (CR 810.9): data/scenarios/team/cr-810-9-archon-of-coronation-* proves it.
prohibitsLosingLife :: LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsLosingLife cause pid gs =
  Foldable.any (\member -> forbids (== ForbiddenAct.LoseLife Nothing) member gs) (Game.lifeSharers pid gs)
    || forbids (== ForbiddenAct.LoseLife (Just cause)) pid gs

-- CR 121.3 / 614.17: does an effect say this player can't draw another card?
-- Read by Parun.Engine.Event.Core.drawCardSpentReturning AHEAD of its proposal, since
-- CR 614.17c lets no replacement effect modify an event that can't happen.
-- data/scenarios/cant-draw proves each.
prohibitsDrawing :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsDrawing = prohibitsMore LimitedAct.Draw 1

-- CR 121.1: does this player draw from the bottom of their library (River
-- Song)? Read by Parun.Engine.Event.Core.nextDraw alone, so the event stays a
-- draw to every replacement, limit and trigger.
drawsFromBottom :: PlayerId.PlayerId -> GameState.GameState -> Bool
drawsFromBottom pid gs = Foldable.any ((== PlayerEffect.DrawsFromBottom) . snd) (applying pid gs)

-- CR 101.2: does an effect say this player can't perform the act this many
-- more times this turn? Read for Draw at 1 by prohibitsDrawing, rule 121.2b's
-- individual draw, and at the number offered by
-- Parun.Engine.Resolve.Common.effectIsImpossible, the choice the same rule
-- withholds, and at a cost's draws by Parun.Engine.Cost.jointlyPayable;
-- for Venture at 1 by Parun.Engine.Dungeon.venture. Per player: CR 810 shares
-- life totals and poison, not draws or ventures.
--
-- A Draw limit counts TurnRegisters.drawsThisTurn, the cards this player has
-- DRAWN this turn: one drawn before the effect began counts (Narset, Parter of
-- Veils's 2019-05-03 ruling) and a draw a replacement took does not (Spirit of
-- the Labyrinth's 2014-02-01 ruling). A Venture limit counts the turn's
-- GameEvent.VentureMarkerEntered of this player's, one per venture that moved
-- their marker (docs/decisions/which-ventures-keen-eared-sentry-counts.md).
prohibitsMore :: LimitedAct.LimitedAct -> Natural.Type.Natural -> PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsMore act count pid gs =
  let done = case act of
        LimitedAct.Draw -> maybe 0 Natural.length (Map.lookup pid (Turn.drawsThisTurn gs))
        LimitedAct.Venture ->
          Natural.length
            ( do
                GameEvent.VentureMarkerEntered entered <- fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
                Monad.guard (VentureMarkerEntered.player entered == pid)
                pure ()
            )
      reaches forbidden = case forbidden of
        ForbiddenAct.MoreThanEachTurn limited limit -> limited == act && done + count > limit
        ForbiddenAct.GainLife -> False
        ForbiddenAct.LoseLife _ -> False
        ForbiddenAct.PayToCastOrActivate {} -> False
        ForbiddenAct.BecomeMonarch -> False
        ForbiddenAct.CausedTo {} -> False
        ForbiddenAct.BlockWithMoreThan _ -> False
   in forbids reaches pid gs

-- CR 119.4b / 601.2h / 602.2b: does an effect say `pid` can't pay life toward
-- the cost `subject` names? A spell's, and an activated ability's of the kind
-- the effect names: Karn's Sylex leaves a mana ability's payable, Yasharn,
-- Implacable Earth does not (its 2020-09-25 ruling's Lithoform Blight). A
-- special action's and CR 118.12's resolution-time payment stay payable, Karn's
-- Sylex's 2022-09-09 rulings and Yasharn's. Read by
-- Parun.Engine.Mana.canPayCommittingGiven, which every payability question
-- about a cast's or a non-mana activation's life reaches, by
-- Parun.Engine.Cost.manaActivationsOn for a mana ability's, and by
-- Parun.Engine.Cost.withoutForbiddenPayments, which refuses the payment itself.
prohibitsPayingLife :: PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsPayingLife subject pid gs =
  let reaches forbidden = case forbidden of
        ForbiddenAct.PayToCastOrActivate ForbiddenPayment.PayingLife which -> paymentReaches which subject
        ForbiddenAct.PayToCastOrActivate (ForbiddenPayment.Sacrificing _) _ -> False
        ForbiddenAct.GainLife -> False
        ForbiddenAct.LoseLife _ -> False
        ForbiddenAct.MoreThanEachTurn {} -> False
        ForbiddenAct.BecomeMonarch -> False
        ForbiddenAct.CausedTo {} -> False
        ForbiddenAct.BlockWithMoreThan _ -> False
   in forbids reaches pid gs

-- CR 509.1b / 611.2a: the most creatures each effect in force lets `pid` block
-- with (Mirri, Weatherlight Duelist), for
-- Parun.Engine.CombatRestriction.playerBlockLimit.
blockerLimits :: PlayerId.PlayerId -> GameState.GameState -> [Natural.Type.Natural]
blockerLimits pid gs = do
  (_, PlayerEffect.Cant (ForbiddenAct.BlockWithMoreThan limit)) <- applying pid gs
  pure limit

-- CR 609.1 / 101.2: which objects an effect says `pid` can't be caused to
-- perform `act` on by the spell or ability `cause` names (Tamiyo, Collector of
-- Tales; The Master, Multiplied), each Filter read from the row that printed
-- it. Nothing where no effect speaks to this act and cause. The scope is
-- anchored to `pid`, prohibitsSearching's cause axis. Read with Scratch.causing
-- by Parun.Engine.Event's sacrifice, discard and exile funnels and by
-- Parun.Engine.Cost.withoutForbiddenPayments for CR 118.12's payment, and with
-- the resolving spell's or ability's ahead of a CR 608.2d choice of what to act on
-- (Parun.Engine.Resolve.Common.causable). A cost to cast or activate causes
-- nothing (Cost.payComponent), and neither does CR 514.1's cleanup discard, so
-- Tamiyo's rulings of 2019-05-03 leave both.
--
-- Partially applied: the rows are gathered once for every object asked.
forbiddenCausing :: CausedAct.CausedAct -> PlayerId.PlayerId -> Cause.Cause -> GameState.GameState -> Maybe (ObjectId.ObjectId -> Bool)
forbiddenCausing act pid cause gs =
  let rows = do
        (source, PlayerEffect.Cant (ForbiddenAct.CausedTo causing)) <- applying pid gs
        Monad.guard (ForbiddenCausing.act causing == act)
        Monad.guard (Foldable.all (\kind -> Cause.kind cause == Just kind) (ForbiddenCausing.sourceKind causing))
        Monad.guard (inScope (Cause.controller cause) pid gs (ForbiddenCausing.cause causing))
        pure (source, ForbiddenCausing.matching causing)
   in case rows of
        [] -> Nothing
        _ -> Just (\oid -> Foldable.any (\(source, matching) -> matchesObjectFor pid source matching oid gs) rows)

-- CR 701.21a / 601.2h / 602.2b: which permanents an effect says `pid` can't
-- sacrifice toward the cost `subject` names (Yasharn, Implacable Earth's
-- "nonland permanents"), each Filter read from the row that printed it, as
-- prohibitsPlayingLand reads CantPlayLands'. Nothing where no effect forbids a
-- sacrifice toward this subject, so a caller asks nothing per permanent.
-- prohibitsPayingLife's subjects, for its reasons.
--
-- Partially applied: the rows are gathered once for every permanent asked.
forbiddenSacrifices :: PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> GameState.GameState -> Maybe (ObjectId.ObjectId -> Bool)
forbiddenSacrifices subject pid gs =
  let rows = do
        (source, PlayerEffect.Cant (ForbiddenAct.PayToCastOrActivate (ForbiddenPayment.Sacrificing criterion) which)) <- applying pid gs
        Monad.guard (paymentReaches which subject)
        pure (source, criterion)
   in case rows of
        [] -> Nothing
        _ -> Just (\oid -> Foldable.any (\(source, criterion) -> matchesObjectFor pid source criterion oid gs) rows)

-- CR 601.2h / 602.2b: whether a PayToCastOrActivate naming this kind of
-- activated ability (every kind where Nothing) reaches the payment `subject`
-- names. Every cast; none of CR 116.2's special actions nor CR 118.12's
-- resolution-time payment, neither casting a spell nor activating an ability.
paymentReaches :: Maybe AbilityKind.AbilityKind -> PaymentSubject.PaymentSubject -> Bool
paymentReaches which subject = case subject of
  PaymentSubject.Casting _ _ -> True
  PaymentSubject.Activating _ kind _ _ _ -> case which of
    Nothing -> True
    Just named -> named == kind
  PaymentSubject.Unlocking _ -> False
  PaymentSubject.TurningFaceUp {} -> False
  PaymentSubject.Foretelling _ -> False
  PaymentSubject.SettingAside _ _ -> False
  PaymentSubject.ForNeither _ _ -> False

-- CR 104.2b / 104.3: does an effect say this player can't win, or can't lose,
-- the game? Read by Parun.Engine.Sba's CR 704.5 losses and Parun.Engine.Resolve.Effect's
-- CR 104.3e LoseGame and CR 104.2b WinGame arms, and by Parun.Engine.Departure for
-- CR 104.3i's emperor's team. CR 104.2a's win when every
-- opponent has left "overrides all effects that would preclude" it, so
-- Parun.Engine.Departure.outcomeAfterLeaving asks nothing; nor does CR 104.3a's
-- concession.
--
-- CR 810.8a: in Two-Headed Giant an effect saying a player can't win or can't
-- lose says it of their whole team, so this asks every member, the reading
-- Parun.Engine.Game.counterSharers gives a team's poison.
precludes :: GameOutcome.GameOutcome -> PlayerId.PlayerId -> GameState.GameState -> Bool
precludes outcome pid gs =
  let says effect = case effect of
        PlayerEffect.Precluded precluded -> precluded == outcome
        -- Every other arm is about casting, playing, targeting, countering,
        -- searching, paying, keeping mana, rule 702 protection, how a coin flip
        -- came out, life or showing or revealing cards. CR 104.2b's and 104.3's outcomes are
        -- none of those -- Cant LoseLife included, which leaves a player's life
        -- total where it is but says nothing of CR 104.3b's loss.
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost _ -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        PlayerEffect.CantBeCountered _ -> False
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.Shows _ -> False
      team = Game.teams gs
      members =
        pid : filter (\other -> GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match gs)) && Teams.sameTeam team pid other) (GameState.seating gs)
   in Foldable.any (\member -> Foldable.any (says . snd) (applying member gs)) members

-- CR 609.4b / 613.11: the clauses saying what this player may spend their mana
-- as though it were (Celestial Dawn). The typed question Parun.Engine.Mana asks
-- at its funnel, so that module never sees a PlayerEffect constructor.
--
-- The CLAUSES and not an answer, because the answer is per-mana and this is
-- per-player: Parun.Engine.Mana.spendableAs folds them against one mana type,
-- which is where the ManaFilter and CR 106.1b's types belong. Taking pid and the
-- state FIRST, as keepsUnspentMana does, so a caller resolving one payment
-- gathers the effects once.
--
-- Read LIVE through `applying`, like every other question here, so a Celestial
-- Dawn destroyed with a payment half made is simply not found (CR 604.2).
--
-- No ordering. CR 613.11 sorts continuous effects by timestamp, and there is
-- nothing here to sort: `spendableAs` unions what the applicable clauses permit,
-- and union does not care which ran first.
spendManaAsThoughRows :: PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, SpendManaAsThough.SpendManaAsThough)]
spendManaAsThoughRows pid gs =
  let spends effect = case effect of
        -- A mana-cost clause speaks about a cost's demands, not a supply
        -- (SpendManaAsThough.manaCost): manaCostGrants reads it.
        PlayerEffect.SpendManaAsThough clause
          | SpendManaAsThough.manaCost clause -> Nothing
          | otherwise -> Just clause
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe (\(source, effect) -> fmap ((,) source) (spends effect)) (applying pid gs)

-- CR 609.4b's clauses that speak about every payment this player makes, whatever
-- it is for.
spendManaAsThough :: PlayerId.PlayerId -> GameState.GameState -> [SpendManaAsThough.SpendManaAsThough]
spendManaAsThough pid gs = spendManaAsThoughEvery (spendManaAsThoughRows pid gs)

-- spendManaAsThough given spendManaAsThoughRows' own answer.
spendManaAsThoughEvery :: [(RowSource.RowSource, SpendManaAsThough.SpendManaAsThough)] -> [SpendManaAsThough.SpendManaAsThough]
spendManaAsThoughEvery = filter ((== SpendScope.EveryPayment) . SpendManaAsThough.scope) . fmap snd

-- CR 609.4b / 113.6d: spendManaAsThough plus, for a payment casting a spell,
-- the clauses naming that spell (Vizier of the Menagerie's "to cast creature
-- spells", read as CR 601.2b's announcement left it, so a bestowed spell is no
-- creature spell) and the clauses its own abilities state about the mana spent to
-- cast it (Tome of the Infinite's perpetual grant), read off its live projection.
-- CR 601.2a has the spell on the stack under `pid` by the time it is paid for,
-- and a perpetual grant reaches it in the hand too, which is where the castability
-- gate asks. The scenario
-- a-printed-spellbook-is-offered-whole-and-the-card-randomness-named-is-the-one
-- proves it.
--
-- For a payment activating an ability, the clauses naming its source instead
-- (CR 602.2b; Agatha's Soul Cauldron's "to activate abilities of creatures you
-- control"), a mana ability's own cost included. data/scenarios'
-- agatha-s-soul-cauldron-pays-a-creature-s-activation-as-any-color proves it.
spendManaAsThoughFor :: PlayerId.PlayerId -> PaymentSubject.PaymentSubject -> GameState.GameState -> [SpendManaAsThough.SpendManaAsThough]
spendManaAsThoughFor pid subject gs = spendManaAsThoughForGiven (spendManaAsThough pid gs) pid subject gs

-- The same clauses given `spendManaAsThough pid gs`'s own answer, which every
-- subject but a cast or an activation is.
spendManaAsThoughForGiven :: [SpendManaAsThough.SpendManaAsThough] -> PlayerId.PlayerId -> PaymentSubject.PaymentSubject -> GameState.GameState -> [SpendManaAsThough.SpendManaAsThough]
spendManaAsThoughForGiven general pid subject gs = case subject of
  PaymentSubject.Casting oid _ -> spendManaAsThoughCasting (Projection.project oid gs) pid oid gs
  PaymentSubject.Activating oid _ named _ _ -> general <> spendManaAsThoughActivating (spendManaAsThoughRows pid gs) pid oid (Binding.acquiredSource =<< named) gs
  PaymentSubject.Unlocking {} -> general
  PaymentSubject.TurningFaceUp {} -> general
  PaymentSubject.Foretelling {} -> general
  PaymentSubject.SettingAside {} -> general
  PaymentSubject.ForNeither _ _ -> general

-- spendManaAsThoughFor's clauses for a cast of `oid`, `here` being its
-- Projection.project on `gs`.
spendManaAsThoughCasting :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [SpendManaAsThough.SpendManaAsThough]
spendManaAsThoughCasting here pid oid gs =
  let view = Projection.viewOfObject oid gs
      namesSpell context clause = case SpendManaAsThough.scope clause of
        SpendScope.EveryPayment -> True
        SpendScope.Casting spell -> Filter.matches context view spell
        SpendScope.Activating _ -> False
   in ( do
          (source, clause) <- spendManaAsThoughRows pid gs
          Monad.guard (namesSpell (contextFor (Just pid) source gs) clause)
          pure clause
      )
        <> filter (\clause -> not (SpendManaAsThough.manaCost clause) && namesSpell (Filter.contextIn gs (Just pid) Nothing) clause) (PC.grantedSpendManaAsThough here)

-- CR 609.4b / 602.2b: the clauses among `rows` (spendManaAsThoughRows' own
-- answer) naming an activation of an ability of `oid` lent by `lender`
-- (Binding.acquiredSource of its name), or by nothing. Lazy in the source's
-- view, so a board with no such clause reads nothing.
--
-- CR 613.1f: a clause about lent abilities reads the card that lent the
-- ability, so an ability `oid` has from anywhere else is no ability it names.
-- data/scenarios'
-- drana-and-linvala-pays-a-lent-ability-and-not-a-granted-one-as-any-color
-- proves it.
--
-- CR 113.7a: a source that a mana ability of the payment took away is read as
-- it last existed, for Parun.Engine.Mana.admitsUnder's reason. data/scenarios'
-- agatha-s-soul-cauldron-still-pays-for-a-creature-sacrificed-for-mana proves it.
-- The lender's half is a fence: Drana and Linvala's is an opponent's creature,
-- which its activator cannot sacrifice for mana (CR 701.21a).
spendManaAsThoughActivating :: [(RowSource.RowSource, SpendManaAsThough.SpendManaAsThough)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> GameState.GameState -> [SpendManaAsThough.SpendManaAsThough]
spendManaAsThoughActivating rows pid oid lender gs =
  let view = Projection.viewOfAbilitySource oid gs
      lentBy context filter' = case lender of
        Just card -> Filter.matches context (Projection.viewOfAbilitySource card gs) filter'
        Nothing -> False
      namesSource (source, clause) = case SpendManaAsThough.scope clause of
        SpendScope.EveryPayment -> False
        SpendScope.Casting _ -> False
        SpendScope.Activating (ActivationScope.MkActivationScope abilitySource lent) ->
          let context = contextFor (Just pid) source gs
           in Filter.matches context view abilitySource && Foldable.all (lentBy context) lent
   in fmap snd (filter namesSource rows)

-- CR 701.6a / 613.11: can this spell or ability on the stack be countered
-- (Spider-Punk, Prowling Serpopard)? The typed question
-- Parun.Engine.Event.Counterspell.counter asks at its funnel, so that module never sees a
-- PlayerEffect constructor.
--
-- Takes the player who controls the VICTIM, which CR 113.8 supplies for the
-- ability half -- "the controller of an activated ability on the stack is the
-- player who activated it" -- and CR 601.2a for the spell half. Never the
-- countering spell's controller: the protection is the victim's.
--
-- Takes the VICTIM's id as well, for the Filter: Prowling Serpopard protects
-- only "creature spells", which is a question about the victim's own
-- characteristics and not about who controls it. Read through the same
-- matchesObject as CR 601.2f's cost adjustments and CR 601.3b's timing
-- permission, so "which objects does this effect name?" has one reading on this
-- axis.
--
-- CR 113.9's other subject needs no case of its own. An ability on the stack has
-- no card behind it -- Game.faceOf answers Nothing for one -- so
-- Projection.viewOfObject hands the matcher an object with no card types and no
-- colours: `And []` is true of it (Spider-Punk still stops a Stifle) and any
-- atom naming a quality is false of it (Prowling Serpopard does not). The rule
-- lives in the card's own filter rather than in a branch here.
--
-- A DISJUNCTION for CR 101.2's reason, the shape every prohibition here takes:
-- one applicable "can't" is enough and nothing outvotes it. CR 613.11's
-- timestamp order has nothing to order, since no answer depends on which ran
-- first.
--
-- Takes the COUNTERER too, the spell or ability object on the stack doing the
-- countering and never its source: Autumn's Veil's "by blue or black spells"
-- leaves an ability from a blue permanent free to counter (its ruling), and
-- that ability's own view has no colour. Its "you" is the victim's controller,
-- the player the row protects.
--
-- Read LIVE through `applying`, like every other question in this module, so a
-- Spider-Punk destroyed earlier in the turn is simply not found (CR 604.2).
cantBeCountered :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
cantBeCountered pid counterer oid gs =
  let stops (source, effect) = case effect of
        PlayerEffect.CantBeCountered prohibition ->
          matchesObjectFrom source (CounterProhibition.countered prohibition) oid gs
            && matchesObjectFor pid source (CounterProhibition.counterers prohibition) counterer gs
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        PlayerEffect.CantBeTargetedBy {} -> False
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        -- Theorist's Proxy's marker: it binds the spell this reads, and stops nothing.
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        -- Autumn's Veil's OTHER clause, which CR 115 reads at targeting.
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        -- Spider-Punk's OTHER sentence, and no part of this answer: CR 615.12
        -- and CR 614.9 are about a damage event and CR 701.6a about an object on
        -- the stack. The two travel together on one card and share nothing.
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFromBottom -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any stops (applying pid gs)

-- CR 115 / 101.2 / 613.11: the targeting restrictions among one player's rows
-- (Autumn's Veil), each with its row's source -- the permanents that player
-- controls which the restriction names can't be targeted. Parun.Engine.Target
-- gathers them once per slot and hands them to `forbidsTargeting`, so that
-- module never sees a PlayerEffect constructor.
targetingRestrictions :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> [(RowSource.RowSource, TargetRestriction.TargetRestriction (Filter.Type.Filter Keyword.Type.Keyword))]
targetingRestrictions =
  let restriction (source, effect) = fmap ((,) source) $ case effect of
        PlayerEffect.RestrictTargeting r -> Just r
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
   in Maybe.mapMaybe restriction

-- CR 115 / 101.2: may a spell or ability of `kind`, whose projection is
-- `aimerView`, NOT target `candidate`, which `pid` controls, under `pid`'s
-- targetingRestrictions? The aimers are matched against the aiming object's
-- view as Parun.Engine.TargetRestriction.stops matches Karplusan Strider's. Both
-- filters' "you" is the effect's controller (CR 109.5, RowSource.controller),
-- `pid` only where the row has none: Vines of Vastwood on an opponent's creature
-- stops the caster's opponents, which
-- data/scenarios/vines-of-vastwood-on-an-opponents-creature-stops-its-controller-and-not-the-caster.json
-- proves.
--
-- Read live at every target choice and every CR 608.2b recheck, so a creature
-- `pid` gains control of after Autumn's Veil resolved is covered (CR 611.2c:
-- the effect changes the rules, not the creatures).
forbidsTargeting :: [(RowSource.RowSource, TargetRestriction.TargetRestriction (Filter.Type.Filter Keyword.Type.Keyword))] -> PlayerId.PlayerId -> StackObjectKind.StackObjectKind -> Filter.View -> ObjectId.ObjectId -> GameState.GameState -> Bool
forbidsTargeting restrictions pid kind aimerView candidate gs =
  Foldable.any
    ( \(source, r) ->
        let you = Maybe.fromMaybe pid (RowSource.controller source)
         in TargetRestriction.kind r == kind
              && matchesObjectFor you source (TargetRestriction.affected r) candidate gs
              && Filter.matches (contextFor (Just you) source gs) aimerView (TargetRestriction.aimers r)
    )
    restrictions

-- CR 702.11e / 702.18a: the hexproof and shroud exemptions among the AIMING
-- player's rows (Detection Tower, Autumn Willow), each with its row's source.
-- Parun.Engine.Target reads them where it asks about either, so that module
-- never sees a PlayerEffect constructor.
hexproofExemptions :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> [(RowSource.RowSource, HexproofExemption.HexproofExemption)]
hexproofExemptions =
  let exemption (source, effect) = fmap ((,) source) $ case effect of
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof e -> Just e
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
   in Maybe.mapMaybe exemption

-- CR 702.11e / 702.18a: may `aimer` target `candidate` as though it didn't
-- have the ability `waived` names? CR 109.5's "you" in the filter is the effect's controller (RowSource.controller),
-- the aimer only where the row has none: Nowhere to Run's "creatures your
-- opponents control" are its controller's opponents' whoever aims, which
-- data/scenarios/nowhere-to-run-lifts-hexproof-only-from-its-controllers-opponents-creatures.json
-- proves. Read live, so a creature an
-- opponent gains control of later in the turn is covered (Detection Tower's
-- third ruling; CR 611.2c).
targetsPastOf :: Untargetable.Untargetable -> [(RowSource.RowSource, HexproofExemption.HexproofExemption)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
targetsPastOf waived exemptions aimer candidate gs =
  Foldable.any
    ( \(source, e) ->
        HexproofExemption.waives e == waived
          && matchesObjectFor (Maybe.fromMaybe aimer (RowSource.controller source)) source (HexproofExemption.permanents e) candidate gs
    )
    exemptions

-- CR 702.11e: may the aiming player target players as though they didn't have
-- hexproof? protectedFromTargeting's `pastHexproof`. A shroud waiver's
-- `players` is dropped: Parun.CardSpec's "no card waives shroud for players".
ignoresPlayerHexproof :: [(RowSource.RowSource, HexproofExemption.HexproofExemption)] -> Bool
ignoresPlayerHexproof = Foldable.any (\(_, e) -> HexproofExemption.players e && HexproofExemption.waives e == Untargetable.Hexproof)

-- CR 615.12 / 613.11: every "damage can't be prevented" effect standing right
-- now (Spider-Punk, Excruciator), each paired with the SOURCE of the ability
-- that says it. The typed question Parun.Engine.Replacement.preventable asks, so
-- neither that module nor Parun.Engine.Event.Core ever sees a PlayerEffect
-- constructor.
--
-- Hands back the PATTERNS rather than a yes/no, because CR 615.12's sentence is
-- about a damage EVENT and the printed narrowings name a quality of one:
-- Excruciator's names its own source. Reading a pattern against an event is CR
-- 615.1's own arithmetic, which Parun.Engine.Replacement.matchesDamagePattern
-- owns for the shields, and one reading of what a DamagePattern means is worth
-- more than a boolean asked here.
--
-- The SOURCE rides out because the pattern's Filter is resolved against it --
-- Filter.IsSource is Excruciator's clause naming the permanent that prints it,
-- and CR 109.5's "you" inside such a filter is that permanent's controller -- and
-- it is the Maybe `applying` already carries. A stored CR 611.2c effect names one
-- too: it is the object that resolved (Lava Burst's own "if Lava Burst would deal
-- damage"), so Filter.IsSource is answerable on both carriers -- the Maybe is the
-- shape Filter.contextFor takes rather than a row that lacks an id.
--
-- Gathered from EVERY still-playing player rather than from one, because
-- `applying` is indexed by player and this effect is not. That reading is EXACT
-- for PlayerScope.Related AnyPlayer, the scope Spider-Punk's possessive-free sentence
-- writes: AnyPlayer is in scope for everybody, so "some player has it applying"
-- and "it applies" are the same fact. Duplicated rows are why the caller folds
-- with `any` and not with a count.
--
-- A narrower scope would make them come apart, and no card may write one:
-- Parun.CardSpec's "no card narrows CR 615.12" lint sweeps both carriers
-- `applying` folds together -- the printed static ability and the stored
-- Effect.AffectPlayers -- and rejects any that pairs this effect with another
-- scope. There is nothing for a scope to select here anyway: CR 615.12's
-- sentence names a damage event, and its narrowings narrow the event rather
-- than the table.
--
-- CR 102.1's departed seats are already excluded, since Game.stillPlaying is
-- what `applying`'s own scope resolution folds over.
--
-- Read LIVE through `applying`, like every other question in this module, so an
-- Excruciator destroyed earlier in the turn simply stops being found and the
-- shields on the board go back to working (CR 604.2).
unpreventable :: GameState.GameState -> [(Maybe ObjectId.ObjectId, DamagePattern.DamagePattern)]
unpreventable gs =
  let says (src, effect) = case effect of
        PlayerEffect.DamageCantBePrevented pattern_ -> Just (RowSource.object src, pattern_)
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
   in Foldable.concatMap (Maybe.mapMaybe says . snd) (applyingEach gs)

-- CR 614.17: the patterns of every "that damage can't be ... dealt instead to
-- another permanent or player" applying right now (Lava Burst), each paired with
-- the SOURCE of the effect that says it. The redirection twin of `unpreventable`
-- above, and a separate gather for the reason its own carrier is a separate arm:
-- the two sentences are separable, so a board carrying one must not answer the
-- other's question.
--
-- Hands back the PATTERNS, `unpreventable`'s posture and for its reason:
-- Lava Burst's sentence is about a damage EVENT and the printed narrowing names its
-- qualities -- Lava Burst's names both its own source and a recipient -- which
-- Parun.Engine.Replacement.matchesDamagePattern already knows how to read.
--
-- What the caller does with a match DIFFERS from the prevention side's, and the
-- rulebook is why: CR 615.12 keeps an inapplicable prevention in the applicable
-- set ("any applicable prevention effects are still applied to it"), where CR
-- 614.9 states no such twin -- its only "the effect does nothing" case is a
-- destination that left the battlefield or a player who left the game. So
-- Parun.Engine.Replacement.applies filters the redirection out of CR 616.1's
-- choice rather than applying it inertly.
--
-- Gathered from EVERY still-playing player, and read LIVE, for the two reasons
-- `unpreventable` gives: PlayerScope.Related AnyPlayer is the only scope a card may
-- pair with this carrier (Parun.CardSpec lints it), so "some player has it
-- applying" and "it applies" are the same fact.
unredirectable :: GameState.GameState -> [(Maybe ObjectId.ObjectId, DamagePattern.DamagePattern)]
unredirectable gs =
  let says (src, effect) = case effect of
        PlayerEffect.DamageCantBeRedirected pattern_ -> Just (RowSource.object src, pattern_)
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
   in Foldable.concatMap (Maybe.mapMaybe says . snd) (applyingEach gs)

-- CR 120.3 / 613.11: the patterns of every "damage is dealt as though its source
-- had" effect applying right now (Phyrexian Unlife, Everlasting Torment), each
-- with the keyword it lends and the SOURCE of the effect that says it.
-- `unpreventable`'s posture and for its reason: the sentence is about a damage
-- event, so the board-wide fold is exact while AnyPlayer is the only scope a card
-- may pair with it (Parun.EffectLintSpec). The row's "as long as" condition is
-- `applying`'s, read live, so Unlife's "0 or less life" is asked as the damage is
-- dealt.
damageAsThough :: GameState.GameState -> [(Maybe ObjectId.ObjectId, DamagePattern.DamagePattern, Keyword.Type.Keyword)]
damageAsThough gs =
  let says (src, effect) = case effect of
        PlayerEffect.DamageAsThoughSourceHad pattern_ keyword -> Just (RowSource.object src, pattern_, keyword)
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
   in Foldable.concatMap (Maybe.mapMaybe says . snd) (applyingEach gs)

-- CR 705.3: every statement in force right now about a coin flip `pid` would
-- flip -- the face it is stated to come up, and whether `pid` is stated to win
-- it. Edgar, King of Figaro is the whole producer.
--
-- A LIST rather than a first or a last, because rule 705.3 puts no limit on how
-- many effects state a result and gives no order for reading them.
-- Parun.Engine.Coin is what combines them, and is where the rule's reading of a
-- disagreement is argued.
--
-- Returns the statements UNFILTERED by Edgar's "the first time ... each turn":
-- that narrowing counts the turn's flips, which is Parun.Engine.Coin's question
-- rather than this module's.
--
-- In timestamp order, `applying`'s order, so a combiner that cares which
-- statement came last can have it.
statedFlips :: PlayerId.PlayerId -> GameState.GameState -> [StatedFlip.StatedFlip]
statedFlips pid gs =
  let says effect = case effect of
        PlayerEffect.StateCoinFlip statement -> Just statement
        PlayerEffect.ModifyDieRoll _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        -- Every other arm is about casting, playing, targeting, countering,
        -- searching, paying, keeping mana, gaining or losing life, or rule 702
        -- protection. CR 705.1's flip is
        -- none of those --
        -- it happens while an instruction that already resolved is being
        -- followed, or inside an entry replacement.
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
   in Maybe.mapMaybe (says . snd) (applying pid gs)

-- CR 706.2's third sentence: every modifier in force right now over a die roll
-- `pid` is about to make from an instruction that knows nothing about it
-- (Clam-I-Am, Wall of Fortune, Night Shift of the Living Dead).
--
-- `statedFlips` above one rule over, and the same division of labour: a LIST
-- rather than a first or a last, because rule 706.2 puts no limit on how many
-- sources modify one roll, and Parun.Engine.Dice is what reads them against the
-- die that came up.
--
-- In timestamp order, `applying`'s order, so a reader that cares which modifier
-- came last can have it. Rule 706.2b gives the ROLLER the pick among competing
-- modifiers rather than the timestamps (Parun.Engine.Dice.pickModifier), which is
-- why nothing here collapses the list.
--
-- Each modifier is TAGGED with the object that states it, `applying`'s own
-- answer, because CR 706.2a's cost is owed by the player that object's "you"
-- names rather than by `pid`: Wall of Fortune reaches every player's roll and
-- charges its own controller. Nothing for a stored carrier with no object behind
-- it, which no printing of this family has (CR 611.2a); Parun.Engine.Dice is what
-- turns the tag into a seat.
rollModifiers :: PlayerId.PlayerId -> GameState.GameState -> [(Maybe ObjectId.ObjectId, ModifiedRoll.ModifiedRoll)]
rollModifiers pid gs =
  let modifies effect = case effect of
        PlayerEffect.ModifyDieRoll modifier -> Just modifier
        PlayerEffect.StateCoinFlip _ -> Nothing
        PlayerEffect.AdditionalVotes _ -> Nothing
        PlayerEffect.AdditionalSurveilCards _ -> Nothing
        PlayerEffect.Cant _ -> Nothing
        PlayerEffect.RevealsDraw _ -> Nothing
        PlayerEffect.Precluded _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.DontLoseUnspentMana {} -> Nothing
        PlayerEffect.LoseLifeForUnspentMana -> Nothing
        PlayerEffect.MayPayLifeForMana {} -> Nothing
        PlayerEffect.MayPayLifeForSymbol _ -> Nothing
        PlayerEffect.SpendManaAsThough _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
        PlayerEffect.RestrictTargeting _ -> Nothing
        PlayerEffect.TargetPastHexproof _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFromBottom -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PayRatherThanManaCost _ -> Nothing
        PlayerEffect.CantGetCounters _ -> Nothing
   in Maybe.mapMaybe (\(source, effect) -> fmap ((,) (RowSource.object source)) (modifies effect)) (applying pid gs)

-- CR 611.2a / Quicken: the one-shot (Expiry.WhenUsed) stored rows `pid` would
-- SPEND by casting `oid` -- every row on castUse's axes that applies to them
-- (`applies`, the readers' own gate, so a row scoped to another seat is neither
-- widened for one player and spent by another) whose criterion matches. WotC's
-- ruling for both flash producers ends the effect "even if you cast it at a
-- time you normally could", so the timing loophole need not have been
-- exercised; and ALL matching rows go together, since two Quickens "will all
-- apply to the very next ... spell you cast".
--
-- Asked, not applied: Parun.Engine.Cast.castSpellWith asks this of the
-- asProposed-stamped PRE-MOVE state -- so the criterion sees the chosen half and
-- CR 708.2a's face-down 2/2, the same view the cast's own gate read -- and hands
-- the rows to `consume` only once CR 601.2h's payment has succeeded, so a
-- rejected or reversed announcement (CR 601.2e, CR 734.1) spends nothing.
-- The scenarios cast-permission/cr-601-2e-a-rejected-cast-leaves-the-grant-standing
-- and cast-permission/cr-708-2a-a-face-down-cast-spends-the-grant-off-the-face-the-gate-read
-- are the proofs.
spentByCast :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ActivePlayerEffect.ActivePlayerEffect]
spentByCast = spentGrants castUse

-- CR 611.2a / 609.4b: the one-shot rows letting `pid` spend mana as though it
-- were mana of any type on the mana cost of `oid` (North Star), which the
-- caster may use up on this spell or keep (manaCostUse).
manaCostGrants :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ActivePlayerEffect.ActivePlayerEffect]
manaCostGrants = spentGrants manaCostUse

-- CR 611.2a: the criterion naming the spells a one-shot row on this axis may
-- be used up by, at its controller's choice as the spell is cast, rather than
-- by the next one cast (castUse): North Star's "for one spell this turn, you
-- may spend mana as though it were mana of any type to pay that spell's mana
-- cost". Nothing on every other axis. Parun.EffectLintSpec reads it too.
manaCostUse :: PlayerEffect.PlayerEffect -> Maybe (Filter.Type.Filter Keyword.Type.Keyword)
manaCostUse effect = case effect of
  PlayerEffect.SpendManaAsThough clause
    | SpendManaAsThough.manaCost clause,
      SpendScope.Casting spell <- SpendManaAsThough.scope clause ->
        Just spell
  _ -> Nothing

-- CR 611.2a: the criterion naming the spells whose CAST uses up a one-shot row
-- on this effect's axis, or Nothing where no cast does: castFlashGrant's axis,
-- CR 601.2f's spell-cost modifier (Hardened Berserker's "the next spell you
-- cast this turn costs {1} less"), spent by the next spell its own Filter names
-- whatever that spell's cost leaves it to take off, CR 118.9's free cast (World
-- War Hulk's "the next red or green creature spell you cast this turn"), spent
-- likewise whichever cost that spell is cast for, and the spell
-- PlayerEffect.SpellsYouCast gives its keywords. The fallthrough is to
-- castFlashGrant, whose own is exhaustive. Parun.EffectLintSpec reads it too: a
-- card may write Duration.UntilUsed on a player effect only on an axis this,
-- manaCostUse or adaptUse answers for.
-- data/scenarios/expiry's "the Berserker's {1} off is used up by the first
-- spell" is the proof.
castUse :: PlayerEffect.PlayerEffect -> Maybe (Filter.Type.Filter Keyword.Type.Keyword)
castUse effect = case effect of
  -- A row reading the spell's TARGETS answers Nothing, so Parun.EffectLintSpec
  -- refuses it a one-shot duration: `matching` alone would spend it on a spell
  -- its target criteria never reached. No card in `data/cards/` writes one.
  PlayerEffect.ModifyCost modifier
    | CostModifier.subject modifier == CostSubject.Spells && Maybe.isNothing (CostModifier.whichTargets modifier) && Maybe.isNothing (CostModifier.perTarget modifier) -> Just (CostModifier.matching modifier)
  -- A grant comparing against a computed number, confined to a zone, limited
  -- to an ordinal or budgeted answers Nothing for the targets' reason: `spells`
  -- alone would spend it on a spell outside its `amount`, `from`, `onlyNth` or
  -- `limit`. No card in `data/cards/` writes one under Duration.UntilUsed.
  PlayerEffect.PayRatherThanManaCost grant
    | Maybe.isNothing (FreeCast.amount grant) && Maybe.isNothing (FreeCast.from grant) && Maybe.isNothing (FreeCast.onlyNth grant) && FreeCast.limit grant == PermissionLimit.Unlimited -> Just (FreeCast.spells grant)
  PlayerEffect.SpellsYouCast criterion _ -> Just criterion
  _ -> fst <$> castFlashGrant effect

-- CR 611.2f: the keywords the stored rows give `oid` as `pid` casts it, one per
-- row and keyword, so two Dark Apostles' rows give two cascades. Read whatever
-- ends the row: a one-shot one is spent beside this (spentByCast), and Yidris,
-- Maelstrom Wielder's stands for every spell cast that turn. Asked of the state
-- spentByCast is asked of, for its reasons.
spellKeywords :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Keyword.Type.Keyword]
spellKeywords pid oid gs = do
  row <- matchingGrants castUse pid oid gs
  PlayerEffect.SpellsYouCast _ keywords <- [ActivePlayerEffect.effect row]
  keywords

-- CR 611.2a / 601.1a's other half: the rows `pid` would spend by playing `oid`
-- as a land. Asked of the pre-move state by Parun.Engine.Engine's Play arm for
-- spentByCast's reason, and consumed once the land has actually moved.
spentByLandPlay :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ActivePlayerEffect.ActivePlayerEffect]
spentByLandPlay = spentGrants (fmap fst . landPlayFlashGrant)

spentGrants :: (PlayerEffect.PlayerEffect -> Maybe (Filter.Type.Filter Keyword.Type.Keyword)) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ActivePlayerEffect.ActivePlayerEffect]
spentGrants useOf pid oid gs = filter (\active -> Expiry.endsAt gs Expiry.Used (ActivePlayerEffect.source active) (ActivePlayerEffect.expiry active)) (matchingGrants useOf pid oid gs)

-- The stored rows applying to `pid` whose criterion on this axis matches `oid`,
-- one-shot or not.
matchingGrants :: (PlayerEffect.PlayerEffect -> Maybe (Filter.Type.Filter Keyword.Type.Keyword)) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ActivePlayerEffect.ActivePlayerEffect]
matchingGrants useOf pid oid gs =
  let matching active =
        standing gs active
          && applies pid (ActivePlayerEffect.controller active) gs (ActivePlayerEffect.scope active)
          && maybe False (\criterion -> matchesObjectFor pid (storedSource active) criterion oid gs) (useOf (ActivePlayerEffect.effect active))
   in filter matching (StoredEffects.playerEffects (GameState.stored gs))

-- CR 701.46a / 609.4: does `oid`, adapting for `pid`, adapt as though it had no
-- +1\/+1 counters on it, and which one-shot rows does that adapt use up? Every
-- matching row applies, and ALL matching one-shot rows go together, spentByCast's
-- reason: each names "the next time", and this is it. Spent whether or not the
-- adapt puts counters: CR 701.46a makes the whole conditional the adapt.
adaptIgnoringCounters :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> (Bool, [ActivePlayerEffect.ActivePlayerEffect])
adaptIgnoringCounters pid oid gs =
  ( Foldable.any (\(src, effect) -> maybe False (\criterion -> matchesObjectFrom src criterion oid gs) (adaptUse effect)) (applying pid gs),
    spentGrants adaptUse pid oid gs
  )

-- CR 611.2a: the criterion naming the permanents whose ADAPT uses up a one-shot
-- row on this effect's axis, castUse's counterpart. Parun.EffectLintSpec reads
-- it beside castUse.
adaptUse :: PlayerEffect.PlayerEffect -> Maybe (Filter.Type.Filter Keyword.Type.Keyword)
adaptUse effect = case effect of
  PlayerEffect.AdaptIgnoringCounters criterion -> Just criterion
  _ -> Nothing

-- Drop the rows spentByCast / spentByLandPlay / adaptIgnoringCounters named,
-- once the play or adapt they were asked about has happened.
consume :: [ActivePlayerEffect.ActivePlayerEffect] -> GameState.GameState -> GameState.GameState
consume rows gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.playerEffects = filter (\x -> Foldable.notElem x rows) (StoredEffects.playerEffects (GameState.stored gs))}}

-- Every PlayerRef this effect holds, traversed rather than read: CR 400.1's zone
-- references live inside the two permission payloads, and both a READER (the slot
-- report Parun.Engine.Resolve.slotsOf owes) and a WRITER (the bake at CR 611.2b,
-- Parun.Engine.Resolve's AffectPlayers arm) want the same walk.
--
-- Exhaustive with no wildcard, Parun.Engine.QuantitySlot's posture: a new arm
-- carrying a reference has to say so here, and @-Werror@ is what asks. Const and
-- Identity are the two instances used.
overPlayerRefs :: (Applicative f) => (PlayerRef.PlayerRef -> f PlayerRef.PlayerRef) -> PlayerEffect.PlayerEffect -> f PlayerEffect.PlayerEffect
overPlayerRefs f effect = case effect of
  PlayerEffect.CantCastSpells -> pure effect
  PlayerEffect.CantActivateAbilities {} -> pure effect
  PlayerEffect.CantCastMoreThan {} -> pure effect
  -- A `perEach` is fixed whole at resolution (overResolutionQuantities), and a
  -- per-target count reads the later cast's own targets (CR 601.2c).
  PlayerEffect.ModifyCost {} -> pure effect
  PlayerEffect.AlternativeKeywordCost _ -> pure effect
  PlayerEffect.PlayAdditionalLands _ -> pure effect
  PlayerEffect.NoMaximumHandSize -> pure effect
  PlayerEffect.SetMaximumHandSize _ -> pure effect
  PlayerEffect.IncreaseMaximumHandSize _ -> pure effect
  PlayerEffect.IncreaseDevotion _ -> pure effect
  PlayerEffect.ReduceMaximumHandSize _ -> pure effect
  PlayerEffect.DontLoseUnspentMana {} -> pure effect
  PlayerEffect.LoseLifeForUnspentMana -> pure effect
  PlayerEffect.MayPayLifeForMana {} -> pure effect
  PlayerEffect.MayPayLifeForSymbol _ -> pure effect
  PlayerEffect.SpendManaAsThough _ -> pure effect
  PlayerEffect.CantBeTargetedBy {} -> pure effect
  PlayerEffect.HasProtectionFrom _ -> pure effect
  PlayerEffect.CastAsThoughItHadFlash {} -> pure effect
  PlayerEffect.MayPlayAsThoughItHadFlash _ -> pure effect
  PlayerEffect.KeywordRiderGrant _ -> pure effect
  PlayerEffect.LoyaltyGrant _ -> pure effect
  PlayerEffect.MayTapForMana _ -> pure effect
  PlayerEffect.CantBeCountered _ -> pure effect
  PlayerEffect.SpellsYouCast _ _ -> pure effect
  PlayerEffect.AdaptIgnoringCounters _ -> pure effect
  PlayerEffect.RestrictTargeting _ -> pure effect
  PlayerEffect.TargetPastHexproof _ -> pure effect
  PlayerEffect.DamageCantBePrevented _ -> pure effect
  PlayerEffect.DamageCantBeRedirected _ -> pure effect
  PlayerEffect.DamageAsThoughSourceHad {} -> pure effect
  PlayerEffect.CantSearchLibraries _ -> pure effect
  PlayerEffect.SearchesTopOfLibraries _ -> pure effect
  PlayerEffect.StateBasedActionDoesntApply _ _ -> pure effect
  PlayerEffect.CantSetSchemesInMotion -> pure effect
  PlayerEffect.PhasesReversed -> pure effect
  PlayerEffect.BlankPlanarDieRollsAreChaos -> pure effect
  PlayerEffect.DrawsFromBottom -> pure effect
  PlayerEffect.TurnOrderReversed -> pure effect
  PlayerEffect.DrawsDuringDrawSteps _ -> pure effect
  PlayerEffect.EntriesTrigger _ -> pure effect
  PlayerEffect.BearersTrigger _ -> pure effect
  PlayerEffect.ControlledWhileSearching -> pure effect
  PlayerEffect.BlocksFromPiles -> pure effect
  PlayerEffect.YouChoose _ _ -> pure effect
  PlayerEffect.ExilesFoundWhileSearching -> pure effect
  PlayerEffect.CantAttackWithCreatures _ -> pure effect
  PlayerEffect.CostToAttack _ -> pure effect
  PlayerEffect.CostToBlock _ -> pure effect
  PlayerEffect.CantCastMatching {} -> pure effect
  PlayerEffect.PutTappedAsYouCascade _ -> pure effect
  PlayerEffect.CastOnlyAtSorcerySpeed -> pure effect
  PlayerEffect.MayForetellDuringAnyTurn -> pure effect
  PlayerEffect.CantPlayLands _ -> pure effect
  PlayerEffect.PlayAsCopy _ -> pure effect
  PlayerEffect.CastFrom grant ->
    fmap (\from -> PlayerEffect.CastFrom grant {CastFromZone.from = from}) (traverse (\inZone -> fmap (\ref -> inZone {InZone.player = ref}) (f (InZone.player inZone))) (CastFromZone.from grant))
  PlayerEffect.PlayLandsFrom inZone ->
    fmap (\ref -> PlayerEffect.PlayLandsFrom inZone {InZone.player = ref}) (f (InZone.player inZone))
  PlayerEffect.PlotFrom grant ->
    fmap (\ref -> PlayerEffect.PlotFrom grant {PlotFromZone.from = (PlotFromZone.from grant) {InZone.player = ref}}) (f (InZone.player (PlotFromZone.from grant)))
  PlayerEffect.PayRatherThanManaCost _ -> pure effect
  PlayerEffect.CantGetCounters _ -> pure effect
  PlayerEffect.StateCoinFlip _ -> pure effect
  PlayerEffect.ModifyDieRoll _ -> pure effect
  PlayerEffect.AdditionalVotes _ -> pure effect
  PlayerEffect.AdditionalSurveilCards _ -> pure effect
  PlayerEffect.Cant _ -> pure effect
  PlayerEffect.RevealsDraw _ -> pure effect
  PlayerEffect.Precluded _ -> pure effect
  PlayerEffect.Shows _ -> pure effect

-- CR 608.2h / 611.2d: the quantities a resolving spell or ability determines
-- once, as it stores this effect: a cost change's `perEach`, Mutated Cultist's
-- "for each counter removed this way"; a counted share of a cost to attack or
-- block, War Tax's and War Cadence's {X}. The reader is Parun.Engine.Resolve.Slots'
-- report, the writer the bake in Parun.Engine.Resolve.Arms.Objects.affectPlayers.
-- A per-target count is not among them: it is read against the later cast's
-- targets (CR 601.2c). Every other arm holds none.
overResolutionQuantities :: (Applicative f) => (Quantity.Type.Quantity -> f Quantity.Type.Quantity) -> PlayerEffect.PlayerEffect -> f PlayerEffect.PlayerEffect
overResolutionQuantities f effect = case effect of
  PlayerEffect.ModifyCost modifier ->
    fmap (\each -> PlayerEffect.ModifyCost modifier {CostModifier.perEach = each}) (traverse f (CostModifier.perEach modifier))
  PlayerEffect.PlayAdditionalLands (LandAllowance.Additional extra) -> PlayerEffect.PlayAdditionalLands . LandAllowance.Additional <$> f extra
  PlayerEffect.CostToAttack cost | PerCreature.Counted share <- AttackCost.perAttacker cost -> fmap (\q -> PlayerEffect.CostToAttack cost {AttackCost.perAttacker = PerCreature.Counted q}) (f share)
  PlayerEffect.CostToBlock cost | PerCreature.Counted share <- BlockCost.perBlocker cost -> fmap (\q -> PlayerEffect.CostToBlock cost {BlockCost.perBlocker = PerCreature.Counted q}) (f share)
  _ -> pure effect

-- overResolutionQuantities read.
resolutionQuantitiesIn :: PlayerEffect.PlayerEffect -> [Quantity.Type.Quantity]
resolutionQuantitiesIn = Functor.getConst . overResolutionQuantities (Functor.Const . pure)

-- overPlayerRefs read, for a caller that only wants the references.
playerRefsIn :: PlayerEffect.PlayerEffect -> [PlayerRef.PlayerRef]
playerRefsIn = Functor.getConst . overPlayerRefs (Functor.Const . pure)

-- overPlayerRefs written, for a caller substituting each reference.
mapPlayerRefs :: (PlayerRef.PlayerRef -> PlayerRef.PlayerRef) -> PlayerEffect.PlayerEffect -> PlayerEffect.PlayerEffect
mapPlayerRefs f = Functor.runIdentity . overPlayerRefs (Functor.Identity . f)

-- Every Parun.Types.DamagePattern this effect holds, traversed rather than read:
-- CR 615.12's prohibition and its CR 614.17 twin each carry one, and CR 601.2c's
-- recipient inside it is baked as the effect is stored (Parun.Engine.Resolve's
-- AffectPlayers arm), exactly as overPlayerRefs above bakes a zone reference.
--
-- Applicative rather than a plain map, and the list instance is why: a pattern
-- whose slot named several recipients yields one effect per recipient, and one
-- whose slot named none yields no effect at all, which is CR 608.2b's answer.
--
-- Exhaustive with no wildcard, overPlayerRefs' posture: a new arm carrying a
-- pattern has to say so here, and @-Werror@ is what asks. This is a
-- CLASSIFICATION of the payload -- which arms narrow a damage event -- and never
-- a case on which card wrote one.
overDamagePatterns :: (Applicative f) => (DamagePattern.DamagePattern -> f DamagePattern.DamagePattern) -> PlayerEffect.PlayerEffect -> f PlayerEffect.PlayerEffect
overDamagePatterns f effect = case effect of
  PlayerEffect.CantCastSpells -> pure effect
  PlayerEffect.CantActivateAbilities {} -> pure effect
  PlayerEffect.CantCastMoreThan {} -> pure effect
  PlayerEffect.ModifyCost {} -> pure effect
  PlayerEffect.AlternativeKeywordCost _ -> pure effect
  PlayerEffect.PlayAdditionalLands _ -> pure effect
  PlayerEffect.NoMaximumHandSize -> pure effect
  PlayerEffect.SetMaximumHandSize _ -> pure effect
  PlayerEffect.IncreaseMaximumHandSize _ -> pure effect
  PlayerEffect.IncreaseDevotion _ -> pure effect
  PlayerEffect.ReduceMaximumHandSize _ -> pure effect
  PlayerEffect.DontLoseUnspentMana {} -> pure effect
  PlayerEffect.LoseLifeForUnspentMana -> pure effect
  PlayerEffect.MayPayLifeForMana {} -> pure effect
  PlayerEffect.MayPayLifeForSymbol _ -> pure effect
  PlayerEffect.SpendManaAsThough _ -> pure effect
  PlayerEffect.CantBeTargetedBy {} -> pure effect
  PlayerEffect.HasProtectionFrom _ -> pure effect
  PlayerEffect.CastAsThoughItHadFlash {} -> pure effect
  PlayerEffect.MayPlayAsThoughItHadFlash _ -> pure effect
  PlayerEffect.KeywordRiderGrant _ -> pure effect
  PlayerEffect.LoyaltyGrant _ -> pure effect
  PlayerEffect.MayTapForMana _ -> pure effect
  PlayerEffect.CantBeCountered _ -> pure effect
  PlayerEffect.SpellsYouCast _ _ -> pure effect
  PlayerEffect.AdaptIgnoringCounters _ -> pure effect
  PlayerEffect.RestrictTargeting _ -> pure effect
  PlayerEffect.TargetPastHexproof _ -> pure effect
  PlayerEffect.DamageCantBePrevented pattern_ -> fmap PlayerEffect.DamageCantBePrevented (f pattern_)
  PlayerEffect.DamageCantBeRedirected pattern_ -> fmap PlayerEffect.DamageCantBeRedirected (f pattern_)
  PlayerEffect.DamageAsThoughSourceHad pattern_ keyword -> fmap (\x -> PlayerEffect.DamageAsThoughSourceHad x keyword) (f pattern_)
  PlayerEffect.CantSearchLibraries _ -> pure effect
  PlayerEffect.SearchesTopOfLibraries _ -> pure effect
  PlayerEffect.StateBasedActionDoesntApply _ _ -> pure effect
  PlayerEffect.CantSetSchemesInMotion -> pure effect
  PlayerEffect.PhasesReversed -> pure effect
  PlayerEffect.BlankPlanarDieRollsAreChaos -> pure effect
  PlayerEffect.DrawsFromBottom -> pure effect
  PlayerEffect.TurnOrderReversed -> pure effect
  PlayerEffect.DrawsDuringDrawSteps _ -> pure effect
  PlayerEffect.EntriesTrigger _ -> pure effect
  PlayerEffect.BearersTrigger _ -> pure effect
  PlayerEffect.ControlledWhileSearching -> pure effect
  PlayerEffect.BlocksFromPiles -> pure effect
  PlayerEffect.YouChoose _ _ -> pure effect
  PlayerEffect.ExilesFoundWhileSearching -> pure effect
  PlayerEffect.CantAttackWithCreatures _ -> pure effect
  PlayerEffect.CostToAttack _ -> pure effect
  PlayerEffect.CostToBlock _ -> pure effect
  PlayerEffect.CantCastMatching {} -> pure effect
  PlayerEffect.PutTappedAsYouCascade _ -> pure effect
  PlayerEffect.CastOnlyAtSorcerySpeed -> pure effect
  PlayerEffect.MayForetellDuringAnyTurn -> pure effect
  PlayerEffect.CantPlayLands _ -> pure effect
  PlayerEffect.PlayAsCopy _ -> pure effect
  PlayerEffect.CastFrom _ -> pure effect
  PlayerEffect.PlayLandsFrom _ -> pure effect
  PlayerEffect.PlotFrom _ -> pure effect
  PlayerEffect.PayRatherThanManaCost _ -> pure effect
  PlayerEffect.CantGetCounters _ -> pure effect
  PlayerEffect.StateCoinFlip _ -> pure effect
  PlayerEffect.ModifyDieRoll _ -> pure effect
  PlayerEffect.AdditionalVotes _ -> pure effect
  PlayerEffect.AdditionalSurveilCards _ -> pure effect
  PlayerEffect.Cant _ -> pure effect
  PlayerEffect.RevealsDraw _ -> pure effect
  PlayerEffect.Precluded _ -> pure effect
  PlayerEffect.Shows _ -> pure effect

-- overDamagePatterns read: the SLOTS this effect's patterns name as their
-- recipient (DamagePattern.boundRecipient), for the dataflow report
-- Parun.Engine.Resolve.Slots.slotsOf owes -- playerRefsIn's shape, one payload
-- over.
boundRecipientSlots :: PlayerEffect.PlayerEffect -> [SlotName.SlotName]
boundRecipientSlots = Functor.getConst . overDamagePatterns (Functor.Const . Maybe.maybeToList . DamagePattern.boundRecipient)
