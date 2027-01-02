{-# LANGUAGE Safe #-}

-- CR 613.10 / 613.11: the continuous effects that affect PLAYERS and the RULES
-- OF THE GAME, applied AFTER the seven layers have run. The dependency is
-- ONE-WAY: this module reads Parun.Engine.Projection's finished answers, and
-- Projection never sees this module.
--
-- Only this module may case on Parun.Types.PlayerEffect and
-- Parun.Types.PlayerScope for what an effect MEANS; every consumer asks a TYPED
-- QUESTION and never sees a constructor.
-- Parun.Engine.Children.playerEffectChildren cases on PlayerEffect too, but
-- only to traverse it.
--
-- Resolve also cases on Parun.Types.AffectedPlayers, since only a resolution
-- can answer the slot its Named arm holds. This module reads the BAKED value.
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
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.CostAdjustments as CostAdjustments.Engine
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.IgnoredAbility as IgnoredAbility
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ManaFilter as ManaFilter
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.NameWords as NameWords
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
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastsCounted as CastsCounted
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.CopiedFrom as CopiedFrom
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostScale as CostScale
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CostedSpecialAction as CostedSpecialAction
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DrawPlace as DrawPlace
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
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCostChange as KeywordCostChange
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordRiderGrant as KeywordRiderGrant
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LimitedAct as LimitedAct
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoyaltyClause as LoyaltyClause
import qualified Parun.Types.LoyaltyGrant as LoyaltyGrant
import qualified Parun.Types.ManaAccess as ManaAccess
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.Ninjutsu as Ninjutsu
import qualified Parun.Types.NinjutsuVariant as NinjutsuVariant
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.Operand as Operand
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
import qualified Parun.Types.PlayedAs as PlayedAs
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
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Superlative as Superlative
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapForMana as TapForMana
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.UnlistedSupertype as UnlistedSupertype
import qualified Parun.Types.Untargetable as Untargetable
import qualified Parun.Types.VariableChoice as VariableChoice
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePermission as ZonePermission

-- CR 109.5: "you" on an object is its controller, and for a static ability the
-- CURRENT controller. The argument order is (asked-about, anchor) and the two
-- are never interchangeable. The anchor is `controller` for every caller but
-- protectedFromTargeting below, which passes the PROTECTED player, because CR
-- 702.11c's "your opponents" are the opponents of whoever has hexproof.
inScope :: PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> PlayerScope.PlayerScope -> Bool
inScope pid controller = inScopeWithin Nothing (Just controller) pid controller

-- inScope with the range a Superlative ranks over named: @reach@ is
-- Plane.rangePerspective's, the anchor's own but for a planar source (CR
-- 801.18), whose printed rows rank the whole table. And with the @source@ a
-- NamedBySource reads, which only a printed row has.
inScopeWithin :: Maybe ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> PlayerScope.PlayerScope -> Bool
inScopeWithin source reach pid controller gs scope = case scope of
  -- CR 102.3's opponents. AnyPlayer includes the controller (Thalia's ruling:
  -- "including your own").
  -- CR 901.12c: a planar row's "you" is the planar team (Plane.readsYouAsTeam).
  PlayerScope.Related relation -> PlayerRelation.holds (Game.teams gs) (if Foldable.any (\x -> Plane.readsYouAsTeam x gs) source then PlayerRelation.asPlanarTeam relation else relation) controller pid
  PlayerScope.Superlative leading -> maybe False (Foldable.elem pid) (leaders source reach (Just controller) gs leading)
  PlayerScope.InRole role -> Foldable.elem pid (Turn.roleHolders role gs)
  PlayerScope.NamedBySource which -> Foldable.any (\oid -> Set.member pid (SourceContext.sourcePlayersOf Projection.viewWithLastKnownAnywhere which oid gs)) source
  PlayerScope.AttackedYou during kinds -> Game.attacked gs during kinds pid controller

-- The same question over a CARRIER's affected set. A Named or AllBut seat is
-- the one CR 601.2c chose and Parun.Engine.Resolve baked.
--
-- Only the stored carrier is asked through this; rowsOf asks for a printed row.
--
-- CR 801.10's range is cut here rather than in inScope, whose other readers ask
-- about a relation between two players and not about an effect's reach. CR
-- 801.18 lifts it for a planar @source@
-- (data/scenarios/planechase/cr-801-18-team-up-lets-a-player-outside-the-planar-controllers-range-win.json).
applies :: ObjectId.ObjectId -> PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> AffectedPlayers.AffectedPlayers PlayerId.PlayerId -> Bool
applies source pid controller gs affected =
  (Game.inRangeOf controller pid gs || Plane.exemptFromRange source gs) && case affected of
    AffectedPlayers.Scoped scope -> inScopeWithin Nothing (Plane.rangePerspective source controller gs) pid controller gs scope
    AffectedPlayers.Named seat -> pid == seat
    AffectedPlayers.AllBut seat -> pid /= seat && pid /= controller

-- PlayerScope.Superlative's players: Players.superlative over the players
-- @reach@'s range holds (CR 801.11) in the superlative's relation to
-- @perspective@ -- undeterminable without one but for the whole table --
-- reading the PROJECTED controller (CR 613.1b layer 2). A player controlling
-- nothing still has a row, so on an empty board a strict lead names nobody.
-- data/scenarios/special-action/cr-801-11-damping-engine-*.json proves the range.
-- A chosen number is @source@'s current choice (CR 608.2d), none without one.
leaders :: Maybe ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> GameState.GameState -> Superlative.Superlative -> Maybe [PlayerId.PlayerId]
leaders source reach perspective gs leading =
  let grants = Projection.controlGrants gs
      chosen = Maybe.fromMaybe Map.empty (source >>= \oid -> Game.currentChoice Chosen.NumberBy oid gs)
      compare' compared = Players.superlative (\oid -> Projection.controllerOfGiven grants oid gs) (\oid -> Just (Projection.viewOfObject oid gs)) chosen compared gs leading
   in fmap compare' (Players.relatedAmong (Players.table reach gs) perspective gs (Superlative.among leading))

-- The same scope as a SET: the players still in the game (CR 102.1) within
-- @reach@'s range (CR 801.5a / 801.10). @reach@ is the perspective's own but
-- for a planar source (CR 801.18, Plane.rangePerspective).
--
-- Nothing is an ABSENT perspective, CR 109.5's "you" with nobody to be.
-- AnyPlayer and Superlative over the whole table are answerable anyway. A
-- NamedBySource reads @source@, and is undeterminable without one.
playersInScope :: Maybe ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> GameState.GameState -> PlayerScope.PlayerScope -> Maybe [PlayerId.PlayerId]
playersInScope source reach perspective gs scope = case scope of
  PlayerScope.Related relation -> Players.relatedAmong (Players.table reach gs) perspective gs relation
  PlayerScope.Superlative leading -> leaders source reach perspective gs leading
  PlayerScope.InRole role -> Just (filter (\x -> Foldable.elem x (Turn.roleHolders role gs)) (Players.table reach gs))
  -- CR 508.5: the "defending player" is the one the source attacks
  -- (drana-the-last-bloodchief-asks-only-the-player-it-attacks).
  PlayerScope.NamedBySource which -> fmap (\oid -> filter (\pid -> Set.member pid (SourceContext.sourcePlayersOf Projection.viewWithLastKnownAnywhere which oid gs)) (Players.table reach gs)) source
  PlayerScope.AttackedYou during kinds -> fmap (\you -> filter (\pid -> Game.attacked gs during kinds pid you) (Players.table reach gs)) perspective

