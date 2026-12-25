{-# LANGUAGE Safe #-}

-- What an ability's own earlier instructions would settle before each instruction
-- adding mana: for CR 106.7, "if the ability were to resolve at that time", and
-- for a mana ability's offer, made before any of them is followed (CR 605.3b). Every
-- outcome their choices allow is followed, up to what public information rules
-- out (docs/decisions/what-a-land-could-produce-by-its-own-resolutions-choices.md).
-- Parun.Engine.Production reads the mana off each; nothing here changes a game.
module Parun.Engine.Foresight where

import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.IfTaken as IfTaken.Engine
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.StickerSupply as StickerSupply
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CouldProduce as CouldProduce
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCostOf as ManaCostOf
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.Settled as Settled
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

-- One way the resolution could stand as an instruction is reached.
data Foreseen = MkForeseen
  { -- | The board, the source's counters and chosen colors as they would be.
    board :: GameState.GameState,
    -- | What made `board` of the one it began on, to be made of another as well;
    -- Nothing where nothing has changed it.
    settling :: Maybe (GameState.GameState -> GameState.GameState),
    -- | The stickers its slots would name (Filter.slotStickers).
    stickers :: Map.Map SlotName.SlotName StickerRef.StickerRef,
    -- | The slots that would name a library's top card, which nobody may be
    -- told about.
    unseen :: Set.Set SlotName.SlotName,
    -- | The slots that would name an object of its cost's, its target's or its
    -- event's choosing, each with every object that could be the one.
    named :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    -- | The clauses whose instructions would have run (CR 118.12).
    ran :: Set.Set ClauseIndex.ClauseIndex
  }

begin :: GameState.GameState -> Foreseen
begin gs = MkForeseen {board = gs, settling = Nothing, stickers = Map.empty, unseen = Set.empty, named = Map.empty, ran = Set.empty}

-- How things could stand as an ability of `oid` with these clauses begins to
-- resolve: `begin` with the slots its cost, its targets and its event fill.
-- docs/decisions/what-a-land-could-produce-by-what-its-cost-target-or-event-names.md
--
-- All that could be named are named together, since every "if" and type in the
-- pool asks whether one of them is such. A count of what the tapped permanent
-- is asks of each alone (Sasaya's Essence).
--
-- Unprinted: a type or an "if" reading what any other cost component, or a
-- target in any other pool, names.
beginnings :: Cost.Cost Keyword.Keyword -> Map.Map SlotName.SlotName TargetSlot.TargetSlot -> Maybe TriggerCondition.TriggerCondition -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [Foreseen]
beginnings cost targets event you oid gs clauses =
  let context = Projection.sourceContext gs you oid
      viewOf = Projection.fullView gs
      admits predicate view = Filter.matches context view predicate
      permanents admitted = Set.filter (maybe False admitted . viewOf) (GameState.battlefield gs)
      heldBy pids view = Foldable.any (\pid -> Foldable.elem pid pids) (Filter.controller view)
      -- CR 106.7 ignores whether the cost could be paid, so neither a "can't be
      -- sacrificed" nor the tapped state an untap starts from counts.
      paid component = case component of
        CostComponent.Sacrifice sacrifice -> Just (Binding.sacrificedPermanent, permanents (\view -> heldBy you view && admits (Sacrifice.whichPermanents sacrifice) view))
        CostComponent.TapPermanents turned ->
          let status = TapPermanents.becoming turned
           in Just (Binding.tapStatePermanent status, permanents (\view -> admits (TapPermanents.whichPermanents turned) view {Filter.tapped = status == TapState.Untapped}))
        _ -> Nothing
      -- Reflecting Pool's ruling (2025-07-25) checks no ability's legality, so
      -- hexproof and its like don't count.
      targeted slot = case TargetSlot.pool slot of
        Pool.CardsInGraveyard (ZoneScope.Scoped scope) ->
          let cards pid = filter (not . Game.beingCast gs) (Foldable.toList (Game.cardsIn Zone.Graveyard pid gs))
              admitted card = Foldable.all (\predicate -> maybe False (admits predicate) (viewOf card)) (TargetSlot.filter slot)
           in Just (Set.fromList (filter admitted (Foldable.concatMap cards (Maybe.fromMaybe [] (PlayerEffect.playersInScope Nothing you you gs scope)))))
        _ -> Nothing
      tapped = case event of
        Just (TriggerCondition.TappedForMana trigger)
          | TappedPermanent.Matching predicate <- TappedForManaTrigger.permanent trigger ->
              Map.singleton Binding.manaSource (permanents (\view -> heldBy (Maybe.fromMaybe [] (Players.related you gs (TappedForManaTrigger.player trigger))) view && admits predicate view))
        _ -> Map.empty
      filled = Map.unions [Map.fromList (Maybe.mapMaybe paid (Cost.components cost)), Map.mapMaybe targeted targets, tapped]
      hidden = do
        CostComponent.MoveTopOfLibrary move <- Cost.components cost
        if MoveTopOfLibrary.destination move == Zone.Graveyard && Foldable.any (libraryHolds gs) you then [Binding.milledCard] else []
      start = (begin gs) {unseen = Set.fromList hidden, named = fmap (Set.map Recipient.ToObject) filled}
      counts = fmap ManaAddition.count (Maybe.mapMaybe ManaAbility.manaProduced (Foldable.concatMap (Foldable.toList . Clause.effects) clauses))
      alone = Foldable.any (Set.member Binding.manaSource . QuantitySlot.allSlots) counts
   in case Set.toList (Map.findWithDefault Set.empty Binding.manaSource tapped) of
        candidates@(_ : _) | alone -> fmap (\one -> start {named = Map.insert Binding.manaSource (Set.singleton (Recipient.ToObject one)) (named start)}) candidates
        _ -> [start]

-- Does this player's library hold a card, less one being cast (CR 601.2a)?
libraryHolds :: GameState.GameState -> PlayerId.PlayerId -> Bool
libraryHolds gs pid = Foldable.any (not . Game.beingCast gs) (Game.cardsIn Zone.Library pid gs)

-- The context a count of an ability of `oid` that `you` controls reads there,
-- with the source at the slot its ability on the stack binds (CR 113.7): Jadzia
-- Dax, Living Legacy counts the counters on her there. `bound` is what else is
-- named.
frame :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Foreseen -> Filter.Context
frame bound you oid foreseen =
  let gs = board foreseen
      ownSlot = Map.singleton Binding.triggerSource (Set.singleton (Recipient.ToObject oid))
   in (Projection.framedBySlots gs (Map.union bound ownSlot) (Projection.sourceContext gs you oid)) {Filter.slotStickers = stickers foreseen}

-- CR 608.2c: every way the clauses of an ability of `oid` could go, each clause
-- beside the mana additions it reaches and how things stand at each. `opens`
-- says whether a clause's other riders let it run, and `starts` is
-- `beginnings`, or `begin` alone for an activation.
-- A clause that may be declined goes both ways where a later one could tell, and
-- so does one nobody can judge.
foresee :: [Foreseen] -> (Foreseen -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool) -> Maybe PlayerId.PlayerId -> Acquisition.Acquisition -> ObjectId.ObjectId -> [Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [[(Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card), [(Foreseen, ManaAddition.ManaAddition)])]]
foresee starts opens you acquisition oid clauses =
  let indexed = zip (fmap ClauseIndex.MkClauseIndex [0 ..]) clauses
      asked = IfTaken.Engine.namedAsCost indexed
      go foreseen remaining = case remaining of
        [] -> [[]]
        (index, clause) : rest -> do
          (after, additions) <- if IfTaken.Engine.holds (ran foreseen) clause && opens foreseen clause then fates foreseen index clause else [(foreseen, [])]
          fmap ((clause, additions) :) (go after rest)
      fates foreseen index clause =
        let -- CR 603.5 / 118.12 / 608.2d: the "may", the cost and the "or".
            optional = case Clause.optionality clause of
              Optionality.Mandatory -> False
              Optionality.Optional _ _ -> True
            declinable = optional || Maybe.isJust (Clause.payGate clause) || Maybe.isJust (Clause.orElse clause)
            telling = asked index || Foldable.any (Maybe.isJust . ManaAbility.settles) (Clause.effects clause)
            declined = if declinable && telling then [(foreseen, [])] else []
            recorded after = after {ran = Set.insert index (ran after)}
            carried (after, additions, outcomes)
              -- CR 608.2d: an option that can't be taken is not offered.
              | optional && not (Foldable.null outcomes) && Foldable.all (== Impossible) outcomes = [(foreseen, [])]
              -- CR 118.12: a "may" taken is recorded, and a mandatory
              -- instruction only once it does something.
              | optional || Foldable.elem Happens outcomes = [(recorded after, additions)]
              | asked index && Foldable.elem Unjudged outcomes = [(recorded after, additions), (after, additions)]
              | otherwise = [(after, additions)]
         in declined <> Foldable.concatMap carried (instructions (asked index) foreseen (Foldable.toList (Clause.effects clause)))
      instructions asCost foreseen effects = case effects of
        [] -> [(foreseen, [], [])]
        effect : rest -> do
          (after, outcome) <- instruction asCost you acquisition oid foreseen effect
          let added = fmap ((,) foreseen) (Maybe.maybeToList (ManaAbility.manaProduced effect))
          fmap (\(end, additions, outcomes) -> (end, added <> additions, outcome : outcomes)) (instructions asCost after rest)
   in Foldable.concatMap (\start -> go start indexed) starts

-- What an instruction would come to, as far as CR 118.12 and 608.2d ask.
data Outcome
  = -- | It would do something.
    Happens
  | -- | It could be tried and do nothing.
    Idle
  | -- | It could not be carried out at all.
    Impossible
  | -- | Nobody can say, and nothing here reads it.
    Unjudged
  deriving (Eq, Show)

-- Each way one instruction could leave things, `asCost` for one whose clause an
-- "If you do" names (CR 118.12).
--
-- Unprinted: a mana addition reading counters its ability first puts on or takes
-- off a permanent other than its source, or whose number a slot or a limit
-- settles.
instruction :: Bool -> Maybe PlayerId.PlayerId -> Acquisition.Acquisition -> ObjectId.ObjectId -> Foreseen -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> [(Foreseen, Outcome)]
instruction asCost you acquisition oid foreseen effect =
  let gs = board foreseen
      context = frame Map.empty you oid foreseen
      viewOf = Projection.fullView gs
      amountOf :: Quantity.Type.Quantity -> Natural.Type.Natural
      amountOf = maybe 0 Integer.toNaturalSaturating . Quantity.evaluate viewOf context gs oid
      isSource ref = ref == ObjectRef.InSlot Binding.triggerSource
      -- One the event names is anybody: Cheering Crowd's "that player".
      playersOf :: PlayerRef.PlayerRef -> [PlayerId.PlayerId]
      playersOf = maybe (Turn.turnOrder gs) (\pids -> if Foldable.null pids then Turn.turnOrder gs else pids) . Count.playersFor viewOf context gs
      unjudged = [(foreseen, Unjudged)]
      changing f = foreseen {board = f gs, settling = Just (maybe f (f .) (settling foreseen))}
   in case ManaAbility.settles effect of
        Nothing -> unjudged
        Just (Settled.Objects slot ref _) -> case ref of
          ObjectRef.TopOfLibrary top
            | Maybe.isNothing (TopOfLibrary.deck top) ->
                if amountOf (TopOfLibrary.count top) > 0 && Foldable.any (libraryHolds gs) (playersOf (TopOfLibrary.player top))
                  then [(foreseen {unseen = Set.insert slot (unseen foreseen)}, Happens)]
                  else [(foreseen, Idle)]
          ObjectRef.InSlot from | Set.member from (unseen foreseen) -> [(foreseen {unseen = Set.insert slot (unseen foreseen)}, Happens)]
          ObjectRef.InSlot from
            | Just objects <- Map.lookup from (named foreseen) ->
                [(foreseen {named = Map.insert slot objects (named foreseen)}, if Set.null objects then Idle else Happens)]
          _ -> unjudged
        -- CR 105.4: several colors offer no type that one of them alone does not.
        Just (Settled.Colors _ among) -> do
          color <- maybe [minBound .. maxBound] Foldable.toList among :: [Color.Color]
          pure (changing (Game.recordChoice Chosen.Colors acquisition (const (Just (Set.singleton color))) oid), Happens)
        Just (Settled.CountersPut put) ->
          let (own, others) = List.partition (isSource . PutCountersPart.ref) (Foldable.toList (PutCounters.parts put))
              allowed part = filter (\kind -> not (CounterRestriction.prohibited CounterAct.Put oid kind gs)) (PutCountersPart.kind part : PutCountersPart.alternatives part)
              open = filter (not . Foldable.null . allowed) own
              putters = maybe (Maybe.maybeToList you) playersOf (PutCounters.putter put)
              cause = if asCost then CounterCause.ByPayment else CounterCause.ByEffect
              outcome landed
                | not (Foldable.null others) = Unjudged
                | Foldable.any (> 0) landed = Happens
                | Foldable.null open = Impossible
                | otherwise = Idle
              placements = do
                kinds <- Traversable.for open (\part -> fmap (\kind -> (kind, amountOf (PutCountersPart.quantity part))) (allowed part))
                pid <- putters
                countersLanding oid (cause pid) (Map.filter (> 0) (Map.fromListWith (+) kinds)) gs
           in if Foldable.null own
                then unjudged
                else fmap (\landed -> (changing (overCounters (Map.unionWith (+) landed) oid), outcome landed)) (ListUtils.nubOrd placements)
        Just (Settled.CountersRemoved removal)
          | isSource (RemoveCounters.ref removal) ->
              let kind = RemoveCounters.kind removal
                  present = Map.findWithDefault 0 kind (CounterRestriction.removable gs oid)
                  asked = amountOf (RemoveCounters.quantity removal)
                  outcome
                    | min asked present > 0 = Happens
                    | asked > 0 = Impossible
                    | otherwise = Idle
               in [(changing (overCounters (Map.adjust (\n -> Natural.minusSaturating n (min asked present)) kind) oid), outcome)]
          | otherwise -> unjudged
        -- CR 123.3b: only its owner puts a sticker on it.
        Just (Settled.StickerPut put)
          | isSource (PutSticker.ref put) ->
              let owns pid = fmap Object.owner (Game.lookupObject oid gs) == Just pid
                  offered pid = StickerSupply.offered pid oid (PutSticker.kinds put) (fmap amountOf (PutSticker.ticketCap put)) (PutSticker.free put) gs
                  placed ref = foreseen {stickers = maybe id (\slot -> Map.insert slot ref) (PutSticker.bound put) (stickers foreseen)}
               in case Foldable.concatMap offered (filter owns (playersOf (PutSticker.player put))) of
                    [] -> [(foreseen, Impossible)]
                    refs -> fmap (\ref -> (placed ref, Happens)) refs
          | otherwise -> unjudged

overCounters :: (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Type.Natural -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Type.Natural) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
overCounters change oid gs = gs {GameState.objects = Map.adjust (\object -> object {Object.counters = change (Object.counters object)}) oid (GameState.objects gs)}

-- CR 616.1: how many of these counters could land on `oid`, one answer per order
-- its replacements could apply in: Vorinclex, Monstrous Raider halves an
-- opponent's one counter to none. Which board forbids them is the caller's to
-- ask (CR 614.17c).
countersLanding :: ObjectId.ObjectId -> CounterCause.CounterCause -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Type.Natural -> GameState.GameState -> [Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Type.Natural]
countersLanding oid cause kinds gs =
  let affecting = Projection.replacementsAffecting gs
      -- The rows CR 614.5 leaves one opportunity on this placement. Of
      -- interchangeable ones only the first, so N alike reach N + 1 states and
      -- not 2^N; the rest stay open after it.
      open (applied, shares) = do
        candidate <- Replacement.distinguishable gs (filter (unspent applied) (Replacement.applicable affecting Nothing gs (ProposedEvent.WouldPutCounters oid shares)))
        ReplacementEffect.CounterR row <- [ReplacementCandidate.effect candidate]
        let pattern_ = CounterR.matching row
            matched = Replacement.matchingShares gs candidate pattern_ (Replacement.matchingCounters pattern_) shares
        pure (Set.insert (ReplacementCandidate.identity candidate) applied, Replacement.replaceShares gs candidate row matched shares)
      unspent :: Set.Set CandidateId.CandidateId -> ReplacementCandidate.ReplacementCandidate -> Bool
      unspent applied candidate = Set.notMember (ReplacementCandidate.identity candidate) applied
      settle states =
        let (done, going) = List.partition (Foldable.null . open) states
         in done <> if Foldable.null going then [] else settle (ListUtils.nubOrd (Foldable.concatMap open going))
   in ListUtils.nubOrd (fmap (Map.unionsWith (+) . Map.elems . snd) (settle [(Set.empty, Map.singleton cause kinds)]))

-- How a production reading the colors, or the colored symbols, of a card nobody
-- may be told about offers them.
--
-- Unprinted: one reading every symbol of such a card, generic ones included.
readsUnseen :: Foreseen -> ManaProduction.ManaProduction -> Maybe ColorSpread.ColorSpread
readsUnseen foreseen production =
  let hides among = not (Set.disjoint (unseen foreseen) (BoundSlots.boundSlots among))
   in case production of
        ManaProduction.ColorAmong payload | hides (ColorAmong.among payload) -> Just (Maybe.fromMaybe ColorSpread.AnyCombination (ColorAmong.spread payload))
        ManaProduction.ManaCostOf payload | hides (ManaCostOf.among payload) -> Just ColorSpread.AnyCombination
        _ -> Nothing

-- "Any type that land produced" (Vorinclex, Voice of Hunger), asked before any
-- tap, as what the permanents it could be could produce.
beforeTapped :: ManaProduction.ManaProduction -> ManaProduction.ManaProduction
beforeTapped production = case production of
  ManaProduction.ProducedByTapped -> ManaProduction.CouldProduce (CouldProduce.MkCouldProduce {CouldProduce.among = Filter.Type.IsBound Binding.manaSource, CouldProduce.types = ManaFilter.Any})
  _ -> production
