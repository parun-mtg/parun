{-# LANGUAGE Safe #-}

-- CR 106.7: what an ability's own earlier instructions would settle before each
-- instruction adding mana, "if the ability were to resolve at that time". Every
-- outcome their choices allow is followed, up to what public information rules
-- out (docs/decisions/what-a-land-could-produce-by-its-own-resolutions-choices.md).
-- Parun.Engine.Production reads the mana off each; nothing here changes a game.
--
-- Not implemented: an object that a cost, a target or the triggering event
-- settles, where a type or an "if" reads it: the card Klothys, God of Destiny
-- exiles, Charmed Pendant's milled one (#15411).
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
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Quantity as Quantity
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
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Settled as Settled
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.Zone as Zone

-- One way the resolution could stand as an instruction is reached.
data Foreseen = MkForeseen
  { -- | The board, the source's counters and chosen colors as they would be.
    board :: GameState.GameState,
    -- | The stickers its slots would name (Filter.slotStickers).
    stickers :: Map.Map SlotName.SlotName StickerRef.StickerRef,
    -- | The slots that would name a library's top card, which nobody may be
    -- told about.
    unseen :: Set.Set SlotName.SlotName,
    -- | The clauses whose instructions would have run (CR 118.12).
    ran :: Set.Set ClauseIndex.ClauseIndex
  }

begin :: GameState.GameState -> Foreseen
begin gs = MkForeseen {board = gs, stickers = Map.empty, unseen = Set.empty, ran = Set.empty}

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
-- says whether a clause's other riders let it run. A clause that may be
-- declined goes both ways where a later one could tell, and so does one nobody
-- can judge.
foresee :: (Foreseen -> Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool) -> Maybe PlayerId.PlayerId -> Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> [Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [[(Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card), [(Foreseen, ManaAddition.ManaAddition)])]]
foresee opens you acquisition oid gs clauses =
  let indexed = zip (fmap ClauseIndex.MkClauseIndex [0 ..]) clauses
      named = IfTaken.Engine.namedAsCost indexed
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
            telling = named index || Foldable.any (Maybe.isJust . ManaAbility.settles) (Clause.effects clause)
            declined = if declinable && telling then [(foreseen, [])] else []
            recorded after = after {ran = Set.insert index (ran after)}
            carried (after, additions, outcomes)
              -- CR 608.2d: an option that can't be taken is not offered.
              | optional && not (Foldable.null outcomes) && Foldable.all (== Impossible) outcomes = [(foreseen, [])]
              -- CR 118.12: a "may" taken is recorded, and a mandatory
              -- instruction only once it does something.
              | optional || Foldable.elem Happens outcomes = [(recorded after, additions)]
              | named index && Foldable.elem Unjudged outcomes = [(recorded after, additions), (after, additions)]
              | otherwise = [(after, additions)]
         in declined <> Foldable.concatMap carried (instructions (named index) foreseen (Foldable.toList (Clause.effects clause)))
      instructions asCost foreseen effects = case effects of
        [] -> [(foreseen, [], [])]
        effect : rest -> do
          (after, outcome) <- instruction asCost you acquisition oid foreseen effect
          let added = fmap ((,) foreseen) (Maybe.maybeToList (ManaAbility.manaProduced effect))
          fmap (\(end, additions, outcomes) -> (end, added <> additions, outcome : outcomes)) (instructions asCost after rest)
   in go (begin gs) indexed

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
      playersOf = maybe (Turn.turnOrder gs) (\named -> if Foldable.null named then Turn.turnOrder gs else named) . Count.playersFor viewOf context gs
      unjudged = [(foreseen, Unjudged)]
      withBoard changed = foreseen {board = changed}
   in case ManaAbility.settles effect of
        Nothing -> unjudged
        Just (Settled.Objects slot ref _) -> case ref of
          ObjectRef.TopOfLibrary top
            | Maybe.isNothing (TopOfLibrary.deck top) ->
                let holdsCard pid = Foldable.any (not . Game.beingCast gs) (Game.cardsIn Zone.Library pid gs)
                 in if amountOf (TopOfLibrary.count top) > 0 && Foldable.any holdsCard (playersOf (TopOfLibrary.player top))
                      then [(foreseen {unseen = Set.insert slot (unseen foreseen)}, Happens)]
                      else [(foreseen, Idle)]
          ObjectRef.InSlot from | Set.member from (unseen foreseen) -> [(foreseen {unseen = Set.insert slot (unseen foreseen)}, Happens)]
          _ -> unjudged
        -- CR 105.4: several colors offer no type that one of them alone does not.
        Just (Settled.Colors _ among) -> do
          color <- maybe [minBound .. maxBound] Foldable.toList among :: [Color.Color]
          pure (withBoard (Game.recordChoice Chosen.Colors acquisition (const (Just (Set.singleton color))) oid gs), Happens)
        Just (Settled.CountersPut put) ->
          let (own, others) = List.partition (isSource . PutCountersPart.ref) (Foldable.toList (PutCounters.parts put))
              allowed part = filter (\kind -> not (CounterRestriction.prohibited oid kind gs)) (PutCountersPart.kind part : PutCountersPart.alternatives part)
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
                else fmap (\landed -> (withBoard (overCounters (Map.unionWith (+) landed) oid gs), outcome landed)) (ListUtils.nubOrd placements)
        Just (Settled.CountersRemoved removal)
          | isSource (RemoveCounters.ref removal) ->
              let kind = RemoveCounters.kind removal
                  present = maybe 0 (Map.findWithDefault 0 kind . Object.counters) (Game.lookupObject oid gs)
                  asked = amountOf (RemoveCounters.quantity removal)
                  outcome
                    | min asked present > 0 = Happens
                    | asked > 0 = Impossible
                    | otherwise = Idle
               in [(withBoard (overCounters (Map.adjust (\n -> Natural.minusSaturating n asked) kind) oid gs), outcome)]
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
      -- The rows CR 614.5 leaves one opportunity on this placement.
      open (applied, shares) = do
        candidate <- Replacement.applicable affecting Nothing gs (ProposedEvent.WouldPutCounters oid shares)
        ReplacementEffect.CounterR row <- [ReplacementCandidate.effect candidate]
        let identity = ReplacementCandidate.identity candidate :: CandidateId.CandidateId
            pattern_ = CounterR.matching row
            matched = Replacement.matchingShares gs candidate pattern_ (Replacement.matchingCounters pattern_) shares
        if Set.member identity applied then [] else [(Set.insert identity applied, Replacement.replaceShares gs candidate row matched shares)]
      settle states =
        let (done, going) = List.partition (Foldable.null . open) states
         in done <> if Foldable.null going then [] else settle (ListUtils.nubOrd (Foldable.concatMap open going))
   in ListUtils.nubOrd (fmap (Map.unionsWith (+) . Map.elems . snd) (settle [(Set.empty, Map.singleton cause kinds)]))

-- Does this production read the colors of a card nobody may be told about?
readsUnseen :: Foreseen -> ManaProduction.ManaProduction -> Maybe ColorAmong.ColorAmong
readsUnseen foreseen production = case production of
  ManaProduction.ColorAmong payload | not (Set.disjoint (unseen foreseen) (BoundSlots.boundSlots (ColorAmong.among payload))) -> Just payload
  _ -> Nothing