-- CR 707.2a: the player abilities this permanent's copiable rules text gives
-- it. Kept here so that Projection never sees Parun.Types.PlayerEffect. Read
-- off Projection.carriedOrFaceOf for CR 612.5 and Projection.fullTextOf for CR
-- 612.6 (data/scenarios/projection's "CR 612.6 the Shapeshifter as Gnat Miser
-- cuts bob's maximum hand size").
playerAbilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> [PlayerStaticAbility.PlayerStaticAbility]
playerAbilitiesOf carrier gs =
  let carried = Projection.carriedOrFaceOf carrier gs
   in case Projection.fullTextGiven carried carrier gs of
        Just pc -> PC.playerAbilities pc
        Nothing -> case carried of
          Right snapshot -> PC.playerAbilities snapshot
          -- CR 709.5: a copy of a Room lands here, Projection.copiableSnapshotOf
          -- answering Nothing for it, and Game.faceOf reads the copied card's
          -- halves against its OWN designations.
          Left printed -> foldMap Face.playerAbilities printed

-- CR 613.7a: each player ability of `carrier`'s text with the timestamp of its
-- effect, which for a text box gained beside its own is the gain's
-- (Projection.addedTextBoxes), those abilities coming last.
stampedPlayerAbilitiesOf :: ObjectId.ObjectId -> Object.Object -> GameState.GameState -> [PlayerStaticAbility.PlayerStaticAbility] -> [(Timestamp.Timestamp, PlayerStaticAbility.PlayerStaticAbility)]
stampedPlayerAbilitiesOf carrier object gs abilities =
  let full = Maybe.isJust (Projection.fullTextOf carrier gs)
      own = Maybe.fromMaybe (Projection.staticTimestampOf carrier object gs) (Monad.mfilter (const full) (Projection.fullTextSince carrier gs))
      gained = Foldable.concatMap (\(ts, box) -> ts <$ PC.playerAbilities (TextBox.text box)) (Projection.textBoxesStanding full carrier gs)
   in zip (replicate (Foldable.length abilities - Foldable.length gained) own <> gained) abilities

-- One object's rows, each ability stamped and read through `changes`,
-- CR 612.1's word swap over the text it is printed in -- none for a
-- granted one (CR 612.3). `controller` is the row's "you".
rowsOf :: GameState.GameState -> [(TextWord.TextWord, TextWord.TextWord)] -> ObjectId.ObjectId -> PlayerId.PlayerId -> [(Timestamp.Timestamp, PlayerStaticAbility.PlayerStaticAbility)] -> [(Timestamp.Timestamp, RowSource.RowSource, Maybe AbilityName.AbilityName, PlayerId.PlayerId -> Bool, PlayerEffect.PlayerEffect)]
rowsOf gs changes oid controller stamped =
  let readAs = if Foldable.null changes then id else Projection.rewritePlayerEffect changes
      -- The "as long as" clause (CR 611.3a).
      --
      -- The VIEW is the FINISHED projection, not a bounded one (CR 613.10 /
      -- 613.11).
      --
      -- The PERSPECTIVE is the permanent's controller, so CR 109.5's "you"
      -- inside the clause is not the taxed player. That one is
      -- PlayerRef.Candidate, substituted per affected player
      -- (Condition.forCandidate), and the Context's recipient, which
      -- Filter.HeldByRecipient reads.
      lives ability pid = case PlayerStaticAbility.condition ability of
        Nothing -> True
        Just c ->
          Condition.holds
            (Projection.fullView gs)
            ((Projection.sourceContext gs (Just controller) oid) {Filter.recipient = Just pid})
            gs
            oid
            (Condition.forCandidate pid (if Foldable.null changes then c else Projection.rewriteCondition changes c))
      -- CR 801.10: within the controller's range of influence
      -- (data/scenarios/range-of-influence's "CR 801.10 a player ability does
      -- not reach a player outside its controller's range"), unless the source
      -- is a planar card (CR 801.18,
      -- data/scenarios/planechase/cr-801-18-a-face-up-plane-s-player-ability-reaches-a-player-outside-the-planar-range.json).
      reaches ability pid =
        (Plane.exemptFromRange oid gs || Game.inRangeOf controller pid gs)
          && inScopeWithin (Just oid) (Plane.rangePerspective oid controller gs) pid controller gs (PlayerStaticAbility.scope ability)
          && lives ability pid
   in fmap (\(stamp, ability) -> (stamp, (liveSource (Just oid)) {RowSource.controller = Just controller}, PlayerStaticAbility.name ability, reaches ability, readAs (PlayerStaticAbility.effect ability))) stamped

-- One printedRows row: (timestamp, source, ability name, reaches, effect).
type PrintedRow = (Timestamp.Timestamp, RowSource.RowSource, Maybe AbilityName.AbilityName, PlayerId.PlayerId -> Bool, PlayerEffect.PlayerEffect)

-- CR 613.7a: the PRINTED carrier's rows, one per player ability on one
-- battlefield permanent, or other object whose ability functions where it is,
-- that still has it.
--
-- UNSORTED and UNFILTERED, both being `applying`'s job: it drops the rows CR
-- 116.2d's ignore suppresses, while affectedBy below must not (see its comment).
printedRows :: GameState.GameState -> [PrintedRow]
printedRows gs =
  let -- Hoisted out of the walk exactly as Projection.gather hoists it: an
      -- inlined call would recompute the whole game's LandSubtype Replace list once
      -- per permanent.
      anySetter = Projection.anySetsLandSubtype gs
      -- Hoisted for the same reason, and a thunk until a permanent that has a
      -- player ability forces it.
      removed = Projection.namedAbilityRemoval gs
      fromPermanent oid = case filter (functionsIn oid gs) (playerAbilitiesOf oid gs) of
        -- Most permanents: no controller projection and no CR 305.7 check is
        -- paid for.
        [] -> []
        -- Looked up INSIDE this branch, so a permanent that prints no player
        -- ability pays for no lookup.
        abilities -> case (Game.lookupObject oid gs, Projection.controllerOf oid gs) of
          (Nothing, _) -> []
          (_, Nothing) -> []
          (Just object, Just controller) ->
            -- TWO ability losses, the pair Projection.gather asks about.
            --
            -- CR 305.7: a land whose subtype has been SET to a basic type.
            -- liveAfterLayers, because the projection is finished here: a
            -- permanent animated into a land at layer 4 is reached (Ashaya on
            -- Thalia, under Blood Moon).
            --
            -- CR 604.2: a CR 613.1f layer-6 removal takes this one with it. CR
            -- 613.6's rescue cannot reach a player effect, which had not
            -- started to apply before layer 6. Asked per ability, by its name,
            -- so a removal naming one leaves the others (Parun.ActivateSpec's
            -- Synthetic Hushed Warden group).
            let kept = filter (\ability -> not (removed (PlayerStaticAbility.name ability) oid)) abilities
             in if Projection.liveAfterLayers anySetter oid gs && not (Foldable.null kept)
                  then
                    -- Computed HERE rather than hoisted beside anySetter above:
                    -- readerTextChanges folds the whole continuous-effect list.
                    let changes = Projection.readerTextChanges oid gs
                        stands ability = functionsIn oid gs ability && not (removed (PlayerStaticAbility.name ability) oid)
                        stamped = filter (stands . snd) (stampedPlayerAbilitiesOf oid object gs (playerAbilitiesOf oid gs))
                     in rowsOf gs changes oid controller stamped
                  else []
      -- CR 613.1f / 613.10 / 613.11: the player abilities layer 6 GRANTED a
      -- permanent, read off the finished projection because only the fold knows
      -- who a static ability's grant reaches. The ability is the RECEIVER's (CR
      -- 113.7), so its "you" is the receiver's controller, and its timestamp is
      -- the later of the receiver's and the granting effect's (CR 613.7a) -- the
      -- receiver's own, since a text-box exchange leaves a grant where it is (CR
      -- 612.3). None of the printed gates above applies: the fold's own removal
      -- already took any grant a later removal reaches (CR 613.7), CR 305.7
      -- strips only a land's rules text, and CR 612.3 keeps a text change out of
      -- a granted ability. One whole-board projection, and only on a board where
      -- something grants a player ability (data/scenarios/player-effect's Nerd
      -- Rage scenarios).
      pcs = Projection.projectAll gs
      grantedFrom oid = case PC.grantedPlayerAbilities (Projection.projectGiven pcs oid gs) of
        [] -> []
        abilities -> case (Game.lookupObject oid gs, Projection.controllerOf oid gs) of
          (Just object, Just controller) -> rowsOf gs [] oid controller (fmap (Bifunctor.first (max (Object.timestamp object))) abilities)
          _ -> []
      -- CR 614.17a / 614.12a: nothing entering affects a player yet
      -- (player-effect/cr-614-17d-platinum-emperion-entering-beside-temple-garden-lets-its-life-be-paid).
      onBattlefield = Projection.establishedSources gs
      -- CR 113.6p / 901.7: a face-up plane or phenomenon, an emblem, a vanguard
      -- (Parun.PlanechaseSpec's "CR 901.7 a face-up plane's player ability
      -- affects the game"). CR 113.6b: so does any other command-zone object,
      -- for an ability stating that zone; functionsIn keeps which.
      inCommand = Set.toList (GameState.command gs)
      -- CR 113.6b: a spell whose ability states the stack; functionsIn keeps
      -- which (the kaervek-s-torch-* scenarios).
      onStack = filter (\oid -> Game.isSpell oid gs) (Game.allStacks gs)
      -- CR 113.6b: a card whose ability states the library, only while it is the
      -- top one (the chittering-illuminator-* scenarios). Its controller is its
      -- owner (CR 108.4a).
      onLibrary = stated Zone.Library (Maybe.mapMaybe (\pid -> Game.topOf Zone.Library pid gs) (Game.stillPlaying gs))
      -- CR 113.6b: a card whose ability states another zone, for its owner too
      -- (the enolc-perfect-clone-* scenarios).
      elsewhere = Foldable.concatMap (\zone -> stated zone (Foldable.concatMap (\pid -> Game.zoneMembers zone pid gs) (Game.stillPlaying gs))) [Zone.Hand, Zone.Graveyard, Zone.Exile]
      stated zone among =
        let stating = Projection.statingPrintings KnownPrintings.playersStating gs zone
         in if Set.null stating then [] else filter (\oid -> Foldable.any (Projection.mayStateZone stating) (Game.lookupObject oid gs)) among
   in Foldable.concatMap fromPermanent (onBattlefield <> inCommand <> onStack <> onLibrary <> elsewhere)
        <> (if Projection.grantsPlayerAbilityAnywhere gs then Foldable.concatMap grantedFrom onBattlefield else [])

-- CR 113.6 / 113.6p: whether an ability stating no zone functions on this
-- object -- a battlefield permanent, or a command-zone object whose abilities
-- function there.
printedCarrier :: ObjectId.ObjectId -> GameState.GameState -> Bool
printedCarrier oid gs = Set.member oid (GameState.battlefield gs) || commandCarrier oid gs

-- CR 113.6p: printedCarrier's command-zone half.
commandCarrier :: ObjectId.ObjectId -> GameState.GameState -> Bool
commandCarrier oid gs = Set.member oid (GameState.command gs) && Vanguard.functionsFromCommandZone oid gs

-- CR 113.6 / 113.6b: whether this ability of this object functions where the
-- object is. The Ur-Sphinx scenarios prove the command-zone arm; Goreclaw's
-- command-zone scenario proves the default leaves a commander's ability inert.
functionsIn :: ObjectId.ObjectId -> GameState.GameState -> PlayerStaticAbility.PlayerStaticAbility -> Bool
functionsIn oid gs ability =
  let zones = PlayerStaticAbility.functionsFrom ability
   in if Set.null zones
        then printedCarrier oid gs
        else Foldable.any (\x -> Set.member x zones) (Game.zoneOf oid gs)

-- CR 113.6m / 602.2b: an activated ability's own "this ability costs less to
-- activate" rider on an object printedRows does not walk. CR 601.2f applies it
-- wherever that ability is activated; only a row naming its own source
-- qualifies, since the object's other player abilities function only where
-- functionsIn says (CR 113.6). The activator is the row's "you". The Razorlash
-- Transmogrant scenarios prove it.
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

-- Is `pid` a player the permanent `oid`'s named ability affects right now? CR
-- 116.2d says only "a player"; every printed producer offers the action to
-- exactly the players its static ability affects.
--
-- Asked over printedRows and NOT over `applying`, which has already dropped the
-- rows this player's own ignore suppresses, so the offer would disappear the
-- moment it was taken. CR 116.2d forbids no repeat (the Damping Engine
-- scenarios under data/scenarios/special-action/).
--
-- The SOURCE **and** the ability's name, CR 116.2d's own grain: Damping
-- Engine's one sentence declares two rows carrying one name, so either offers
-- the action and taking it suppresses both.
affectedBy :: PlayerId.PlayerId -> ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> Bool
affectedBy pid oid name gs =
  let affected (_, source, abilityName, reaches, _) =
        RowSource.object source == Just oid && abilityName == Just name && reaches pid
   in Foldable.any affected (printedRows gs)

-- CR 604.2: every player effect applying to `pid` right now. Gathered LIVE on
-- every read and never captured.
--
-- A Scoped set is resolved DYNAMICALLY: CR 611.2c lets a rules-modifying effect
-- reach objects that were not affected when it began, so no OBJECT set is ever
-- frozen on this axis. A Named seat is fixed (CR 601.2c).
--
-- Returned in TIMESTAMP ORDER (CR 613.10, CR 613.11), sorted at this one gather
-- so that no ordered reader can forget to; maximumHandSize below is the one
-- ordered fold, a cost adjustment following CR 601.2f instead (CR 613.11).
-- STABLE, so two abilities printed on ONE permanent, which share its timestamp,
-- keep the order the card wrote them in.
--
-- The SOURCE rides out alongside the effect because a row's Filter reads it
-- (Filter.IsSource). A stored row's source also carries the choices baked as it
-- began (storedSource), which contextFor below reads in place of the object's.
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
      -- never re-derived, while its scope is resolved live.
      --
      -- Neither ability loss in printedRows touches it, since it is not an
      -- ability for CR 613.1f to remove (CR 611.2a). No CR 612.1 rewrite either:
      -- its words were fixed by the spell that made it, whose own text a swap
      -- reaches while it is still on the stack
      -- (Parun.Engine.Projection.Rewrite.rewriteEffect).
      storedOne active =
        ( ActivePlayerEffect.timestamp active,
          storedSource active,
          -- CR 611.2a: not an ability, so there is no printed name for CR
          -- 116.2d's ignore to have named.
          Nothing,
          \who -> applies (ActivePlayerEffect.source active) who (ActivePlayerEffect.controller active) gs (ActivePlayerEffect.scope active),
          ActivePlayerEffect.effect active
        )
      stored = fmap storedOne (filter (standing gs) (StoredEffects.playerEffects (GameState.stored gs)))
      -- CR 116.2d: a player who has paid to ignore a permanent's static ability
      -- sees no row that ability produced, matched by name, so a permanent's
      -- OTHER abilities keep applying.
      --
      -- An UNNAMED row can never be suppressed: a face that names no ability
      -- grants no ignore either (Parun.AbilitySlotLintSpec joins the two).
      --
      -- Applied to `printed` alone rather than to the concatenation: an
      -- activated ability of a permanent stores rows under that permanent's own
      -- id, which a shared filter would suppress.
      notIgnored (_, source, name, _, _) = not (Foldable.any (\s -> IgnoredAbility.ignoredBy pid s name gs) (RowSource.object source))
      applyingScope (_, _, _, reaches, _) = reaches pid
      effectOf (_, source, _, _, effect) = (source, effect)
      stampOf (timestamp, _, _, _, _) = timestamp
   in fmap effectOf (List.sortOn stampOf (filter applyingScope (filter notIgnored printed <> stored)))

-- CR 611.2a: a stored row whose window has not begun applies to nobody yet
-- (Expiry.begun). CR 611.2b: nor does one whose duration has ended though the
-- sweep at the next settle has yet to drop it, as inside one instruction
-- (Parun.VisibilitySpec's "CR 611.2b Temporal Aperture's reveal ends as its card
-- leaves the top, inside one instruction").
--
-- Settle False, since whether an "until end of turn" effect kept past its time
-- ends (`settling`) is itself read off these rows; the sweep ends it.
standing :: GameState.GameState -> ActivePlayerEffect.ActivePlayerEffect -> Bool
standing gs active = Expiry.begun gs (ActivePlayerEffect.expiry active) && not (Expiry.endsAt gs (Expiry.Settle False) (ActivePlayerEffect.source active) (ActivePlayerEffect.expiry active))

-- A printed row's source: its choices are read off the object live (CR 611.3a).
liveSource :: Maybe ObjectId.ObjectId -> RowSource.RowSource
liveSource source = RowSource.MkRowSource source Nothing Nothing Map.empty Nothing Nothing

-- A stored row's source, carrying the choices baked as it began (CR 608.2h).
storedSource :: ActivePlayerEffect.ActivePlayerEffect -> RowSource.RowSource
storedSource active = RowSource.MkRowSource (Just (ActivePlayerEffect.source active)) (Just (ActivePlayerEffect.choices active)) (ActivePlayerEffect.ability active) (ActivePlayerEffect.slots active) (Just (ActivePlayerEffect.controller active)) (Just (ActivePlayerEffect.began active))

-- CR 601.2i: how many spells matching `criterion` this player has cast this
-- turn, each judged as it was cast (CR 608.2i). The whole turn, including
-- spells cast before the source was on the battlefield and a spell later
-- countered (Rule of Law's and Phyrexian Censor's rulings).
--
-- Given an event group, only the casts logged in it or later count (Irencrag
-- Feat's ruling, 2019-10-04). A group, not a position in the log: in Grand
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
-- cast?
castMatching :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> SpellWasCast.SpellWasCast -> Bool
castMatching pid source criterion gs cast =
  let context = contextFor (Just pid) source gs
   in SpellWasCast.player cast == pid
        && maybe False (\view -> Filter.matches context view criterion) (Count.snapshotView (Projection.viewWithLastKnownAnywhere gs) context gs (EventShape.SpellCast CastWindow.ThisTurn) (GameEvent.SpellCast cast))

-- CR 601.3's prohibit half. A DISJUNCTION (CR 101.2).
--
-- Takes the SPELL as the proposal shows it, so `gs` must be
-- Cast.asProposed-stamped for the half and facing being asked about: CR 709.3b
-- leaves the view one half's name, and a face-down proposal carries CR 708.2a's
-- empty name rather than the card's. A quality is a Filter asked of the
-- proposal's projection in castBanContext.
--
-- CR 601.3a's LOOKAHEAD rides on the Filter arm, in choiceCouldEscape below. X
-- is the one choice searched for there. `variable` says whether X is a choice at
-- all for the candidate being asked about: CR 107.3b fixes it at 0 for a cost
-- that pays neither the mana cost nor an alternative cost including X, and CR
-- 107.3c defines its values.
--
-- Bestow, flashback and a face-down morph need no search:
-- Parun.Engine.Cast.castable asks this once per candidate and per (half,
-- facing) pair, each on the board that announcement produces (Cast.proposedFor,
-- CR 702.103d;
-- data/scenarios/face-down/cr-708-4-a-prohibition-naming-the-card-stops-the-face-up-cast-and-not-the-morph-one.json).
prohibitsCasting :: PlayerId.PlayerId -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> Bool
prohibitsCasting pid oid variable gs =
  let prohibits (source, effect) = case effect of
        PlayerEffect.CantCastSpells -> True
        PlayerEffect.CantActivateAbilities {} -> False
        -- The Filter names the spell asked about and the spells counted alike.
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
        -- CR 305.1: a land is never cast.
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
        PlayerEffect.ReduceMaximumHandSize _ -> False
        PlayerEffect.DontLoseUnspentMana {} -> False
        PlayerEffect.LoseLifeForUnspentMana -> False
        PlayerEffect.MayPayLifeForMana {} -> False
        PlayerEffect.MayPayLifeForSymbol _ -> False
        PlayerEffect.SpendManaAsThough _ -> False
        -- CR 702.18a / 702.11c restrict TARGETING, not casting.
        PlayerEffect.CantBeTargetedBy {} -> False
        -- CR 601.3b ALLOWS, and this is the prohibit half.
        PlayerEffect.CastAsThoughItHadFlash {} -> False
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> False
        PlayerEffect.KeywordRiderGrant _ -> False
        PlayerEffect.LoyaltyGrant _ -> False
        PlayerEffect.MayTapForMana _ -> False
        PlayerEffect.MayActivateAsController _ -> False
        -- CR 701.6a is about a spell or ability ALREADY on the stack.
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        -- Read off the proposal's projection, so it reaches the face a morph
        -- proposal shows, with CR 601.3a's LOOKAHEAD on top.
        --
        -- The quality can be the ZONE the cast is from (Filter.IsInZone): both
        -- callers ask this before CR 601.2a's move.
        --
        -- CR 109.5's "you" is the CASTER and not the card's controller, which
        -- it has none of in a hand -- see castBanContext below.
        PlayerEffect.CantCastMatching criterion amount ->
          not (choiceCouldEscape (castBanContext pid source amount oid gs) criterion oid variable gs)
        PlayerEffect.PutTappedAsYouCascade _ -> False
        -- CR 307.5. HERE and not in Cast.timingOk, which `castable` alone asks:
        -- `castableWhenOffered` omits it for CR 608.2g's cast and Panglacial
        -- Wurm's mid-search cast but keeps CR 601.3's PROHIBIT limb, which this
        -- clause is (CR 101.2;
        -- cast-restriction/cr-307-5-the-offered-path-an-opponent-s-mid-search-cast-is-refused-under-teferi).
        --
        -- Both call sites ask this BEFORE CR 601.2a moves the card to the
        -- stack; after the move the spell itself would make the empty-stack
        -- conjunct False.
        PlayerEffect.CastOnlyAtSorcerySpeed -> not (Turn.sorcerySpeedWindow pid gs)
        PlayerEffect.MayForetellDuringAnyTurn -> False
        -- CR 305.1: a land is played and never cast.
        PlayerEffect.CantPlayLands _ -> False
        PlayerEffect.PlayAsCopy _ -> False
        -- CR 601.3's other half: this arm ALLOWS a cast. mayCastFrom reads it.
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any prohibits (applying pid gs)

-- CR 602.5 / 101.2: does an effect stop this player activating an ability with
-- these facts? Its own question beside prohibitsCasting, since an activated
-- ability is neither a spell nor a special action (CR 602.2a, 112.1, 116.1).
--
-- The caller states the CR 605.1a kind and gathers the rows, so
-- Parun.Engine.Cost.manaActivations can ask it inside its own hoisted sweep.
--
-- A row's source Filter narrows by the ability's SOURCE, read as the zone shows
-- it: Grand Abolisher's leaves a cycling card in hand alone (ruling of
-- 2011-09-22).
prohibitsActivatingGiven :: AbilityFacts.AbilityFacts -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Bool
prohibitsActivatingGiven facts srcId gs effects =
  let bars (row, effect) = case effect of
        PlayerEffect.CantActivateAbilities sources criteria ->
          Filter.abilityMeets criteria facts
            && matchesObjectFrom row sources srcId gs
        _ -> False
   in Foldable.any bars effects

-- CR 305.1: does any effect prohibit `pid` from PLAYING this land? A separate
-- question from prohibitsCasting, since a land is never a spell. A DISJUNCTION
-- (CR 101.2).
--
-- `gs` is the board the play is proposed on, Parun.Engine.Cast.asPlayed's: a
-- modal double-faced card shows the land face being played (CR 712.9).
-- `effects` is `pid`'s `applying` list on `gs`.
prohibitsPlayingLand :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
prohibitsPlayingLand effects pid oid gs =
  let prohibits (source, effect) = case effect of
        -- CR 305.1: playing a land is never casting. The land play's own window
        -- is Action.legalActions' to ask.
        PlayerEffect.CastOnlyAtSorcerySpeed -> False
        PlayerEffect.MayForetellDuringAnyTurn -> False
        -- No CR 601.3a lookahead: a land play announces no choice that could
        -- move a characteristic (CR 305.1), and Cast.playAsCopyCandidates asks
        -- this of each random candidate of a play-as-copy.
        PlayerEffect.CantPlayLands criterion -> matchesObjectFor pid source criterion oid gs
        PlayerEffect.PlayAsCopy _ -> False
        PlayerEffect.CastFrom _ -> False
        PlayerEffect.PlayLandsFrom _ -> False
        PlayerEffect.PlotFrom _ -> False
        -- CR 305.2's and CR 305.3's limits are asked by Action.legalActions.
        -- Neither is a question about WHICH land, which is all this one asks.
        PlayerEffect.CantCastSpells -> False
        PlayerEffect.CantActivateAbilities {} -> False
        PlayerEffect.CantCastMoreThan {} -> False
        PlayerEffect.ModifyCost {} -> False
        PlayerEffect.AlternativeKeywordCost {} -> False
        -- CR 305.2 raises HOW MANY lands may be played, never WHICH.
        PlayerEffect.PlayAdditionalLands _ -> False
        PlayerEffect.NoMaximumHandSize -> False
        PlayerEffect.SetMaximumHandSize _ -> False
        PlayerEffect.IncreaseMaximumHandSize _ -> False
        PlayerEffect.IncreaseDevotion _ -> False
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        PlayerEffect.CantAttackWithCreatures _ -> False
        PlayerEffect.CostToAttack _ -> False
        PlayerEffect.CostToBlock _ -> False
        PlayerEffect.CantCastMatching {} -> False
        PlayerEffect.PutTappedAsYouCascade _ -> False
        PlayerEffect.PayRatherThanManaCost _ -> False
        PlayerEffect.CantGetCounters _ -> False
        PlayerEffect.StateCoinFlip _ -> False
        PlayerEffect.ModifyDieRoll _ -> False
        PlayerEffect.AdditionalVotes _ -> False
        PlayerEffect.AdditionalSurveilCards _ -> False
        PlayerEffect.Cant _ -> False
        PlayerEffect.RevealsDraw _ -> False
        PlayerEffect.Precluded _ -> False
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any prohibits effects

-- Both of a CantSearchLibraries row's scopes, read from the searcher `pid`.
searchReached :: PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> CantSearchLibraries.CantSearchLibraries -> Bool
searchReached pid owner causeController gs narrowing =
  inScope owner pid gs (CantSearchLibraries.library narrowing)
    && inScope causeController pid gs (CantSearchLibraries.cause narrowing)

-- The prices on the search prohibitsSearching asks about, each with the object
-- asking it.
searchPrices :: PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> [(Maybe ObjectId.ObjectId, ManaCost.ManaCost)]
searchPrices pid owner causeController gs = do
  (source, PlayerEffect.CantSearchLibraries narrowing) <- applying pid gs
  Monad.guard (searchReached pid owner causeController gs narrowing)
  price <- Maybe.maybeToList (CantSearchLibraries.price narrowing)
  pure (RowSource.object source, price)

-- CR 614.1a, 701.23f: how many of a library's top cards `pid` searches instead
-- of the library, or Nothing where no effect replaces the search. The LEAST of
-- several: each replacement narrows what the one before left, so the order CR
-- 616.1 would ask after changes nothing.
searchPortion :: PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Type.Natural
searchPortion pid gs =
  let portion effect = case effect of
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries count -> Just count
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
      portions = Maybe.mapMaybe (portion . snd) (applying pid gs)
   in if Foldable.null portions then Nothing else Just (Foldable.minimum portions)

-- CR 701.23: does any effect prohibit `pid` from searching `owner`'s library,
-- where the search is caused by a spell or ability `causeController` controls?
--
-- Three players, because a printed prohibition narrows on both other axes. Both
-- narrowings are read from the PROHIBITED player, which is NOT CR 109.5's
-- "you". See Parun.Types.CantSearchLibraries.
--
-- A DISJUNCTION (CR 101.2). A row with a price prohibits nothing here; it is
-- searchPrices'.
prohibitsSearching :: PlayerId.PlayerId -> PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsSearching pid owner causeController gs =
  let prohibits effect = case effect of
        PlayerEffect.CantSearchLibraries narrowing ->
          Maybe.isNothing (CantSearchLibraries.price narrowing) && searchReached pid owner causeController gs narrowing
        -- CR 701.23f: a narrowed search is still a search (searchPortion).
        PlayerEffect.SearchesTopOfLibraries _ -> False
        -- CR 702.16 states no clause about searching.
        PlayerEffect.HasProtectionFrom _ -> False
        -- Who decides a search and where its finds go, never that it may not
        -- happen.
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
        PlayerEffect.YouChoose _ _ -> False
        PlayerEffect.ExilesFoundWhileSearching -> False
        -- CR 701.23's search is an action taken while FOLLOWING an instruction
        -- that has already resolved, so no other arm reaches it.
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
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
        PlayerEffect.WinsOnceGone _ -> False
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

-- CR 508.1a / 509.1a / 601.2c / 701.38a / 613.11: the row changing how `pid`
-- declares attackers or blockers, chooses targets or votes, among those `wanted`
-- keeps -- the latest, CR 613.11's timestamp order making the last one created
-- the one that applies.
choiceRow :: (PlayerEffect.PlayerEffect -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> Maybe (RowSource.RowSource, PlayerEffect.PlayerEffect)
choiceRow wanted pid gs = Maybe.listToMaybe (reverse (filter (wanted . snd) (applying pid gs)))

-- CR 508.1a / 509.1a / 601.2c / 701.38a: whether this effect hands that choice on, and to
-- whom: Nothing for CR 109.5's "you" of the row, else the role's holder.
handedBy :: HandedChoice.HandedChoice -> PlayerEffect.PlayerEffect -> Maybe (Maybe PlayerRole.PlayerRole)
handedBy choice effect = case effect of
  PlayerEffect.YouChoose chooser handed | handed == choice -> Just chooser
  _ -> Nothing

-- CR 601.2c / 603.3d / 115.7: who decides the targets `pid` chooses: the "you"
-- of the latest row handing them on, `pid` still being the player what is legal
-- is judged for (docs/decisions/what-gleemaxs-controller-chooses.md).
--
-- Unprinted: a row naming a role, which this passes over. Parun.CardSpec's
-- "CR 509.1a / 601.2c no card hands a combat declaration to the defending player,
-- or targets to a role" keeps it out of card data.
targetDecider :: PlayerId.PlayerId -> GameState.GameState -> Decider.Decider
targetDecider pid gs = Decide.deciderFor (Maybe.fromMaybe pid (RowSource.controller . fst =<< choiceRow ((== Just Nothing) . handedBy HandedChoice.Targets) pid gs)) gs

-- CR 601.2c: are the targets `pid` announces drawn at random (High Troller)?
targetsAtRandom :: PlayerId.PlayerId -> GameState.GameState -> Bool
targetsAtRandom pid gs = Maybe.isJust (choiceRow (== PlayerEffect.TargetsAtRandom) pid gs)

-- What this player is called, short a letter for each row deleting one; none
-- where the host gave no name or no letter is left
-- (docs/decisions/what-stet-deletes-from-a-name.md).
namesOf :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> Set.Set CardName.CardName
namesOf rows pid gs =
  let called = foldMap (NameWords.printed . CardName.MkCardName) (Map.lookup pid (GameSettings.playerNames (MatchScope.settings (GameState.match gs))))
      deletions = filter ((== PlayerEffect.DeletesNameInitial) . snd) rows
   in Foldable.foldl' (\names _ -> foldMap (foldMap Set.singleton . NameWords.deleteInitial) names) called deletions

-- CR 205.3: the subtypes these rows say their player has (Enroll in the
-- Coalition).
subtypesGiven :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Set.Set Subtype.Subtype
subtypesGiven rows = Set.fromList $ do
  (_, PlayerEffect.HasSubtype subtype) <- rows
  pure subtype

-- CR 701.23: the objects whose rows have `pid` exile each card they find while
-- searching their own library, in timestamp order. Each is a replacement of
-- where the finds go, so where there are several the affected cards' owner
-- chooses one (CR 616.1) -- the searcher, or whoever controls them.
exilersWhileSearching :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
exilersWhileSearching pid gs =
  do
    (source, PlayerEffect.ExilesFoundWhileSearching) <- applying pid gs
    Just oid <- [RowSource.object source]
    pure oid

-- CR 101.2 with CR 122.1: does an effect in force right now say that `pid`
-- CAN'T GET counters of `kind`? Asked ahead of CR 616.1's loop (CR 614.17c). A
-- DISJUNCTION.
prohibitsCounters :: PlayerId.PlayerId -> PlayerCounterKind.PlayerCounterKind -> GameState.GameState -> Bool
prohibitsCounters pid kind gs =
  let prohibits effect = case effect of
        -- Nothing is every kind.
        PlayerEffect.CantGetCounters named -> Maybe.maybe True (== kind) named
        -- CR 122.1's counters are placed by an effect that has already resolved,
        -- by a rule or by a cost, so no other arm reaches one.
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in -- CR 810.10c: a teammate who can't get poison counters stops the team,
      -- since the team shares them (Game.counterSharers).
      Foldable.any (\member -> Foldable.any (prohibits . snd) (applying member gs)) (Game.counterSharers kind pid gs)

-- CR 726.4 / 101.2: is `pid` forbidden from becoming the monarch? CR 726.1 and
-- CR 726.3 only ALLOW a crowning.
prohibitsBecomingMonarch :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsBecomingMonarch = forbids (== ForbiddenAct.BecomeMonarch)

-- CR 122.1 / 101.2: is `pid` forbidden from removing counters of this kind from a
-- player?
prohibitsRemovingPlayerCounters :: PlayerCounterKind.PlayerCounterKind -> PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsRemovingPlayerCounters kind = forbids (== ForbiddenAct.RemovePlayerCounters kind)

-- CR 704.5c / 704.6b: how many more poison counters than the rules' number it
-- takes for `pid` to lose the game, every effect's added.
poisonTolerance :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
poisonTolerance pid gs =
  let more effect = case effect of
        PlayerEffect.PoisonTolerance n -> n
        _ -> 0
   in Foldable.sum (fmap (more . snd) (applying pid gs))

-- CR 903.10a: how many times over combat damage a commander deals `pid` counts,
-- every effect's multiplied together.
commanderDamageFactor :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
commanderDamageFactor pid gs =
  let times effect = case effect of
        PlayerEffect.MultiplyCommanderDamage n -> n
        _ -> 1
   in Foldable.product (fmap (times . snd) (applying pid gs))

-- CR 408.1: the source of an effect that lets `pid` keep only one commander in
-- the command zone, where one does.
commanderLimit :: PlayerId.PlayerId -> GameState.GameState -> Maybe (Maybe ObjectId.ObjectId)
commanderLimit pid gs =
  fmap (RowSource.object . fst) (Foldable.find ((== PlayerEffect.OneCommanderInCommandZone) . snd) (applying pid gs))

-- CR 702.166a: may `pid` sacrifice any permanent to bargain?
bargainsAnyPermanent :: PlayerId.PlayerId -> GameState.GameState -> Bool
bargainsAnyPermanent pid gs = Foldable.any ((== PlayerEffect.BargainsAnyPermanent) . snd) (applying pid gs)

-- CR 702.133a: is a spell `pid` cast using jump-start not exiled by it?
keepsJumpStartSpells :: PlayerId.PlayerId -> GameState.GameState -> Bool
keepsJumpStartSpells pid gs = Foldable.any ((== PlayerEffect.KeepsJumpStartSpells) . snd) (applying pid gs)

-- CR 700.2 / 613.11: a modal spell or ability `pid` controls, its instruction
-- letting them choose one or more modes in place of the number printed where an
-- effect says so (Far Out).
withModeEffects :: PlayerId.PlayerId -> GameState.GameState -> Modal.Type.Modal card ability -> Modal.Type.Modal card ability
withModeEffects pid gs =
  Modal.changingSelection $ \count selection ->
    if Foldable.any ((== PlayerEffect.MayChooseOneOrMoreModes) . snd) (applying pid gs) then Modal.orOneOrMore count selection else selection

-- CR 701.21a: what `pid` may sacrifice where a sacrifice asks for this, each
-- interchange in force admitted
-- (docs/decisions/what-slobad-lets-a-sacrifice-take.md).
sacrificeFilter :: PlayerId.PlayerId -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Filter.Type.Filter Keyword.Type.Keyword
sacrificeFilter pid gs filter_ =
  let widen f effect = case effect of
        PlayerEffect.SacrificesInterchangeably types -> Filter.interchanging types f
        _ -> f
   in Foldable.foldl' widen filter_ (fmap snd (applying pid gs))

-- sacrificeFilter where the predicate itself says whose permanents it takes:
-- each player's interchange admits only what that player controls.
sacrificeFilterForEach :: GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Filter.Type.Filter Keyword.Type.Keyword
sacrificeFilterForEach gs filter_ =
  let widened = do
        pid <- GameState.seating gs
        let theirs = sacrificeFilter pid gs filter_
        Monad.guard (theirs /= filter_)
        pure (Filter.Type.And [Filter.Type.HeldByPlayer Holder.Controller pid, theirs])
   in if Foldable.null widened then filter_ else Filter.Type.Or (filter_ : widened)

-- CR 732.1 / 101.2: can the game not become this? The rule names no player, so
-- one the effect reaches is enough.
prohibitsDaytime :: Daytime.Daytime -> GameState.GameState -> Bool
prohibitsDaytime designation = Foldable.any (Foldable.any ((== PlayerEffect.Cant (ForbiddenAct.BecomeDaytime designation)) . snd) . snd) . applyingEach

-- CR 700.13 / 101.2: is `pid` forbidden from committing a crime?
prohibitsCrimes :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsCrimes = forbids (== ForbiddenAct.CommitCrime)

-- CR 118.9 / 101.2: is `pid` forbidden from casting a spell for an alternative
-- cost?
prohibitsAlternativeCosts :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsAlternativeCosts = forbids (== ForbiddenAct.CastForAlternativeCost)

-- CR 704: does the state-based action not apply to `oid`, a permanent `pid`
-- controls? The printed rows are taken before `pid`, so a check asking about
-- every legend on the board walks them once.
stateBasedActionDoesntApplyTo :: StateBasedAction.StateBasedAction -> GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> Bool
stateBasedActionDoesntApplyTo action gs =
  let printed = printedRows gs
   in \pid oid -> Foldable.any (exemptsFrom action oid gs) (applyingGiven printed pid gs)

-- CR 704: do no state-based actions apply to this player (Rules Lawyer)?
exemptFromStateBasedActions :: PlayerId.PlayerId -> GameState.GameState -> Bool
exemptFromStateBasedActions pid gs =
  let exempts effect = case effect of
        PlayerEffect.StateBasedActionDoesntApply StateBasedAction.Every _ -> True
        _ -> False
   in Foldable.any (exempts . snd) (applying pid gs)

exemptsFrom :: StateBasedAction.StateBasedAction -> ObjectId.ObjectId -> GameState.GameState -> (RowSource.RowSource, PlayerEffect.PlayerEffect) -> Bool
exemptsFrom action oid gs =
  let exempts (source, effect) = case effect of
        PlayerEffect.StateBasedActionDoesntApply exempted matching -> (exempted == action || exempted == StateBasedAction.Every) && matchesObjectFrom source matching oid gs
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in exempts

-- | CR 500.1: are the phases of `pid`'s turn reversed right now? Each row
-- applying to them reverses the order once more, so an even number cancel out
-- (Topsy Turvy's ruling).
phasesReversed :: PlayerId.PlayerId -> GameState.GameState -> Bool
phasesReversed pid gs = odd (Foldable.length (filter ((== PlayerEffect.PhasesReversed) . snd) (applying pid gs)))

-- | CR 514.2: do "until end of turn" and "this turn" effects outlast this
-- cleanup step (Staying Power)? Read for every player, the effects being no
-- one player's. Once it has gone they end at the next cleanup step
-- (docs/decisions/when-effects-staying-power-kept-end.md).
turnEffectsLast :: GameState.GameState -> Bool
turnEffectsLast gs = Foldable.any (\pid -> Foldable.any ((== PlayerEffect.TurnEffectsDontEnd) . snd) (applying pid gs)) (Game.stillPlaying gs)

-- | CR 611.2b: a settle of this board, at which an effect kept past its time
-- ends only if a cleanup step would now end it (turnEffectsLast).
settling :: GameState.GameState -> Expiry.Moment
settling gs = Expiry.Settle (not (turnEffectsLast gs))

-- | CR 405.5 / 608.1: the stack, the object to resolve next first: its bottom
-- one under Queue of Beetles, the rest in their order. Read for every player,
-- the stack being no one player's.
resolutionOrder :: GameState.GameState -> [ObjectId.ObjectId]
resolutionOrder gs =
  let stack = TurnRegisters.stack (GameState.turn gs)
      reversed = Foldable.any (\pid -> Foldable.any ((== PlayerEffect.StackReversed) . snd) (applying pid gs)) (Game.stillPlaying gs)
   in case List.unsnoc stack of
        Just (rest@(_ : _), bottom) | reversed -> bottom : rest
        _ -> stack

-- | CR 901.9b: is `pid`'s planar die roll showing `face` a chaos roll?
isChaosRoll :: PlayerId.PlayerId -> PlanarDieFace.PlanarDieFace -> GameState.GameState -> Bool
isChaosRoll pid face gs = case face of
  PlanarDieFace.Chaos -> True
  PlanarDieFace.Blank -> Foldable.any ((== PlayerEffect.BlankPlanarDieRollsAreChaos) . snd) (applying pid gs)
  PlanarDieFace.Planeswalker -> False

-- | CR 504.1 / 613.11: how many cards nonactive `pid` draws during this draw
-- step beside the active players' turn-based draws, one per row whose relation
-- to `pid` an active player stands in.
drawStepDraws :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
drawStepDraws pid gs =
  Natural.length
    ( do
        (_, PlayerEffect.DrawsDuringDrawSteps relation) <- applying pid gs
        Monad.guard (Foldable.any (PlayerRelation.holds (Game.teams gs) relation pid) (Turn.activePlayers gs))
        pure relation
    )

-- | CR 101.4: do static abilities reverse the turn order right now? The printed
-- sentence names no player, so each row counts once however many seats it
-- reaches, and reverses the order once more, an even number cancelling out.
turnOrderReversedByStatic :: [(PlayerId.PlayerId, [(RowSource.RowSource, PlayerEffect.PlayerEffect)])] -> Bool
turnOrderReversedByStatic each =
  let sources =
        Set.fromList
          ( do
              (_, rows) <- each
              (source, PlayerEffect.TurnOrderReversed) <- rows
              pure source
          )
   in odd (Set.size sources)

-- | CR 401.2: the players whose libraries static abilities hold turned over
-- right now. Each row turns the library over once more, an even number
-- cancelling out.
librariesTurnedOver :: [(PlayerId.PlayerId, [(RowSource.RowSource, PlayerEffect.PlayerEffect)])] -> Set.Set PlayerId.PlayerId
librariesTurnedOver each = Set.fromList (fmap fst (filter (odd . Foldable.length . filter ((== PlayerEffect.LibraryTurnedOver) . snd) . snd) each))

-- | CR 101.4 / 401.2 / 611.3a: what static abilities say of the turn order and
-- of which way up each library lies. 'turnOrderReversedByStatic' is sampled into
-- Bookkeeping for Parun.Engine.Turn.turnOrder, which sits below the gather of
-- static abilities, and a library whose owner joins or leaves
-- 'librariesTurnedOver' is reversed where it lies
-- (docs/decisions/what-turning-the-libraries-over-does.md). Nothing announces a
-- static ability starting or stopping to apply, so the settle before priority
-- and each instruction of a resolution
-- (Parun.Engine.Resolve.Effect.applyEffectWith) sample them.
sampleStatics :: GameState.GameState -> GameState.GameState
sampleStatics gs =
  let each = applyingEach gs
      bookkeeping = GameState.bookkeeping gs
      earlier = Bookkeeping.librariesTurnedOver bookkeeping
      now = librariesTurnedOver each
      turned = Set.union (Set.difference earlier now) (Set.difference now earlier)
   in gs
        { GameState.bookkeeping = bookkeeping {Bookkeeping.turnOrderReversedByStatic = turnOrderReversedByStatic each, Bookkeeping.librariesTurnedOver = now},
          GameState.library = Foldable.foldr (Map.adjust Seq.reverse) (GameState.library gs) turned
        }

-- CR 701.32 / 904.9 / 101.2: may no scheme be set in motion right now? The
-- printed sentence names no player, so it is gathered from every still-playing
-- seat: "some player has it applying" is "it applies".
schemesCantBeSetInMotion :: GameState.GameState -> Bool
schemesCantBeSetInMotion gs =
  let prohibits effect = case effect of
        PlayerEffect.CantSetSchemesInMotion -> True
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any (Foldable.any (prohibits . snd) . snd) (applyingEach gs)

-- CR 603.6a / 603.2d / 613.11 / 101.2: how the effects applying to `pid`
-- change the triggering of `pid`'s abilities of `bearer` that `entrant`
-- entering causes to trigger, one entry per effect admitting it. `gs` is the
-- game immediately after the entry, so an effect's source entering beside the
-- entrant, or being it, counts (Hushwing Gryff's and Yarok, the Desecrated's
-- rulings).
entryTriggerings :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> [EntryTriggering.EntryTriggering]
entryTriggerings pid entrant bearer gs = moveTriggerings TriggeringMove.Entering pid [entrant] (bearer, gs) gs gs

-- CR 603.6a / 603.2d / 603.6c / 700.4 / 508.3 / 119.9 / 601.2i / 707.10 / 708.8
-- / 510.2 / 120.3 / 613.11 / 101.2: how the effects applying to `pid` in
-- `effects` change the triggering of `pid`'s abilities of the bearer that
-- `subjects` making `move`, `pid` gaining life, or `pid` casting or copying
-- `subjects`, cause to trigger, one entry per effect admitting any of them,
-- once however many attackers caused it. Each subject is read off `board`, and
-- the ability's bearer off the board paired with it. CR 109.5's "you" in either
-- filter is `pid`, not the object's controller.
moveTriggerings :: TriggeringMove.TriggeringMove -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> (ObjectId.ObjectId, GameState.GameState) -> GameState.GameState -> GameState.GameState -> [EntryTriggering.EntryTriggering]
moveTriggerings move pid subjects bearer effects board = fmap (EntriesTrigger.triggering . snd) (moveRules move pid subjects bearer effects board)

-- `moveTriggerings`, each rule whole and beside its source.
moveRules :: TriggeringMove.TriggeringMove -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> (ObjectId.ObjectId, GameState.GameState) -> GameState.GameState -> GameState.GameState -> [(RowSource.RowSource, EntriesTrigger.EntriesTrigger)]
moveRules move pid subjects (bearer, atBearer) effects board =
  let triggering (source, effect) = case effect of
        PlayerEffect.EntriesTrigger entries ->
          if EntriesTrigger.move entries == move && admitsSubjects source entries && matchesObjectFor pid source (EntriesTrigger.bearers entries) bearer atBearer
            then Just (source, entries)
            else Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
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
        TriggeringMove.BecomingTarget -> anySubject source entries
      anySubject source entries = Foldable.any (\subject -> matchesObjectFor pid source (EntriesTrigger.entrants entries) subject board) subjects
   in Maybe.mapMaybe triggering (applying pid effects)

-- CR 603.6a / 613.11: does an effect keep `entrant` entering from triggering
-- `pid`'s abilities of `bearer`?
silencesEntry :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
silencesEntry pid entrant bearer gs = Foldable.elem EntryTriggering.NoTrigger (entryTriggerings pid entrant bearer gs)

-- CR 700.4 / 613.11: does an effect applying to `pid` in `effects` keep
-- `dying` dying from triggering `pid`'s abilities of `bearer`, read off
-- `effects`? `before` is the game immediately before the death, so the
-- permanent is read as it last existed on the battlefield (Hushbringer's ruling
-- on an animated land).
silencesDeath :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> Bool
silencesDeath pid dying bearer effects before = Foldable.elem EntryTriggering.NoTrigger (moveTriggerings TriggeringMove.Dying pid [dying] (bearer, effects) effects before)

-- CR 603.2d: how many additional times each of `pid`'s abilities of the bearer
-- that `subjects` making `move` cause to trigger triggers, one per effect in
-- `effects` (Yarok, the Desecrated's and Teysa Karlov's rulings on two), with
-- each subject read off `board` and the bearer off the board paired with it.
additionalMoveTriggers :: TriggeringMove.TriggeringMove -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> (ObjectId.ObjectId, GameState.GameState) -> GameState.GameState -> GameState.GameState -> Natural.Type.Natural
additionalMoveTriggers move pid subjects bearer effects board =
  let counts (_, rule) = EntriesTrigger.triggering rule == EntryTriggering.AnAdditionalTime && Maybe.isNothing (EntriesTrigger.tapping rule)
   in List.genericLength (filter counts (moveRules move pid subjects bearer effects board))

-- CR 603.2d: what `pid` may tap for additional times as `entrant` entering
-- makes their ability of `bearer` trigger (EntriesTrigger.tapping), one offer
-- per effect, read off `gs` as `entryTriggerings` is.
entryTappings :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, Filter.Type.Filter Keyword.Type.Keyword)]
entryTappings pid entrant bearer gs =
  let offer (source, rule) = fmap ((,) source) (EntriesTrigger.tapping rule)
   in Maybe.mapMaybe offer (moveRules TriggeringMove.Entering pid [entrant] (bearer, gs) gs gs)

-- CR 603.2d / 613.11 / 101.2: how the effects applying to `pid` change the
-- triggering of `ability`, `pid`'s triggered ability of `bearer`, whatever its
-- event, one entry per effect admitting it (Roaming Throne's ruling on two
-- Thrones), asked of the game `gs` as the ability triggers (Event.Match picks
-- the board). CR 109.5's "you" in the bearers is the row's controller. An
-- ability is admitted by the keyword that minted it (TriggeredAbility.keyword),
-- so "ward abilities" reach rule 702.21a's and no printed twin.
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe triggering (applying pid gs)

-- CR 603.2d: how many additional times `ability`, `pid`'s triggered ability of
-- `bearer`, triggers, one per effect (`bearerTriggerings`).
additionalTriggers :: PlayerId.PlayerId -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility card ability -> GameState.GameState -> Natural.Type.Natural
additionalTriggers pid bearer ability gs = List.genericLength (filter (== EntryTriggering.AnAdditionalTime) (bearerTriggerings pid bearer ability gs))

-- CR 613.11 / 101.2: does an effect keep `ability`, `pid`'s triggered ability
-- of `bearer`, from triggering at all? Parun.Engine.Event.Match.bearerTriggers
-- is the reader, for the event scan alone: rule 702.21a's ward, the one
-- ability a row names (grep, 2026-11-15), is no state trigger.
silencesTriggers :: PlayerId.PlayerId -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility card ability -> GameState.GameState -> Bool
silencesTriggers pid bearer ability gs = Foldable.elem EntryTriggering.NoTrigger (bearerTriggerings pid bearer ability gs)

-- CR 508.1c / 101.2: is `pid` forbidden from attacking with creatures at all?
prohibitsAttackingWithCreatures :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsAttackingWithCreatures pid gs = Foldable.any (Maybe.isNothing . snd) (attackBans pid gs)

-- CR 508.1c / 611.2c: for each effect letting `pid` attack only one neighbor and
-- the planeswalkers they control, the player that is now: Nothing where nobody
-- is. Every one binds, so two naming different players leave nobody to attack
-- (Teyo's ruling, 2023-07-28), as when one ability resolves twice: each effect
-- keeps the direction chosen as it resolved (CR 608.2h, 611.2d). A nearest
-- opponent out of the effect's controller's range is nobody
-- (docs/decisions/whether-a-neighbor-out-of-range-is-passed-over.md).
soleAttackable :: PlayerId.PlayerId -> GameState.GameState -> [Maybe PlayerId.PlayerId]
soleAttackable pid gs =
  let seen source x = Foldable.elem x (Players.table (RowSource.controller source) gs)
      nearest (source, except) = fmap (\neighbor -> Monad.mfilter (seen source) (Filter.neighborOf (Game.teams gs) (Turn.orderReversed gs) (Game.stillPlayingInOrder gs) neighbor pid)) except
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe (traverse banOf) (applying pid gs)

-- CR 508.1h / 509.1d / 611.2a: the costs to attack (Left) and to block (Right)
-- installed over `pid`, each with its row's source.
-- Parun.Engine.AttackCost.costsOn judges each Left's scope against `pid` as the
-- protected player.
combatCostsOver :: PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, Either AttackCost.AttackCost BlockCost.BlockCost)]
combatCostsOver pid gs =
  let costOf (source, effect) = case effect of
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack cost -> Just (source, Left cost)
        PlayerEffect.CostToBlock cost -> Just (source, Right cost)
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe costOf (applying pid gs)

-- Does this OBJECT match a player effect's Filter? Not "does this spell match":
-- a noncreature criterion is true of a noncreature PERMANENT, so WHICH objects
-- an effect is asked about is the caller's to say.
--
-- Evaluated against the PROJECTED view (CR 613.1d, CR 613.1e), from the row's
-- controller's perspective (CR 109.5). An ability on the stack has no card, so
-- every atom naming a quality is false of it while `And []` stays true.
--
-- The SOURCE is the row's own, which is what makes IsHostOfSource (CR 303.4b)
-- and IsSource answerable. Its HOST is read live (CR 611.3a).
matchesObjectFrom :: RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Bool
matchesObjectFrom src filter_ oid gs =
  Filter.matches (contextFrom src oid gs) (Projection.viewOfObject oid gs) filter_

-- matchesObjectFrom with CR 109.5's "you" NAMED rather than read off the object.
--
-- A card being cast has no controller yet (CR 108.4), so its "you" is the
-- caster and not its owner: the two part for a card in another player's hand,
-- graveyard or library, which Filter.HeldBy Holder.CastFromPile You turns away.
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
-- A printed row's CR 607.2d choices come from Projection.framedBy, read through
-- CR 608.2h's last known information. A stored row's were baked as it began
-- (RowSource.choices; the Cheering Fanatic scenario under data/scenarios/cost).
-- The baked colour and subtype are a regression fence: no source changes them
-- under a stored row today.
--
-- A stored row's bound slots frame it, so a Filter.IsBound in the row names what
-- its resolution captured or Parun.Engine.Cast.bindUser bound.
--
-- CR 801.11: what the row sees is cut to its controller's range of influence,
-- whoever `you` is (Filter.ranger;
-- cr-801-11-cornered-market-sees-only-permanents-within-its-controllers-range-of-influence).
contextFor :: Maybe PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> Filter.Context
contextFor you row gs =
  let src = RowSource.object row
      frame s = Projection.framedWith (Maybe.fromMaybe (SourceContext.choicesOf (Game.acquisitionOf s gs) s gs) (RowSource.choices row)) s gs
      bound = RowSource.slots row
      slotted = if Map.null bound then id else Projection.framedBySlots gs (fmap (Set.map Recipient.ToObject) bound)
   in slotted (maybe id frame src ((Filter.contextIn gs you src) {Filter.ranger = RowSource.controller row}))

-- CR 601.3a's LOOKAHEAD: could a choice still to be made during this spell's
-- proposal leave the criterion not naming it? True means the player may begin
-- to cast the spell ignoring the effect, so prohibitsCasting negates it. The
-- spell as it stands is one of the views asked, except under CR 107.3c's
-- defined X, where it is no view the cast can reach.
--
-- X is the ONE choice SEARCHED for: CR 202.3e counts it as zero off the stack,
-- so the card and the spell may land on opposite sides. Flashback, face-down
-- and bestowed casts are each judged on a board of their own (Cast.proposedFor),
-- and no other choice changes a characteristic this criterion can read.
--
-- Over the PRINTED MANA COST's variables alone, where CR 202.3 reads a mana
-- value from, and only where X is the caster's to announce (CR 107.3b;
-- data/scenarios/cast-permission's "CR 107.3b a free cast fixes X at 0, so the
-- {X} spell is refused as even").
--
-- Lenience to BEGIN only: CR 601.2e judges the announced X, which
-- prohibitsAtManaValue below asks.
--
-- `context` must be the one the match was made in (castBanContext), the
-- caster's perspective and the ban's amount included, since this asks whether
-- that match could flip.
--
-- A ban on the one mana value its source's chosen number names needs no
-- threshold: reachableXs samples three or more, and at most one is banned.
--
-- Unprinted: a ban whose amount or chosen number bounds the mana value from
-- above ("less than the number of ..."), or which bans every mana value but the
-- chosen one, which X could escape past a bound reachableManaValues does not
-- sample to. Parun.FilterPositionLintSpec's "CR 601.3a no player effect
-- compares a mana value against anything but a literal" keeps it out of card
-- data.
choiceCouldEscape :: Filter.Context -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> Bool
choiceCouldEscape context criterion oid variable gs = not (Foldable.all (\view -> Filter.matches context view criterion) (proposedViews (Projection.viewOfObject oid gs) criterion oid variable gs))

-- CR 601.3a / 601.3b: the views of `oid` the choices its proposal has still to
-- make can leave it with on the stack, from `view` (the object's, or a half's
-- for an offer, CR 709.3a), enough of them to see every verdict `criterion`
-- gives: the view as it stands, and that view at each mana value an announced X
-- reaches (reachableManaValues). CR 107.3c's defined X replaces both: the spell
-- is cast at one of those values and never at its X of 0 off the stack (CR
-- 202.3e;
-- data/scenarios/spoils-of-war-under-omniscience-escapes-a-ban-on-its-in-hand-mana-value.json).
-- Empty only for a defined X with nobody to choose, which no cast reaches.
proposedViews :: Filter.View -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> [Filter.View]
proposedViews view criterion oid variable gs =
  let variables = variablesIn oid gs
      at mv = view {Filter.manaValue = Just mv}
   in case (Filter.manaValue view, variable) of
        (Just base, VariableChoice.Announced) -> view : fmap at (reachableManaValues criterion variables base)
        (Just base, VariableChoice.FixedAt x) -> [at (base + variables * toInteger x)]
        (Just base, VariableChoice.Defined xs) -> fmap (\x -> at (base + variables * toInteger x)) (Set.toAscList xs)
        _ -> [view]

-- CR 202.3e: the mana values a spell whose mana cost prints `variables` X's can
-- have once X is announced, from `base`, its mana value off the stack. Empty
-- when nothing varies.
--
-- FINITE by Filter.manaValueThresholds' argument: two steps past the greatest
-- literal the criterion compares against, nothing but parity is left to change,
-- so `climb + 2` samples have seen every verdict.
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

-- How many {X} the object's mana cost prints (CR 107.3), counted rather than
-- tested, because a cost printing the symbol twice moves the mana value in
-- steps of two.
--
-- Over all the MANA COST FACES (CR 202.3b), since CR 202.3c reads a melded
-- permanent's cost off two cards.
--
-- None where an effect has set that cost, no set cost having an {X}
-- (Modification.SetManaCost); an object printing none is never projected.
variablesIn :: ObjectId.ObjectId -> GameState.GameState -> Integer
variablesIn oid gs =
  let printed = Foldable.sum (fmap (maybe 0 Quantity.variablesOf . Face.manaCost) (Game.manaCostFacesOf oid gs))
   in if printed > 0 && Maybe.isJust (PC.setManaCost (Projection.project oid gs)) then 0 else printed

-- CR 601.2e: the legality check choiceCouldEscape's lenience defers to: a
-- quality-bearing prohibition asked again at `manaValue`, X now announced.
-- Only CantCastMatching, the one prohibition reading a quality X moves;
-- prohibitsCasting judged the rest at the proposal
-- (cast-permission/cr-601-2e-an-announced-x-that-leaves-the-spell-even-takes-the-cast-back).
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

-- CR 601.3: the Context a CastFrom row's `matching` is matched against:
-- matchesObjectFor's, at the holder's "you", with the grant's `amount` framed
-- in. The player the row applies to is the Context's recipient, as
-- `printedRows` makes it for a condition, for Filter.HeldByRecipient.
permissionContext :: PlayerId.PlayerId -> RowSource.RowSource -> CastFromZone.CastFromZone -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context
permissionContext pid source grant oid gs =
  amountFramed (targetPerspective pid source gs) source (CastFromZone.amount grant) oid gs ((contextFor (Just (permissionHolder pid (RowSource.object source) gs)) source gs) {Filter.recipient = Just pid})

-- CR 601.2e / 601.3: prohibitsAtManaValue's permission-side twin. Does the CR
-- 601.3 permission a cast is made under admit `oid` at one of the views
-- `variable` leaves it (proposedViews)? Nothing, a cast needing no permission,
-- always does (data/scenarios/cast-permission's "CR 601.2e Serra Paragon admits
-- Protean Hydra at X = 2 and not at X = 3").
--
-- The permission names only its source and grant, so the rows under that pair
-- are looked up again for their RowSource, which carries a stored row's baked
-- choices (CR 608.2h); any of them admitting it is enough. A pair no row
-- answers to any more falls back to the source read live. That and framing in
-- the grant's `amount` are regression fences.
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
-- in one of the views `variable` leaves it (proposedViews)?
grantMatches :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> RowSource.RowSource -> CastFromZone.CastFromZone -> ObjectId.ObjectId -> GameState.GameState -> Bool
grantMatches variable pid source grant oid gs = Foldable.any (\view -> Filter.matches (permissionContext pid source grant oid gs) view (CastFromZone.matching grant)) (proposedViews (Projection.viewOfObject oid gs) (CastFromZone.matching grant) oid variable gs)

-- CR 613.11 / 601.2f: the cost increases, reductions and additional non-mana
-- components that apply to `pid` CASTING `oid`.
--
-- `targets` is CR 601.2c's announcement, empty for a caller standing before it.
-- `gs` has the spell on the stack, a gate's caller handing in Game.asSpell's
-- board, so its caster controls it (CR 112.2) and no count of a graveyard holds
-- it (CR 601.2a).
spellCostAdjustments :: Set.Set Recipient.Recipient -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
spellCostAdjustments targets pid oid gs =
  let peers = Projection.fullView gs
   in modifierAdjustments
        (spellCostRows pid oid gs)
        (\source wanted -> perTargetCount peers targets pid source gs wanted)
        (perEachCount pid oid gs)

-- | CR 601.2f: the mana each player's effects add to what `pid` pays to cast
-- `oid`, the keyword's cost it is cast for included, before any reduction.
-- Arguments as spellCostAdjustments'.
spellTaxes :: Set.Set Recipient.Recipient -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Map.Map PlayerId.PlayerId Natural.Type.Natural
spellTaxes targets pid oid gs =
  let peers = Projection.fullView gs
      castFor = Keyword.familyOf =<< Object.castUsing =<< Game.lookupObject oid gs
   in taxesOf
        (spellCostRows pid oid gs <> foldMap (\family -> keywordCostRows (applying pid) family pid oid gs) castFor)
        (\source wanted -> perTargetCount peers targets pid source gs wanted)
        (perEachCount pid oid gs)

-- The mana modifierAdjustments' increases come to, by the player each row's
-- "you" names (CR 109.5). A row no player controls taxes nobody.
taxesOf :: [(RowSource.RowSource, CostModifier.CostModifier)] -> (RowSource.RowSource -> PerTarget.PerTarget -> Natural.Type.Natural) -> (RowSource.RowSource -> CountedAgainst.CountedAgainst -> Quantity.Type.Quantity -> Natural.Type.Natural) -> Map.Map PlayerId.PlayerId Natural.Type.Natural
taxesOf rows counted each = Map.fromListWith (+) $ do
  row@(source, _) <- rows
  Just who <- [RowSource.controller source]
  let added = CostAdjustments.increases (modifierAdjustments [row] counted each)
  pure (who, Integer.toNaturalSaturating (Foldable.sum (fmap Quantity.manaCostValue added)))

-- CR 118.7 / 116.2: the cost increases, reductions and additional components
-- that apply to `pid` paying the cost of this special action with `oid`: the
-- Room whose door is unlocked, or the card being plotted. A special action has
-- no targets and no ordinal, Parun.Codec.CostModifier refusing both, so neither
-- is asked.
specialActionCostAdjustments :: CostedSpecialAction.CostedSpecialAction -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
specialActionCostAdjustments action pid oid gs =
  let reaches source modifier =
        Foldable.elem (CostModifier.subject modifier) (CostSubject.SpecialActions action : anyWay)
          && matchesObjectFor pid source (CostModifier.matching modifier) oid gs
      anyWay = case action of
        CostedSpecialAction.TurnFaceUp _ -> [CostSubject.SpecialActions (CostedSpecialAction.TurnFaceUp Nothing)]
        _ -> []
   in modifierAdjustments
        ( do
            (source, PlayerEffect.ModifyCost modifier) <- applying pid gs
            Monad.guard (reaches source modifier)
            pure (source, modifier)
        )
        (\_ _ -> 0)
        (perEachCount pid oid gs)

-- CR 601.2f: the adjustments that apply to the cost `family`'s keyword offers
-- `pid` casting `oid`. Parun.Codec.CostModifier refuses a target and an
-- ordinal, so neither is asked.
keywordCostAdjustments :: KeywordFamily.KeywordFamily -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
keywordCostAdjustments family pid = keywordCostAdjustmentsGiven (applying pid) family pid

-- keywordCostAdjustments, and an activation's too (CR 602.2b), given the effect
-- list: activationCostAdjustmentsGiven's contract.
keywordCostAdjustmentsGiven :: (GameState.GameState -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)]) -> KeywordFamily.KeywordFamily -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
keywordCostAdjustmentsGiven effects family pid oid gs =
  modifierAdjustments (keywordCostRows effects family pid oid gs) (\_ _ -> 0) (perEachCount pid oid gs)

-- The ModifyCost rows that reach the cost `family`'s keyword offers.
keywordCostRows :: (GameState.GameState -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)]) -> KeywordFamily.KeywordFamily -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, CostModifier.CostModifier)]
keywordCostRows effects family pid oid gs = do
  (source, PlayerEffect.ModifyCost modifier) <- effects gs
  Monad.guard (CostModifier.subject modifier == CostSubject.KeywordCosts family)
  Monad.guard (matchesObjectFor pid source (CostModifier.matching modifier) oid gs)
  pure (source, modifier)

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
-- `counted` answers `perTarget`, which repeats the change, and `whichTargets`:
-- with `leastTargets` or more matching the change applies, once however many do
-- (Kopala, Warden of Waves' ruling). `each` answers `perEach`, which repeats it
-- again.
--
-- A repeated change is its amount or components REPEATED rather than
-- multiplied, so a typed amount needs no arithmetic. Each reduction keeps its
-- OWN floor and colour confinement, and each addition its SCALE for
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
              let repeated = ManaCost.MkManaCost . Foldable.concat . List.genericReplicate times . ManaCost.unwrap
              pure (reduction {AppliedReduction.amount = repeated (AppliedReduction.amount reduction), AppliedReduction.orElse = fmap repeated (AppliedReduction.orElse reduction)}),
          -- CR 118.8. A spell's own PRINTED additional costs are NOT among
          -- these: they arrive through Parun.Engine.Cost.plus at CR 601.2b. Nor
          -- is an OPTIONAL addition, which spellOptionalAdditions offers then.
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

-- CR 613.11 / 601.2f: the ModifyCost rows that reach `pid` casting `oid`.
spellCostRows :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, CostModifier.CostModifier)]
spellCostRows pid oid gs =
  let reaches source modifier = case CostModifier.subject modifier of
        CostSubject.Spells ->
          matchesObjectFor pid source (CostModifier.matching modifier) oid gs
            && maybe True (nthCast pid source (CostModifier.matching modifier) (CostModifier.whichTargets modifier) oid gs) (CostModifier.onlyNth modifier)
        -- Turned away by the SUBJECT and not by its Filter.
        CostSubject.Activations _ -> False
        CostSubject.SpecialActions _ -> False
        -- Reaches the keyword's cost alone (keywordCostAdjustments,
        -- keywordCostChange).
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
-- casting `oid`, one per row, each with its source and the reduction paying it
-- brings, judged of the spell on the stack (Game.asSpell) as
-- spellCostAdjustments is: a fence, no such row asking who controls it. Asked before CR 601.2c, so no target is
-- read: a fence too, Parun.Codec.CostModifier's additionCheck refusing an
-- optional addition that is per target or per each.
spellOptionalAdditions :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, CostAddition.CostAddition, AppliedReduction.AppliedReduction)]
spellOptionalAdditions pid oid gs =
  do
    (source, modifier) <- spellCostRows pid oid (Game.asSpell pid oid gs)
    CostChange.Add addition <- [CostModifier.change modifier]
    Just reduction <- [CostAddition.optional addition]
    pure (source, addition, reduction)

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

