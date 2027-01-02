{-# LANGUAGE Safe #-}

-- Gathering what has triggered, and the per-turn limits on how often an
-- ability triggers or resolves (CR 603.2h).
module Parun.Engine.Event.Limit where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.InstructionLimit as InstructionLimit
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.AbilityWatch as AbilityWatch
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.History as History
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.WatchedAbility as WatchedAbility

-- Everything that has triggered and is not yet on the stack, plus the delayed
-- store as it stands afterwards.
--
-- Takes the GROUPED events, because eventTriggers depends on which of them were
-- simultaneous (CR 603.10a). `given` is a snapshot CR 603.8's scan may ask of
-- `gs`, taken of it or of a state differing in no field a snapshot reads.
gatherTriggers :: Maybe Snapshot.Snapshot -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> Game.Type.Game ([PendingTrigger.PendingTrigger], Seq.Seq DelayedTrigger.DelayedTrigger)
gatherTriggers given grouped gs = do
  -- Already CR 603.4-filtered: which entries survive depends on the answer. In
  -- Game because CR 603.7b's second sentence asks the entry's controller.
  (fromDelayed, surviving) <- Trigger.delayedPending grouped gs
  pure (Maybe.mapMaybe (Trigger.asTriggered gs) (Trigger.eventTriggers grouped gs) <> Trigger.stateTriggers (maybe (Left gs) (Right . Snapshot.withState gs) given) <> fromDelayed, surviving)

-- | CR 603.3b: the abilities a round of GameEvent.AbilityTriggered records fires,
-- for Parun.Engine.Engine.reactions to fold into the same batch.
--
-- `gatherTriggers`' event half alone. CR 603.8's state triggers are not re-run:
-- they match no event, so a second call would duplicate every one of them.
-- Engine.reactions re-runs the CR 603.7 delayed store itself.
reactionTriggers :: [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
reactionTriggers events gs = reactionTriggersGiven Nothing (Trigger.standingOf gs) events gs

-- `reactionTriggers` over Trigger.eventTriggersGiven's `scope` and `standing`.
reactionTriggersGiven :: Maybe (Set.Set ObjectId.ObjectId) -> Trigger.Standing -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
reactionTriggersGiven scope standing events gs = Maybe.mapMaybe (Trigger.asTriggered gs) (Trigger.eventTriggersGiven scope standing events gs)

-- CR 704.5v: the objects an ability has triggered from since the last scan,
-- before any of it is placed, for Parun.Engine.Sba's earlier CR 704.5 pass.
--
-- The event and state scans, and the CR 603.12 reflexive entries, each under
-- the CR 603.4 check and then withinTriggerLimit. The rest of the CR 603.7
-- store is left out: whether such an entry triggers can turn on its
-- controller's CR 603.7b choice, which a state-based action cannot ask, and no
-- battle face in MTGJSON's 2026-08-23 dump arms one.
--
-- Only the event scan is proved (data/scenarios/battle's "CR 704.5v whole card:
-- a Siege at defense 0 waits for its own enters ability").
triggeredSources :: GameState.GameState -> Set.Set ObjectId.ObjectId
triggeredSources gs =
  let reflexive = do
        entry <- Foldable.toList (StoredEffects.delayedTriggers (GameState.stored gs))
        Monad.guard (Trigger.isReflexive entry)
        Monad.guard (Trigger.delayedArmed gs entry)
        pure (Trigger.reflexiveFiring entry)
      pending = filter (Trigger.interveningHolds gs) (Trigger.eventTriggers (Record.unscannedGrouped gs) gs <> reflexive) <> Trigger.stateTriggers (Left gs)
   in Set.fromList
        ( do
            TriggerSource.OfObject oid <- fmap PendingTrigger.source (withinTriggerLimit gs pending)
            pure oid
        )

-- The printed riders "This ability triggers only once each turn" (or "twice")
-- and "This ability triggers only once" (Parun.Types.TriggerLimit), applied to
-- one gathered batch: drop every entry whose ability has already triggered
-- inside its rider's window its `allowance` for each instance its source bears.
--
-- The per-TURN window is TurnRegisters.events (CR 603.3b), the per-GAME one
-- History.triggeredThisGame. The log records a per-game trigger too, so each
-- window is tallied from its own store alone. Keyed on the SOURCE and the
-- ABILITY (CR 113.7), so a permanent that leaves and returns re-arms (CR
-- 400.7); a change of CONTROL spends nothing. Spent on TRIGGERING, except CR
-- 603.2h's rider, spent as its instruction is taken
-- (TurnRegisters.instructionsTakenThisTurn).
--
-- COUNTED against PendingTrigger.copies: CR 113.2c makes two value-identical
-- instances on one source two abilities, each with its own allowance
-- (Parun.EventTriggerSpec's per-game rider case). Two granters' grants are
-- unequal (Binding.acquiredFrom), so the count is reached only by instances one
-- printing or one granter repeats
-- (data/scenarios/event-trigger/cr-113-2c-two-well-rested-on-one-creature-each-trigger-once-that-turn.json)
withinTriggerLimit :: GameState.GameState -> [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger]
withinTriggerLimit gs =
  let -- The per-game rider reads History.triggeredThisGame instead.
      perTurn record =
        let ability = AbilityTriggered.ability record
         in spentByTriggering ability && TriggeredAbility.limit ability /= TriggerLimit.OncePerGame
      tally :: [InstructionLimit.LimitKey] -> Map.Map InstructionLimit.LimitKey Natural.Type.Natural
      tally = Foldable.foldl' (\m key -> Map.insertWith (+) key 1 m) Map.empty
      go spent pendings = case pendings of
        [] -> []
        pending : rest -> case limitedKey gs pending of
          Nothing -> pending : go spent rest
          Just key
            | Map.findWithDefault 0 key spent >= PendingTrigger.copies pending * allowance (PendingTrigger.ability pending) -> go spent rest
            | otherwise -> pending : go (if spentByTriggering (PendingTrigger.ability pending) then Map.insertWith (+) key 1 spent else spent) rest
   in go
        ( tally
            ( fmap InstructionLimit.spentKey (filter perTurn (Maybe.mapMaybe (abilityTriggeredOf . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs))))
                <> fmap InstructionLimit.spentKey (Foldable.toList (History.triggeredThisGame (GameState.history gs)))
                <> fmap InstructionLimit.spentKey (Foldable.toList (Turn.tallyThisTurn TurnRegisters.instructionsTakenThisTurn gs))
            )
        )
        . sharedOnce

-- CR 603.2 / 601.2i: one gathered batch less each first-time watch of its
-- bearer's abilities (WatchedAbility.OfBearer) that an ACTIVATION fired after
-- another ability of that bearer in the batch had triggered: one triggering as
-- the activation's costs are paid triggered first, and is gathered only now
-- (data/scenarios/the-cosplayzer-copies-the-ability-its-tap-cost-triggered-and-not-the-one-activated.json).
withoutOvertaken :: [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger]
withoutOvertaken pendings =
  let moment = fmap (LoggedEvent.group . NonEmpty.head) . PendingTrigger.firedBy
      watchesFirst pending = case TriggeredAbility.condition (PendingTrigger.ability pending) of
        TriggerCondition.AbilityWatch watch -> AbilityWatch.ability watch == WatchedAbility.OfBearer TriggerFrequency.FirstTimeEachTurn
        _ -> False
      byActivation pending = case fmap (LoggedEvent.event . NonEmpty.head) (PendingTrigger.firedBy pending) of
        Just (GameEvent.AbilityActivated _) -> True
        _ -> False
      overtaken pending = Foldable.any (\other -> PendingTrigger.source other == PendingTrigger.source pending && Maybe.isJust (moment other) && moment other < moment pending) pendings
   in filter (\pending -> not (watchesFirst pending && byActivation pending && overtaken pending)) pendings

-- TriggerLimit.SharedByBearers over one gathered batch: the first entry stands
-- for every other whose ability, trigger event and bindings are the same,
-- whichever object bears it
-- (docs/decisions/whether-two-fioran-reformists-make-two-democracies.md). The
-- name goes unread: Projection gives a granted ability one naming its granter.
sharedOnce :: [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger]
sharedOnce =
  let occurrence pending = ((PendingTrigger.ability pending) {TriggeredAbility.name = Nothing}, PendingTrigger.firedBy pending, PendingTrigger.bindings pending)
      go seen pendings = case pendings of
        [] -> []
        pending : rest
          | TriggeredAbility.limit (PendingTrigger.ability pending) /= TriggerLimit.SharedByBearers -> pending : go seen rest
          | Foldable.elem (occurrence pending) seen -> go seen rest
          | otherwise -> pending : go (occurrence pending : seen) rest
   in go []

-- Whether triggering spends an ability's rider. CR 603.2h's is spent only as its
-- instruction is taken, so every occurrence in one batch triggers (CR 603.2c)
-- (data/scenarios/leonardo-the-balance-triggers-for-each-of-two-tokens-and-a-declined-one-leaves-the-other.json).
spentByTriggering :: TriggeredAbility.TriggeredAbility card ability -> Bool
spentByTriggering ability = case TriggeredAbility.limit ability of
  TriggerLimit.PerTurn (SpentOn.Triggering _) -> True
  TriggerLimit.PerTurn (SpentOn.TakingInstruction _) -> False
  TriggerLimit.OncePerGame -> True
  TriggerLimit.SharedByBearers -> False
  TriggerLimit.Unlimited -> False

-- How often one instance may spend its rider inside the rider's window. An
-- ability without a rider is never asked (limitedKey).
-- (data/scenarios/nadu-winged-wisdom-triggers-twice-each-turn-for-each-creature-you-control.json)
allowance :: TriggeredAbility.TriggeredAbility card ability -> Natural.Type.Natural
allowance ability = case TriggeredAbility.limit ability of
  TriggerLimit.PerTurn (SpentOn.Triggering times) -> times
  TriggerLimit.PerTurn (SpentOn.TakingInstruction _) -> 1
  TriggerLimit.OncePerGame -> 1
  TriggerLimit.SharedByBearers -> 1
  TriggerLimit.Unlimited -> 1

-- CR 612.1: a pending trigger's ability as printed where a text change rewrote
-- it, and Nothing for a sourceless one, which no text change reaches.
unrewrittenPending :: GameState.GameState -> PendingTrigger.PendingTrigger -> Maybe (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card))
unrewrittenPending gs pending = case PendingTrigger.source pending of
  TriggerSource.Sourceless -> Nothing
  TriggerSource.OfObject oid -> Projection.unrewrittenTriggeredAbility oid gs (PendingTrigger.ability pending)

-- CR 607.5: the acquisition a pending trigger's ability came with: Own for a
-- sourceless one, and for a delayed one, which is none of its source's (CR
-- 603.7a).
acquisitionOfPending :: GameState.GameState -> PendingTrigger.PendingTrigger -> Acquisition.Acquisition
acquisitionOfPending gs pending = case PendingTrigger.source pending of
  TriggerSource.OfObject oid | Maybe.isNothing (PendingTrigger.createdAt pending) -> Game.acquisitionFor (TriggeredAbility.name (PendingTrigger.ability pending)) oid gs
  _ -> Acquisition.Own

-- The key one pending trigger spends, or Nothing when its ability prints no
-- rider.
limitedKey :: GameState.GameState -> PendingTrigger.PendingTrigger -> Maybe InstructionLimit.LimitKey
limitedKey gs pending =
  let key = InstructionLimit.limitKey (PendingTrigger.source pending) (acquisitionOfPending gs pending) (PendingTrigger.controller pending) (Maybe.fromMaybe (PendingTrigger.ability pending) (unrewrittenPending gs pending))
   in case TriggeredAbility.limit (PendingTrigger.ability pending) of
        TriggerLimit.Unlimited -> Nothing
        TriggerLimit.PerTurn _ -> Just key
        TriggerLimit.OncePerGame -> Just key
        TriggerLimit.SharedByBearers -> Nothing

-- The record an event carries if it is one ability triggering (CR 603.3b).
abilityTriggeredOf :: GameEvent.GameEvent -> Maybe AbilityTriggered.AbilityTriggered
abilityTriggeredOf event = case event of
  GameEvent.AbilityTriggered record -> Just record
  GameEvent.SpellCast {} -> Nothing
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  GameEvent.TurnedFaceUp _ -> Nothing
  GameEvent.PermanentActed _ -> Nothing
  GameEvent.Transformed {} -> Nothing
  GameEvent.BecameDesignated {} -> Nothing
  GameEvent.Mentored {} -> Nothing
  GameEvent.Exploited {} -> Nothing
  GameEvent.BecameCrewed _ -> Nothing
  GameEvent.Convoked _ -> Nothing
  GameEvent.TappedForKeyword _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.PermanentSacrificed {} -> Nothing
  GameEvent.Moved {} -> Nothing
  GameEvent.DamageDealt _ -> Nothing
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  GameEvent.Revealed {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  GameEvent.SpellCountered _ -> Nothing
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  GameEvent.CountersPut {} -> Nothing
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  GameEvent.CountersRemoved {} -> Nothing
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  GameEvent.LeftTheGame _ -> Nothing
  GameEvent.ArrivedUnseen _ -> Nothing
  GameEvent.Milled {} -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  GameEvent.LandPlayed {} -> Nothing
  GameEvent.LostTheGame _ -> Nothing
  GameEvent.ManifestedDread {} -> Nothing
  GameEvent.Instructed {} -> Nothing
  GameEvent.CommittedCrime {} -> Nothing
  GameEvent.Expended {} -> Nothing
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
  GameEvent.BandDeclared _ -> Nothing
  GameEvent.BecameTapped _ -> Nothing
  GameEvent.TappedToPay _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  GameEvent.Resolving _ -> Nothing
  GameEvent.CardArrived _ -> Nothing
