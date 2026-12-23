{-# LANGUAGE Safe #-}

-- Gathering what has triggered, and the per-turn limits on how often an
-- ability triggers or resolves (CR 603.2h).
module Parun.Engine.Event.Limit where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.History as History
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- Everything that has triggered and is not yet on the stack, from all three
-- sources, plus the delayed store as it stands afterwards. One function, so
-- Parun.Engine.Engine never needs to know how many sources there are.
--
-- Takes the GROUPED events, because eventTriggers is the one gatherer whose
-- answer depends on which of them were simultaneous (CR 603.10a). The other two
-- take the events alone. `given` is a snapshot CR 603.8's scan may read of `gs`
-- (Trigger.stateTriggers).
gatherTriggers :: Maybe Snapshot.Snapshot -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> Game.Type.Game ([PendingTrigger.PendingTrigger], Seq.Seq DelayedTrigger.DelayedTrigger)
gatherTriggers given grouped gs = do
  -- Already CR 603.4-filtered: delayedPending has to run the check itself,
  -- since which entries survive in its second component depends on the
  -- answer. Running it over these again would be a redundant no-op, the
  -- GameState being the same one, so only the other two are filtered here.
  --
  -- In Game rather than pure because CR 603.7b's second sentence is a QUESTION
  -- for the entry's controller, and every prompt goes through Game.ask. The
  -- other two gatherers stay pure and are merged in here.
  (fromDelayed, surviving) <- Trigger.delayedPending grouped gs
  pure (Maybe.mapMaybe (Trigger.asTriggered gs) (Trigger.eventTriggers grouped gs) <> Trigger.stateTriggers given gs <> fromDelayed, surviving)

-- | CR 603.3b: the abilities a round of GameEvent.AbilityTriggered records fires,
-- for Parun.Engine.Engine.reactions to fold into the same batch.
--
-- `gatherTriggers`' event half alone. CR 603.8's state triggers are deliberately
-- not re-run: they were gathered once for this batch already and match no event
-- at all, so a second call would duplicate every one of them. The CR 603.7
-- delayed store is re-run by Engine.reactions itself, which writes it back.
reactionTriggers :: [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
reactionTriggers events gs = reactionTriggersGiven Nothing (Trigger.standingOf gs) events gs

-- `reactionTriggers` over Trigger.eventTriggersGiven's `scope` and `standing`.
reactionTriggersGiven :: Maybe (Set.Set ObjectId.ObjectId) -> Trigger.Standing -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
reactionTriggersGiven scope standing events gs = Maybe.mapMaybe (Trigger.asTriggered gs) (Trigger.eventTriggersGiven scope standing events gs)

-- CR 704.5v's "the source of an ability that has triggered": the objects an
-- ability has triggered from since the last scan, before any of it is placed.
-- Asked by Parun.Engine.Sba, whose CR 704.5 pass runs ahead of
-- Engine.placePendingTriggers.
--
-- gatherTriggers' sources that need no question: the event and state scans, and
-- the CR 603.12 reflexive entries (Invasion of Tarkir's "When you do"), each
-- under the CR 603.4 check and then withinTriggerLimit, since a spent "only once"
-- rider means the ability did not trigger. The rest of the CR 603.7 store is left
-- out, because whether such an entry triggers can turn on its controller's CR
-- 603.7b choice, which a state-based action cannot ask. No battle face in
-- MTGJSON's 2026-08-23 dump arms one: of the texts matching "next", "until",
-- "delayed" or "when you do", the two "when you do"s are reflexive and the rest
-- are durations or Invasion of Alara's "exile ... until".
--
-- Only the event scan is proved, by Parun.BattleSpec's "CR 704.5v whole card: a
-- Siege at defense 0 waits for its own enters ability". The rest are fences: no
-- Siege in data/cards/ has a state trigger, a reflexive ability, an intervening
-- "if" or a rider, and dropping the limit filter left the suite green
-- (2026-09-26).
triggeredSources :: GameState.GameState -> Set.Set ObjectId.ObjectId
triggeredSources gs =
  let reflexive = do
        entry <- Foldable.toList (StoredEffects.delayedTriggers (GameState.stored gs))
        Monad.guard (Trigger.isReflexive entry)
        Monad.guard (Trigger.delayedArmed gs entry)
        pure (Trigger.reflexiveFiring entry)
      pending = filter (Trigger.interveningHolds gs) (Trigger.eventTriggers (Record.unscannedGrouped gs) gs <> reflexive) <> Trigger.stateTriggers Nothing gs
   in Set.fromList
        ( do
            TriggerSource.OfObject oid <- fmap PendingTrigger.source (withinTriggerLimit gs pending)
            pure oid
        )

-- The printed riders "This ability triggers only once each turn" (or "twice")
-- and "This ability triggers only once" (Parun.Types.TriggerLimit), applied to one gathered
-- batch: drop every entry whose ability carries a rider and has already triggered
-- inside that rider's window its `allowance` for each instance its source bears.
-- The per-TURN window needs no stored flag -- the record is CR 603.3b's own log, and
-- TurnRegisters.events is cleared at the turn handoff, which makes "in the log" mean
-- "this turn". The per-GAME window reads History.triggeredThisGame, which
-- survives that handoff and which Engine.reactions writes. The log records a
-- per-game trigger too, so each window is tallied from its own store alone and
-- a per-game trigger is counted once. CR 702.179d's
-- inherent twin is limited here like any other, the log recording a sourceless
-- trigger too. Keyed on the SOURCE and the ABILITY, so two permanents with the
-- same printed ability spend separate limits (CR 113.7), one that leaves and
-- returns re-arms (CR 400.7), and two DISTINCT abilities of one source spend
-- separate limits; a change of CONTROL spends nothing. Spent on TRIGGERING,
-- except CR 603.2h's rider, which TurnRegisters.instructionsTakenThisTurn spends as
-- its instruction is taken (instructionTaken).
--
-- COUNTED against PendingTrigger.copies, as stateTriggers counts CR 603.8's
-- suppression: CR 113.2c makes two value-identical instances on one source two
-- abilities, each with its own allowance. Two granters' grants are unequal
-- (Binding.acquiredFrom), so the count is reached only by instances one printing
-- or one granter repeats; Parun.EventTriggerSpec's per-game rider case drives
-- it directly, and data/scenarios/event-trigger/cr-113-2c-two-well-rested-on-one-creature-each-trigger-once-that-turn.json
-- proves the two granters' grants.
withinTriggerLimit :: GameState.GameState -> [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger]
withinTriggerLimit gs =
  let perTurn record = case TriggeredAbility.limit (AbilityTriggered.ability record) of
        TriggerLimit.PerTurn (SpentOn.Triggering _) -> True
        TriggerLimit.PerTurn (SpentOn.TakingInstruction _) -> False
        TriggerLimit.Unlimited -> False
        TriggerLimit.OncePerGame -> False
      tally :: [LimitKey] -> Map.Map LimitKey Natural.Type.Natural
      tally = Foldable.foldl' (\m key -> Map.insertWith (+) key 1 m) Map.empty
      go spent pendings = case pendings of
        [] -> []
        pending : rest -> case limitedKey gs pending of
          Nothing -> pending : go spent rest
          Just key
            | Map.findWithDefault 0 key spent >= PendingTrigger.copies pending * allowance (PendingTrigger.ability pending) -> go spent rest
            | otherwise -> pending : go (Map.insertWith (+) key 1 spent) rest
   in go
        ( tally
            ( fmap spentKey (filter perTurn (Maybe.mapMaybe (abilityTriggeredOf . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs))))
                <> fmap spentKey (Foldable.toList (History.triggeredThisGame (GameState.history gs)))
                <> fmap spentKey (Foldable.toList (Turn.tallyThisTurn TurnRegisters.instructionsTakenThisTurn gs))
            )
        )

-- How often one instance may spend its rider inside the rider's window. An
-- ability without a rider is never asked (limitedKey). "Twice" is proved by
-- data/scenarios/nadu-winged-wisdom-triggers-twice-each-turn-for-each-creature-you-control.json.
allowance :: TriggeredAbility.TriggeredAbility card ability -> Natural.Type.Natural
allowance ability = case TriggeredAbility.limit ability of
  TriggerLimit.PerTurn (SpentOn.Triggering times) -> times
  TriggerLimit.PerTurn (SpentOn.TakingInstruction _) -> 1
  TriggerLimit.OncePerGame -> 1
  TriggerLimit.Unlimited -> 1

-- What ONE INSTANCE of a triggered ability is, for the rider's purposes: what it
-- hangs on and which ability it is -- the discriminator Parun.Types.TriggerEntry
-- carries, and its haddock argues for the ability VALUE over an ordinal -- plus
-- the controller for a SOURCELESS ability or CR 603.2h's rider. Rule 726.2 and rule
-- 702.179d give each player their own instance of one inherent ability with no
-- object to tell them apart, where an object-borne ability is CR 113.7's one
-- instance whoever controls it.
--
-- The controller component is proved by data/scenarios/team's "CR 702.179d
-- each active teammate's speed rises once": under the shared team turns option two
-- active players each spend their own instance of rule 702.179d's ability.
-- CR 603.2h's by data/scenarios/baron-strucker-hydra-overlord-spends-a-taken-instruction-only-for-the-controller-who-took-it.json.
--
-- A grant is told apart by its name, drawn from its granter
-- (Binding.acquiredFrom), so a new granter's grant is unspent; the Well Rested
-- and Tyvar the Bellicose files in data/scenarios prove it. The ability is the
-- one printed, before any text change (CR 612.1), as
-- Projection.printedActivatedAbility keys an activation's rider; data/scenarios'
-- elvish-warmaster-* text-change pair proves it, spent before the change and
-- under one, and baron-strucker-s-instruction-taken-under-one-text-change-stays-spent-under-another
-- CR 603.2h's.
type LimitKey = (TriggerSource.TriggerSource, Maybe PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card))

limitKey :: TriggerSource.TriggerSource -> PlayerId.PlayerId -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> LimitKey
limitKey src ctrl ability =
  ( src,
    case src of
      TriggerSource.Sourceless -> Just ctrl
      TriggerSource.OfObject _ -> case TriggeredAbility.limit ability of
        -- CR 603.2h: what "its source's controller" has taken, so a new
        -- controller's instance is unspent.
        TriggerLimit.PerTurn (SpentOn.TakingInstruction _) -> Just ctrl
        TriggerLimit.PerTurn (SpentOn.Triggering _) -> Nothing
        TriggerLimit.Unlimited -> Nothing
        TriggerLimit.OncePerGame -> Nothing,
    ability
  )

-- The key a record of an ability having triggered, or of its instruction having
-- been taken, spent.
spentKey :: AbilityTriggered.AbilityTriggered -> LimitKey
spentKey record = limitKey (AbilityTriggered.source record) (AbilityTriggered.controller record) (Maybe.fromMaybe (AbilityTriggered.ability record) (AbilityTriggered.printed record))

-- CR 612.1: a pending trigger's ability as printed where a text change rewrote
-- it (AbilityTriggered.printed), and Nothing for a sourceless one, which no text
-- change reaches.
unrewrittenPending :: GameState.GameState -> PendingTrigger.PendingTrigger -> Maybe (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card))
unrewrittenPending gs pending = case PendingTrigger.source pending of
  TriggerSource.Sourceless -> Nothing
  TriggerSource.OfObject oid -> Projection.unrewrittenTriggeredAbility oid gs (PendingTrigger.ability pending)