-- CR 601.2c / 601.2f: how many times a per-target cost change applies: the
-- DISTINCT objects and players among the announced `targets` that `wanted`
-- matches, against each one's own view with the effect's source framing it and
-- `targetPerspective`'s "you". Distinct, not per instance of the word (Hinata,
-- Dawn-Crowned's ruling), so Filter.View's `targetCount`, which counts
-- instances, is not this. Merging by referent is a regression fence: the
-- announcement's union already merges a recipient named twice.
perTargetCount :: Count.ViewOf -> Set.Set Recipient.Recipient -> PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> PerTarget.PerTarget -> Natural.Type.Natural
perTargetCount peers targets pid source gs perTarget =
  let referent r = (Recipient.objectOf r, Recipient.playerOf r)
      matching = Set.map referent (Set.filter (perTargetMatches peers pid source gs (PerTarget.matching perTarget)) targets)
   in Foldable.sum (fmap (perTargetTimes peers pid source gs perTarget . fst) (Set.toList matching))

-- CR 601.2f: how many times ONE matching target repeats a per-target change --
-- once, or its `each` read against that target with perEachCount's context. A
-- player target has no object to read, so a count gives it no times: a fence,
-- since no `each` in data/cards/ admits a player. `peers` is perTargetMatches'.
perTargetTimes :: Count.ViewOf -> PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> PerTarget.PerTarget -> Maybe ObjectId.ObjectId -> Natural.Type.Natural
perTargetTimes peers pid source gs perTarget target = case PerTarget.each perTarget of
  Nothing -> 1
  Just quantity ->
    let context = contextFor (Just (targetPerspective pid source gs)) source gs
     in maybe 0 Integer.toNaturalSaturating (target >>= \oid -> Quantity.evaluate peers context gs oid quantity)

