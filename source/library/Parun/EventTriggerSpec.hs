{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Trigger over the events that are not zone changes: draws,
-- discards, counters placed and removed, life gained and lost, damage, casts,
-- and attack declarations. The machinery is Parun.TriggerSpec.
module Parun.EventTriggerSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Limit as Event
import qualified Parun.Engine.Event.Match as Match
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.History as History
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- The Food token Bartered Cow makes, by name, which is how the case below
-- reads the trigger's whole payload off the board.
foodTokenName :: CardName.CardName
foodTokenName = CardName.MkCardName (Text.pack "Food Token")

-- CR 702.29a: cycling IS discarding, so a cycling discard fires "when you
-- discard this card" too, and CR 702.29d once. The gameplay cases are
-- data/scenarios/event-trigger (cr-701-9a-whole-card-discarding-the-cow-creates-a-food-token.json
-- and its neighbours). This one stays in Haskell: no printing carries both this
-- condition and cycling (a Scryfall sweep for "you discard this card" returns
-- Bartered Cow, Edgar's Awakening and Titanbones, none of them a cycler), so the
-- two causes are driven through Event.discard, the one funnel every discard in
-- the engine shares, a unit call no scenario move reaches.
selfDiscardTriggerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
selfDiscardTriggerSpec s registry =
  let settle gs = S.runPure S.identityAnswer gs Engine.priorityLoop
   in Spec.describe s "SelfDiscardTrigger" $ do
        Spec.it s "CR 702.29a a cycling discard fires it too, and CR 702.29d once" $ do
          cow <- S.printingOf s registry "Bartered Cow"
          let (gs, cowId) = S.handOne cow (Setup.emptyGame S.bothPlayers)
              run cause = S.runPure S.identityAnswer gs (Event.discard Settle.none cause S.alice cowId)
              stackAfter g = length (TurnRegisters.stack (GameState.turn (S.runPure S.identityAnswer g Engine.settleForPriority)))
          Spec.assertEqWith s "an ordinary discard makes one Food" (S.countOnBattlefieldByName foodTokenName S.alice (settle (run DiscardCause.Ordinary))) 1
          Spec.assertEqWith s "a cycling discard makes one too" (S.countOnBattlefieldByName foodTokenName S.alice (settle (run DiscardCause.ToPayCyclingCost))) 1
          Spec.assertEqWith s "and the cycle placed ONE trigger, not two" (stackAfter (run DiscardCause.ToPayCyclingCost)) 1

-- The printed rider "This ability triggers only once each turn"
-- (Parun.Types.TriggerLimit), on top of CR 601.2i's cast trigger event.
-- No comprehensive rule states the clause; CR 702.179d is where the rulebook
-- prints it verbatim, and Parun.Engine.Event.Limit.withinTriggerLimit is what spends it.
--
-- Whispering Wizard, {3}{U} Creature -- Human Wizard 3/2: "Whenever you cast a
-- noncreature spell, create a 1/1 white Spirit creature token with flying. This
-- ability triggers only once each turn." Nothing of the card is omitted. It is
-- Young Pyromancer with the rider and a wider filter, which is the point:
-- the SAME three casts run past both creatures below, and the Pyromancer's three
-- Elementals are what prove the board really offers three trigger events rather
-- than one.
--
-- The three casts resolved one at a time are a scenario
-- (data/scenarios/event-trigger/three-noncreature-casts-trigger-whispering-wizard-once-and-pyromancer-three-times.json).
-- The case below stays in Haskell: it needs all three SpellCast events unscanned
-- when the triggers are placed, which a game reaches only if a single resolution
-- casts several spells, and no scenario move casts two spells without
-- priority between them.
--
-- THREE seats, so Vision Skeins' "each player" is not two readings at once, and
-- twelve library cards apiece so CR 104.3c decks nobody mid-case.
whisperingWizardSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
whisperingWizardSpec s registry =
  let spirit = CardName.MkCardName (Text.pack "Spirit Token")
      spiritsOf = S.countOnBattlefieldByName spirit
      elemental = CardName.MkCardName (Text.pack "Elemental Token")
      -- CR 603.3b's own record of an ability triggering, counted for one source.
      -- The Spirit count says what RESOLVED; this says what TRIGGERED, which is
      -- what the rider limits.
      firedBy oid gs =
        length
          ( do
              GameEvent.AbilityTriggered record <- S.eventsOf gs
              Monad.guard (AbilityTriggered.source record == TriggerSource.OfObject oid)
              pure ()
          )
      board island bearer n =
        let withLands = S.landsFor island S.alice 10 S.threePlayerGame
            addBearer (ids, g) _ = let (oid, g2) = S.addPermanent bearer S.alice g in (ids <> [oid], g2)
            (bearers, withBearers) = List.foldl' addBearer ([], withLands) [1 .. (n :: Int)]
            stock g pid = List.foldl' (\g2 _ -> snd (S.addLibraryCard island pid g2)) g [1 .. (12 :: Int)]
            stocked = List.foldl' stock withBearers [S.alice, S.bob, S.carol]
         in ( bearers,
              stocked
                { GameState.turn =
                    (GameState.turn stocked)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice
                      }
                }
            )
      -- The same three trigger events inside ONE gather: nobody receives priority
      -- between the casts, so all three SpellCast events are unscanned when
      -- Engine.placePendingTriggers finally runs and the batch holds three
      -- entries at once. Three INSTANTS, since CR 307.1 would not let a sorcery
      -- go on a stack that is not empty.
      threeAtOnce think skeins gs0 =
        let (t1, g1) = S.addHandCard think S.alice gs0
            (t2, g2) = S.addHandCard think S.alice g1
            (v, g3) = S.addHandCard skeins S.alice g2
            castAll = S.runPure S.identityAnswer g3 (S.cast S.alice t1 >> S.cast S.alice t2 >> S.cast S.alice v)
         in S.runPure S.identityAnswer castAll Engine.priorityLoop
   in Spec.describe s "TriggerLimit" $ do
        -- The other half of "more than once in a turn": three trigger events in
        -- ONE batch, where no event is in the log yet when the batch is filtered.
        -- The Pyromancer half is the same board one creature apart, and proves
        -- the batch really does hold three entries.
        Spec.it s "three casts in one batch trigger Whispering Wizard once" $ do
          island <- S.printingOf s registry "Island"
          wizard <- S.printingOf s registry "Whispering Wizard"
          pyromancer <- S.printingOf s registry "Young Pyromancer"
          think <- S.printingOf s registry "Think Twice"
          skeins <- S.printingOf s registry "Vision Skeins"
          let (bearers, gs) = board island wizard 1
              after = threeAtOnce think skeins gs
              (twins, twinBoard) = board island pyromancer 1
              twinAfter = threeAtOnce think skeins twinBoard
          Spec.assertEqWith s "all three spells resolved" (S.handSize S.alice after) 4
          Spec.assertEqWith s "the ability triggered exactly once" (fmap (\x -> firedBy x after) bearers) [1]
          Spec.assertEqWith s "so exactly one Spirit token" (spiritsOf S.alice after) 1
          Spec.assertEqWith s "the unlimited twin saw three events in that batch" (fmap (\x -> firedBy x twinAfter) twins) [3]
          Spec.assertEqWith s "and made three Elementals" (S.countOnBattlefieldByName elemental S.alice twinAfter) 3

-- The same CR 601.2i cast, read for WHICH cast of the turn it was --
-- SpellCast.ordinal. The cast-side twin of Erudite Wizard's draw ordinal
-- (data/scenarios/event-trigger), and the two conditions answer the same question
-- about different events.
--
-- Clarion Spirit, {1}{W} Creature -- Spirit 2/2: "Whenever you cast your second
-- spell each turn, create a 1/1 white Spirit creature token with flying."
-- Nothing of this card is omitted, and nothing of it is anything but the
-- ordinal -- so these cases cannot be passing on some other clause. Chosen over
-- Lavinia, Foil to Conspiracy, who prints the same ordinal beside a mana ability
-- and an activation rider naming a turn with no phase (Parun.ManaSpec's
-- laviniaTurnRiderSpec) -- two more clauses, neither bearing on the ordinal
-- either way.
--
-- The per-turn count across the handoff is a scenario
-- (data/scenarios/event-trigger/cr-601-2i-the-count-is-per-turn-the-handoff-clears-it-and-the-next-turn-fires-again.json);
-- the case below calls Match.castOrdinal on a spell no log holds, which no
-- scenario move reaches and no real board produces.
--
-- The spells cast are Boil, {3}{R} Instant "Destroy all Islands": it targets
-- nothing, so no answerer choice enters the fixture, and nobody here controls an
-- Island, so a resolution changes nothing an assertion reads. The Spirit token is
-- the only thing a cast can add to the battlefield.
clarionSpiritSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
clarionSpiritSpec s registry =
  let -- Four Mountains per Boil.
      board mountain clarion =
        let addLands pid n g = List.foldl' (\g2 _ -> snd (S.addPermanent mountain pid g2)) g [1 .. (n :: Int)]
            withLands = addLands S.bob 4 (addLands S.alice 16 S.threePlayerGame)
            (_, withClarion) = S.addPermanent clarion S.alice withLands
         in withClarion
              { GameState.turn =
                  (GameState.turn withClarion)
                    { TurnRegisters.phase = Phase.PrecombatMain,
                      TurnRegisters.activePlayer = S.alice,
                      TurnRegisters.priority = Just S.alice
                    }
              }
      castAndResolve caster oid gs = S.runPure S.identityAnswer (S.runPure S.identityAnswer gs (S.cast caster oid)) Engine.priorityLoop
      -- n copies of Boil in a hand, returned in the order they were added.
      handOf boil pid n gs =
        List.foldl'
          (\(oids, g) _ -> let (oid, g2) = S.addHandCard boil pid g in (oids <> [oid], g2))
          ([], gs)
          [1 .. (n :: Int)]
   in Spec.describe s "SpellCast, an ordinal" $ do
        -- A spell the log holds no cast of has no ordinal, as it has no storm
        -- count: Game.castsBefore answers Nothing for both readers. No real
        -- board reaches it (CR 601.2i logs the cast before CR 603.2 checks), so
        -- the never-cast Boil in hand stands in for it.
        Spec.it s "CR 601.2i a spell with no cast in the log has no place among the turn's casts" $ do
          mountain <- S.printingOf s registry "Mountain"
          clarion <- S.printingOf s registry "Clarion Spirit"
          boil <- S.printingOf s registry "Boil"
          case handOf boil S.alice 2 (board mountain clarion) of
            ([first, uncast], gs) -> do
              let afterFirst = castAndResolve S.alice first gs
                  logged = Maybe.mapMaybe (Game.castOf . LoggedEvent.event) (Foldable.toList (TurnRegisters.events (GameState.turn afterFirst)))
                  context = Filter.contextFor (Game.teams afterFirst) (Just S.alice) Nothing
                  ordinal oid = Match.castOrdinal context (Filter.Type.And []) Nothing S.alice oid afterFirst
              case logged of
                [cast] -> do
                  Spec.assertEqWith s "the uncast Boil has no ordinal" (ordinal uncast) Nothing
                  Spec.assertEqWith s "and no casts before it" (fmap length (Game.castsBefore uncast afterFirst)) Nothing
                  Spec.assertEqWith s "while the cast one is the first" (ordinal (SpellWasCast.spell cast)) (Just 1)
                other -> Spec.assertFailure s ("expected one logged cast, got " <> show (length other))
            _ -> Spec.assertFailure s "fixture should put two Boil in alice's hand"

-- CR 113.2c: two instances of one ability function independently, so each
-- spends its own "This ability triggers only once each turn"
-- (Parun.Engine.Event.Limit.withinTriggerLimit). Well Rested, {1}{G} Enchantment --
-- Aura: "Enchant creature / Enchanted creature has 'Whenever this creature
-- becomes untapped, put two +1/+1 counters on it, then you gain 2 life and draw
-- a card. This ability triggers only once each turn.'" Nothing omitted.
--
-- Two on one Goblin Piker grant it two value-identical instances. The untap
-- step fires both; a second untap that turn, through Event.untap, fires
-- neither.
wellRestedSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
wellRestedSpec s registry =
  Spec.describe s "Well Rested" $ do
    -- The two-instances-fire-once case is a scenario
    -- (data/scenarios/event-trigger/cr-113-2c-two-well-rested-on-one-creature-each-trigger-once-that-turn.json).
    -- The ordering prompt's entry equality is a unit call on Engine.entryOf, no
    -- scenario check kind compares two prompt entries, so it stays here.
    Spec.it s "CR 113.2c the ordering prompt shows two granted instances as one entry" $ do
      rested <- S.printingOf s registry "Well Rested"
      piker <- S.printingOf s registry "Goblin Piker"
      let (pikerId, g0) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
          (first, g1) = S.addPermanent rested S.alice g0
          (second, g2) = S.addPermanent rested S.alice g1
          stocked = S.attach second pikerId (S.attach first pikerId g2)
          -- Each grant is named for its Aura (Binding.acquiredFrom), but CR
          -- 603.3b's ordering prompt shows the two as written (Engine.entryOf),
          -- so its two entries are equal.
          granted = PC.triggeredAbilities (Projection.project pikerId stocked)
          entryFor ability = Engine.entryOf (PendingTrigger.MkPendingTrigger (TriggerSource.OfObject pikerId) S.alice ability Map.empty Nothing Nothing EventGroup.first 1 Map.empty Nothing)
      case granted of
        [one, other] -> do
          Spec.assertBool s (one /= other) "each grant is named for its own Aura"
          Spec.assertEqWith s "and the ordering prompt shows the two grants as one entry" (entryFor one) (entryFor other)
        _ -> Spec.assertFailure s "the Piker should bear the two granted abilities"
    -- The per-GAME rider on the same tally. Engine.reactions writes one
    -- Acrobatic Cheerleader triggering to the turn's log AND to
    -- History.triggeredThisGame; it is one triggering, so a second instance
    -- is still owed its own. A regression fence driving withinTriggerLimit
    -- directly: no card in data/cards/ grants a "triggers only once" ability,
    -- and the Cheerleader's event recurs once a turn, so no board gives a source
    -- its second instance between two such events in one turn.
    Spec.it s "CR 113.2c a per-game rider spent this turn is counted once" $ do
      cheerleader <- S.printingOf s registry "Acrobatic Cheerleader"
      case Face.triggeredAbilities (S.combinedFace cheerleader) of
        [] -> Spec.assertFailure s "Acrobatic Cheerleader should declare one triggered ability"
        ability : _ -> do
          let (oid, g0) = S.addPermanent cheerleader S.alice (Setup.emptyGame S.bothPlayers)
              record = AbilityTriggered.MkAbilityTriggered (TriggerSource.OfObject oid) S.alice ability Nothing Map.empty
              spent = Event.recordEvent (GameEvent.AbilityTriggered record) g0 {GameState.history = (GameState.history g0) {History.triggeredThisGame = Seq.singleton record}}
              pending n = PendingTrigger.MkPendingTrigger (TriggerSource.OfObject oid) S.alice ability Map.empty Nothing Nothing EventGroup.first n Map.empty Nothing
          Spec.assertEqWith s "the second of two instances still triggers" (length (Event.withinTriggerLimit spent [pending 2])) 1
          Spec.assertEqWith s "while a lone instance is spent" (length (Event.withinTriggerLimit spent [pending 1])) 0

-- CR 603.2h: "Do this only once each turn" is spent by taking the instruction,
-- and only for "its source's controller". Baron Strucker, HYDRA Overlord, {2}{B}
-- Legendary Creature -- Human Villain 2/2: "Villain spells you cast cost {1}
-- less to cast. / Whenever another Villain you control enters, you may have it
-- connive. Do this only once each turn." Driving withinTriggerLimit directly:
-- the two Baron scenarios in data/scenarios prove the gameplay, and no board
-- there changes Baron's control mid-turn.
baronStruckerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
baronStruckerSpec s registry =
  Spec.describe s "Baron Strucker, HYDRA Overlord" $ do
    Spec.it s "CR 603.2h a taken instruction is spent only for the player who took it" $ do
      baron <- S.printingOf s registry "Baron Strucker, HYDRA Overlord"
      case Face.triggeredAbilities (S.combinedFace baron) of
        [] -> Spec.assertFailure s "Baron Strucker should declare one triggered ability"
        ability : _ -> do
          let (oid, g0) = S.addPermanent baron S.alice (Setup.emptyGame S.bothPlayers)
              taken = Event.instructionTaken (AbilityTriggered.MkAbilityTriggered (TriggerSource.OfObject oid) S.alice ability Nothing Map.empty) g0
              pending who = PendingTrigger.MkPendingTrigger (TriggerSource.OfObject oid) who ability Map.empty Nothing Nothing EventGroup.first 1 Map.empty Nothing
          Spec.assertEqWith s "untaken, alice's instance triggers" (length (Event.withinTriggerLimit g0 [pending S.alice])) 1
          Spec.assertEqWith s "taken by alice, her next instance does not" (length (Event.withinTriggerLimit taken [pending S.alice])) 0
          Spec.assertEqWith s "while bob, controlling Baron now, has taken nothing" (length (Event.withinTriggerLimit taken [pending S.bob])) 1

-- CR 701.68d's blight as a TRIGGER EVENT, which nothing could watch: the whole
-- printed pool blights, and not one card triggers on a player doing it
-- (Scryfall oracle:blight, every "whenever" clause read, 2026-09-05). So the
-- watcher is made up -- Synthetic Blight Chronicler {1}{B} 1/3 Creature --
-- Human Cleric (data/cards/synthetic-blight-chronicler.json): "Whenever a
-- player blights, you draw a card and you lose 1 life." One trigger condition over one event,
-- and both effects are ones the engine already had, so the only new thing these
-- cases can be passing on is the condition and the event behind it.
--
-- The blighter is Sinister Gnarlbark, {2}{B} 0/4 Creature -- Treefolk Warlock
-- (data/cards/sinister-gnarlbark.json): "At the beginning of your end step,
-- draw a card and blight 1." (Name, cost, type line, P/T and oracle text
-- checked against Scryfall.) Its own draw is what tells rule 101.3's ignored
-- PART from an aborted instruction on the no-creature board below.
--
-- WHY A COUNTER TRIGGER CANNOT STAND IN, which is the whole of rule 701.68d's
-- last clause: the Solemnity case blights with every counter kept off the
-- board, so no GameEvent.CountersPut is written and the Chronicler fires all
-- the same.
blightChroniclerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
blightChroniclerSpec s registry =
  let placeTriggers gs = S.runPure S.identityAnswer gs Engine.settleForPriority
      resolveOne gs = S.runPure S.identityAnswer gs Stack.resolveTop
      minusCountersOn oid gs = fmap (Map.findWithDefault 0 CounterKind.MinusOneMinusOne . Object.counters) (Game.lookupObject oid gs)
   in Spec.describe s "Synthetic Blight Chronicler" $ do
        -- The card on its plainest board: alice's Gnarlbark blights her own
        -- Gnarlbark, and bob's Chronicler -- a seat away from the blight --
        -- draws and drains him for it.
        Spec.it s "CR 701.68d a blight triggers a watcher on another seat" $ do
          (gnarlbarkId, board) <- blightChroniclerBoard s registry False False
          let blighted = resolveOne board
              placed = placeTriggers blighted
              after = resolveOne placed
          Spec.assertEqWith s "bob loses 1 to his Chronicler" (S.lifeOf S.bob after) (Just 19)
          Spec.assertEqWith s "and draws the card beside it" (S.handSize S.bob after) 1
          Spec.assertEqWith s "the Gnarlbark took rule 701.68a's counter" (minusCountersOn gnarlbarkId blighted) (Just 1)
          Spec.assertEqWith s "one trigger reached the stack, and only one" (length (TurnRegisters.stack (GameState.turn placed))) 1
        -- Rule 701.68d's "regardless of what events actually occurred", one
        -- permanent apart from the case above: Solemnity, {2}{W} Enchantment
        -- (data/cards/solemnity.json), "If a counter would be put on an
        -- artifact, creature, enchantment, or land, it isn't." The blight puts
        -- nothing, so a condition reading GameEvent.CountersPut would see no
        -- event at all -- and the Chronicler still fires.
        Spec.it s "CR 701.68d Solemnity keeps every counter off and the Chronicler still triggers" $ do
          (gnarlbarkId, board) <- blightChroniclerBoard s registry True False
          let blighted = resolveOne board
              placed = placeTriggers blighted
              after = resolveOne placed
          Spec.assertEqWith s "bob loses 1 all the same" (S.lifeOf S.bob after) (Just 19)
          Spec.assertEqWith s "though no counter was put on the Gnarlbark" (minusCountersOn gnarlbarkId blighted) (Just 0)
          Spec.assertEqWith s "and alice's own draw still happened" (S.handSize S.alice blighted) 1
        -- Rule 701.68b's board, and the negative of the first case one
        -- permanent apart: the Gnarlbark dies to state-based actions with its
        -- own trigger already on the stack (CR 603.3b), so alice controls no
        -- creature, rule 701.68a's process never runs, and no blight happened
        -- to trigger on. The draw beside it still does, which is what tells CR
        -- 101.3's ignored part from an aborted instruction.
        Spec.it s "CR 701.68b a controller with no creature blights nothing, and nothing triggers" $ do
          (gnarlbarkId, board) <- blightChroniclerBoard s registry False False
          let dead = S.settleSba (S.markDamage gnarlbarkId 4 board)
              blighted = resolveOne dead
              placed = placeTriggers blighted
              after = resolveOne placed
          Spec.assertEqWith s "bob's life is untouched" (S.lifeOf S.bob after) (Just 20)
          Spec.assertEqWith s "and he drew nothing" (S.handSize S.bob after) 0
          Spec.assertBool s (not (S.onBattlefield gnarlbarkId blighted)) "the Gnarlbark left before its trigger resolved"
          Spec.assertEqWith s "alice drew all the same" (S.handSize S.alice blighted) 1
          Spec.assertEqWith s "and nothing reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 0
        -- CR 102.1's bare "a player", which PlayerRelation.AnyPlayer is and
        -- neither You nor Opponent is: a second Chronicler under ALICE, the
        -- blighting seat, fires beside bob's. An Opponent reading would leave
        -- her at 20 and a You reading would leave him there, so the one board
        -- separates all three.
        Spec.it s "CR 701.68d AnyPlayer reaches the blighting player's own seat too" $ do
          (_, board) <- blightChroniclerBoard s registry False True
          let blighted = resolveOne board
              placed = placeTriggers blighted
              after = resolveOne (resolveOne placed)
          Spec.assertEqWith s "alice loses 1 to her own Chronicler" (S.lifeOf S.alice after) (Just 19)
          Spec.assertEqWith s "and bob loses 1 to his" (S.lifeOf S.bob after) (Just 19)
          Spec.assertEqWith s "both triggers reached the stack" (length (TurnRegisters.stack (GameState.turn placed))) 2