-- The key one pending trigger spends, or Nothing when its ability prints no
-- rider.
limitedKey :: GameState.GameState -> PendingTrigger.PendingTrigger -> Maybe LimitKey
limitedKey gs pending =
  let key = limitKey (PendingTrigger.source pending) (PendingTrigger.controller pending) (Maybe.fromMaybe (PendingTrigger.ability pending) (unrewrittenPending gs pending))
   in case TriggeredAbility.limit (PendingTrigger.ability pending) of
        TriggerLimit.Unlimited -> Nothing
        TriggerLimit.PerTurn _ -> Just key
        TriggerLimit.OncePerGame -> Just key

-- CR 603.2h: the clause a resolving triggered ability's "Do this only once each
-- turn" qualifies and the record taking it spends, keyed as limitedKey keys a
-- pending trigger, or Nothing when its ability prints no such rider.
-- `controller` is the ability's (CR 603.3a). Only an object-borne ability
-- reaches the stack as a Parun.Types.TriggeredAbilitySource, so the source is
-- always an object.
instructionRecord :: PlayerId.PlayerId -> TriggeredAbilitySource.TriggeredAbilitySource -> Maybe (ClauseIndex.ClauseIndex, AbilityTriggered.AbilityTriggered)
instructionRecord controller src =
  let ability = TriggeredAbilitySource.ability src
   in case TriggeredAbility.limit ability of
        TriggerLimit.PerTurn (SpentOn.TakingInstruction instruction) ->
          Just
            ( instruction,
              AbilityTriggered.MkAbilityTriggered
                { AbilityTriggered.source = TriggerSource.OfObject (TriggeredAbilitySource.source src),
                  AbilityTriggered.controller = controller,
                  AbilityTriggered.ability = ability,
                  AbilityTriggered.stackObject = Nothing,
                  AbilityTriggered.causers = Map.empty,
                  AbilityTriggered.printed = TriggeredAbilitySource.printed src
                }
            )
        TriggerLimit.PerTurn (SpentOn.Triggering _) -> Nothing
        TriggerLimit.Unlimited -> Nothing
        TriggerLimit.OncePerGame -> Nothing

-- CR 603.2h: has this instruction been taken this turn? An instance that
-- triggered before it was taken does nothing as it resolves (Nykthos Paragon's
-- ruling of 2021-06-18), so the resolution asks this as well as
-- withinTriggerLimit.
instructionSpent :: GameState.GameState -> AbilityTriggered.AbilityTriggered -> Bool
instructionSpent gs record =
  Foldable.any ((== spentKey record) . spentKey) (Turn.tallyThisTurn TurnRegisters.instructionsTakenThisTurn gs)

-- CR 603.2h: spend the instruction's turn.
instructionTaken :: AbilityTriggered.AbilityTriggered -> GameState.GameState -> GameState.GameState
instructionTaken record gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.instructionsTakenThisTurn = TurnRegisters.instructionsTakenThisTurn (GameState.turn gs) |> record
          }
    }

-- `triggeredEvent` read back: the record an event carries if it is one ability
-- triggering (CR 603.3b), and nothing otherwise.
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
  GameEvent.Saddled _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.Crewed _ -> Nothing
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
  GameEvent.VotesRevealed {} -> Nothing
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
  GameEvent.FacedDilemma {} -> Nothing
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
  GameEvent.CardArrived _ -> Nothing