-- CR 118.9: does a free-cast grant cover this card, `pid` its filter's "you"?
--
-- CR 107.3c / 202.3e: a defined X (`variable`) is judged at the values it can
-- take, any one enough
-- (docs/decisions/whether-a-cast-permission-judges-a-defined-x-at-the-spells-mana-value.md);
-- an announced X is CR 107.3b's 0 under a free cast, the view as it stands
-- (spoils-of-war-under-fires-of-invention-is-judged-at-its-defined-x).
-- Parun.Engine.Cast.grantAdmits re-asks it at the X announced.
freeCastAdmits :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> RowSource.RowSource -> FreeCast.FreeCast -> ObjectId.ObjectId -> GameState.GameState -> Bool
freeCastAdmits variable pid source grant oid gs =
  let views = case variable of
        VariableChoice.Announced -> [Projection.viewOfObject oid gs]
        _ -> proposedViews (Projection.viewOfObject oid gs) (FreeCast.spells grant) oid variable gs
   in Foldable.any (\view -> Filter.matches (amountFramed (targetPerspective pid source gs) source (FreeCast.amount grant) oid gs (contextFor (Just pid) source gs)) view (FreeCast.spells grant)) views
        && maybe True (nthCast pid source (FreeCast.spells grant) Nothing oid gs) (FreeCast.onlyNth grant)

-- CR 118.9: the budget a cast paying `grant`'s cost spends -- Just Nothing for
-- an unlimited grant, Just its key while a use is left, and Nothing once it is
-- spent. A once-per-effect grant has no stored row to drop, so no use
-- (Parun.EffectLintSpec's OncePerEffect lint keeps a card from writing one).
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
-- (Parun.Engine.Engine.closeTurn; Warped Space's once-each-turn scenario).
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
-- CastFromZone's) reads with targetPerspective's "you", a cast ban's with the
-- caster's (castBanContext).
amountFramed :: PlayerId.PlayerId -> RowSource.RowSource -> Maybe Quantity.Type.Quantity -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context -> Filter.Context
amountFramed you source amount oid gs context = case amount of
  Nothing -> context
  Just quantity ->
    let against = Maybe.fromMaybe oid (RowSource.object source)
        perspective = contextFor (Just you) source gs
     in context {Filter.slotAmount = const (Quantity.evaluate (Projection.fullView gs) perspective gs against quantity)}

-- CR 601.3a / 109.5: the Context a CantCastMatching row judges `oid` in: the
-- caster `pid` is "you", of the Filter and of the `amount` beside it (the
-- cast-prohibition scenarios naming Lavinia).
castBanContext :: PlayerId.PlayerId -> RowSource.RowSource -> Maybe Quantity.Type.Quantity -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context
castBanContext pid source amount oid gs = amountFramed pid source amount oid gs (contextFor (Just pid) source gs)

-- CR 601.2f: how many times a `perEach` cost change applies, its Quantity read
-- as the total is determined. ChangeSource reads it against the row's SOURCE
-- (CR 113.7) with `targetPerspective`'s "you", or against the object paying
-- where the row names no source. PaidFor reads it against the spell or
-- activation source `oid`, with the paying player `pid` as "you" (CR 109.5;
-- Parun.CostSpec's "Hum of the Radix" group). Still framed by the row's source,
-- so its choices reach the count (CR 607.2d;
-- data/scenarios/cost/cr-601-2f-607-2d-seal-of-the-guildpact-*). A negative or
-- undeterminable count applies the change no times.
perEachCount :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> RowSource.RowSource -> CountedAgainst.CountedAgainst -> Quantity.Type.Quantity -> Natural.Type.Natural
perEachCount pid oid gs source countedAgainst quantity =
  let (context, against) = case countedAgainst of
        CountedAgainst.ChangeSource -> (contextFor (Just (targetPerspective pid source gs)) source gs, Maybe.fromMaybe oid (RowSource.object source))
        CountedAgainst.PaidFor -> (contextFor (Just pid) source gs, oid)
   in maybe 0 Integer.toNaturalSaturating (Quantity.evaluate (Projection.fullView gs) context gs against quantity)

-- Does one announced target count towards a per-target change? `peers` is the
-- caller's one Projection.fullView of `gs`, so asking many targets gathers once;
-- bind the partial application outside the loop to share the context too.
perTargetMatches :: Count.ViewOf -> PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Recipient.Recipient -> Bool
perTargetMatches peers pid source gs wanted =
  let context = contextFor (Just (targetPerspective pid source gs)) source gs
   in maybe False (\view -> Filter.matches context view wanted) . Count.viewOfRecipient peers gs

-- CR 109.5: the "you" a cost modifier's TARGET criteria are read with -- the
-- row's controller. Not the target's own controller, which would make "a
-- creature you control" true of every creature, and not the paying player, who
-- may be that controller's opponent (Parun.CostSpec's "Kopala, Warden of Waves"
-- group).
--
-- A source naming no controller (liveSource) falls back to its object's, then
-- to the paying player.
targetPerspective :: PlayerId.PlayerId -> RowSource.RowSource -> GameState.GameState -> PlayerId.PlayerId
targetPerspective pid source gs = Maybe.fromMaybe pid (Foldable.asum [RowSource.controller source, RowSource.object source >>= \oid -> Projection.controllerOf oid gs])

-- Every question a cost change in force for `pid` asks of ONE target, answered:
-- its `whichTargets` as 0 or 1 and its `perTarget` as the times the target
-- repeats the change, -1 where it does not match. These are the only reads the
-- gathered adjustments make of CR 601.2c's targets, so two targets answering
-- alike are interchangeable to them (Parun.Engine.Cost.aimingSignature). Asked
-- of every such change in force, not only those reaching the cost at hand: an
-- extra question only splits targets further.
--
-- `effects` are `applying pid gs` and `peers` Projection.fullView of `gs`. Bind
-- the partial application outside a loop over targets, or each target frames
-- every row again.
targetQuestions :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Count.ViewOf -> PlayerId.PlayerId -> GameState.GameState -> Recipient.Recipient -> [Integer]
targetQuestions effects peers pid gs =
  let ask (source, effect) = case effect of
        PlayerEffect.ModifyCost modifier ->
          let matches wanted =
                let meets = perTargetMatches peers pid source gs wanted
                 in case CostModifier.subject modifier of
                      CostSubject.Spells -> meets
                      CostSubject.Activations _ -> meets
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

-- "The FIRST activated ability you activate during your turn": in a turn the
-- scope admits, are there exactly one fewer than the ordinal activations by
-- `pid` earlier this turn matching the criteria? Reduced or not, and whether or
-- not the effect asking existed yet (Tezzeret, Betrayer of Flesh's ruling).
-- Asked of TurnRegisters.activationsThisTurn's snapshots rather than the live
-- board (Count.pastView).
nthActivation :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ActivationCriteria.ActivationCriteria Keyword.Type.Keyword -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> GameState.GameState -> TurnOrdinal.TurnOrdinal -> Bool
nthActivation pid source criterion criteria aimedAt gs (TurnOrdinal.MkTurnOrdinal scope n) =
  let admits past =
        PastActivation.activator past == pid
          && Filter.matches (contextFor (Just (targetPerspective pid source gs)) source gs) (Count.pastView (PastActivation.source past)) criterion
          && Count.activationMeets criteria past
          && aimedAtSome pid source gs aimedAt (PastActivation.targets past)
   in Turn.turnScopeAdmits (Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) (contextFor (Just pid) source gs) gs) gs scope (TurnRegisters.activePlayer (GameState.turn gs)) pid
        && countIs n admits (Foldable.toList (Turn.activationsThisTurn gs))

-- Is this a reduction reaching only the nth activation of a turn?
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

-- nthActivation's twin over CR 601.2i's casts: in a turn the scope admits, did
-- `pid` cast exactly one fewer than the ordinal spells matching `criterion`,
-- and aimed at something `aimedAt` matches, earlier this turn? Reduced or not,
-- and whether or not the effect asking existed yet (Shadow in the Warp's
-- ruling).
--
-- Asked of the casts the log holds before `oid`'s own (Game.castsBefore), or of
-- all of them while `oid` is still being cast, since CR 601.2f runs before CR
-- 601.2i files it.
nthCast :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> ObjectId.ObjectId -> GameState.GameState -> TurnOrdinal.TurnOrdinal -> Bool
nthCast pid source criterion aimedAt oid gs (TurnOrdinal.MkTurnOrdinal scope n) =
  let context = contextFor (Just pid) source gs
      earlier = Maybe.fromMaybe (Foldable.toList (Game.castsInLog (Turn.eventsThisTurn gs))) (Game.castsBefore oid gs)
   in Turn.turnScopeAdmits (Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) context gs) gs scope (TurnRegisters.activePlayer (GameState.turn gs)) pid
        && countIs n (\cast -> castMatching pid source criterion gs cast && aimedAtSome pid source gs aimedAt (SpellWasCast.targets cast)) earlier

-- CR 118.9 through CR 602.2b: the costs `pid` may pay RATHER THAN the stated
-- cost of an ability of `srcId` stamped `stamp`. Offered at CR 601.2b; CR
-- 118.9d's increases and reductions then apply to whichever is chosen.
-- `effects` is `applying pid gs`, which an enumeration takes once for every
-- ability.
alternativeActivationCosts :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe Keyword.Type.Keyword -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
alternativeActivationCosts effects pid srcId stamp gs =
  let admitted (source, AlternativeKeywordCost.MkAlternativeKeywordCost granted criterion onlyFirst amount) =
        if maybe True (nthActivation pid source criterion ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Just granted, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Nothing, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False} Nothing gs . firstOf) onlyFirst
          then Just amount
          else Nothing
   in Maybe.mapMaybe admitted (alternativeKeywordRows effects pid srcId stamp gs)

-- CR 118.12 and Thick-Skinned Goblin's ruling: the costs `pid` may pay rather
-- than the cost a resolving ability that `stamp` TRIGGERED offers, its source
-- being `srcId`. Offered beside the stated cost.
--
-- Unprinted: an ordinal on such a row, which counts activations and so is never
-- offered here. Parun.CardSpec's "no card writes an ordinal alternative to a
-- triggered keyword's cost" keeps it out of card data.
alternativeTriggerCosts :: PlayerId.PlayerId -> ObjectId.ObjectId -> Keyword.Type.Keyword -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
alternativeTriggerCosts pid srcId stamp gs =
  fmap (AlternativeKeywordCost.cost . snd) (filter (Maybe.isNothing . AlternativeKeywordCost.onlyFirst . snd) (alternativeKeywordRows (applying pid gs) pid srcId (Just stamp) gs))

-- The AlternativeKeywordCost rows among `effects` reaching an ability of
-- `srcId` stamped `stamp`: the criterion is matched against `srcId` with CR
-- 109.5's "you" the player `pid` the rows apply to, not `srcId`'s controller
-- (thick-skinned-goblin-offers-no-zero-for-the-echo-of-a-permanent-an-opponent-took-in-response).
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
-- additional components that apply to `pid` ACTIVATING an ability of `srcId`.
--
-- The criterion is matched against `srcId`, the ability's SOURCE PERMANENT,
-- projected rather than printed. `facts` are the facts about the ABILITY that
-- Parun.Types.ActivationCriteria asks, which only the caller has. Each is a
-- rulebook citation or classification, never what the ability does.
--
-- `targets` are CR 601.2c's announced targets. A caller that has not reached CR
-- 601.2c hands the empty set (Parun.Engine.Activate.activateAbility gathers
-- once before the targets exist and again after), and one that has to MEASURE
-- the cost before that moment searches the aimings
-- (Parun.Engine.Activatable.aimingSomewhere).
activationCostAdjustments :: Set.Set Recipient.Recipient -> AbilityFacts.AbilityFacts -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
activationCostAdjustments targets facts pid srcId gs = activationCostAdjustmentsGiven (applying pid gs) pid targets facts srcId gs

-- CR 602.2b / 601.2f: the ModifyCost rows that reach `pid` activating this
-- ability of `srcId`, given activationCostAdjustmentsGiven's effect list.
activationCostRows :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> AbilityFacts.AbilityFacts -> ObjectId.ObjectId -> GameState.GameState -> [(RowSource.RowSource, CostModifier.CostModifier)]
activationCostRows effects pid facts srcId gs =
  let -- CR 602.1b: an instruction of the source's own ability misses one another
      -- object lent it, whatever name or keyword they share; the lent one's
      -- comes under the lender's name (Projection.lentCostRows;
      -- agatha-s-soul-cauldron-lends-a-drain-its-holder-s-own-drain-does-not-cheapen).
      lentByAnother criteria =
        not (Foldable.any Binding.isAcquired (ActivationCriteria.whichAbility criteria))
          && Foldable.any (/= srcId) (Binding.acquiredSource =<< AbilityFacts.name facts)
      -- The source filter, the facts about the ABILITY that no source filter can
      -- answer, then the ordinal, asked with the same criteria.
      reaches source modifier = case CostModifier.subject modifier of
        CostSubject.Activations criteria ->
          let criterion = CostModifier.matching modifier
           in matchesObjectFrom source criterion srcId gs
                && Filter.abilityMeets criteria facts
                && not (Filter.ofThisAbility criteria && lentByAnother criteria)
                && maybe True (nthActivation pid source criterion criteria (CostModifier.whichTargets modifier) gs) (CostModifier.onlyNth modifier)
        -- Turned away by the SUBJECT and not by the Filter, which a noncreature
        -- permanent could match.
        CostSubject.Spells -> False
        CostSubject.SpecialActions _ -> False
        CostSubject.KeywordCosts _ -> False
   in do
        (source, PlayerEffect.ModifyCost modifier) <- effects <> ownActivationRows pid srcId gs
        Monad.guard (reaches source modifier)
        pure (source, modifier)

-- | spellTaxes for an activation (CR 602.2b), arguments as
-- activationCostAdjustments'.
activationTaxes :: Set.Set Recipient.Recipient -> AbilityFacts.AbilityFacts -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Map.Map PlayerId.PlayerId Natural.Type.Natural
activationTaxes targets facts pid srcId gs =
  let peers = Projection.fullView gs
      effects = applying pid gs
   in taxesOf
        (activationCostRows effects pid facts srcId gs <> foldMap (\family -> keywordCostRows (const effects) family pid srcId gs) (Keyword.familyOf =<< AbilityFacts.keyword facts))
        (\source perTarget -> perTargetCount peers targets pid source gs perTarget)
        (perEachCount pid srcId gs)

-- The same gather given the effect list the CALLER has already taken:
-- `applying` walks everything in play and does not depend on which permanent's
-- ability is being adjusted, so a loop over permanents hoists it.
--
-- IT MUST BE `applying pid gs`'s OWN ANSWER for the same pid and the same
-- board; nothing in the type says so. The per-object half it lacks,
-- ownActivationRows, is added here.
activationCostAdjustmentsGiven :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> Set.Set Recipient.Recipient -> AbilityFacts.AbilityFacts -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
activationCostAdjustmentsGiven effects pid targets facts srcId gs =
  let peers = Projection.fullView gs
      gathered =
        modifierAdjustments
          (activationCostRows effects pid facts srcId gs)
          -- CR 601.2c's chosen targets, players included: Dwarven Mauler's "equip
          -- abilities you activate THAT TARGET THIS CREATURE", High Troller's
          -- "targeted". None on an empty set.
          (\source perTarget -> perTargetCount peers targets pid source gs perTarget)
          (perEachCount pid srcId gs)
      -- CR 702.193a/b: power-up's own reduction, the rule's and not an effect's,
      -- so it is asked of the ability's stamp rather than gathered off a row.
      -- Read off the projection, so a copy reduces by the mana cost it copied
      -- (CR 707.2); CR 107.3g's {X} is 0
      -- (data/scenarios/activate/cr-702-193a-whole-card-hulk-powers-up-once-for-3-and-is-refused-the-second-time.json).
      ruleReduction
        | Foldable.any Keyword.reducesByManaCostOnEntry (AbilityFacts.keyword facts) && matchesObjectFrom (liveSource (Just srcId)) (Filter.Type.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Battlefield, EnteredZone.from = Set.empty, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}) srcId gs =
            fmap (\manaCost -> AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost (filter (/= ManaSymbol.Variable) (ManaCost.unwrap manaCost))) 0 Nothing []) (Maybe.maybeToList (PC.manaCost (Projection.project srcId gs)))
        | otherwise = []
      -- CR 903.8's tax, on the one ability that says it owes it.
      commanderTax = do
        Just (Keyword.Type.Ninjutsu payload) <- [AbilityFacts.keyword facts]
        Monad.guard (Ninjutsu.variant payload == NinjutsuVariant.FixedCommander)
        let casts = Commander.taxedCasts pid srcId gs
        Monad.guard (casts > 0)
        pure (ManaCost.MkManaCost [ManaSymbol.Generic (2 * casts)])
      -- A mono permanent's additional {T} (CR 118.8), the supertype's and not an
      -- effect's: once however many effects made it mono, and only where the
      -- activation cost lacks one.
      monoTap :: [(CostScale.CostScale, CostComponent.CostComponent Keyword.Type.Keyword)]
      monoTap = do
        Monad.guard (Set.notMember ProhibitedCost.WithTapSymbol (AbilityFacts.costs facts))
        Monad.guard (Foldable.any (Set.member (Supertype.Unlisted UnlistedSupertype.Mono) . Filter.supertypes) (peers srcId))
        pure (CostScale.Once, CostComponent.TapThis)
   in gathered
        { CostAdjustments.components = CostAdjustments.components gathered <> monoTap,
          CostAdjustments.increases = commanderTax <> CostAdjustments.increases gathered,
          CostAdjustments.reductions = ruleReduction <> CostAdjustments.reductions gathered,
          -- The cost adjusted is the one paid alone, an alternative one
          -- included.
          CostAdjustments.keywordCost = keywordCostChange (const effects) (AbilityFacts.keyword facts) 0 pid srcId gs
        }

-- CR 601.3b: may `pid` begin to cast `oid` as though it had flash? By CR
-- 702.8a and CR 117.1a that is any time they have priority, so a True here is
-- the whole of the widening, and Parun.Engine.Cast.timingOk needs no second
-- window to compare against.
--
-- Asked BESIDE Cast.instantSpeed rather than inside it: folding this into
-- instantSpeed, let alone into Turn.sorcerySpeedWindow (CR 307.1), would make
-- an equip ability on the same board instant-speed, which CR 307.5 does not say
-- (cast-permission/cr-307-5-vedalken-orrery-does-not-give-it-back-on-bob-s-turn).
--
-- The criterion is asked of the spell as it stands AND of what a choice still
-- to be made during the proposal could make of it (choiceCouldApply below).
-- `gs` is asProposed-stamped, so the view is the chosen half's. `effects` is
-- `pid`'s `applying` list on it.
mayCastAsThoughItHadFlash :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayCastAsThoughItHadFlash effects pid oid gs = Foldable.any (grantReaches castFlashGrant pid oid gs) effects

-- CR 601.1a / 601.3b: may `pid` PLAY `oid` as though it had flash, for CR
-- 116.2a's land-play window?
--
-- Reads ONLY MayPlayAsThoughItHadFlash, and not CastAsThoughItHadFlash: a land
-- is never cast (CR 305.1). `effects` is `pid`'s `applying` list on `gs`.
mayPlayAsThoughItHadFlash :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayPlayAsThoughItHadFlash effects pid oid gs = Foldable.any (grantReaches landPlayFlashGrant pid oid gs) effects