-- Sinister Gnarlbark on alice's battlefield and a Synthetic Blight Chronicler
-- on bob's, with the libraries stocked past every draw these cases take (CR
-- 104.3c), alice's end step begun
-- and the Gnarlbark's trigger settled onto the stack (CR 603.3b). Returns the
-- Gnarlbark and that state.
--
-- Two flags, each adding ONE permanent, so every pair of boards below differs in
-- exactly one thing: Solemnity on bob's battlefield, and a second Chronicler on
-- alice's.
blightChroniclerBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  Bool ->
  Bool ->
  m (ObjectId.ObjectId, GameState.GameState)
blightChroniclerBoard s registry withSolemnity withOwnWatcher = do
  swamp <- S.printingOf s registry "Swamp"
  gnarlbark <- S.printingOf s registry "Sinister Gnarlbark"
  chronicler <- S.printingOf s registry "Synthetic Blight Chronicler"
  solemnity <- S.printingOf s registry "Solemnity"
  let (gnarlbarkId, g1) = S.addPermanent gnarlbark S.alice (Setup.emptyGame S.bothPlayers)
      (_, g2) = S.addPermanent chronicler S.bob g1
      g3 = if withSolemnity then snd (S.addPermanent solemnity S.bob g2) else g2
      g4 = if withOwnWatcher then snd (S.addPermanent chronicler S.alice g3) else g3
      g5 = List.foldl' (\g _ -> snd (S.addLibraryCard swamp S.alice g)) g4 [1 :: Int .. 3]
      g6 = List.foldl' (\g _ -> snd (S.addLibraryCard swamp S.bob g)) g5 [1 :: Int .. 3]
      endStep = Phase.Ending EndingStep.EndStep
      begun =
        Event.recordEvent
          (GameEvent.StepBegan (StepBegan.MkStepBegan endStep S.alice))
          ( g6
              { GameState.turn =
                  (GameState.turn g6)
                    { TurnRegisters.phase = endStep,
                      TurnRegisters.activePlayer = S.alice
                    }
              }
          )
  pure (gnarlbarkId, S.runPure S.identityAnswer begun Engine.settleForPriority)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Trigger" $ do
  selfDiscardTriggerSpec s registry
  whisperingWizardSpec s registry
  clarionSpiritSpec s registry
  wellRestedSpec s registry
  baronStruckerSpec s registry
  blightChroniclerSpec s registry
