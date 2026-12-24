{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Trigger over triggers on life changing (CR 119, CR 603.7, CR
-- 702.15e): gaining and losing life, the amount bound, lifelink's gain events,
-- and the delayed triggers that read them. Split out of Parun.EventTriggerSpec,
-- which keeps the machinery.
module Parun.LifeTriggerSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Binding as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Extra.Int as Int
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 119.9: "If a player gains 0 life, no life gain event has occurred, and
-- these abilities won't trigger." The gameplay cases of the lifelink gain
-- (Ajani's Pridemate, Sphinx of the Revelation, Sanguine Bond) are scenarios in
-- data/scenarios/life-trigger; this case stays in Haskell because no scenario
-- can hand the engine a 0-damage event.
lifeGainTriggerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
lifeGainTriggerSpec s registry =
  Spec.describe s "LifeChanges Gained" $ do
    -- CR 119.9's last sentence: "if a player gains 0 life, no life gain event
    -- has occurred".
    --
    -- Hand-built, and honestly so: no card in the pool can hand applyDamage a
    -- 0-amount event, CR 510.1a dropping a creature that assigns 0 or less and
    -- Resolve's DealDamage arm guarding its own quantity. What this pins is
    -- therefore applyDamage's own contract -- the door a future producer would
    -- come through -- rather than a board a player could sit at.
    --
    -- Asserted on the LOG rather than through a counter, because the claim is
    -- about the RECORD: a counter assertion would also pass for an engine that
    -- recorded the zero and then declined to match it, which is not what the
    -- rule says. The 2-damage half is the paired control, so an empty answer
    -- cannot pass for the wrong reason.
    Spec.it s "CR 119.9 a 0-damage lifelink event records no life gain at all" $ do
      childOfNight <- S.printingOf s registry "Child of Night"
      let (oid, gs0) = S.addPermanent childOfNight S.alice (Setup.emptyGame S.bothPlayers)
          evOf n = DamageEvent.MkDamageEvent oid (Recipient.ToPlayer S.bob) n 0 False False False 0 (Just S.alice) Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Combat False
          gainsIn gs =
            Maybe.mapMaybe
              ( \event -> case event of
                  GameEvent.LifeGained (LifeChange.MkLifeChange p _ _ _ _) -> Just p
                  _ -> Nothing
              )
              (S.eventsOf gs)
          after n = S.runPure S.identityAnswer gs0 (Damage.applyDamage Settle.none [evOf n])
      Spec.assertEqWith s "two damage records the gain" (gainsIn (after 2)) [S.alice]
      Spec.assertEqWith s "zero damage records nothing" (gainsIn (after 0)) []

-- CR 119.9 read for its NUMBER, in isolation: the gameplay proofs are the
-- Sanguine Bond scenarios in data/scenarios/life-trigger (a 6 from Renewed Faith
-- and a 2 from Radiant Fountain).
lifeGainAmountSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
lifeGainAmountSpec s =
  Spec.describe s "CR 119.9 that much life" $ do
    -- eventBindings in isolation, so the binding is pinned to the RULE rather
    -- than to one card's payload -- becameSlotSpec's shape. The 7 is neither
    -- life total nor any other number in reach, so an arm binding anything but
    -- the event's own amount fails here.
    --
    -- BOB's gain read under the You relation, which is what pins the gainer to
    -- the EVENT rather than to the relation: the arm binds whichever player the
    -- event names, and an arm that reached for the ability's controller instead
    -- would answer alice here.
    Spec.it s "CR 603.2 eventBindings binds the amount the event carries, and the player who gained it" $
      Spec.assertEqWith
        s
        "thatMuch is the gain and thatPlayer is the gainer"
        (Event.eventBindings (Setup.emptyGame S.bothPlayers) Nothing Map.empty (ObjectId.MkObjectId 0) S.bob (TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Gained PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing Nothing)) (GameEvent.LifeGained (LifeChange.MkLifeChange S.bob 7 True Nothing Nothing)))
        (Binding.setTriggerPlayer S.bob (Map.singleton Binding.eventAmount (Binding.toAmount 7)))

-- CR 101.4: two delayed entries with DIFFERENT controllers matched by one batch
-- are choices made at the same time, so the active player makes theirs first and
-- the nonactive players follow in turn order. CR 101.4b is what makes the order
-- load-bearing rather than cosmetic, the later chooser knowing what the earlier
-- one named, and CR 603.7d fixes each entry's chooser as the player who
-- controlled the spell that created it.
--
-- The two entries are two copies of Synthetic Singular Cure, one cast by each of
-- two seats; no second card is needed. StoredEffects.delayedTriggers appends in
-- RESOLUTION order and the stack is last-in-first-out (CR 405.2 / 608.1), so the seat who
-- casts LAST arms FIRST -- which is how arming order and APNAP order come apart
-- on a two-seat board at all. The proving pair is in data/scenarios/life-trigger
-- (cr-101-4-the-active-player-is-asked-first-even-though-the-other-seat-armed-first.json
-- and cr-101-4-arming-the-other-way-round-changes-nothing.json); the vacuity guard
-- stays here.
--
-- The batch is Centaur Peacemaker entering, "each player
-- gains 4 life", one EventGroup across the seats (CR 608.2f), so each entry's
-- per-occurrence condition matches three times and each controller is asked.
--
-- The answerer has to be able to SEE the order or nothing here is observable: a
-- pure Prompt r -> r answers two structurally alike prompts alike whatever the
-- engine did, and both orders then drain the same seats. `laterKnows` is CR
-- 101.4b turned into an answer -- the seat asked FIRST names its own gain, and
-- the seat asked SECOND names carol's, carol controlling no entry of her own --
-- so which seat drains itself is exactly the ordering question.
apnapDelayedSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
apnapDelayedSpec s registry =
  let -- Which candidate is the named seat's own gain. FILTERED rather than
      -- guessed: the answer indexes the offered list, so it is built from the
      -- candidates the engine handed over.
      indexOf pid candidates =
        let gained event = case event of
              GameEvent.LifeGained lc -> LifeChange.player lc == pid
              _ -> False
         in maybe 0 Int.toNaturalSaturating (List.findIndex gained (NonEmpty.toList candidates))
      -- The state is the sequence of controllers asked, which is both what the
      -- later answer depends on and what `asked` below reads.
      laterKnows :: Prompt.Prompt r -> State.State [PlayerId.PlayerId] r
      laterKnows p = case p of
        Prompt.ChooseDelayedTriggerEvent _ controller _ candidates -> do
          earlier <- State.get
          State.put (earlier <> [controller])
          pure (indexOf (if Foldable.null earlier then controller else S.carol) candidates)
        _ -> pure (S.identityAnswer p)
      -- One run, read twice, so the controllers asked and the life totals cannot
      -- come from different games.
      played gs = State.runState (Engine.runGame laterKnows gs (Engine.settleForPriority >> Engine.priorityLoop)) []
      asked gs = snd (played gs)
      after gs = snd (fst (played gs))
   in Spec.describe s "CR 101.4 simultaneous delayed triggers" $ do
        -- The vacuity guard: the same Peacemaker with NO entry armed asks nobody
        -- anything and leaves all three seats holding their 4 (CR 119.3). Without
        -- it an empty question list in the proving scenarios would read as a passing
        -- order.
        Spec.it s "CR 119.3 with no entry armed, nobody is asked and each seat keeps its 4" $ do
          peacemaker <- S.printingOf s registry "Centaur Peacemaker"
          let (peacemakerId, placed) = S.addPermanent peacemaker S.alice S.threePlayerGame
              moved = ZoneChange.MkZoneChange peacemakerId peacemakerId Zone.Stack Zone.Battlefield
              gs = S.withEvents [GameEvent.Moved (Moved.moved moved (Projection.project peacemakerId placed))] placed
          Spec.assertEqWith s "no question is raised" (asked gs) []
          Spec.assertEqWith s "alice is at 24" (S.lifeOf S.alice (after gs)) (Just 24)
          Spec.assertEqWith s "bob is at 24" (S.lifeOf S.bob (after gs)) (Just 24)
          Spec.assertEqWith s "carol is at 24" (S.lifeOf S.carol (after gs)) (Just 24)

-- CR 603.2c's FIRST sentence on the LIFE side, and the CR 608.2f bracket that
-- makes it reachable: "each player gains 4 life" is ONE action taken on several
-- players, processed simultaneously, so every seat's gain shares one
-- Parun.Types.EventGroup and an ability watching "one or more players gain life"
-- finds one trigger event where the per-seat conditions above find one each.
--
-- Only a batch condition can tell the two apart: every other reader of a life
-- gain answers per occurrence, which is why the grouping went unobserved for as
-- long as it did.
--
--   * Synthetic Communal Vigil {1}{W} Enchantment
--     (data/cards/synthetic-communal-vigil.json): "Whenever one or more players
--     gain life, draw a card."
--
-- WHY A SYNTHETIC. Scryfall o:/one or more [^.]*gain(s)? life/, 2026-08-26,
-- matches one printing: Path of Bravery, whose "one or more" counts ATTACKING
-- CREATURES and whose life gain is the ability's effect rather than its trigger
-- event. So no printing reads a life gain in the batch scope, and a printing
-- that did -- "whenever one or more players gain life" -- would refute this.
-- Nothing in the CR forbids one: CR 603.2c's first sentence is written for
-- exactly this shape, and a OneOrMore Leaves is the same wording one event family
-- over.
--
-- The batch comes from Centaur Peacemaker, {1}{G}{W} Creature -- Centaur Cleric
-- 3/3, "When this creature enters, each player gains 4 life." Every seat's LIFE
-- TOTAL is the same under either reading, which is why what the cases read is
-- how many CARDS the Vigil drew: one for the batch, where a seat-at-a-time
-- reading draws one per seat.
communalVigilSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
communalVigilSpec s registry =
  let -- The distinct EventGroups the log's life gains carry, and how many gains
      -- there were. The precondition every case below rests on, asserted rather
      -- than assumed: were the seats' gains not one group, "once for the table"
      -- would be proving nothing about CR 608.2f.
      gainsIn gs =
        Maybe.mapMaybe
          ( \logged -> case LoggedEvent.event logged of
              GameEvent.LifeGained _ -> Just (LoggedEvent.group logged)
              _ -> Nothing
          )
          (Foldable.toList (TurnRegisters.events (GameState.turn gs)))
      -- Settle and resolve until the stack is empty: the Peacemaker's entry
      -- trigger gains the life, and the Vigil's own trigger only reaches the
      -- stack at the CR 117.5 scan after it. Resolving the top alone would leave
      -- the card undrawn.
      resolveEverything gs =
        let settled = S.runPure S.identityAnswer gs Engine.settleForPriority
         in if Foldable.null (TurnRegisters.stack (GameState.turn settled))
              then settled
              else resolveEverything (S.runPure S.identityAnswer settled Stack.resolveTop)
      -- alice's Vigil already on the battlefield and `gainer` entering with its
      -- CR 603.6a trigger settled onto the stack. Six Plains in her library, so
      -- the Vigil can draw four times over without CR 104.3c deciding a case for
      -- it: a board that could not answer a per-seat reading's four cards would
      -- pass the batch assertion for the wrong reason.
      vigilBoard gainer base = do
        plains <- S.printingOf s registry "Plains"
        vigil <- S.printingOf s registry "Synthetic Communal Vigil"
        entering <- S.printingOf s registry gainer
        let stocked = Foldable.foldr (\_ g -> snd (S.addLibraryCard plains S.alice g)) base [1 .. 6 :: Int]
            withVigil = snd (S.addPermanent vigil S.alice stocked)
            (_, entered) = S.entersWithTrigger entering S.alice withVigil
        pure (snd (Engine.runGamePure S.identityAnswer entered Engine.settleForPriority))
   in Spec.describe s "CR 603.2c Synthetic Communal Vigil" $ do
        -- The proving case. Three seats gain 4 apiece out of one resolution, and
        -- alice draws ONE card -- 3 is the seat-at-a-time reading and 0 is
        -- silence.
        Spec.it s "CR 608.2f three seats gaining at once are one event, so the Vigil draws one card" $ do
          board <- vigilBoard "Centaur Peacemaker" S.threePlayerGame
          let after = resolveEverything board
          Spec.assertEqWith s "alice drew one card for the whole batch" (S.handSize S.alice after) 1
          Spec.assertEqWith s "alice held nothing before" (S.handSize S.alice board) 0
          Spec.assertEqWith s "all three seats really gained their 4" (fmap (\pid -> S.lifeOf pid after) [S.alice, S.bob, S.carol]) [Just 24, Just 24, Just 24]
          Spec.assertEqWith s "and the three gains were one event group" (Set.size (Set.fromList (gainsIn after))) 1
          Spec.assertEqWith s "three gains, not one" (Foldable.length (gainsIn after)) 3
        -- The other half of the pair, differing in exactly one thing -- how many
        -- gains the batch holds. FOUR seats and still one card, where a
        -- per-occurrence reading now draws four.
        Spec.it s "CR 603.2c a fourth seat in the batch is not a fourth trigger" $ do
          board <- vigilBoard "Centaur Peacemaker" S.fourPlayerGame
          let after = resolveEverything board
          Spec.assertEqWith s "alice still drew exactly one" (S.handSize S.alice after) 1
          Spec.assertEqWith s "dave gained his 4 too" (S.lifeOf S.dave after) (Just 24)
          Spec.assertEqWith s "four gains in one event group" (Foldable.length (gainsIn after), Set.size (Set.fromList (gainsIn after))) (4, 1)
        -- The plumbing control: ONE gain, from Radiant Fountain's "you gain 2
        -- life", draws one card too -- the reading both implementations share.
        -- Without it a Vigil that fired on nothing at all would read as a passing
        -- 1 above.
        Spec.it s "CR 119.3 a lone gain draws one card as well" $ do
          board <- vigilBoard "Radiant Fountain" S.threePlayerGame
          let after = resolveEverything board
          Spec.assertEqWith s "alice drew her card" (S.handSize S.alice after) 1
          Spec.assertEqWith s "and she is the only seat that gained" (fmap (\pid -> S.lifeOf pid after) [S.alice, S.bob, S.carol]) [Just 22, Just 20, Just 20]
          Spec.assertEqWith s "one gain, one group" (Foldable.length (gainsIn after), Set.size (Set.fromList (gainsIn after))) (1, 1)

-- CR 603.2c's FIRST sentence on the CR 603.7 DELAYED path, which the two groups
-- above cannot reach between them: Synthetic Communal Vigil proves the batch
-- reading for an object's own triggered ability, and False Cure proves the
-- per-occurrence reading for a delayed entry. Neither asks what a delayed entry
-- whose condition is BATCH-scoped does with a batch, and the answer used to be
-- "fire once per member" -- Event.eventTriggers consulted Event.batchScoped and
-- Event.delayedPending did not; see #2384.
--
--   * Forth Eorlingas! {X}{R}{W} Sorcery (data/cards/forth-eorlingas.json):
--     "Create X 2/2 red Human Knight creature tokens with trample and haste.
--     Whenever one or more creatures you control deal combat damage to one or
--     more players this turn, you become the monarch." Name, cost, type line
--     and Oracle text checked against Scryfall 2026-09-02.
--
-- It replaced Synthetic Communal Reckoning ("until end of turn, whenever one or
-- more players gain life, you lose 3 life") once batched combat damage was a
-- TriggerCondition; see #2940. CR 603.7b's second sentence turns on an entry
-- having NO stated duration, which "this turn" is not; Dunbarrow Revivalist's
-- boon is that durationless batch entry, in
-- data/scenarios/card-trigger/cr-603-7b-two-goblins-entering-at-once-spend-the-boon-once.json.
--
-- The board: alice casts it for X in her precombat main, and the hasty Knights
-- attack bob and connect in one combat damage step -- one Parun.Types.EventGroup,
-- Parun.Engine.Damage.dealWave bracketing the step (CR 510.2), which the group
-- count pins as the precondition. The monarch is a designation a player has or
-- lacks (CR 726.1), so crowning alice twice looks exactly like crowning her
-- once -- Monarch.crown records nothing for a player already crowned -- and the
-- COUNT of firings is read off the stack as the step's turn-based action
-- settles, the reading Megrim's group takes above: one trigger for the batch,
-- where a per-member gatherer stacks two.
--
-- "Creatures you control": on alice's own turn no creature she does not control
-- can deal combat damage to a player, so the HeldBy Controller half of the filter is
-- written as printed and unexercised here.
forthEorlingasSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
forthEorlingasSpec s registry =
  let resolveAll gs = snd (Engine.runGamePure S.identityAnswer gs Engine.priorityLoop)
      combatDamage = Phase.Combat CombatStep.CombatDamage
      declareAttackers = Phase.Combat CombatStep.DeclareAttackers
      -- CR 601.2b's X, and nothing else pinned: the answer is what makes X
      -- tokens rather than none.
      choosingX :: Natural.Natural -> Prompt.Prompt r -> r
      choosingX x p = case p of
        Prompt.ChooseX {} -> XDecision.Announces x
        _ -> S.identityAnswer p
      knights gs = filter (\oid -> Set.member Subtype.Knight (Projection.subtypesOf oid gs)) (Set.toList (GameState.battlefield gs))
      -- The distinct EventGroups the log's combat damage carries.
      combatDamageGroups gs =
        Set.toList
          ( Set.fromList
              ( Maybe.mapMaybe
                  ( \logged -> case LoggedEvent.event logged of
                      GameEvent.DamageDealt ev | DamageEvent.kind ev == DamageKind.Combat -> Just (LoggedEvent.group logged)
                      _ -> Nothing
                  )
                  (Foldable.toList (TurnRegisters.events (GameState.turn gs)))
              )
          )
      -- Run whole steps until `done` holds of the board, bounded so a bug cannot
      -- loop forever.
      runUntil step done gs0 =
        let go n g =
              if n <= (0 :: Int) || done g || Maybe.isJust (GameState.result g)
                then g
                else go (n - 1) (step g)
         in go 40 gs0
      -- alice, in her precombat main with the four lands {2}{R}{W} needs at X=2,
      -- casts the spell for `x` and resolves it, both libraries stocked.
      armed = armedAmong S.bothPlayers
      armedAmong players x = do
        mountain <- S.printingOf s registry "Mountain"
        plains <- S.printingOf s registry "Plains"
        spell <- S.printingOf s registry "Forth Eorlingas!"
        let lands = S.landsFor plains S.alice 2 (S.landsFor mountain S.alice 2 (Setup.emptyGame players))
            stocked = Foldable.foldl' (\g pid -> snd (S.addLibraryCard plains pid g)) lands (Foldable.concat (replicate 4 (NonEmpty.toList players)))
            (spellId, withSpell) = S.addHandCard spell S.alice stocked
            gs =
              withSpell
                { GameState.turn =
                    (GameState.turn withSpell)
                      { TurnRegisters.phase = Phase.PrecombatMain,
                        TurnRegisters.activePlayer = S.alice,
                        TurnRegisters.priority = Just S.alice,
                        TurnRegisters.remaining = Seq.drop 1 (Seq.dropWhileL (/= Phase.PrecombatMain) (TurnRegisters.remaining (GameState.turn withSpell)))
                      }
                }
        pure (resolveAll (snd (Engine.runGamePure (choosingX x) gs (S.cast S.alice spellId))))
      -- From a board sitting at some turn's declare attackers step: the Knights
      -- attack bob, the damage step's turn-based action deals their damage, and
      -- the settle that follows puts whatever triggered onto the stack. Read
      -- there for the count, then resolved for the crown -- one run, read twice.
      connecting = connectingWith S.aggressiveAnswer
      connectingWith :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> (GameState.GameState, GameState.GameState)
      connectingWith answer gs =
        let atDamage = S.runToStep combatDamage answer gs
            placed = S.runPure answer atDamage (Engine.runTurnBasedActions combatDamage >> Engine.settleForPriority)
         in (placed, resolveAll placed)
   in Spec.describe s "CR 603.2c Forth Eorlingas!" $ do
        -- "To ONE OR MORE PLAYERS": three seats, and the Knights split between
        -- bob and carol, so the step damages two players and is still one
        -- trigger event -- where "to a player" (Feline Sovereign) is one per
        -- damaged player. Each Knight's CR 508.1b announcement is pinned by its
        -- position among the offered attackers.
        Spec.it s "CR 603.2c two Knights connecting with two players in one step are still one trigger event" $ do
          gs <- armedAmong S.threePlayers 2
          let ready = runUntil (\g -> S.runPure S.identityAnswer g Engine.runStep) ((== declareAttackers) . (TurnRegisters.phase . GameState.turn)) gs
          case knights ready of
            [first, _] -> do
              let split :: Prompt.Prompt r -> r
                  split p = case p of
                    Prompt.ChooseAttackTarget _ _ attacker options ->
                      let who = if attacker == first then S.bob else S.carol
                       in Maybe.fromMaybe (NonEmpty.head options) (Foldable.find (== AttackTarget.OfPlayer who) (NonEmpty.toList options))
                    _ -> S.aggressiveAnswer p
                  (placed, after) = connectingWith split ready
              Spec.assertEqWith s "one trigger on the stack for the step, not one per damaged player" (Foldable.length (TurnRegisters.stack (GameState.turn placed))) 1
              Spec.assertEqWith s "alice became the monarch" (S.monarchOf after) (Just S.alice)
              Spec.assertEqWith s "CR 508.1b each Knight connected with its own player, for two each" (S.lifeOf S.bob after, S.lifeOf S.carol after) (Just 18, Just 18)
            other -> Spec.assertFailure s ("expected exactly two Knight tokens, got " <> show (Foldable.length other))
        -- The floor the two readings share: one Knight is one occurrence either
        -- way, so a fixed count of one passes here and fails the two-Knight
        -- scenario, data/scenarios/life-trigger/cr-603-2c-two-knights-connecting-in-one-step-are-one-trigger-event-so-the-entry-fires-once.json.
        Spec.it s "CR 603.2c a lone Knight connecting is one trigger event as well" $ do
          gs <- armed 1
          let (placed, after) = connecting (runUntil (\g -> S.runPure S.identityAnswer g Engine.runStep) ((== declareAttackers) . (TurnRegisters.phase . GameState.turn)) gs)
          Spec.assertEqWith s "alice became the monarch" (S.monarchOf after) (Just S.alice)
          Spec.assertEqWith s "one trigger on the stack" (Foldable.length (TurnRegisters.stack (GameState.turn placed))) 1
          Spec.assertEqWith s "the one Knight connected, for two" (S.lifeOf S.bob after) (Just 18)
        -- The control that separates "once per event GROUP" from a collapse
        -- coarser than the group -- once per scan, the wrong-direction fix the
        -- boards above cannot tell apart, each holding one group. TWO combat
        -- damage groups reach ONE settle, and each is its own trigger event: two
        -- triggers. A per-scan collapse stacks one.
        --
        -- The log is written directly, S.withEvents giving each event its own
        -- group, because every funnel that deals a second batch also settles
        -- between them -- and then the two groups would be two scans, which is
        -- not the reading under test.
        Spec.it s "CR 704.3 two combat damage groups in one scan are two trigger events" $ do
          gs <- armed 2
          let hit knight = GameEvent.DamageDealt (DamageEvent.MkDamageEvent knight (Recipient.ToPlayer S.bob) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Combat False)
              staged = S.withEvents (fmap hit (knights gs)) gs
              placed = S.runPure S.identityAnswer staged Engine.settleForPriority
          Spec.assertEqWith s "one trigger per group, so two" (Foldable.length (TurnRegisters.stack (GameState.turn placed))) 2
          Spec.assertEqWith s "two damage events, in two event groups" (Foldable.length (combatDamageGroups staged)) 2

-- CR 603.2c per SOURCE, on Belltower Sphinx, {4}{U} Creature -- Sphinx 2/5,
-- "Flying. Whenever a source deals damage to this creature, that source's
-- controller mills that many cards." One source's damage, with its controller
-- and amount, is the scenarios cr-120-1-a-bolt-from-bob-mills-bob-for-3.json and
-- cr-120-1-a-shock-from-carol-mills-carol-for-2.json in data/scenarios/life-trigger.
-- This case stays in Haskell: it needs two sources under different controllers
-- dealing noncombat damage to one creature in ONE simultaneous batch, which no
-- card in the pool produces and which a scenario has no move to stage.
--
-- THREE SEATS, so that source's controller is not the opponent by elimination.
belltowerSphinxSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
belltowerSphinxSpec s registry =
  let resolveAll gs = snd (Engine.runGamePure S.identityAnswer gs Engine.priorityLoop)
      settle gs = snd (Engine.runGamePure S.identityAnswer gs Engine.settleForPriority)
      dealing events gs = resolveAll (settle (S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none events)))
      -- Every library is stocked past the largest mill, or the mill runs out of
      -- cards and both readings of the rule produce the same graveyard.
      stock printing pid n gs = Foldable.foldl' (\g _ -> snd (S.addLibraryCard printing pid g)) gs [1 .. (n :: Int)]
      noncombat src target amount = DamageEvent.MkDamageEvent src (Recipient.ToCreature target) amount 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      graveyardSize pid gs = Foldable.length (Game.zoneMembers Zone.Graveyard pid gs)
      graves g = (graveyardSize S.alice g, graveyardSize S.bob g, graveyardSize S.carol g)
      damageOn oid gs = fmap Object.damage (Game.lookupObject oid gs)
      -- One board for both cases: alice's Sphinx, and an IDENTICAL Goblin Piker
      -- under each of the two opponents, so the pair below differs in the damager
      -- alone.
      board sphinx piker =
        let (sphinxId, g1) = S.addPermanent sphinx S.alice S.threePlayerGame
            (bobsId, g2) = S.addPermanent piker S.bob g1
            (carolsId, g3) = S.addPermanent piker S.carol g2
         in (sphinxId, bobsId, carolsId, stock piker S.alice 9 (stock piker S.bob 9 (stock piker S.carol 9 g3)))
   in Spec.describe s "CR 120.1 that source's controller" $ do
        -- CR 603.2c per SOURCE: "a source deals damage to this creature" is one
        -- occurrence per damage event, where "is dealt damage" (Ripjaw Raptor
        -- above) is one per batch. Both Pikers' events land in one
        -- Damage.applyDamage, one simultaneous batch; the batch reading would mill
        -- one seat 4, the first damager's controller reading the summed amount.
        Spec.it s "CR 603.2c two sources at once trigger it twice, each source's controller milling its own amount" $ do
          sphinx <- S.printingOf s registry "Belltower Sphinx"
          piker <- S.printingOf s registry "Goblin Piker"
          let (sphinxId, bobsId, carolsId, gs) = board sphinx piker
              both = dealing [noncombat bobsId sphinxId 3, noncombat carolsId sphinxId 1] gs
          Spec.assertEqWith s "every graveyard starts empty" (graves gs) (0, 0, 0)
          Spec.assertEqWith s "both events landed on the Sphinx" (damageOn sphinxId both) (Just 4)
          Spec.assertEqWith s "bob mills his Piker's 3 and carol her Piker's 1" (graves both) (0, 3, 1)

-- The life-GAIN amount group's mirror: eventBindings read for a life LOSS, in
-- isolation. The gameplay proofs (Exquisite Blood with and without infect,
-- Mindcrank, The Master of Lake-town) are scenarios in
-- data/scenarios/life-trigger.
lifeLossTriggerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
lifeLossTriggerSpec s =
  Spec.describe s "LifeChanges Lost" $ do
    -- eventBindings in isolation, so the binding is pinned to the RULE rather
    -- than to one card's payload -- the gain group's last case, mirrored. The
    -- 7 is no life total and no other number in reach, so an arm binding
    -- anything but the event's own amount fails here.
    --
    -- Both slots at once, and as a WHOLE map rather than a lookup: CR 603.2
    -- makes the amount and the player one environment, and an equality on the
    -- whole map is what would catch an arm that bound a third thing.
    Spec.it s "CR 603.2 eventBindings binds the amount the loss event carries and the loser" $
      Spec.assertEqWith
        s
        "thatMuch is the loss and thatPlayer is who lost it"
        (Event.eventBindings (Setup.emptyGame S.bothPlayers) Nothing Map.empty (ObjectId.MkObjectId 0) S.alice (TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.Opponent (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing Nothing)) (GameEvent.LifeLost (LifeChange.MkLifeChange S.bob 7 True (Just LifeLossCause.ByEffect) Nothing)))
        (Map.fromList [(Binding.eventAmount, Binding.toAmount 7), (Binding.triggerPlayer, Binding.toPlayer S.bob)])
    -- The loser is bound under the OTHER relation too, and that is a claim
    -- about the event rather than about the relation: CR 603.2's environment
    -- is what the event named, and Event.eventBindingSlots answers per
    -- CONDITION with no relation in hand, so a slot it promises has to hold
    -- for every relation the condition admits.
    Spec.it s "CR 603.2 the loser is bound under the You relation as well" $
      Spec.assertEqWith
        s
        "thatPlayer names the loser whichever relation matched"
        (Event.eventBindings (Setup.emptyGame S.bothPlayers) Nothing Map.empty (ObjectId.MkObjectId 0) S.alice (TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing Nothing)) (GameEvent.LifeLost (LifeChange.MkLifeChange S.alice 3 True (Just LifeLossCause.ByEffect) Nothing)))
        (Map.fromList [(Binding.eventAmount, Binding.toAmount 3), (Binding.triggerPlayer, Binding.toPlayer S.alice)])

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Trigger" $ do
  lifeGainTriggerSpec s registry
  lifeGainAmountSpec s
  apnapDelayedSpec s registry
  communalVigilSpec s registry
  forthEorlingasSpec s registry
  belltowerSphinxSpec s registry
  lifeLossTriggerSpec s