-- CR 116.2h / 702.143a: may `pid` foretell on any player's turn, past the
-- rule's "during their turn"?
mayForetellDuringAnyTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
mayForetellDuringAnyTurn pid gs = Foldable.any ((== PlayerEffect.MayForetellDuringAnyTurn) . snd) (applying pid gs)

-- CR 305.1 / 601.3 / 707.2: the permissions to play a card as a copy, as a land
-- (Dakkon Blackblade Avatar) or a spell (Form of the Mulldrifter) by `playedAs`,
-- under which `pid` may play `oid`, a land from their own hand alone, the card
-- matched as it lies from each permission's source, which is named with it.
-- Unprinted: a stored row of one, with no object to name; none is offered.
-- `effects` is `pid`'s `applying` list on `gs`.
playAsCopyPermissions :: PlayedAs.PlayedAs -> [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(ObjectId.ObjectId, PlayAsCopy.PlayAsCopy)]
playAsCopyPermissions playedAs effects pid oid gs
  | playedAs == PlayedAs.LandAtRandom && Foldable.notElem oid (Game.zoneMembers Zone.Hand pid gs) = []
  | otherwise = do
      (source, PlayerEffect.PlayAsCopy permission) <- effects
      Monad.guard (PlayAsCopy.playedAs permission == playedAs && matchesObjectFrom source (PlayAsCopy.cards permission) oid gs)
      Just src <- [RowSource.object source]
      pure (src, permission)

-- CR 109.1 / 707.2: the objects in the game playAsCopyPermissions' cast
-- permissions let `pid` cast `oid` as a copy of, wherever they are.
copiedInGame :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
copiedInGame effects pid oid gs = do
  row@(source, PlayerEffect.PlayAsCopy permission) <- effects
  Monad.guard (PlayAsCopy.copiedFrom permission == CopiedFrom.TheGame && not (Foldable.null (playAsCopyPermissions (PlayAsCopy.playedAs permission) [row] pid oid gs)))
  filter (\x -> matchesObjectFrom source (PlayAsCopy.original permission) x gs) (Map.keys (GameState.objects gs))

-- CR 201.4 / 601.3: the permissions to play a card as another `pid` names
-- (Richard Garfield, Ph.D.; Fourth Stage of Magic Design) with a use left, each
-- with its source. `effects` is `pid`'s `applying` list on `gs`. Unprinted: a
-- stored row of one; none is offered.
namedCopyPermissions :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [(RowSource.RowSource, ObjectId.ObjectId, PlayAsCopy.PlayAsCopy)]
namedCopyPermissions effects pid gs = do
  (source, PlayerEffect.PlayAsCopy permission) <- effects
  Monad.guard $ case PlayAsCopy.playedAs permission of
    PlayedAs.LandAtRandom -> False
    PlayedAs.SpellOfChoice -> False
    PlayedAs.SpellNamed -> True
    PlayedAs.CardNamed -> True
  Just src <- [RowSource.object source]
  let unspent = Set.notMember (Game.acquisitionOf src gs, permission) (Map.findWithDefault Set.empty src (Turn.keyedThisTurn Set.union TurnRegisters.playsAsCopyUsedThisTurn gs))
  Monad.guard $ case PlayAsCopy.limit permission of
    PermissionLimit.Unlimited -> True
    PermissionLimit.OnceEachTurn -> unspent
    PermissionLimit.OnceEachOfYourTurns -> Turn.isActive gs pid && unspent
    PermissionLimit.OncePerEffect -> False
  pure (source, src, permission)

-- CR 201.4 / 601.3: a play made under one of namedCopyPermissions: the names of
-- the card chosen join those `pid` chose for `src` before, and a per-turn use
-- is spent.
spendNamedCopy :: PlayerId.PlayerId -> ObjectId.ObjectId -> PlayAsCopy.PlayAsCopy -> Set.Set CardName.CardName -> GameState.GameState -> GameState.GameState
spendNamedCopy pid src permission names gs =
  let acquisition = Game.acquisitionOf src gs
      chosen = Game.recordChoice Chosen.Names acquisition (Just . Map.insertWith Set.union pid names . Maybe.fromMaybe Map.empty) src gs
   in if PlayAsCopy.limit permission == PermissionLimit.Unlimited
        then chosen
        else chosen {GameState.turn = (GameState.turn chosen) {TurnRegisters.playsAsCopyUsedThisTurn = Map.insertWith Set.union src (Set.singleton (acquisition, permission)) (TurnRegisters.playsAsCopyUsedThisTurn (GameState.turn chosen))}}

-- CR 602.5: the clauses of its rider that grants let `pid` activate an ability
-- under this rule-702 keyword of `srcId` past, or under any or none where the
-- grant names no keyword. The keyword is compared against
-- Parun.Types.ActivatedAbility.keyword, so reconfigure -- no equip ability, per
-- Forge Anew's ruling -- is not reached. The criterion is asked of the
-- permanent from the effect's source.
keywordRiderGrants :: Maybe Keyword.Type.Keyword -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [RiderClause.RiderClause]
keywordRiderGrants stamp pid srcId gs = keywordRiderGrantsGiven (applying pid gs) stamp srcId gs

-- The same grants given `applying pid gs`'s own answer.
keywordRiderGrantsGiven :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Maybe Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> [RiderClause.RiderClause]
keywordRiderGrantsGiven effects stamp srcId gs =
  do
    (source, PlayerEffect.KeywordRiderGrant grant) <- effects
    Monad.guard (maybe True (\named -> Foldable.any (Keyword.designates named) stamp) (KeywordRiderGrant.abilities grant))
    Monad.guard (matchesObjectFrom source (KeywordRiderGrant.permanents grant) srcId gs)
    pure (KeywordRiderGrant.relaxes grant)

-- CR 606.3: the clauses of the rule that grants let `pid` relax for the
-- loyalty abilities of `srcId`, one per grant. The criterion is asked of the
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

-- CR 116.2c: the life the player may pay for mana now, each beside an object the
-- effect came from, one per distinct price and mana: two Channels offer one
-- action, since taking it through either leaves the same board. The object is
-- only ever ManaAdded.source, read by AbilityAddsMana's filter, and every
-- producer is a sorcery named Channel, so no such filter tells the two apart.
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
-- 2 life for rather than that mana. `effects` is the player's `applying` list.
lifeForSymbols :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Set.Set Color.Color
lifeForSymbols effects = Set.fromList $ do
  (_, PlayerEffect.MayPayLifeForSymbol color) <- effects
  pure color

-- CR 119.4b: `lifeForSymbols`' answer toward one payment, none where an effect
-- says `pid` can't pay life for it.
lifeForSymbolsOf :: Set.Set Color.Color -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> GameState.GameState -> Set.Set Color.Color
lifeForSymbolsOf colors subject pid gs =
  if Set.null colors || prohibitsPayingLife subject pid gs then Set.empty else colors

-- CR 602.2's exception granted by an effect rather than printed on the object:
-- each way `pid` may activate `oid`'s mana abilities though they don't control
-- it, empty where no grant reaches it. `effects` is the player's `applying`
-- list on `gs`. Partially applied, so a sweep over every permanent shares one
-- filter of it.
manaAccessGrants :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> GameState.GameState -> ObjectId.ObjectId -> [ManaAccess.ManaAccess]
manaAccessGrants effects gs =
  let grants = Foldable.concatMap (\(source, effect) -> fmap ((,) source) (Foldable.toList (granting effect))) effects
      granting effect = case effect of
        PlayerEffect.MayTapForMana grant -> Just (TapForMana.permanents grant, ManaAccess.Tapping (TapForMana.restriction grant))
        PlayerEffect.MayActivateAsController permanents -> Just (permanents, ManaAccess.AsController)
        _ -> Nothing
   in \oid -> fmap (\(_, (_, access)) -> access) (filter (\(source, (permanents, _)) -> matchesObjectFrom source permanents oid gs) grants)

-- CR 602.2 / 609.4: may the player whose `applying` list `effects` is activate
-- this permanent's abilities as though they controlled it (The Fearsome Flock)?
-- manaAccessGrants' sharing.
activationGrants :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> GameState.GameState -> ObjectId.ObjectId -> Bool
activationGrants effects gs =
  let access = manaAccessGrants effects gs
   in \oid -> Set.member oid (GameState.battlefield gs) && Foldable.elem ManaAccess.AsController (access oid)

-- CR 602.2b / 609.4: does `pid` control this permanent, or activate its
-- abilities as though they did? What a cost component naming the source itself
-- asks of its payer (Cost.canPayComponent;
-- docs/decisions/what-as-though-you-control-them-pays.md).
activatesAsController :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
activatesAsController pid oid gs = Projection.controllerOf oid gs == Just pid || activationGrants (applying pid gs) gs oid

-- One row of `applying`, asked whether the grant `grantOf` reads off it reaches
-- `oid`: CR 601.3b's first sentence through matchesObjectFor, and its second
-- through choiceCouldApply.
grantReaches :: (PlayerEffect.PlayerEffect -> Maybe FlashGrant) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> (RowSource.RowSource, PlayerEffect.PlayerEffect) -> Bool
grantReaches grantOf pid oid gs (source, effect) =
  maybe False (\(criterion, first) -> (matchesObjectFor pid source criterion oid gs || choiceCouldApply pid source criterion oid gs) && flashFirst pid source criterion oid gs first) (grantOf effect)

-- A grant on the "as though it had flash" axis: the criterion the spell or card
-- must meet, and PlayerEffect.CastAsThoughItHadFlash's scope, Nothing for every
-- matching one.
type FlashGrant = (Filter.Type.Filter Keyword.Type.Keyword, Maybe TurnScope.TurnScope)

-- "The first creature spell you cast each turn": nthCast asked with the grant's
-- own criterion. True without a scope.
flashFirst :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Maybe TurnScope.TurnScope -> Bool
flashFirst pid source criterion oid gs = maybe True (nthCast pid source criterion Nothing oid gs . firstOf)

-- A scope's "first" as an ordinal, for the limits that print no other.
firstOf :: TurnScope.TurnScope -> TurnOrdinal.TurnOrdinal
firstOf scope = TurnOrdinal.MkTurnOrdinal {TurnOrdinal.scope = scope, TurnOrdinal.ordinal = 1}

-- CR 601.1a / 601.3b: the criterion a grant on the "as though it had flash"
-- axis applies to a LAND PLAY, or Nothing. Only the play-scoped grant reaches a
-- land, which is never cast (CR 305.1). Exhaustive, so a new PlayerEffect is
-- named here by -Werror; castFlashGrant below leans on that.
landPlayFlashGrant :: PlayerEffect.PlayerEffect -> Maybe FlashGrant
landPlayFlashGrant effect = case effect of
  PlayerEffect.MayPlayAsThoughItHadFlash criterion -> Just (criterion, Nothing)
  PlayerEffect.KeywordRiderGrant _ -> Nothing
  PlayerEffect.LoyaltyGrant _ -> Nothing
  PlayerEffect.MayTapForMana _ -> Nothing
  PlayerEffect.MayActivateAsController _ -> Nothing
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
  PlayerEffect.PoisonTolerance _ -> Nothing
  PlayerEffect.MultiplyCommanderDamage _ -> Nothing
  PlayerEffect.OneCommanderInCommandZone -> Nothing
  PlayerEffect.BargainsAnyPermanent -> Nothing
  PlayerEffect.KeepsJumpStartSpells -> Nothing
  PlayerEffect.MayChooseOneOrMoreModes -> Nothing
  PlayerEffect.SacrificesInterchangeably {} -> Nothing
  PlayerEffect.MaximumLifeTotal _ -> Nothing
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
  PlayerEffect.TurnEffectsDontEnd -> Nothing
  PlayerEffect.StackReversed -> Nothing
  PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
  PlayerEffect.DrawsFrom _ -> Nothing
  PlayerEffect.TurnOrderReversed -> Nothing
  PlayerEffect.LibraryTurnedOver -> Nothing
  PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
  PlayerEffect.EntriesTrigger _ -> Nothing
  PlayerEffect.BearersTrigger _ -> Nothing
  PlayerEffect.ControlledWhileSearching -> Nothing
  PlayerEffect.BlocksFromPiles -> Nothing
  PlayerEffect.TargetsAtRandom -> Nothing
  PlayerEffect.HasSubtype _ -> Nothing
  PlayerEffect.DeletesNameInitial -> Nothing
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
  PlayerEffect.WinsOnceGone _ -> Nothing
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
-- criterion to start naming it?
--
-- Bestow (CR 702.103b), prototype (CR 719.3a/b, CR 601.3e) and an announced X
-- (CR 202.3e) can do it. announcedReadings stamps the first two onto a state
-- that is only read, prototype only where the card has it, since
-- Filter.IsPrototyped reads the stamp itself. X is sampled as choiceCouldEscape
-- samples it, and Cast.flashRefusedAt judges the X announced
-- (Parun.CastPermissionSpec's "CR 601.3b Untimely Aluren lets Protean Hydra
-- begin on the opponent's turn";
-- cast-permission/cr-601-3b-718-3b-yeva-lets-rust-goliath-begin-prototyped-on-the-opponent-s-turn).
--
-- Morph needs none of it: a face-down cast is a proposal of its own (CR 708.4).
--
-- Asks only whether the choice EXISTS, not whether its cost is payable: the
-- rule lets the player BEGIN. Cast.windowedCandidates withholds a cost whose
-- own choice leaves the permission not naming the spell (flashNamesCandidate).
--
-- Read off the PROJECTION's keywords (CR 613.1): a granted bestow offers the
-- choice too.
choiceCouldApply :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Bool
choiceCouldApply pid src criterion oid gs =
  xCouldApply pid src criterion oid VariableChoice.Announced gs
    || Foldable.any (matchesObjectFor pid src criterion oid) (announcedReadings (Projection.project oid gs) oid gs)

-- CR 601.3e: the boards a cast of `oid` is judged on where announcing it gives
-- the spell other characteristics than the card's: bestowed (CR 702.103d) and
-- prototyped (CR 719.3a), each only where its projection has the keyword.
-- Parun.Engine.Cast.proposedFor writes the same stamps for the candidate that
-- makes the choice
-- (danitha-new-benalia-s-light-casts-a-hopeful-eidolon-bestowed-from-the-graveyard).
-- `here` is the card's Projection.project on `gs`.
announcedReadings :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [GameState.GameState]
announcedReadings here oid gs =
  (Monad.guard (not (Foldable.null (Keyword.bestowCosts (Map.keysSet (PC.keywords here))))) *> [Game.stampBestowed oid gs])
    <> prototypedReading here oid gs

-- announcedReadings' prototype half (CR 702.160a), empty where the projection
-- has no prototype.
prototypedReading :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [GameState.GameState]
prototypedReading here oid gs =
  Monad.guard (not (Foldable.null (Keyword.prototypes (Map.keysSet (PC.keywords here))))) *> [Projection.stampPrototyped oid gs]

-- choiceCouldApply's X half: does `criterion` name `oid` in some view its
-- proposal can leave (proposedViews; CR 107.3b fixes X under FixedAt)?
xCouldApply :: PlayerId.PlayerId -> RowSource.RowSource -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> Bool
xCouldApply pid src criterion oid variable gs = Foldable.any (\view -> Filter.matches (contextFor (Just pid) src gs) view criterion) (proposedViews (Projection.viewOfObject oid gs) criterion oid variable gs)

-- CR 601.3b asked of ONE candidate, on the board its own choice produces
-- (Cast.proposedFor): does a cast-scoped flash grant name the spell that
-- candidate makes, searching only its X (proposedViews)? The choice the
-- candidate stands for has been made, so bestow is not searched again.
flashNamesCandidate :: PlayerId.PlayerId -> ObjectId.ObjectId -> VariableChoice.VariableChoice -> GameState.GameState -> Bool
flashNamesCandidate pid oid variable gs =
  let names (source, effect) = maybe False (\(criterion, first) -> xCouldApply pid source criterion oid variable gs && flashFirst pid source criterion oid gs first) (castFlashGrant effect)
   in Foldable.any names (applying pid gs)

-- CR 601.2e / 601.3b: does a grant on castFlashGrant's axis applying to `pid`
-- name `oid` at `manaValue`? mayCastAsThoughItHadFlash with the mana value
-- replaced and no lookahead, since the choices it searched have been made.
mayCastAsThoughItHadFlashAt :: PlayerId.PlayerId -> ObjectId.ObjectId -> Integer -> GameState.GameState -> Bool
mayCastAsThoughItHadFlashAt pid oid manaValue gs =
  let view = (Projection.viewOfObject oid gs) {Filter.manaValue = Just manaValue}
      admits (source, effect) = maybe False (\(criterion, first) -> Filter.matches (contextFor (Just pid) source gs) view criterion && flashFirst pid source criterion oid gs first) (castFlashGrant effect)
   in Foldable.any admits (applying pid gs)

-- CR 400.1: whose copies of a zone a reference inside a permission applying to
-- `pid` names. The perspective is the AFFECTED player and not the row's
-- controller, so PlayerRef.Relative You reads as "your graveyard" for whoever
-- the permission reached.
--
-- The slot-reading arms name nobody, their bindings being gone by the time a
-- stored row is read (Parun.Engine.Resolve bakes them first), and so do the
-- excluding arms: in a permission, widening on an unanswerable reference would
-- read WEAKER than printed. Candidate names nobody, no fold running here. A
-- permission naming nobody opens nothing.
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
-- player whose copy of it that is? The object's owner is the seat compared (CR
-- 400.1, 400.3), here rather than in Parun.Engine.Cast.zoneCandidates, which
-- offers every player's copy.
--
-- A graveyard reference naming `pid`'s own also opens a card inGraveyardAsYours
-- counts as there (CR 609.4a;
-- maestros-ascendancy-leaves-an-opponent-s-card-cast-under-trance-in-its-graveyard).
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
-- `pid` playing or casting it? In its owner's always, and in `pid`'s too where
-- a CastFrom row applying to `pid` opens its graveyard "as though those cards
-- were in your graveyard" and covers it. For the play or cast alone (CR 609.4):
-- an ability activated from a graveyard, or a count of "your graveyard", still
-- asks the owner
-- (data/scenarios/cast-permission/shamans-trance-casts-an-opponent-s-flashback-card-for-its-flashback-cost.json).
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
-- Asked beside the object-scoped Parun.Types.CastingPermission.CastFrom.
--
-- Says nothing about the TOP of a library, which stays
-- Parun.Engine.Cast.pileCandidates' half of the question.
-- CastingPermission.CastFromLibraryWhileSearching is NOT read here: Panglacial
-- Wurm's permission is scoped to a search in progress, and reading it here
-- would let it be cast off the top at any time.
--
-- The half being proposed is read off the STATE, which callers stamp through
-- Parun.Engine.Cast.asProposed first.
mayCastFrom :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> Zone.Zone -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayCastFrom variable pid zone oid gs = not (Foldable.null (castPermissionsFrom variable pid (CastOrigin.FromZone zone) oid gs))

-- CR 400.11: the objects granting a CastFrom row applying to `pid` that opens
-- their cards outside the game.
outsideGrants :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
outsideGrants pid gs =
  do
    (source, effect) <- applying pid gs
    Just grant <- [castFromGrantOf effect]
    Monad.guard (opensOutside gs grant)
    Just sid <- [RowSource.object source]
    pure sid

-- CR 400.11 / 903.11: does this permission open cards outside the game? In a
-- Commander game, only one that specifically says so:
-- docs/decisions/whether-playtest-wish-reaches-into-a-commander-game.md
opensOutside :: GameState.GameState -> CastFromZone.CastFromZone -> Bool
opensOutside gs grant = CastFromZone.outsideTheGame grant && (CastFromZone.intoCommanderGames grant || not (Commander.isCommanderGame gs))

-- CR 601.3e: mayCastFrom on the card as printed or as an announcement could
-- make it (announcedReadings), for a gate asked before the candidate is chosen.
-- Parun.Engine.Cast.candidateInZone asks each candidate exactly, on its own
-- board.
couldCastFrom :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> Zone.Zone -> ObjectId.ObjectId -> GameState.GameState -> Bool
couldCastFrom variable pid zone oid gs = Foldable.any (mayCastFrom variable pid zone oid) (gs : announcedReadings (Projection.project oid gs) oid gs)

-- The CR 601.3 CastFrom grant a player effect is, if it is one.
castFromGrantOf :: PlayerEffect.PlayerEffect -> Maybe CastFromZone.CastFromZone
castFromGrantOf effect = case effect of
  PlayerEffect.CastFrom grant -> Just grant
  -- Names a TIME, and this question is about a ZONE.
  PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
  PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
  PlayerEffect.KeywordRiderGrant _ -> Nothing
  PlayerEffect.LoyaltyGrant _ -> Nothing
  PlayerEffect.MayTapForMana _ -> Nothing
  PlayerEffect.MayActivateAsController _ -> Nothing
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
  PlayerEffect.PoisonTolerance _ -> Nothing
  PlayerEffect.MultiplyCommanderDamage _ -> Nothing
  PlayerEffect.OneCommanderInCommandZone -> Nothing
  PlayerEffect.BargainsAnyPermanent -> Nothing
  PlayerEffect.KeepsJumpStartSpells -> Nothing
  PlayerEffect.MayChooseOneOrMoreModes -> Nothing
  PlayerEffect.SacrificesInterchangeably {} -> Nothing
  PlayerEffect.MaximumLifeTotal _ -> Nothing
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
  PlayerEffect.TurnEffectsDontEnd -> Nothing
  PlayerEffect.StackReversed -> Nothing
  PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
  PlayerEffect.DrawsFrom _ -> Nothing
  PlayerEffect.TurnOrderReversed -> Nothing
  PlayerEffect.LibraryTurnedOver -> Nothing
  PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
  PlayerEffect.EntriesTrigger _ -> Nothing
  PlayerEffect.BearersTrigger _ -> Nothing
  PlayerEffect.ControlledWhileSearching -> Nothing
  PlayerEffect.BlocksFromPiles -> Nothing
  PlayerEffect.TargetsAtRandom -> Nothing
  PlayerEffect.HasSubtype _ -> Nothing
  PlayerEffect.DeletesNameInitial -> Nothing
  PlayerEffect.YouChoose _ _ -> Nothing
  PlayerEffect.ExilesFoundWhileSearching -> Nothing
  PlayerEffect.CantAttackWithCreatures _ -> Nothing
  PlayerEffect.CostToAttack _ -> Nothing
  PlayerEffect.CostToBlock _ -> Nothing
  -- A PROHIBITION, which CR 601.3 asks separately (prohibitsCasting).
  PlayerEffect.CantCastMatching {} -> Nothing
  PlayerEffect.PutTappedAsYouCascade _ -> Nothing
  PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
  PlayerEffect.MayForetellDuringAnyTurn -> Nothing
  PlayerEffect.CantPlayLands _ -> Nothing
  PlayerEffect.PlayAsCopy _ -> Nothing
  -- Can name the same ZONE and still permits no cast: playing a land is a
  -- special action (CR 305.1).
  PlayerEffect.PlayLandsFrom _ -> Nothing
  PlayerEffect.PlotFrom _ -> Nothing
  -- A COST and not a permission: CR 601.3's is still owed separately.
  PlayerEffect.PayRatherThanManaCost _ -> Nothing
  PlayerEffect.CantGetCounters _ -> Nothing
  PlayerEffect.StateCoinFlip _ -> Nothing
  PlayerEffect.ModifyDieRoll _ -> Nothing
  PlayerEffect.AdditionalVotes _ -> Nothing
  PlayerEffect.AdditionalSurveilCards _ -> Nothing
  PlayerEffect.Cant _ -> Nothing
  PlayerEffect.RevealsDraw _ -> Nothing
  PlayerEffect.Precluded _ -> Nothing
  PlayerEffect.WinsOnceGone _ -> Nothing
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
-- to `pid` that opens `origin` for `oid` and has a use left, paired with the
-- object that granted it, in `applying`'s timestamp order.
--
-- CR 601.3 / 202.3e: a row's `matching` is asked of the views `variable` leaves
-- the spell (proposedViews), any one enough (Glarb, Calamity's Augur's ruling);
-- a defined X is judged at its values alone (CR 107.3c), per
-- docs/decisions/whether-a-cast-permission-judges-a-defined-x-at-the-spells-mana-value.md.
-- CR 601.2e re-asks the X announced (admitsUnder;
-- spoils-of-war-on-top-under-glarb-is-cast-where-its-defined-x-reaches-mana-value-4).
--
-- A row whose limit is spent is ABSENT rather than flagged, so the permission a
-- cast is offered under (castPermissionOptions below) and the one it consumes
-- cannot disagree.
castPermissionsFrom :: VariableChoice.VariableChoice -> PlayerId.PlayerId -> CastOrigin.CastOrigin -> ObjectId.ObjectId -> GameState.GameState -> [(Maybe ObjectId.ObjectId, CastFromZone.CastFromZone)]
castPermissionsFrom variable pid origin oid gs =
  let opens grant = case origin of
        CastOrigin.FromZone zone -> Foldable.any (\inZone -> opensZoneOf pid zone oid inZone gs) (CastFromZone.from grant)
        -- CR 400.11: a card outside the game is offered as the object
        -- Parun.Engine.Event.Outside.offerOutside stands in for it, owned by `from`'s
        -- player, or by the holder where it names no zone (CR 400.11a).
        CastOrigin.OutsideTheGame ->
          opensOutside gs grant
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
      -- make "cards you own" true of every card.
      inPool source pool = case pool of
        PermissionPool.EveryCard -> True
        PermissionPool.InExiledPile pile -> inExiledPile source pile oid gs
        -- CR 113.8 / 109.5: what a spell or ability the row's "you"
        -- controlled exiled, any source's, as ExileLink.controller recorded it
        -- (data/scenarios/evelyn-the-covetous-plays-what-its-controller-s-earlier-evelyn-exiled.json).
        PermissionPool.ExiledByYou ->
          (ExileLink.controller =<< Map.lookup oid (Links.exiledWith (GameState.links gs))) == Just (permissionHolder pid (RowSource.object source) gs)
        -- CR 404.1: the graveyard's top card on THIS board, so the card under
        -- one just cast becomes castable once that spell leaves the pile
        -- (data/scenarios/bosium-strip-casts-only-the-top-graveyard-instant-or-sorcery-and-exiles-it.json).
        -- A card CR 609.4a opens in another player's graveyard is on top where
        -- it tops its owner's pile, per
        -- docs/decisions/whose-top-card-bosium-strip-reads-in-a-graveyard-shamans-trance-opens.md.
        PermissionPool.TopCard -> case origin of
          CastOrigin.FromZone zone -> maybe False (\obj -> Game.topOf zone (Object.owner obj) gs == Just oid) (Game.lookupObject oid gs)
          CastOrigin.OutsideTheGame -> False
   in fmap (Bifunctor.first RowSource.object) (filter allows (Maybe.mapMaybe grantOf (applying pid gs)))

-- | CR 607.2a: is this card in the pile a row's ability reads? The linked set is
-- the cards Links.exiledWith files against the row's very source object,
-- under the row's ability's pair (CR 607.5, Binding.isLinkedExile;
-- data/scenarios/urianger-augurelt-s-play-arcanum-skips-what-an-acquired-ability-exiled.json).
inExiledPile :: RowSource.RowSource -> ExiledPile.ExiledPile -> ObjectId.ObjectId -> GameState.GameState -> Bool
inExiledPile source pile oid gs = case (RowSource.object source, Map.lookup oid (Links.exiledWith (GameState.links gs))) of
  (Just sid, Just filed) | Just link <- Game.linkSeenBy sid gs filed -> Binding.isLinkedExile (RowSource.ability source) (maybe (Game.acquisitionFor (RowSource.ability source) sid gs) SourceChoices.acquisition (RowSource.choices source)) pile sid link
  _ -> False

-- CR 601.3: has this permission a use left? A once-each-of-your-turns one only
-- on `pid`'s own turn, its team's under CR 805.4a.
--
-- A once-per-effect one always while its row stands, since spendCastPermission
-- drops the row with its use -- a STORED row, RowSource.choices' Just; a
-- printed row has nothing to drop, so it has no use.
--
-- A row carrying NO source answers True and is never spent, but `applying`
-- stamps every row with one.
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

-- CR 601.3 / 400.7h: the ways a cast of `oid` out of `origin` can be made.
-- Asked of the PRE-MOVE state, so the permissions offered are the ones the gate
-- read, and spent only once the announcement has succeeded, so a rejected or
-- reversed cast (CR 601.2e, CR 734.1) spends nothing.
--
-- Open without any of them where something else allows the cast (`open`): the
-- rules for a card in its owner's hand, or a permission an exiled or graveyard
-- card carries for itself (Parun.Engine.Cast.castWays). A cast an effect offers
-- during resolution is not asked here at all (CR 608.2g). Nor is a keyword's
-- permission: it offers its own CR 601.2b candidate, so the candidate chosen
-- says whether the cast was made under it (data/scenarios/cast-permission's "CR
-- 702.138a an escaped Chimera takes neither Serra Paragon's use nor its rider").
--
-- `own` is a permission the card carries for itself that adds a cost or entry
-- counters of its own, or names the keyword cast for, and so is a way like a
-- player's (Parun.Engine.Cast.ownGraveyardWays). `differs` is
-- permissionOptions'.
castPermissionOptions :: VariableChoice.VariableChoice -> (ObjectId.ObjectId -> Bool) -> Bool -> Bool -> [(Maybe ObjectId.ObjectId, CastFromZone.CastFromZone)] -> PlayerId.PlayerId -> CastOrigin.CastOrigin -> ObjectId.ObjectId -> GameState.GameState -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
castPermissionOptions variable linked open differs own pid origin oid gs =
  let owner = fmap Object.owner (Game.lookupObject oid gs)
      exiles relation = PlayerRelation.holdsFor (Game.teams gs) relation (Just pid) owner
   in permissionOptions linked exiles (open || (origin == CastOrigin.FromZone Zone.Hand && owner == Just pid)) differs (castPermissionsFrom variable pid origin oid gs <> own)

-- CR 601.3 / 305.1: the ways a play admitted by `usable` can be made, one per
-- distinguishable outcome -- Nothing, where `open` says the play needs none of
-- them, then each permission, the unlimited ones before the budgeted ones and
-- each group in timestamp order. So the head spends nothing wherever something
-- admits the play for free.
--
-- Two ways are ONE, the first kept, where they spend the same budget, are
-- linked to the same source's rider or trigger (`linked`, CR 607.2h), add the
-- same costs (CR 118.8), take off the same reduction (CR 601.2f), offer the
-- same alternative cost (CR 118.9), let mana be spent alike (CR 118.14), give
-- the same entry counters and tap state (CR 614.1d) and creature types (CR
-- 205.1b), and an exile rider (CR 614.1a) to both or neither -- `exiles`
-- answers whether a rider's relation reaches the card's owner from the player
-- (CR 400.3).
--
-- `differs` says the play needing none of them is made under a permission the
-- card holds that spends a budget of its own (Parun.Types.PlayBudget) or gives
-- the play something: a way apart from every unlimited permission, and after
-- them (Locke, Treasure Hunter's ruling, 2025-06-06;
-- locke-treasure-hunter-s-one-spell-is-not-spent-by-a-knight-cast-under-haakon).
--
-- Every budgeted permission is a way of its own, two copies of one card
-- included: whose use is spent shows once the other leaves the battlefield.
--
-- The tap state is a regression fence: the one permission in data/cards/ giving
-- it (Edgar, Master Machinist) is budgeted.
permissionOptions :: (ObjectId.ObjectId -> Bool) -> (PlayerRelation.PlayerRelation -> Bool) -> Bool -> Bool -> [(Maybe ObjectId.ObjectId, CastFromZone.CastFromZone)] -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
permissionOptions linked exiles open differs usable =
  let rows = do
        (Just sid, grant) <- usable
        pure (sid, grant)
      (unlimited, limited) = List.partition ((== PermissionLimit.Unlimited) . CastFromZone.limit . snd) rows
      free = do
        Monad.guard open
        [Nothing]
      key option = (differs && Maybe.isNothing option, permissionSpent option, option >>= \(sid, _) -> if linked sid then Just sid else Nothing, permissionCosts option, permissionReductions option, permissionAlternative option, permissionSpending option, permissionSpendOnly option, option >>= CastFromZone.entersWith . snd, fmap (CastFromZone.spellEnters . snd) option == Just TapState.Tapped, Foldable.any exiles (option >>= CastFromZone.exiledInstead . snd), foldMap (CastFromZone.creatureTypes . snd) option)
   in ListUtils.nubOrdOn
        key
        ( if differs
            then fmap Just unlimited <> free <> fmap Just limited
            else free <> fmap Just (unlimited <> limited)
        )

-- CR 118.8: the additional costs a cast made under `option` pays.
permissionCosts :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> [CostComponent.CostComponent Keyword.Type.Keyword]
permissionCosts = foldMap (CastFromZone.additionalCosts . snd)

-- CR 601.2f: the reduction a spell cast under `option` takes, generic mana.
permissionReductions :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> [AppliedReduction.AppliedReduction]
permissionReductions option =
  do
    Just (_, grant) <- [option]
    let n = CastFromZone.reduction grant
    Monad.guard (n > 0)
    pure (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic n]) 0 Nothing [])

-- CR 118.9: the alternative cost a spell cast under `option` may pay rather
-- than its mana cost.
permissionAlternative :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Maybe PermissionCost.PermissionCost
permissionAlternative option = CastFromZone.alternativeCost . snd =<< option

-- CR 118.14: how mana may be spent on a spell cast under `option`, as produced
-- for a cast made under no permission.
permissionSpending :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> ManaSpending.ManaSpending
permissionSpending = maybe ManaSpending.AsProduced (CastFromZone.spending . snd)

-- CR 601.2h: the only mana that may pay for a spell cast under `option`.
permissionSpendOnly :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Maybe ManaSpecification.ManaSpecification
permissionSpendOnly option = CastFromZone.spendOnly . snd =<< option

-- The budget a play made under `option` spends.
permissionSpent :: Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone) -> Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)
permissionSpent option = case option of
  Just (_, grant) | CastFromZone.limit grant /= PermissionLimit.Unlimited -> option
  _ -> Nothing

-- Spend the permission permissionSpent named, once the play `pid` was asked
-- about has happened. A per-turn budget is recorded, and cleared at the turn
-- handoff.
--
-- CR 611.2a: a once-per-effect budget is its stored row, so the play drops ONE
-- row, the oldest that source stored carrying this permission for `pid`, and a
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
                && applies (ActivePlayerEffect.source active) pid (ActivePlayerEffect.controller active) gs (ActivePlayerEffect.scope active)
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

-- CR 305.1 / 601.3: the Play-verb permissions that let `pid` play the land
-- `oid` out of `origin` -- castPermissionsFrom's rows, so the budget the two
-- sides spend is one key.
landPermissionsFrom :: PlayerId.PlayerId -> CastOrigin.CastOrigin -> ObjectId.ObjectId -> GameState.GameState -> [(Maybe ObjectId.ObjectId, CastFromZone.CastFromZone)]
landPermissionsFrom pid origin oid gs = filter (\(_, grant) -> CastFromZone.verb grant == PermissionVerb.Play) (castPermissionsFrom VariableChoice.Announced pid origin oid gs)

-- The (zone, owner) piles some Play-verb permission opens to `pid`; which of
-- their lands it admits is landPermissionsFrom's per-card answer.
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
-- permission of its own (`held`; Parun.Engine.Cast.playLandAs), so a
-- once-each-turn permission standing beside either is a choice, not a spend
-- (a-forest-tablet-of-discovery-milled-leaves-muldrotha-s-land-play).
-- `differs` is permissionOptions'.
landPermissionOptions :: (ObjectId.ObjectId -> Bool) -> Bool -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)]
landPermissionOptions linked held differs pid oid gs = case Game.lookupObject oid gs of
  Nothing -> []
  Just obj -> permissionOptions linked (\relation -> PlayerRelation.holds (Game.teams gs) relation pid (Object.owner obj)) (held || landPlayOpen pid oid gs) differs (landPermissionsFrom pid (Game.castOrigin (Game.zoneOf oid gs)) oid gs)

-- CR 305.1: may `pid` play the land `oid` at no cost under neither a Play-verb
-- permission nor one the card holds?
landPlayOpen :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
landPlayOpen pid oid gs = case (Game.lookupObject oid gs, Game.castOrigin (Game.zoneOf oid gs)) of
  (Nothing, _) -> False
  -- CR 400.11: a card outside the game is admitted by a Play-verb permission
  -- alone (Parun.Types.CastFromZone's outsideTheGame).
  (_, CastOrigin.OutsideTheGame) -> False
  (Just obj, CastOrigin.FromZone zone) -> (zone == Zone.Hand && Object.owner obj == pid) || Foldable.elem (zone, Object.owner obj) (playLandPiles (applying pid gs) pid gs) || mayPlayByMayhem pid oid gs || mayPlayFromOwnGraveyard Map.empty PermissionVerb.Play pid oid gs

-- CR 702.187c: may `pid` play `oid` out of their graveyard under the card's own
-- costless mayhem? The keyword is read off the projection, so a granted
-- instance counts. CR 400.7 makes a card that left the graveyard and came back
-- a new object with no discard behind it.
--
-- A per-CARD permission, so Parun.Engine.Action.playableLands asks it of each
-- graveyard member rather than opening the pile.
mayPlayByMayhem :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
mayPlayByMayhem pid oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj ->
    Object.zone obj == Zone.Graveyard
      && Object.owner obj == pid
      -- The turn's log before the projection, which gathers the whole board
      -- for every card in the graveyard.
      && Game.discardedThisTurn (Just pid) oid gs
      && Keyword.hasCostlessMayhem (Map.keysSet (Projection.keywordsOf oid gs))

-- CR 601.3 / 305.1: may `pid` `verb` `oid` out of their graveyard (CR 609.4a's
-- inGraveyardAsYours) under a costless permission the card has there, stating
-- no family, cost or counters: CastingPermission.PlayFromGraveyard for either
-- verb, a bare graveyard CastFrom for Cast alone, while its condition holds
-- (permissionHolds). Read through the projection (CR 613.1f), and never through
-- Cost.permissionsOf, whose bare graveyard CastFrom is a keyword's priced one.
-- Read out of a Projection.projectOffBoard map of the same state where the
-- caller holds one, afresh otherwise.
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
-- casting the card, its would-be controller and so its "you"? A player other
-- than the owner may attempt it (CR 609.4a; the
-- glimpse-the-cosmos-cast-under-trance-* scenarios).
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

-- CR 702.170f: the (zone, owner) piles some PlotFrom grant opens to `pid`;
-- which of their cards it covers is mayPlotFrom's per-card answer.
-- `effects` is `pid`'s `applying` list on `gs`.
plotPiles :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [(Zone.Zone, PlayerId.PlayerId)]
plotPiles effects pid gs =
  do
    (_, PlayerEffect.PlotFrom grant) <- effects
    let inZone = PlotFromZone.from grant
    owner <- zoneOwners pid (InZone.player inZone) gs
    pure (InZone.zone inZone, owner)

-- CR 702.170f: does some PlotFrom grant let plot function for `oid` in `zone`
-- for `pid`? The narrowing to a library's top card is the caller's
-- (Parun.Engine.Cast.pileCandidates).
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
-- cast paying it? Whether it reaches the card proposed is ratherThanManaCost's.
appliesFlashCost :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Bool
appliesFlashCost effects = Foldable.or $ do
  (_, PlayerEffect.PayRatherThanManaCost grant) <- effects
  pure (FreeCast.asThoughFlash grant)

-- CR 118.9: what may `pid` pay rather than `oid`'s mana cost, because an EFFECT
-- applies that alternative cost to it? One price and list of components per
-- distinct cost, {0} and empty for "without paying its mana cost", each with the
-- budget it spends (freeCastBudget) and whether paying it lends flash (CR
-- 601.3c).
--
-- NOT a permission: what this adds is one more CR 601.2b candidate each, and
-- Parun.Engine.Cast.castable demands a permission alongside an affordable
-- candidate.
--
-- Two effects offering the same {0} give the player one choice (CR 118.9b),
-- hence the nub, which keeps two budgets apart as permissionOptions does. The
-- half is read off the STATE, which the caller stamped through
-- Parun.Engine.Cast.asProposed.
--
-- A grant's `from` is the GRANTEE's zone: "from YOUR hand" says nothing of a
-- cast from another player's hand, so the card's owner is asked beside its zone.
-- `variable` is the cast's Cost.castChoice, which freeCastAdmits judges a
-- defined X by.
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        -- The CR 601.3 permissions, which say WHERE a spell may be cast from and
        -- WHEN. Neither states a cost.
        PlayerEffect.CastFrom _ -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.MayActivateAsController _ -> Nothing
        PlayerEffect.PlayLandsFrom _ -> Nothing
        PlayerEffect.PlotFrom _ -> Nothing
        PlayerEffect.PlayAdditionalLands _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        -- CR 118.7's increases and reductions change what a cost COMES TO; this
        -- arm supplies a different cost to start from (CR 118.9c). The two
        -- compose at Parun.Engine.Cost.total.
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
        PlayerEffect.YouChoose _ _ -> Nothing
        PlayerEffect.ExilesFoundWhileSearching -> Nothing
        PlayerEffect.CantAttackWithCreatures _ -> Nothing
        PlayerEffect.CostToAttack _ -> Nothing
        PlayerEffect.CostToBlock _ -> Nothing
        -- The PROHIBITIONS, read at their own gate (prohibitsCasting above):
        -- folding them here would let a permission outvote one (CR 101.2).
        PlayerEffect.CantCastMatching {} -> Nothing
        PlayerEffect.PutTappedAsYouCascade _ -> Nothing
        PlayerEffect.CastOnlyAtSorcerySpeed -> Nothing
        PlayerEffect.MayForetellDuringAnyTurn -> Nothing
        PlayerEffect.CantPlayLands _ -> Nothing
        PlayerEffect.PlayAsCopy _ -> Nothing
   in ListUtils.nubOrd (Maybe.mapMaybe allows (applying pid gs))

-- CR 305.1: which piles may `pid` play a land from because an EFFECT says so?
-- The PLAY-side sibling of mayCastFrom above. Neither permission implies the
-- other.
--
-- Duplicates are left in; the caller nubs the ids it ends up with. The arm
-- carries no Filter, so a grant opens a named pile or none of it; how much of a
-- pile that is stays the ZONE's answer (Parun.Engine.Cast.pileCandidates).
-- `effects` is `pid`'s `applying` list on `gs`.
playLandPiles :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [(Zone.Zone, PlayerId.PlayerId)]
playLandPiles effects pid gs =
  let piles effect = case effect of
        PlayerEffect.PlayLandsFrom inZone -> fmap ((,) (InZone.zone inZone)) (zoneOwners pid (InZone.player inZone) gs)
        -- A Cast-verb grant reaches no land play (CR 305.1), and a Play-verb one
        -- narrows by card and spends a budget, so playPermissionPiles and
        -- landPermissionsFrom answer for it rather than this unfiltered list.
        PlayerEffect.CastFrom _ -> []
        -- CR 702.170f's plot plays nothing.
        PlayerEffect.PlotFrom _ -> []
        -- CR 305.2's COUNT, which says nothing about a zone.
        PlayerEffect.PlayAdditionalLands _ -> []
        PlayerEffect.CastAsThoughItHadFlash {} -> []
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> []
        PlayerEffect.KeywordRiderGrant _ -> []
        PlayerEffect.LoyaltyGrant _ -> []
        PlayerEffect.MayTapForMana _ -> []
        PlayerEffect.MayActivateAsController _ -> []
        PlayerEffect.CantCastSpells -> []
        PlayerEffect.CantActivateAbilities {} -> []
        PlayerEffect.CantCastMoreThan {} -> []
        PlayerEffect.ModifyCost {} -> []
        PlayerEffect.AlternativeKeywordCost {} -> []
        PlayerEffect.NoMaximumHandSize -> []
        PlayerEffect.SetMaximumHandSize _ -> []
        PlayerEffect.IncreaseMaximumHandSize _ -> []
        PlayerEffect.IncreaseDevotion _ -> []
        PlayerEffect.PoisonTolerance _ -> []
        PlayerEffect.MultiplyCommanderDamage _ -> []
        PlayerEffect.OneCommanderInCommandZone -> []
        PlayerEffect.BargainsAnyPermanent -> []
        PlayerEffect.KeepsJumpStartSpells -> []
        PlayerEffect.MayChooseOneOrMoreModes -> []
        PlayerEffect.SacrificesInterchangeably {} -> []
        PlayerEffect.MaximumLifeTotal _ -> []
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
        PlayerEffect.TurnEffectsDontEnd -> []
        PlayerEffect.StackReversed -> []
        PlayerEffect.BlankPlanarDieRollsAreChaos -> []
        PlayerEffect.DrawsFrom _ -> []
        PlayerEffect.TurnOrderReversed -> []
        PlayerEffect.LibraryTurnedOver -> []
        PlayerEffect.DrawsDuringDrawSteps _ -> []
        PlayerEffect.EntriesTrigger _ -> []
        PlayerEffect.BearersTrigger _ -> []
        PlayerEffect.ControlledWhileSearching -> []
        PlayerEffect.BlocksFromPiles -> []
        PlayerEffect.TargetsAtRandom -> []
        PlayerEffect.HasSubtype _ -> []
        PlayerEffect.DeletesNameInitial -> []
        PlayerEffect.YouChoose _ _ -> []
        PlayerEffect.ExilesFoundWhileSearching -> []
        PlayerEffect.CantAttackWithCreatures _ -> []
        PlayerEffect.CostToAttack _ -> []
        PlayerEffect.CostToBlock _ -> []
        -- The PROHIBITIONS, read at their own gate (prohibitsPlayingLand above):
        -- folding them here would let a permission outvote one (CR 101.2).
        PlayerEffect.CantCastMatching {} -> []
        PlayerEffect.PutTappedAsYouCascade _ -> []
        PlayerEffect.CastOnlyAtSorcerySpeed -> []
        PlayerEffect.MayForetellDuringAnyTurn -> []
        PlayerEffect.CantPlayLands _ -> []
        PlayerEffect.PlayAsCopy _ -> []
        -- A cost, not a zone (CR 118.9).
        PlayerEffect.PayRatherThanManaCost _ -> []
        PlayerEffect.CantGetCounters _ -> []
        PlayerEffect.StateCoinFlip _ -> []
        PlayerEffect.ModifyDieRoll _ -> []
        PlayerEffect.AdditionalVotes _ -> []
        PlayerEffect.AdditionalSurveilCards _ -> []
        PlayerEffect.Cant _ -> []
        PlayerEffect.RevealsDraw _ -> []
        PlayerEffect.Precluded _ -> []
        PlayerEffect.WinsOnceGone _ -> []
        PlayerEffect.Shows _ -> []
   in Foldable.concatMap (piles . snd) effects

-- CR 702.18a / 702.11c: is `pid` protected from being the target of a spell or
-- ability controlled by `caster`? The PLAYER halves of shroud and hexproof; the
-- permanent halves are keywords.
--
-- The scope is read against `pid`, the PROTECTED player: CR 702.11c's "you" is
-- the player who has hexproof. That is a DIFFERENT anchor from the one
-- PlayerStaticAbility.scope uses (the effect's controller), which is why the
-- two player arguments here read (caster, protected) and inScope's read
-- (asked-about, controller).
--
-- A Nothing caster is nobody's opponent, so hexproof does not stop it, while
-- shroud does: CR 702.18a names no player.
--
-- Takes the gathered rows because Parun.Engine.Target.targetable asks this and
-- protectedFromGiven below about the SAME player, and `applying` can force a
-- whole-board gather.
--
-- `pastHexproof` is CR 702.11e's exemption for the caster (hexproofExemptions):
-- it lifts CR 702.11c's scope, Related Opponent, and leaves shroud's.
--
-- A quality (CR 702.11d) is asked of the aiming object, `source` and its view;
-- CR 109.5's "you" is again the protected player. Each row is its own ability
-- (CR 702.11f).
--
-- A row naming a kind stops only an aiming object of that kind (CR 115.1).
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
            -- Unlike AnyPlayer, this one does ask the caster a question, and a
            -- sourceless spell or ability is nobody.
            PlayerScope.Superlative _ -> False
            -- A sourceless caster holds no role.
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
        -- CR 701.6a grants no targeting immunity: a countering spell may still
        -- target a protected spell legally and still resolves.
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any (stops . snd) rows

-- CR 702.16b / 702.16c: does `pid` have protection from the object `oid`? The
-- PLAYER half of rule 702.16; the permanent half is a keyword
-- (Parun.Engine.Filter.protectionQuality,
-- Parun.Engine.Keyword.mintedAttachRestrictionsFor). Which consequence follows
-- is the caller's.
--
-- MEMBERSHIP, never a tally (CR 702.16m).
protectedFrom :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Bool
protectedFrom oid pid gs = protectedFromGiven (applying pid gs) Nothing (Projection.viewOfObject oid gs) gs

-- protectedFrom against an already-gathered row list and the source's view;
-- Parun.Engine.Target.targetable's view answers a gone source from its last
-- known information (CR 608.2b). `aimer` is Filter.aimingController: Just the
-- controller of the spell or ability aiming at the player, for rule 702.16k's
-- targeting clause, and Nothing at the Aura bar (the cast-prohibition scenario
-- "an opponent's ability still can't target the protected player once she steals
-- its source in response").
protectedFromGiven :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> Maybe (Maybe PlayerId.PlayerId) -> Filter.View -> GameState.GameState -> Bool
protectedFromGiven rows aimer view gs =
  let stops (source, effect) = case effect of
        -- CR 702.16a's quality, matched against the object's projected view. CR
        -- 702.16j's "protection from everything" is the empty conjunction.
        --
        -- CR 109.5's "you" is the CARRIER's controller, as at rule 702.16e's
        -- shield, not the matched object's. The cr-702-16i scenarios under
        -- data/scenarios/cast-prohibition prove the targeting and Aura halves.
        PlayerEffect.HasProtectionFrom quality ->
          Filter.matches
            ((contextFor (RowSource.object source >>= (\x -> Projection.controllerOf x gs)) source gs) {Filter.aimingController = aimer})
            view
            quality
        -- CR 702.18a and CR 702.11c stop TARGETING alone. Read at their own gate
        -- (protectedFromTargeting above).
        PlayerEffect.CantBeTargetedBy {} -> False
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any stops rows

-- CR 702.16e's damage half, as the (protected player, carrier, quality) rows
-- Parun.Engine.Replacement.collect mints a CR 615.1 shield from: a prevention
-- has to exist as a row before an event is proposed.
--
-- The QUALITY as the row wrote it, never the set of things it currently
-- matches, so a chosen name (CR 201.4) stays a LIVE read at the damage event,
-- which the shield's Context answers off the carrier. A STORED row hands over
-- the choices it baked as it began (CR 608.2h) for that Context to use instead
-- (the Synthetic Name Ward scenario under data/scenarios/cast-prohibition).
--
-- A row with no carrier makes no row here; both carriers on this axis name
-- their source (see `applying`).
--
-- ONE ROW PER (player, carrier): two carriers naming one card give the player
-- two PreventAll rows, and the second has nothing left to prevent (CR 702.16m).
--
-- A walk per SEAT rather than one gather over the axis: CR 116.2d's ignore and
-- every scope in Parun.Types.PlayerScope are asked about a particular player.
protectionCarriers :: GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId, Maybe SourceChoices.SourceChoices, Filter.Type.Filter Keyword.Type.Keyword)]
protectionCarriers gs =
  let carrier pid (source, effect) = case effect of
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Foldable.concatMap (\(pid, rows) -> Maybe.mapMaybe (carrier pid) rows) (applyingEach gs)

-- CR 305.2: the number of lands a player may normally play during their turn.
defaultLandPlays :: Natural.Type.Natural
defaultLandPlays = 1

-- CR 305.2a / 305.3: whether `pid` has a land play left now, to make (a play
-- during a resolution included, CR 305.2b) or to give up for a
-- CostComponent.GiveUpLandPlay, those given up counting against the allowance
-- (Boulder Jockey's ruling).
--
-- CR 305.2: strictly less, since the allowance can fall below the tally
-- (Exploration destroyed after the second land). An allowance raised without
-- bound (Naya's "any number") refuses nothing.
landDropOpen :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> Bool
landDropOpen effects pid gs =
  let used = Map.findWithDefault 0 pid (GameState.landsPlayed gs) + Map.findWithDefault 0 pid (GameState.landPlaysGivenUp gs)
   in Turn.isActive gs pid && Foldable.all (used <) (landPlaysAllowed effects pid gs)

-- CR 305.2 / 305.2a: how many lands `pid` may play this turn.
--
-- A SUM over every applicable grant, added to CR 305.2's normal one, and not a
-- membership test: CR 305.2 states no redundancy.
--
-- Each grant's count is read against its source; a stored row's was fixed as it
-- began (overResolutionQuantities), so an X outlives its slot. Nothing is the
-- number raised without bound, which absorbs every other grant.
--
-- Read LIVE through `applying` (CR 604.2), so once a grant is gone CR 305.2b
-- permits no further play. `effects` is `pid`'s `applying` list on `gs`.
landPlaysAllowed :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Type.Natural
landPlaysAllowed effects pid gs =
  let grantOf effect = case effect of
        PlayerEffect.PlayAdditionalLands extra -> Just extra
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.MayActivateAsController _ -> Nothing
        PlayerEffect.CantCastSpells -> Nothing
        PlayerEffect.CantActivateAbilities {} -> Nothing
        PlayerEffect.CantCastMoreThan {} -> Nothing
        PlayerEffect.ModifyCost {} -> Nothing
        PlayerEffect.AlternativeKeywordCost {} -> Nothing
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseMaximumHandSize _ -> Nothing
        PlayerEffect.IncreaseDevotion _ -> Nothing
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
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

-- CR 701.38d: how many ballots `pid` casts in one vote unasked. The votes a
-- player MAY cast are `offeredExtras`'s, asked one grant at a time.
--
-- A SUM over every applicable grant. The vote reads this ONCE, off the board the
-- vote begins on.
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
        PlayerEffect.PoisonTolerance {} -> Nothing
        PlayerEffect.MultiplyCommanderDamage {} -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal {} -> Nothing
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
        PlayerEffect.MayActivateAsController {} -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in defaultVotes + Foldable.sum (Maybe.mapMaybe (grantOf . snd) (applying pid gs))

-- CR 701.25b / 701.38d: the "may" grants `pid` takes up or declines one at a
-- time, each its source and the grant. One per grant, so each "may" is asked on
-- its own: Enhanced Surveillance's ruling (2018-10-05) has both of two copies
-- apply, making the extra cards four. Every row's source is an object, so the
-- Maybe dropped here drops nothing.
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
        PlayerEffect.PoisonTolerance {} -> False
        PlayerEffect.MultiplyCommanderDamage {} -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal {} -> False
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
        PlayerEffect.MayActivateAsController {} -> False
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
      rowOf (source, effect) = case RowSource.object source of
        Just oid | offered effect -> Just (oid, effect)
        _ -> Nothing
   in Maybe.mapMaybe rowOf (applying pid gs)

-- CR 702.85b: the "as you cascade" actions `pid` may take, each its row's
-- source and the Filter of the exiled card it may put onto the battlefield
-- tapped. One per row, in timestamp order, each asked on its own.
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
        PlayerEffect.PoisonTolerance {} -> Nothing
        PlayerEffect.MultiplyCommanderDamage {} -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal {} -> Nothing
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
        PlayerEffect.MayActivateAsController {} -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe (\(source, effect) -> fmap ((,) (RowSource.object source)) (grantOf effect)) (applying pid gs)

-- CR 603.11 / 121.9: the draw-time reveals that apply to `pid`'s @nth@ draw of
-- a turn, each with the object whose static ability states it -- the object
-- RevealCause.AsDrawnUnder names, so only that object's trigger fires (CR
-- 607.2h). One per row, in timestamp order: God-Eternal Kefnet's ruling
-- (2019-05-03) reveals the card once for each of two Kefnets. Every row's source
-- is an object, so the Maybe dropped here drops nothing.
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
        PlayerEffect.PoisonTolerance {} -> Nothing
        PlayerEffect.MultiplyCommanderDamage {} -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal {} -> Nothing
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
        PlayerEffect.MayActivateAsController {} -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
      revealing reveal = case DrawReveal.nth reveal of
        Nothing -> True
        Just ordinal -> ordinal == nth
      rowOf (source, effect) = (,) <$> RowSource.object source <*> (revealOf effect >>= \reveal -> if revealing reveal then Just reveal else Nothing)
   in Maybe.mapMaybe rowOf (applying pid gs)

-- CR 401.5 / 400.2 / 406.3 / 708.5: the grants showing this player's hidden
-- cards, each naming whom it shows them to, beside its row (CR 109.5's
-- controller, and the frame its `matching` Filter is read in). `printed` is
-- printedRows of this same `gs`.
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
        PlayerEffect.PoisonTolerance {} -> Nothing
        PlayerEffect.MultiplyCommanderDamage {} -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal {} -> Nothing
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
        PlayerEffect.MayActivateAsController {} -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows grant -> Just grant
   in Maybe.mapMaybe (\(source, effect) -> (,) source <$> grantOf effect) (applyingGiven printed pid gs)

-- CR 402.2: a player's maximum hand size. NOT CR 103.5's starting hand size, a
-- different seven (Mulligan.openingHand) that this constant deliberately does
-- not share.
defaultMaximumHandSize :: Natural.Type.Natural
defaultMaximumHandSize = 7

-- CR 402.2 / 613.11: this player's maximum hand size. Nothing IS "no maximum
-- hand size", never a sentinel.
--
-- An ordered fold (CR 613.11): a removal and a set DISAGREE, so the last one
-- applied wins (Reliquary Tower's ruling, beside The Ten Rings). The two
-- ADJUSTING arms compose with what they find, and leave no maximum as no
-- maximum.
--
-- CR 313.6's hand modifier is part of the fold's SEED and not one more effect
-- (CR 902.5b).
--
-- CR 107.1b floors the reduction at zero, written as a comparison because
-- Natural subtraction would throw. A set's quantity takes the same floor, and
-- reads 0 where it cannot be determined.
--
-- A set's quantity is read live against the row's source, with the row's
-- controller as CR 109.5's "you" (CR 611.3a;
-- data/scenarios/winter-misanthropic-guide-*.json). A stored row is read live
-- too, where CR 608.2h would fix the number as it began; only static abilities
-- print one (Scryfall o:"maximum hand size is equal to", 2026-11-15).
maximumHandSize :: PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Type.Natural
maximumHandSize pid gs =
  let apply current (source, effect) = case effect of
        PlayerEffect.NoMaximumHandSize -> Nothing
        PlayerEffect.SetMaximumHandSize limit -> Just (rowQuantity pid source limit gs)
        PlayerEffect.IncreaseMaximumHandSize extra -> fmap (extra +) current
        PlayerEffect.ReduceMaximumHandSize fewer -> fmap (\limit -> if fewer >= limit then 0 else limit - fewer) current
        PlayerEffect.IncreaseDevotion _ -> current
        PlayerEffect.PoisonTolerance _ -> current
        PlayerEffect.MultiplyCommanderDamage _ -> current
        PlayerEffect.OneCommanderInCommandZone -> current
        PlayerEffect.BargainsAnyPermanent -> current
        PlayerEffect.KeepsJumpStartSpells -> current
        PlayerEffect.MayChooseOneOrMoreModes -> current
        PlayerEffect.SacrificesInterchangeably {} -> current
        PlayerEffect.MaximumLifeTotal _ -> current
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
        PlayerEffect.MayActivateAsController _ -> current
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
        PlayerEffect.TurnEffectsDontEnd -> current
        PlayerEffect.StackReversed -> current
        PlayerEffect.BlankPlanarDieRollsAreChaos -> current
        PlayerEffect.DrawsFrom _ -> current
        PlayerEffect.TurnOrderReversed -> current
        PlayerEffect.LibraryTurnedOver -> current
        PlayerEffect.DrawsDuringDrawSteps _ -> current
        PlayerEffect.EntriesTrigger _ -> current
        PlayerEffect.BearersTrigger _ -> current
        PlayerEffect.ControlledWhileSearching -> current
        PlayerEffect.BlocksFromPiles -> current
        PlayerEffect.TargetsAtRandom -> current
        PlayerEffect.HasSubtype _ -> current
        PlayerEffect.DeletesNameInitial -> current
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
        PlayerEffect.WinsOnceGone _ -> current
        PlayerEffect.Shows _ -> current
   in Foldable.foldl' apply (Just (Vanguard.handSize defaultMaximumHandSize pid gs)) (applying pid gs)

-- CR 500.5 / 106.4 / 613.11: which of the unspent mana in this player's pool do
-- they keep as a step or phase ends (CR 703.4q)?
--
-- A PER-UNIT predicate rather than a Bool about the whole pool, because a card
-- may name only some of it. The pid and the state are taken FIRST so a caller
-- sweeping a pool resolves the applicable effects once and asks the units
-- afterwards.
--
-- A card that keeps only the mana it just added says different things about two
-- manas of one pool, which no player-axis filter can express, so its retention
-- rides the UNIT instead (Parun.Types.ManaRetention).
-- Parun.Engine.Mana.emptiedManaPools takes the disjunction of the two carriers.
--
-- Only the rows naming NO type. One that names a type replaces the loss
-- (lostManaBecomes below), so there must be a loss first.
keepsUnspentMana :: PlayerId.PlayerId -> GameState.GameState -> ManaUnit.ManaUnit -> Bool
keepsUnspentMana pid gs =
  let named = Maybe.mapMaybe (\row -> case row of (_, names, Nothing) -> Just names; (_, _, Just _) -> Nothing) (unspentManaRows pid gs)
   in \unit -> Foldable.any (\names -> names unit) named

-- CR 614.1a: the types a unit of mana this player would lose becomes instead,
-- each with the object whose effect says so, none where the loss stands.
--
-- One entry per TYPE, in timestamp order: two effects naming one type are
-- indistinguishable, and two naming different types are CR 616.1's choice,
-- which the caller asks (Parun.Engine.Mana.chooseLossReplacements).
lostManaBecomes :: PlayerId.PlayerId -> GameState.GameState -> ManaUnit.ManaUnit -> [(ManaType.ManaType, Maybe ObjectId.ObjectId)]
lostManaBecomes pid gs =
  let rows = Maybe.mapMaybe (\row -> case row of (source, names, Just becomes) -> Just (names, (becomes, RowSource.object source)); (_, _, Nothing) -> Nothing) (unspentManaRows pid gs)
   in \unit -> ListUtils.nubOrdOn fst (fmap snd (filter (\row -> fst row unit) rows))

-- The applicable PlayerEffect.DontLoseUnspentMana rows.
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
   in Maybe.mapMaybe (\(source, effect) -> fmap (\(f, becomes) -> (source, ManaFilter.matches f, becomes)) (keeps effect)) (applying pid gs)

-- CR 500.5 / 119.3: does this player lose life for the unspent mana rule 500.5's
-- sweep is about to take?
--
-- A BOOL about the whole pool: the printed sentence charges for "that much" and
-- names no mana. HOW MUCH is what the sweep removed, which the caller alone
-- knows.
--
-- A DISJUNCTION, per Yurlok of Scorch Thrash's ruling: "multiple Yurloks on the
-- battlefield won't cause additional life loss". Read LIVE through `applying`
-- (CR 604.2).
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any (charges . snd) (applying pid gs)

-- CR 119.7: does an effect say this player can't gain life?
--
-- A STATIC RESTRICTION rather than a replacement, so it is consulted AHEAD of
-- the proposal (CR 119.7's last clause).
--
-- CR 810.9g: asked of every player sharing this one's life total.
prohibitsGainingLife :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsGainingLife pid gs = Foldable.any (\member -> forbids (== ForbiddenAct.GainLife) member gs) (Game.lifeSharers pid gs)

-- You Compleat Me's "your maximum life total": the least any player sharing the
-- total has. Asked by the one funnel a gain settles through
-- (Parun.Engine.Event.resolveLifeGainSpent).
maximumLifeTotal :: PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Type.Natural
maximumLifeTotal pid gs =
  let caps = do
        member <- Game.lifeSharers pid gs
        (_, PlayerEffect.MaximumLifeTotal most) <- applying member gs
        pure most
   in case caps of
        [] -> Nothing
        most : others -> Just (Foldable.foldl' min most others)

-- CR 101.2 / 614.17: does an effect say `pid` can't perform an act `reaches`
-- names? The one reading of PlayerEffect.Cant. A DISJUNCTION, read LIVE through
-- `applying` (CR 604.2).
forbids :: (ForbiddenAct.ForbiddenAct -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> Bool
forbids reaches pid live =
  let -- CR 614.17a: with what left in the event an entry under way is in.
      gs = Game.entryBoard live
      prohibits effect = case effect of
        PlayerEffect.Cant forbidden -> reaches forbidden
        -- No other arm names a ForbiddenAct -- LoseLifeForUnspentMana included, which
        -- CHARGES life rather than saying anything about whether a charge may
        -- land.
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any (prohibits . snd) (applying pid gs)

-- CR 119.8: does an effect say this player can't lose life for this cause? Read
-- ahead of the proposal and by Event.canPayLife, which rule 119.8's last
-- sentence makes refuse every amount but CR 119.4b's 0.
--
-- This reaches DAMAGE only through its RESULT (CR 120.3a): the damage is still
-- dealt, so a lifelink gain, a wither counter and an infect poison counter all
-- still happen.
--
-- CR 810.9h: asked of every player sharing this one's life total
-- (data/scenarios/team/cr-810-9h-*). One cause's effect does not say the player
-- can't lose life, so it is asked of this player alone (CR 810.9;
-- data/scenarios/team/cr-810-9-archon-of-coronation-*).
prohibitsLosingLife :: LifeLossCause.LifeLossCause -> PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsLosingLife cause pid gs =
  Foldable.any (\member -> forbids (== ForbiddenAct.LoseLife Nothing) member gs) (Game.lifeSharers pid gs)
    || forbids (== ForbiddenAct.LoseLife (Just cause)) pid gs

-- CR 121.3 / 614.17: does an effect say this player can't draw another card?
-- Read AHEAD of the draw's proposal, since CR 614.17c lets no replacement effect
-- modify an event that can't happen (data/scenarios/cant-draw's
-- "cr-121-3-a-player-who-can-t-draw-is-not-offered-a-draw" and
-- "cr-614-17c-a-draw-that-can-t-happen-is-not-replaced").
prohibitsDrawing :: PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsDrawing = prohibitsMore LimitedAct.Draw 1

-- CR 121.1: the sources of the effects having this player draw from that place
-- in their library. Read by Parun.Engine.Event.Core.drawnCard alone, so the
-- event stays a draw to every replacement, limit and trigger.
drawsFrom :: DrawPlace.DrawPlace -> PlayerId.PlayerId -> GameState.GameState -> [RowSource.RowSource]
drawsFrom place pid gs = fmap fst (filter ((== PlayerEffect.DrawsFrom place) . snd) (applying pid gs))

-- CR 101.2: does an effect say this player can't perform the act this many more
-- times this turn? Rule 121.2b's individual draw asks at 1, and the choice the
-- same rule withholds at the number offered. Per player: CR 810 shares life
-- totals and poison, not draws or ventures.
--
-- A Draw limit counts the cards this player has DRAWN this turn: one drawn
-- before the effect began counts (Narset, Parter of Veils's 2019-05-03 ruling)
-- and a draw a replacement took does not (Spirit of the Labyrinth's 2014-02-01
-- ruling). A Venture limit counts GameEvent.VentureMarkerEntered, one per
-- venture that moved their marker
-- (docs/decisions/which-ventures-keen-eared-sentry-counts.md).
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
        ForbiddenAct.RemovePlayerCounters _ -> False
        ForbiddenAct.BecomeDaytime _ -> False
        ForbiddenAct.CommitCrime -> False
        ForbiddenAct.CastForAlternativeCost -> False
        ForbiddenAct.CausedTo {} -> False
        ForbiddenAct.BlockWithMoreThan _ -> False
   in forbids reaches pid gs

-- CR 119.4b / 601.2h / 602.2b: does an effect say `pid` can't pay life toward
-- the cost `subject` names? A spell's, and an activated ability's of the kind
-- the effect names: Karn's Sylex leaves a mana ability's payable, Yasharn,
-- Implacable Earth does not (its 2020-09-25 ruling's Lithoform Blight). A
-- special action's and CR 118.12's resolution-time payment stay payable (Karn's
-- Sylex's 2022-09-09 rulings and Yasharn's).
prohibitsPayingLife :: PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> GameState.GameState -> Bool
prohibitsPayingLife subject pid gs =
  let reaches forbidden = case forbidden of
        ForbiddenAct.PayToCastOrActivate ForbiddenPayment.PayingLife which -> paymentReaches which subject
        ForbiddenAct.PayToCastOrActivate (ForbiddenPayment.Sacrificing _) _ -> False
        ForbiddenAct.GainLife -> False
        ForbiddenAct.LoseLife _ -> False
        ForbiddenAct.MoreThanEachTurn {} -> False
        ForbiddenAct.BecomeMonarch -> False
        ForbiddenAct.RemovePlayerCounters _ -> False
        ForbiddenAct.BecomeDaytime _ -> False
        ForbiddenAct.CommitCrime -> False
        ForbiddenAct.CastForAlternativeCost -> False
        ForbiddenAct.CausedTo {} -> False
        ForbiddenAct.BlockWithMoreThan _ -> False
   in forbids reaches pid gs

-- CR 509.1b / 611.2a: the most creatures each effect in force lets `pid` block
-- with.
blockerLimits :: PlayerId.PlayerId -> GameState.GameState -> [Natural.Type.Natural]
blockerLimits pid gs = do
  (_, PlayerEffect.Cant (ForbiddenAct.BlockWithMoreThan limit)) <- applying pid gs
  pure limit

-- CR 609.1 / 101.2: which objects an effect says `pid` can't be caused to
-- perform `act` on by the spell or ability `cause` names, each Filter read from
-- the row that printed it. Nothing where no effect speaks to this act and cause.
-- The scope is anchored to `pid`. A cost to cast or activate causes nothing
-- (Cost.payComponent), and neither does CR 514.1's cleanup discard, so Tamiyo's
-- rulings of 2019-05-03 leave both.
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
-- sacrifice toward the cost `subject` names, each Filter read from the row that
-- printed it. Nothing where no effect forbids a sacrifice toward this subject,
-- so a caller asks nothing per permanent.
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

-- CR 104.2b: the players a stored effect says win the game now, each with that
-- effect's source: those still playing whose every awaited player has left. Not
-- cut to the players an effect says can't win.
--
-- Unprinted: a WinsOnceGone outside a resolution's row over named players,
-- which no reader asks about. Parun.EffectLintSpec's "no card waits for a win
-- but over named players" keeps it out of card data.
winning :: GameState.GameState -> [(ObjectId.ObjectId, PlayerId.PlayerId)]
winning gs =
  let playing = Game.stillPlaying gs
      gone ref = case ref of
        PlayerRef.Specific pid -> Foldable.notElem pid playing
        _ -> False
   in do
        active <- Foldable.toList (StoredEffects.playerEffects (GameState.stored gs))
        PlayerEffect.WinsOnceGone awaited <- [ActivePlayerEffect.effect active]
        Monad.guard (Foldable.all gone awaited && standing gs active)
        pid <- playing
        Monad.guard (applies (ActivePlayerEffect.source active) pid (ActivePlayerEffect.controller active) gs (ActivePlayerEffect.scope active))
        pure (ActivePlayerEffect.source active, pid)

-- The players a WinsOnceGone awaits fixed as `named` reads each reference, one
-- naming nobody left standing: it is never gone.
fixAwaited :: (PlayerRef.PlayerRef -> [PlayerId.PlayerId]) -> PlayerEffect.PlayerEffect -> PlayerEffect.PlayerEffect
fixAwaited named effect = case effect of
  PlayerEffect.WinsOnceGone awaited ->
    PlayerEffect.WinsOnceGone (fmap (\ref -> case named ref of [pid] -> PlayerRef.Specific pid; _ -> ref) awaited)
  _ -> effect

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
-- the game? Not asked for CR 104.2a's win when every opponent has left, nor for
-- CR 104.3a's concession.
--
-- CR 810.8a: in Two-Headed Giant this asks every member of the team.
precludes :: GameOutcome.GameOutcome -> PlayerId.PlayerId -> GameState.GameState -> Bool
precludes outcome pid gs =
  let says effect = case effect of
        PlayerEffect.Precluded precluded -> precluded == outcome
        PlayerEffect.WinsOnceGone _ -> False
        -- No other arm says anything of CR 104.2b's and 104.3's outcomes -- Cant
        -- LoseLife included, which says nothing of CR 104.3b's loss.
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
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
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
   in Foldable.any (\member -> Foldable.any (says . snd) (applying member gs)) (losingWith pid gs)

-- CR 810.8: the players who lose as this one does: their whole team in
-- Two-Headed Giant, else themselves alone.
losingWith :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
losingWith pid gs =
  pid : filter (\other -> GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match gs)) && Teams.sameTeam (Game.teams gs) pid other) (GameState.seating gs)

-- CR 609.4b / 613.11: the clauses saying what this player may spend their mana
-- as though it were. The CLAUSES and not an answer, because the answer is
-- per-mana (Parun.Engine.Mana.spendableAs). Taking pid and the state FIRST, so a
-- caller resolving one payment gathers the effects once.
--
-- Read LIVE through `applying` (CR 604.2). No ordering, since `spendableAs`
-- unions what the clauses permit.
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
        PlayerEffect.ReduceMaximumHandSize _ -> Nothing
        PlayerEffect.CantBeTargetedBy {} -> Nothing
        PlayerEffect.CastAsThoughItHadFlash {} -> Nothing
        PlayerEffect.MayPlayAsThoughItHadFlash _ -> Nothing
        PlayerEffect.KeywordRiderGrant _ -> Nothing
        PlayerEffect.LoyaltyGrant _ -> Nothing
        PlayerEffect.MayTapForMana _ -> Nothing
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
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
-- the clauses naming that spell (read as CR 601.2b's announcement left it, so a
-- bestowed spell is no creature spell) and the clauses its own abilities state
-- about the mana spent to cast it, read off its live projection, which reaches
-- it in the hand too, where the castability gate asks
-- (a-printed-spellbook-is-offered-whole-and-the-card-randomness-named-is-the-one).
--
-- For a payment activating an ability, the clauses naming its source instead
-- (CR 602.2b), a mana ability's own cost included
-- (agatha-s-soul-cauldron-pays-a-creature-s-activation-as-any-color).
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

-- CR 202.3e / 609.4b: what the clauses about casting a spell among `effects`
-- ask of it, for a gate to sample its X by (Cost.priceXs), the number a
-- clause's source chose beside them as the mana value it may be compared with.
spendManaAsThoughCriteria :: [(RowSource.RowSource, PlayerEffect.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [Filter.Type.Filter Keyword.Type.Keyword]
spendManaAsThoughCriteria effects pid gs = do
  (source, PlayerEffect.SpendManaAsThough clause) <- effects
  SpendScope.Casting spell <- [SpendManaAsThough.scope clause]
  let chosen n = Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly (Operand.Literal (toInteger n)))
  spell : foldMap (pure . chosen) (Filter.sourceChosenNumber (contextFor (Just pid) source gs))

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
-- CR 613.1f: a clause about lent abilities reads the card that lent the ability
-- (drana-and-linvala-pays-a-lent-ability-and-not-a-granted-one-as-any-color).
--
-- CR 113.7a: a source that a mana ability of the payment took away is read as
-- it last existed
-- (agatha-s-soul-cauldron-still-pays-for-a-creature-sacrificed-for-mana). The
-- lender's half is a regression fence.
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

-- CR 701.6a / 613.11: can this spell or ability on the stack be countered?
--
-- Takes the player who controls the VICTIM (CR 113.8, 601.2a), never the
-- countering spell's controller.
--
-- `oid` is the VICTIM, for the Filter. An ability on the stack (CR 113.9) has
-- no card, so `And []` is true of it and any atom naming a quality is false of
-- it.
--
-- Takes the COUNTERER too, the spell or ability object on the stack and never
-- its source: Autumn's Veil's "by blue or black spells" leaves an ability from
-- a blue permanent free to counter (its ruling). Its "you" is the victim's
-- controller, the player the row protects.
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
        PlayerEffect.PoisonTolerance _ -> False
        PlayerEffect.MultiplyCommanderDamage _ -> False
        PlayerEffect.OneCommanderInCommandZone -> False
        PlayerEffect.BargainsAnyPermanent -> False
        PlayerEffect.KeepsJumpStartSpells -> False
        PlayerEffect.MayChooseOneOrMoreModes -> False
        PlayerEffect.SacrificesInterchangeably {} -> False
        PlayerEffect.MaximumLifeTotal _ -> False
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
        PlayerEffect.MayActivateAsController _ -> False
        -- It binds the spell this reads, and stops nothing.
        PlayerEffect.SpellsYouCast _ _ -> False
        PlayerEffect.AdaptIgnoringCounters _ -> False
        -- CR 115 reads it at targeting.
        PlayerEffect.RestrictTargeting _ -> False
        PlayerEffect.TargetPastHexproof _ -> False
        -- CR 615.12 and CR 614.9 are about a damage event.
        PlayerEffect.DamageCantBePrevented _ -> False
        PlayerEffect.DamageCantBeRedirected _ -> False
        PlayerEffect.DamageAsThoughSourceHad {} -> False
        PlayerEffect.CantSearchLibraries _ -> False
        PlayerEffect.SearchesTopOfLibraries _ -> False
        PlayerEffect.HasProtectionFrom _ -> False
        PlayerEffect.StateBasedActionDoesntApply _ _ -> False
        PlayerEffect.CantSetSchemesInMotion -> False
        PlayerEffect.PhasesReversed -> False
        PlayerEffect.TurnEffectsDontEnd -> False
        PlayerEffect.StackReversed -> False
        PlayerEffect.BlankPlanarDieRollsAreChaos -> False
        PlayerEffect.DrawsFrom _ -> False
        PlayerEffect.TurnOrderReversed -> False
        PlayerEffect.LibraryTurnedOver -> False
        PlayerEffect.DrawsDuringDrawSteps _ -> False
        PlayerEffect.EntriesTrigger _ -> False
        PlayerEffect.BearersTrigger _ -> False
        PlayerEffect.ControlledWhileSearching -> False
        PlayerEffect.BlocksFromPiles -> False
        PlayerEffect.TargetsAtRandom -> False
        PlayerEffect.HasSubtype _ -> False
        PlayerEffect.DeletesNameInitial -> False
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
        PlayerEffect.WinsOnceGone _ -> False
        PlayerEffect.Shows _ -> False
   in Foldable.any stops (applying pid gs)

-- CR 115 / 101.2 / 613.11: the targeting restrictions among one player's rows,
-- each with its row's source -- the permanents that player controls which the
-- restriction names can't be targeted. Parun.Engine.Target gathers them once per
-- slot and hands them to `forbidsTargeting`.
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
   in Maybe.mapMaybe restriction

-- CR 115 / 101.2: may a spell or ability of `kind`, whose projection is
-- `aimerView`, NOT target `candidate`, which `pid` controls, under `pid`'s
-- targetingRestrictions? Both filters' "you" is the effect's controller (CR
-- 109.5, RowSource.controller), `pid` only where the row has none
-- (data/scenarios/vines-of-vastwood-on-an-opponents-creature-stops-its-controller-and-not-the-caster.json).
--
-- Read live at every target choice and every CR 608.2b recheck, so a creature
-- `pid` gains control of after the effect began is covered (CR 611.2c).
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
-- player's rows, each with its row's source.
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
        PlayerEffect.DamageCantBePrevented _ -> Nothing
        PlayerEffect.DamageCantBeRedirected _ -> Nothing
        PlayerEffect.DamageAsThoughSourceHad {} -> Nothing
        PlayerEffect.CantSearchLibraries _ -> Nothing
        PlayerEffect.SearchesTopOfLibraries _ -> Nothing
        PlayerEffect.HasProtectionFrom _ -> Nothing
        PlayerEffect.StateBasedActionDoesntApply _ _ -> Nothing
        PlayerEffect.CantSetSchemesInMotion -> Nothing
        PlayerEffect.PhasesReversed -> Nothing
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
        PlayerEffect.Shows _ -> Nothing
        PlayerEffect.CantBeCountered _ -> Nothing
        PlayerEffect.SpellsYouCast _ _ -> Nothing
        PlayerEffect.AdaptIgnoringCounters _ -> Nothing
   in Maybe.mapMaybe exemption

-- CR 702.11e / 702.18a: may `aimer` target `candidate` as though it didn't have
-- the ability `waived` names? CR 109.5's "you" in the filter is the effect's
-- controller (RowSource.controller), the aimer only where the row has none
-- (data/scenarios/nowhere-to-run-lifts-hexproof-only-from-its-controllers-opponents-creatures.json).
-- Read live, so a creature an opponent gains control of later in the turn is
-- covered (Detection Tower's third ruling; CR 611.2c).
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
-- now, each paired with the SOURCE of the ability that says it.
--
-- Hands back the PATTERNS rather than a yes/no, since a printed narrowing names
-- a quality of the damage EVENT. The SOURCE rides out because the pattern's
-- Filter is resolved against it (Filter.IsSource).
--
-- Gathered from EVERY still-playing player, because `applying` is indexed by
-- player and this effect is not: exact for PlayerScope.Related AnyPlayer, the
-- only scope a card may write (Parun.EffectLintSpec's "no card narrows CR
-- 615.12's "damage can't be prevented" by player"). Rows are duplicated, so the
-- caller folds with `any` and not with a count.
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
   in Foldable.concatMap (Maybe.mapMaybe says . snd) (applyingEach gs)

-- CR 614.17: the patterns of every "that damage can't be ... dealt instead to
-- another permanent or player" applying right now, each paired with the SOURCE
-- of the effect that says it. A separate gather from `unpreventable` because a
-- board carrying one sentence must not answer the other's question.
--
-- What the caller does with a match DIFFERS from the prevention side's: CR
-- 615.12 keeps an inapplicable prevention in the applicable set, where CR 614.9
-- states no such twin. So Parun.Engine.Replacement.applies filters the
-- redirection out of CR 616.1's choice rather than applying it inertly.
--
-- Gathered from EVERY still-playing player for the reason `unpreventable`
-- gives, the same lint holding this carrier to PlayerScope.Related AnyPlayer.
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
   in Foldable.concatMap (Maybe.mapMaybe says . snd) (applyingEach gs)

-- CR 120.3 / 613.11: the patterns of every "damage is dealt as though its
-- source had" effect applying right now, each with the keyword it lends and the
-- SOURCE of the effect that says it. The board-wide fold is exact while
-- AnyPlayer is the only scope a card may pair with it (Parun.EffectLintSpec).
-- The row's "as long as" condition is read live, as the damage is dealt.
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
        PlayerEffect.WinsOnceGone _ -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
   in Foldable.concatMap (Maybe.mapMaybe says . snd) (applyingEach gs)

-- CR 705.3: every statement in force right now about a coin flip `pid` would
-- flip: the face it is stated to come up, and whether `pid` is stated to win it.
--
-- A LIST in timestamp order, because rule 705.3 puts no limit on how many
-- effects state a result and gives no order for reading them; Parun.Engine.Coin
-- combines them. UNFILTERED by "the first time ... each turn", which is
-- Parun.Engine.Coin's question too.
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
        PlayerEffect.WinsOnceGone _ -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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
-- `pid` is about to make from an instruction that knows nothing about it.
--
-- A LIST in timestamp order: rule 706.2 puts no limit on how many sources
-- modify one roll, and rule 706.2b gives the ROLLER the pick among competing
-- modifiers (Parun.Engine.Dice.pickModifier).
--
-- Each modifier is TAGGED with the object that states it, because CR 706.2a's
-- cost is owed by the player that object's "you" names rather than by `pid`.
-- Nothing for a stored carrier with no object behind it (CR 611.2a).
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
        PlayerEffect.WinsOnceGone _ -> Nothing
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
        PlayerEffect.PoisonTolerance _ -> Nothing
        PlayerEffect.MultiplyCommanderDamage _ -> Nothing
        PlayerEffect.OneCommanderInCommandZone -> Nothing
        PlayerEffect.BargainsAnyPermanent -> Nothing
        PlayerEffect.KeepsJumpStartSpells -> Nothing
        PlayerEffect.MayChooseOneOrMoreModes -> Nothing
        PlayerEffect.SacrificesInterchangeably {} -> Nothing
        PlayerEffect.MaximumLifeTotal _ -> Nothing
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
        PlayerEffect.MayActivateAsController _ -> Nothing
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
        PlayerEffect.TurnEffectsDontEnd -> Nothing
        PlayerEffect.StackReversed -> Nothing
        PlayerEffect.BlankPlanarDieRollsAreChaos -> Nothing
        PlayerEffect.DrawsFrom _ -> Nothing
        PlayerEffect.TurnOrderReversed -> Nothing
        PlayerEffect.LibraryTurnedOver -> Nothing
        PlayerEffect.DrawsDuringDrawSteps _ -> Nothing
        PlayerEffect.EntriesTrigger _ -> Nothing
        PlayerEffect.BearersTrigger _ -> Nothing
        PlayerEffect.ControlledWhileSearching -> Nothing
        PlayerEffect.BlocksFromPiles -> Nothing
        PlayerEffect.TargetsAtRandom -> Nothing
        PlayerEffect.HasSubtype _ -> Nothing
        PlayerEffect.DeletesNameInitial -> Nothing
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

-- CR 611.2a: the one-shot (Expiry.WhenUsed) stored rows `pid` would SPEND by
-- casting `oid`: every row on castUse's axes that applies to them whose
-- criterion matches. Whether or not the timing loophole was exercised, and ALL
-- matching rows together (WotC's rulings for the flash producers).
--
-- Asked, not applied: Parun.Engine.Cast.castSpellWith asks this of the
-- asProposed-stamped PRE-MOVE state, so the criterion sees the chosen half and
-- CR 708.2a's face-down 2/2
-- (cast-permission/cr-708-2a-a-face-down-cast-spends-the-grant-off-the-face-the-gate-read),
-- and hands the rows to `consume` only once CR 601.2h's payment has succeeded,
-- so a rejected or reversed announcement (CR 601.2e, CR 734.1) spends nothing
-- (cast-permission/cr-601-2e-a-rejected-cast-leaves-the-grant-standing).
spentByCast :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ActivePlayerEffect.ActivePlayerEffect]
spentByCast = spentGrants castUse

-- CR 611.2a / 609.4b: the one-shot rows letting `pid` spend mana as though it
-- were mana of any type on the mana cost of `oid`, which the caster may use up
-- on this spell or keep (manaCostUse).
manaCostGrants :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ActivePlayerEffect.ActivePlayerEffect]
manaCostGrants = spentGrants manaCostUse

-- CR 611.2a: the criterion naming the spells a one-shot row on this axis may
-- be used up by, at its controller's choice as the spell is cast, rather than
-- by the next one cast (castUse). Nothing on every other axis.
manaCostUse :: PlayerEffect.PlayerEffect -> Maybe (Filter.Type.Filter Keyword.Type.Keyword)
manaCostUse effect = case effect of
  PlayerEffect.SpendManaAsThough clause
    | SpendManaAsThough.manaCost clause,
      SpendScope.Casting spell <- SpendManaAsThough.scope clause ->
        Just spell
  _ -> Nothing

-- CR 611.2a: the criterion naming the spells whose CAST uses up a one-shot row
-- on this effect's axis, or Nothing where no cast does. CR 601.2f's spell-cost
-- modifier is spent whatever that spell's cost leaves it to take off, CR 118.9's
-- free cast whichever cost that spell is cast for. The fallthrough is to
-- castFlashGrant, whose own is exhaustive.
--
-- A card may write Duration.UntilUsed on a player effect only on an axis this,
-- manaCostUse or adaptUse answers for (Parun.EffectLintSpec;
-- data/scenarios/expiry's "the Berserker's {1} off is used up by the first
-- spell").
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
-- row and keyword, so two rows give two cascades. Read whatever ends the row: a
-- one-shot one is spent beside this (spentByCast), and another stands for every
-- spell cast while it lasts. Asked of the state spentByCast is asked of.
spellKeywords :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Keyword.Type.Keyword]
spellKeywords pid oid gs = do
  row <- matchingGrants castUse pid oid gs
  PlayerEffect.SpellsYouCast _ keywords <- [ActivePlayerEffect.effect row]
  keywords

-- CR 611.2a / 601.1a's other half: the rows `pid` would spend by playing `oid`
-- as a land. Asked of the pre-move state, and consumed once the land has
-- actually moved.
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
          && applies (ActivePlayerEffect.source active) pid (ActivePlayerEffect.controller active) gs (ActivePlayerEffect.scope active)
          && maybe False (\criterion -> matchesObjectFor pid (storedSource active) criterion oid gs) (useOf (ActivePlayerEffect.effect active))
   in filter matching (StoredEffects.playerEffects (GameState.stored gs))

-- CR 701.46a / 609.4: does `oid`, adapting for `pid`, adapt as though it had no
-- +1\/+1 counters on it, and which one-shot rows does that adapt use up? Every
-- matching row applies, and ALL matching one-shot rows go together: each names
-- "the next time", and this is it. Spent whether or not the adapt puts counters:
-- CR 701.46a makes the whole conditional the adapt.
adaptIgnoringCounters :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> (Bool, [ActivePlayerEffect.ActivePlayerEffect])
adaptIgnoringCounters pid oid gs =
  ( Foldable.any (\(src, effect) -> maybe False (\criterion -> matchesObjectFrom src criterion oid gs) (adaptUse effect)) (applying pid gs),
    spentGrants adaptUse pid oid gs
  )

-- CR 611.2a: the criterion naming the permanents whose ADAPT uses up a one-shot
-- row on this effect's axis, castUse's counterpart.
adaptUse :: PlayerEffect.PlayerEffect -> Maybe (Filter.Type.Filter Keyword.Type.Keyword)
adaptUse effect = case effect of
  PlayerEffect.AdaptIgnoringCounters criterion -> Just criterion
  _ -> Nothing

-- Drop the rows a play or adapt used up, once it has happened.
consume :: [ActivePlayerEffect.ActivePlayerEffect] -> GameState.GameState -> GameState.GameState
consume rows gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.playerEffects = filter (\x -> Foldable.notElem x rows) (StoredEffects.playerEffects (GameState.stored gs))}}

-- Every PlayerRef this effect holds, traversed for both a READER (the slot
-- report) and a WRITER (the bake at CR 611.2b).
--
-- Exhaustive with no wildcard: a new arm carrying a reference has to say so
-- here, and @-Werror@ is what asks.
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
  PlayerEffect.PoisonTolerance _ -> pure effect
  PlayerEffect.MultiplyCommanderDamage _ -> pure effect
  PlayerEffect.OneCommanderInCommandZone -> pure effect
  PlayerEffect.BargainsAnyPermanent -> pure effect
  PlayerEffect.KeepsJumpStartSpells -> pure effect
  PlayerEffect.MayChooseOneOrMoreModes -> pure effect
  PlayerEffect.SacrificesInterchangeably {} -> pure effect
  PlayerEffect.MaximumLifeTotal _ -> pure effect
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
  PlayerEffect.MayActivateAsController _ -> pure effect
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
  PlayerEffect.TurnEffectsDontEnd -> pure effect
  PlayerEffect.StackReversed -> pure effect
  PlayerEffect.BlankPlanarDieRollsAreChaos -> pure effect
  PlayerEffect.DrawsFrom _ -> pure effect
  PlayerEffect.TurnOrderReversed -> pure effect
  PlayerEffect.LibraryTurnedOver -> pure effect
  PlayerEffect.DrawsDuringDrawSteps _ -> pure effect
  PlayerEffect.EntriesTrigger _ -> pure effect
  PlayerEffect.BearersTrigger _ -> pure effect
  PlayerEffect.ControlledWhileSearching -> pure effect
  PlayerEffect.BlocksFromPiles -> pure effect
  PlayerEffect.TargetsAtRandom -> pure effect
  PlayerEffect.HasSubtype _ -> pure effect
  PlayerEffect.DeletesNameInitial -> pure effect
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
  PlayerEffect.WinsOnceGone gone -> fmap PlayerEffect.WinsOnceGone (traverse f gone)
  PlayerEffect.Shows _ -> pure effect

-- CR 608.2h / 611.2d: the quantities a resolving spell or ability determines
-- once, as it stores this effect. The reader is Parun.Engine.Resolve.Slots'
-- report, the writer the bake in Parun.Engine.Resolve.Arms.Objects.affectPlayers.
-- A per-target count is not among them: it is read against the later cast's
-- targets (CR 601.2c). Nor is SetMaximumHandSize's (see maximumHandSize).
overResolutionQuantities :: (Applicative f) => (Quantity.Type.Quantity -> f Quantity.Type.Quantity) -> PlayerEffect.PlayerEffect -> f PlayerEffect.PlayerEffect
overResolutionQuantities f effect = case effect of
  PlayerEffect.ModifyCost modifier ->
    fmap (\each -> PlayerEffect.ModifyCost modifier {CostModifier.perEach = each}) (traverse f (CostModifier.perEach modifier))
  PlayerEffect.PlayAdditionalLands (LandAllowance.Additional extra) -> PlayerEffect.PlayAdditionalLands . LandAllowance.Additional <$> f extra
  PlayerEffect.CostToAttack cost | PerCreature.Counted share <- AttackCost.perAttacker cost -> fmap (\q -> PlayerEffect.CostToAttack cost {AttackCost.perAttacker = PerCreature.Counted q}) (f share)
  PlayerEffect.CostToBlock cost | PerCreature.Counted share <- BlockCost.perBlocker cost -> fmap (\q -> PlayerEffect.CostToBlock cost {BlockCost.perBlocker = PerCreature.Counted q}) (f share)
  _ -> pure effect

resolutionQuantitiesIn :: PlayerEffect.PlayerEffect -> [Quantity.Type.Quantity]
resolutionQuantitiesIn = Functor.getConst . overResolutionQuantities (Functor.Const . pure)

playerRefsIn :: PlayerEffect.PlayerEffect -> [PlayerRef.PlayerRef]
playerRefsIn = Functor.getConst . overPlayerRefs (Functor.Const . pure)

mapPlayerRefs :: (PlayerRef.PlayerRef -> PlayerRef.PlayerRef) -> PlayerEffect.PlayerEffect -> PlayerEffect.PlayerEffect
mapPlayerRefs f = Functor.runIdentity . overPlayerRefs (Functor.Identity . f)

-- Every Parun.Types.DamagePattern this effect holds, traversed rather than
-- read: CR 601.2c's recipient inside CR 615.12's prohibition and its CR 614.17
-- twin is baked as the effect is stored.
--
-- Applicative rather than a plain map, for the list instance: a pattern whose
-- slot named several recipients yields one effect per recipient, and one whose
-- slot named none yields no effect at all (CR 608.2b).
--
-- Exhaustive with no wildcard, for overPlayerRefs' reason.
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
  PlayerEffect.PoisonTolerance _ -> pure effect
  PlayerEffect.MultiplyCommanderDamage _ -> pure effect
  PlayerEffect.OneCommanderInCommandZone -> pure effect
  PlayerEffect.BargainsAnyPermanent -> pure effect
  PlayerEffect.KeepsJumpStartSpells -> pure effect
  PlayerEffect.MayChooseOneOrMoreModes -> pure effect
  PlayerEffect.SacrificesInterchangeably {} -> pure effect
  PlayerEffect.MaximumLifeTotal _ -> pure effect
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
  PlayerEffect.MayActivateAsController _ -> pure effect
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
  PlayerEffect.TurnEffectsDontEnd -> pure effect
  PlayerEffect.StackReversed -> pure effect
  PlayerEffect.BlankPlanarDieRollsAreChaos -> pure effect
  PlayerEffect.DrawsFrom _ -> pure effect
  PlayerEffect.TurnOrderReversed -> pure effect
  PlayerEffect.LibraryTurnedOver -> pure effect
  PlayerEffect.DrawsDuringDrawSteps _ -> pure effect
  PlayerEffect.EntriesTrigger _ -> pure effect
  PlayerEffect.BearersTrigger _ -> pure effect
  PlayerEffect.ControlledWhileSearching -> pure effect
  PlayerEffect.BlocksFromPiles -> pure effect
  PlayerEffect.TargetsAtRandom -> pure effect
  PlayerEffect.HasSubtype _ -> pure effect
  PlayerEffect.DeletesNameInitial -> pure effect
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
  PlayerEffect.WinsOnceGone _ -> pure effect
  PlayerEffect.Shows _ -> pure effect

-- The SLOTS this effect's patterns name as their recipient
-- (DamagePattern.boundRecipient), for the dataflow report
-- Parun.Engine.Resolve.Slots.slotsOf owes.
boundRecipientSlots :: PlayerEffect.PlayerEffect -> [SlotName.SlotName]
boundRecipientSlots = Functor.getConst . overDamagePatterns (Functor.Const . Maybe.maybeToList . DamagePattern.boundRecipient)
