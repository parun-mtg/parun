{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Keyword's triggered abilities -- the CR 702 keywords whose rule
-- text IS a trigger -- gathered by the same Parun.Engine.Event.Core scan a printed
-- trigger goes through, plus the CR 508/509 combat declarations several of them
-- ride on. The machinery is Parun.TriggerSpec.
module Parun.KeywordTriggerSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Binding as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Soulbond as Soulbond
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.Action as A
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Casualty as Casualty
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCount as KeywordCount
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- CR 702.70: poisonous -- the first keyword whose rule text IS a triggered
-- ability, so it is minted by Parun.Engine.Keyword and gathered by the same
-- Parun.Engine.Event.Trigger.eventTriggers scan a printed trigger goes through, with the damaged
-- player carried across in the reserved Binding.triggerPlayer slot.
poisonousSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
poisonousSpec s _ =
  Spec.describe s "Poisonous" $ do
    -- CR 702.70b: "If a creature has multiple instances of poisonous, each
    -- triggers separately." So the count is a MULTIPLICITY, not a sum --
    -- the opposite of CR 702.164b's toxic, which sums its N values into one
    -- rider. The falsifier is a mint that collapses the count to one
    -- ability.
    Spec.it s "CR 702.70b each instance of poisonous is its own ability" $ do
      Spec.assertEqWith s "poisonous 1 held twice is two abilities" (Keyword.triggeredAbilitiesOf (Map.singleton (Keyword.Type.Poisonous 1) 2)) (fmap (Keyword.mintedTriggerBy (Keyword.Type.Poisonous 1)) [Keyword.poisonous 1, Keyword.poisonous 1])
      Spec.assertEqWith s "and poisonous 3 once is one" (Keyword.triggeredAbilitiesOf (Map.singleton (Keyword.Type.Poisonous 3) 1)) (fmap (Keyword.mintedTriggerBy (Keyword.Type.Poisonous 3)) [Keyword.poisonous 3])
    -- Rule 702.70 is the only keyword in the pool that mints an ability;
    -- every other one is read where it matters (Projection.hasKeyword, the
    -- infect/toxic damage riders), so it must mint nothing here.
    Spec.it s "CR 702.164 toxic mints no triggered ability" $ do
      Spec.assertEqWith s "toxic is a damage rider, not a trigger" (Keyword.triggeredAbilitiesOf (Map.fromList [(Keyword.Type.Toxic 2, 1), (Keyword.Type.Flying, 1), (Keyword.Type.Infect, 1)])) []
    -- CR 702.70a's "that player": the trigger's own event names them, and
    -- the scan stamps them under the reserved slot as it gathers. The
    -- falsifier is an implementation that hands the poison to the ability's
    -- controller (Binding.you) instead.
    Spec.it s "CR 603.2 the damaged player rides the trigger in the reserved slot" $ do
      let ev = GameEvent.DamageDealt (DamageEvent.MkDamageEvent (ObjectId.MkObjectId 7) (Recipient.ToPlayer S.bob) 2 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Combat False)
          bindings = Event.eventBindings (Setup.emptyGame S.bothPlayers) Nothing Map.empty (ObjectId.MkObjectId 0) S.alice Mint.dealsCombatDamageToAPlayer ev
      Spec.assertEqWith s "bob is bound under thatPlayer" (Map.lookup Binding.triggerPlayer (Binding.targetsOf bindings)) (Just (Set.singleton (Recipient.ToPlayer S.bob)))

-- CR 702.115a's ingest, on Culling Drone, a 2/2 with devoid and ingest and
-- nothing else that could produce the exile.
--
-- Every board stocks the libraries with TWO DISTINCT printings, top and second,
-- and reads the exile zone by NAME: an implementation that exiled the bottom,
-- or two, or the wrong player's, puts a different name in exile.
ingestSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
ingestSpec s _ =
  Spec.describe s "Ingest" $ do
    -- CR 702.115b: "If a creature has multiple instances of ingest, each
    -- triggers separately." So the count is a MULTIPLICITY, poisonous'
    -- reading rather than shadow's redundancy. The falsifier is a mint that
    -- collapses the count to one ability.
    Spec.it s "CR 702.115b each instance of ingest is its own ability" $ do
      Spec.assertEqWith s "ingest held twice is two abilities" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Ingest 2)) (fmap (Keyword.mintedTriggerBy Keyword.Type.Ingest) [Keyword.ingest, Keyword.ingest])
      Spec.assertEqWith s "and once is one" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Ingest 1)) (fmap (Keyword.mintedTriggerBy Keyword.Type.Ingest) [Keyword.ingest])

-- CR 702.86a's annihilator, on Slivdrazi Monstrosity, which reaches it the long
-- way round: "Eldrazi you control are Slivers" (layer 4) feeds "Slivers you
-- control have devoid and annihilator 1" (layer 6), so a Slaughter Drone is
-- what attacks. That CR 613.8 dependency is pinned for the devoid half in
-- Parun.ColorSpec.
--
-- THREE SEATS, because rule 702.86a names the DEFENDING player (CR 508.5,
-- 508.5a): at two players "the attacker's one opponent" is the same player, so
-- an implementation that bound the wrong one would pass.
annihilatorSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
annihilatorSpec s registry =
  let -- alice fields Slivdrazi Monstrosity and a Slaughter Drone; bob and carol
      -- each field a Goblin Piker and a Mountain.
      --
      -- TWO permanents each, and that is the point: Effect.PlayerSacrifices
      -- elides the prompt when the candidates do not outnumber the count (CR
      -- 609.3), so a player with exactly one permanent would prove only the
      -- forced path. One of the two is a LAND, which rule 702.86a's unqualified
      -- "N permanents" admits -- and which is the permanent that goes.
      board = do
        slivdrazi <- S.printingOf s registry "Slivdrazi Monstrosity"
        drone <- S.printingOf s registry "Slaughter Drone"
        piker <- S.printingOf s registry "Goblin Piker"
        mountain <- S.printingOf s registry "Mountain"
        pure (S.threePlayerCombat [slivdrazi, drone] [piker, mountain] [piker, mountain])
   in Spec.describe s "Annihilator" $ do
        -- CR 702.86b: "If a creature has multiple instances of annihilator, each
        -- triggers separately." The count is a MULTIPLICITY, exactly as CR
        -- 702.70b makes poisonous'. The falsifier is a mint that collapses the
        -- count to one ability.
        Spec.it s "CR 702.86b each instance of annihilator is its own ability" $ do
          Spec.assertEqWith s "annihilator 1 held twice is two abilities" (Keyword.triggeredAbilitiesOf (Map.singleton (Keyword.Type.Annihilator (KeywordCount.Fixed 1)) 2)) (fmap (Keyword.mintedTriggerBy (Keyword.Type.Annihilator (KeywordCount.Fixed 1))) [Keyword.annihilator (KeywordCount.Fixed 1), Keyword.annihilator (KeywordCount.Fixed 1)])
          Spec.assertEqWith s "and annihilator 2 once is one" (Keyword.triggeredAbilitiesOf (Map.singleton (Keyword.Type.Annihilator (KeywordCount.Fixed 2)) 1)) (fmap (Keyword.mintedTriggerBy (Keyword.Type.Annihilator (KeywordCount.Fixed 2))) [Keyword.annihilator (KeywordCount.Fixed 2)])
        -- CR 508.5 through CR 603.2: the declaration event carries the defending
        -- player, and the scan stamps them under the reserved slot rule 702.86a's
        -- "defending player" reads. The falsifier is an arm that binds the
        -- attacking side instead.
        Spec.it s "CR 603.2 the defending player rides the declaration in the reserved slot" $ do
          let bindings = Event.eventBindings (Setup.emptyGame S.bothPlayers) Nothing Map.empty (ObjectId.MkObjectId 0) S.alice (TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)) (GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared (ObjectId.MkObjectId 7) S.carol (AttackTarget.OfPlayer S.carol) 1 S.alice (S.permanentSnapshot (ObjectId.MkObjectId 7) S.alice 0)))
          Spec.assertEqWith s "carol is bound under thatPlayer, beside the attacker" (Binding.targetsOf bindings) (Map.fromList [(Binding.triggerPlayer, Set.singleton (Recipient.ToPlayer S.carol)), (Binding.attackingCreature, Set.singleton (Recipient.ToObject (ObjectId.MkObjectId 7)))])
        -- CR 613.8's dependency, read off the projection before any attack: WHICH
        -- permanents actually carry the granted keyword. Without this the two
        -- board cases below could pass off a keyword nobody has.
        Spec.it s "CR 702.86 Slivdrazi Monstrosity grants annihilator 1 to the Slivers it makes" $ do
          (gs, ours, yours, _) <- board
          case (ours, yours) of
            (slivdrazi : drone : _, piker : _) -> do
              Spec.assertBool s (Projection.hasKeyword (Keyword.Type.Annihilator (KeywordCount.Fixed 1)) drone gs) "the Eldrazi, made a Sliver, has annihilator 1"
              Spec.assertBool s (Projection.hasKeyword (Keyword.Type.Annihilator (KeywordCount.Fixed 1)) slivdrazi gs) "and so does Slivdrazi itself, being a Sliver"
              Spec.assertBool s (not (Projection.hasKeyword (Keyword.Type.Annihilator (KeywordCount.Fixed 1)) piker gs)) "bob's creature, which alice does not control, does not"
            _ -> Spec.assertFailure s "fixture should have two permanents a side"

-- CR 702.91a's battle cry.
--
-- Hero of Bladehold's two attack triggers, one CR 603.3b ordering choice, are
-- scenarios under data/scenarios/keyword-trigger/.
battleCrySpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
battleCrySpec s _ =
  Spec.describe s "BattleCry" $ do
    -- CR 702.91b: the count is a MULTIPLICITY, as CR 702.70b makes poisonous'.
    -- Asked of the mint directly rather than of a board: no card in this pool
    -- prints battle cry twice, and nothing here grants it, so a second instance
    -- is not reachable through play.
    Spec.it s "CR 702.91b each instance of battle cry is its own ability" $ do
      Spec.assertEqWith s "battle cry held twice is two abilities" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.BattleCry 2)) (fmap (Keyword.mintedTriggerBy Keyword.Type.BattleCry) [Keyword.battleCry, Keyword.battleCry])
      Spec.assertEqWith s "and held once is one" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.BattleCry 1)) (fmap (Keyword.mintedTriggerBy Keyword.Type.BattleCry) [Keyword.battleCry])

-- CR 509.3e's form that reads HOW MANY a creature blocks.
--
-- Lairwatch Giant 5/3, "This creature can block an additional creature each
-- combat / Whenever this creature blocks two or more creatures, it gains first
-- strike until end of turn", is the only card that can reach the condition on
-- its own text.
selfBlocksAtLeastSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
selfBlocksAtLeastSpec s registry =
  let blockEverything :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      blockEverything blocker p = case p of
        Prompt.DeclareBlockers _ _ _ attackers -> Map.singleton blocker (Set.fromList attackers)
        _ -> S.aggressiveAnswer p
      blockOne :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      blockOne blocker p = case p of
        Prompt.DeclareBlockers _ _ _ attackers -> case attackers of
          [] -> Map.empty
          a : _ -> Map.singleton blocker (Set.singleton a)
        _ -> S.aggressiveAnswer p
   in Spec.describe s "SelfBlocksAtLeast" . Spec.it s "CR 509.3e blocking two grants first strike, blocking one does not" $ do
        piker <- S.printingOf s registry "Goblin Piker"
        giant <- S.printingOf s registry "Lairwatch Giant"
        let (gs, _, theirs) = S.combatBoardOf [piker, piker] [giant]
            atDamage :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState
            atDamage answer = S.runToStep (Phase.Combat CombatStep.CombatDamage) answer gs
        case theirs of
          [oid] ->
            -- Both legs are the same board and the same card, differing only in
            -- how many attackers the declaration gave it -- which is rule
            -- 509.3e's own variable.
            Spec.assertEqWith
              s
              "two blocks grant it, one does not"
              ( Projection.hasKeyword Keyword.Type.FirstStrike oid (atDamage (blockEverything oid)),
                Projection.hasKeyword Keyword.Type.FirstStrike oid (atDamage (blockOne oid))
              )
              (True, False)
          _ -> Spec.assertFailure s "fixture should give bob one Lairwatch Giant"

-- CR 509.3a: the blocking side's declaration trigger.
--
-- Pride Guardian 0/3, "Defender / Whenever this creature blocks, you gain 3
-- life": its payload names nothing about the attacker it blocked, and 0 power
-- keeps combat damage from moving the number the assertions read.
--
-- The blocker is BOB's (CR 509.1), so every life total below is read off the
-- defending seat.
selfBlocksSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
selfBlocksSpec s registry =
  let -- Attacks with everything and declines every block. aggressiveAnswer's
      -- control leg: the same game with CR 509.1's declaration switched off, and
      -- the only difference between the two answerers.
      noBlocks :: Prompt.Prompt r -> r
      noBlocks p = case p of
        Prompt.DeclareBlockers {} -> Map.empty
        _ -> S.aggressiveAnswer p
      board mine theirs = do
        ours <- traverse (S.printingOf s registry) mine
        yours <- traverse (S.printingOf s registry) theirs
        pure (S.combatBoardOf ours yours)
   in Spec.describe s "SelfBlocks" $ do
        -- The proving test, and its control. alice attacks with a 2/1 Goblin
        -- Piker; bob blocks with the Guardian. 20 + 3 = 23 blocking, and
        -- 20 - 2 = 18 declining -- distinct numbers, and neither reachable from
        -- the other by an off-by-one.
        Spec.it s "CR 509.3a whole card: blocking gains 3 life, declining to block gains none" $ do
          (gs, _, theirs) <- board ["Goblin Piker"] ["Pride Guardian"]
          let blocked = S.runCombat S.aggressiveAnswer gs
              unblocked = S.runCombat noBlocks gs
          case theirs of
            [guardian] -> do
              Spec.assertEqWith s "the 0/3 Guardian survives the Piker's 2" (S.lifeOf S.bob blocked) (Just 23)
              Spec.assertBool s (S.onBattlefield guardian blocked) "and is still on the battlefield"
              Spec.assertEqWith s "alice gains nothing: the trigger is the blocker controller's (CR 603.3a)" (S.lifeOf S.alice blocked) (Just 20)
              Spec.assertEqWith s "control leg: no block, no gain, and the Piker's 2 gets through" (S.lifeOf S.bob unblocked) (Just 18)
            _ -> Spec.assertFailure s "fixture should give bob one Pride Guardian"

-- CR 509.3b: selfBlocksSpec's condition with the attacker NAMED, bound under
-- Binding.blockedCreature and compared against the condition's own Filter.
--
-- Loyal Sentry 1/1, "When this creature blocks a creature, destroy that
-- creature and this creature", is the unnarrowed card; Netcaster Spider and
-- Crimson Roc are the narrowed pair, in the last case below. Every reading is
-- taken at the COMBAT DAMAGE step, before damage is dealt, so a death there is
-- the trigger's (CR 509.2a) and never combat's.
selfBlocksCreatureSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
selfBlocksCreatureSpec s registry =
  let noBlocks :: Prompt.Prompt r -> r
      noBlocks p = case p of
        Prompt.DeclareBlockers {} -> Map.empty
        _ -> S.aggressiveAnswer p
      -- aggressiveAnswer blocks the FIRST attacker with everything, which cannot
      -- tell "the attacker the bearer blocked" from "the first attacker". This
      -- one blocks the SECOND.
      blockSecond :: Prompt.Prompt r -> r
      blockSecond p = case p of
        Prompt.DeclareBlockers _ _ mine attackers -> case attackers of
          _ : a : _ -> Map.fromList (fmap (\(b, _) -> (b, Set.singleton a)) mine)
          _ -> Map.empty
        _ -> S.aggressiveAnswer p
      board mine theirs = do
        ours <- traverse (S.printingOf s registry) mine
        yours <- traverse (S.printingOf s registry) theirs
        pure (S.combatBoardOf ours yours)
      atDamage = S.runToStep (Phase.Combat CombatStep.CombatDamage) S.aggressiveAnswer
      atDamageWithout = S.runToStep (Phase.Combat CombatStep.CombatDamage) noBlocks
      atDamageSecond = S.runToStep (Phase.Combat CombatStep.CombatDamage) blockSecond
   in Spec.describe s "CreatureBlocksCreature" $ do
        -- The proving test, and its control: the same board with CR 509.1's
        -- declaration switched off. Blocking, both creatures are gone before
        -- damage; declining, both are alive and the Piker's 2 gets through.
        Spec.it s "CR 509.3b whole card: blocking destroys the attacker and the Sentry" $ do
          (gs, mine, theirs) <- board ["Goblin Piker"] ["Loyal Sentry"]
          case (mine, theirs) of
            ([piker], [sentry]) -> do
              Spec.assertEqWith
                s
                "both are gone at the combat damage step, and bob took nothing"
                (S.onBattlefield piker (atDamage gs), S.onBattlefield sentry (atDamage gs), S.lifeOf S.bob (S.runCombat S.aggressiveAnswer gs))
                (False, False, Just 20)
              Spec.assertEqWith
                s
                "control leg: no block, so neither dies and the Piker's 2 gets through"
                (S.onBattlefield piker (atDamageWithout gs), S.onBattlefield sentry (atDamageWithout gs), S.lifeOf S.bob (S.runCombat noBlocks gs))
                (True, True, Just 18)
            _ -> Spec.assertFailure s "fixture should give each seat one creature"
        -- "That creature" is the attacker THIS blocker was declared against.
        -- alice attacks with a 2/1 Piker and a 3/3 Hill Giant; the Sentry
        -- blocks the Giant.
        --
        -- The load-bearing reading is the Piker's: a binding taken off the
        -- wrong attacker kills it instead, and one that named the bearer kills
        -- nothing but the Sentry.
        Spec.it s "CR 509.3b that creature is the attacker the bearer blocked" $ do
          (gs, mine, theirs) <- board ["Goblin Piker", "Hill Giant"] ["Loyal Sentry"]
          case (mine, theirs) of
            ([piker, giant], [sentry]) -> do
              let struck = atDamageSecond gs
              Spec.assertEqWith
                s
                "the blocked Giant died, the unblocked Piker lived, and the Sentry died with it"
                (S.onBattlefield giant struck, S.onBattlefield piker struck, S.onBattlefield sentry struck)
                (False, True, False)
              Spec.assertEqWith s "and only the Piker's 2 reached bob" (S.lifeOf S.bob (S.runCombat blockSecond gs)) (Just 18)
            _ -> Spec.assertFailure s "fixture should give alice two attackers and bob one blocker"
        -- CR 509.3b's bearer is the BLOCKER. The same card attacking and becoming
        -- blocked matches nothing, which is what pins the arm's `blocker ==
        -- bearer` against reading the pair the other way round -- under that
        -- reading the attacking Sentry triggers and destroys itself in the
        -- declare blockers step.
        Spec.it s "CR 509.3b becoming blocked is not blocking" $ do
          (gs, mine, theirs) <- board ["Loyal Sentry"] ["Goblin Piker"]
          case (mine, theirs) of
            ([sentry], [piker]) -> do
              let struck = atDamage gs
              Spec.assertEqWith
                s
                "nothing triggered, so both are still there when damage is about to be dealt"
                (S.onBattlefield sentry struck, S.onBattlefield piker struck)
                (True, True)
              -- The positive control on the same pair of cards: with the Sentry
              -- blocking instead, both are gone by then.
              (blocking, otherPikers, otherSentries) <- board ["Goblin Piker"] ["Loyal Sentry"]
              let controlStruck = atDamage blocking
              Spec.assertEqWith
                s
                "the same two cards with the Sentry blocking do trigger"
                (fmap (\x -> S.onBattlefield x controlStruck) (otherPikers <> otherSentries))
                [False, False]
            _ -> Spec.assertFailure s "fixture should give each seat one creature"
        -- CR 509.3b's FILTER, which narrows the printed "a creature" to
        -- Netcaster Spider's "a creature with flying" (+2/+0) and Crimson Roc's
        -- "without flying" (+1/+0 and first strike). Reach and flying let both
        -- block the flier (CR 702.9b).
        --
        -- BOTH stand on bob's side of BOTH boards, which differ only in alice's
        -- lone attacker: No-Regrets Egret 2/2 flying or Icehide Golem 2/2.
        --
        -- Two cards whose Filters are each other's negation tell "the Filter is
        -- read" from "the field is there and ignored", and each board carries a
        -- leg that FIRES beside the leg that does not, so neither absence can
        -- pass where no block happened.
        Spec.it s "CR 509.3b the Filter narrows which attacker fires it" $ do
          (flier, _, blockingFlier) <- board ["No-Regrets Egret"] ["Netcaster Spider", "Crimson Roc"]
          (ground, _, blockingGround) <- board ["Icehide Golem"] ["Netcaster Spider", "Crimson Roc"]
          case (blockingFlier, blockingGround) of
            ([spiderF, rocF], [spiderG, rocG]) -> do
              let struckFlier = atDamage flier
                  struckGround = atDamage ground
              Spec.assertEqWith
                s
                "the Spider fires on the flier and not on the ground creature, and the Roc the other way round"
                ( S.powerToughnessOf spiderF struckFlier,
                  S.powerToughnessOf spiderG struckGround,
                  S.powerToughnessOf rocG struckGround,
                  S.powerToughnessOf rocF struckFlier
                )
                (Just (4, 3), Just (2, 3), Just (3, 2), Just (2, 2))
              -- The Roc's second clause, on the leg that fired and the leg that
              -- did not: rule 702.7a's first strike is the half a power reading
              -- cannot see.
              Spec.assertEqWith
                s
                "and the granted first strike came with the pump, on that leg alone"
                ( Map.member Keyword.Type.FirstStrike (Projection.keywordsOf rocG struckGround),
                  Map.member Keyword.Type.FirstStrike (Projection.keywordsOf rocF struckFlier)
                )
                (True, False)
            _ -> Spec.assertFailure s "fixture should give bob a Spider and a Roc on each board"

-- CR 509.3e's FILTERED forms, both halves of one printed sentence.
--
-- Serra Inquisitors 3/3, "Whenever this creature blocks or becomes blocked by
-- one or more black creatures, this creature gets +2/+0 until end of turn", is
-- one CR 603.1b ability with two conditions. A creature cannot block and be
-- blocked in the same combat (CR 509.1a), so at most one branch of the AnyOf
-- can fire per combat.
--
-- Bog Wraith 3/3 is the black creature and Hill Giant 3/3 the control,
-- differing only in colour. Every reading is taken at the COMBAT DAMAGE step,
-- before damage is dealt, so 3 -> 5 is the trigger's and never combat's.
selfBlocksOneOrMoreSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
selfBlocksOneOrMoreSpec s registry =
  let board mine theirs = do
        ours <- traverse (S.printingOf s registry) mine
        yours <- traverse (S.printingOf s registry) theirs
        pure (S.combatBoardOf ours yours)
   in Spec.describe s "SelfBlocksOneOrMore" $ do
        -- The proving test for the BLOCKING half, and its control: two boards
        -- differing only in the attacker's colour.
        Spec.it s "CR 509.3e whole card: blocking a black creature is +2/+0, blocking a nonblack one is nothing" $ do
          (black, _, mine) <- board ["Bog Wraith"] ["Serra Inquisitors"]
          (other, _, theirs) <- board ["Hill Giant"] ["Serra Inquisitors"]
          case (mine, theirs) of
            ([blocking], [control]) ->
              Spec.assertEqWith
                s
                "5/3 against the Wraith, 3/3 against the Giant"
                (S.powerToughnessOf blocking (S.atDamage S.aggressiveAnswer black), S.powerToughnessOf control (S.atDamage S.aggressiveAnswer other))
                (Just (5, 3), Just (3, 3))
            _ -> Spec.assertFailure s "fixture should give bob one Serra Inquisitors on each board"

-- CR 509.3e read by a BYSTANDER on the ATTACKING side, the number a floor
-- rather than an exact count.
--
-- Seifer, Balamb Rival, "Whenever a creature attacking one of your opponents
-- becomes blocked by two or more creatures, that attacking creature gains
-- deathtouch until end of turn", is the only printing of it with a floor above
-- one (Scryfall, 2026-08-21).
--
-- Seifer's "Whenever you attack a player, goad ..." (CR 508.3e,
-- Parun.EventTriggerSpec) fires on every board below, which is why `firedBy`
-- asks which CONDITION triggered rather than counting Seifer's triggers.
--
-- Llanowar Elves 1/1 attacks and Hill Giant 3/3 blocks, which makes the grant
-- observable whatever the damage assignment: one power kills a 3/3 only under
-- CR 704.5h. Seifer never joins the combat on either side.
creatureBecomesBlockedByAtLeastSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
creatureBecomesBlockedByAtLeastSpec s registry =
  let board mine theirs = do
        ours <- traverse (S.printingOf s registry) mine
        yours <- traverse (S.printingOf s registry) theirs
        pure (S.combatBoardOf ours yours)
      -- Attacks with `attacker` alone and blocks it with `blockers` alone, which
      -- neither S.aggressiveAnswer nor selfBlocksOneOrMoreSpec's blockEverything
      -- can express: both send everything the seat has into combat, and Seifer
      -- has to stay out of it on whichever seat it sits.
      declaring :: ObjectId.ObjectId -> [ObjectId.ObjectId] -> Prompt.Prompt r -> r
      declaring attacker blockers p = case p of
        Prompt.DeclareAttackers _ _ ids -> filter (== attacker) ids
        Prompt.DeclareBlockers _ _ _ attackers -> case attackers of
          [] -> Map.empty
          a : _ -> Map.fromList (fmap (\b -> (b, Set.singleton a)) blockers)
        _ -> S.aggressiveAnswer p
      afterCombat :: ObjectId.ObjectId -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
      afterCombat attacker blockers = S.runToStep (Phase.Combat CombatStep.EndOfCombat) (declaring attacker blockers)
      giants :: GameState.GameState -> Int
      giants = S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Hill Giant")) S.bob
      -- `board` with the defending seat stocked to cast Flash Foliage `copies`
      -- times in the declare blockers step: three Forests per copy, that many
      -- copies in hand, and that many cards left in the library so its draw is
      -- never a CR 104.3c loss.
      --
      -- Duplicated from Parun.CombatEffectSpec's foliageBoard rather than
      -- hoisted into Parun.Support, which rebuilds every spec in the tree.
      foliageBoard copies mine theirs = do
        (gs0, ours, yours) <- board mine theirs
        forest <- S.printingOf s registry "Forest"
        foliage <- S.printingOf s registry "Flash Foliage"
        let lands = Foldable.foldl' (\g _ -> snd (S.addPermanent forest S.bob g)) gs0 (replicate (3 * copies) ())
            stocked = Foldable.foldl' (\g _ -> snd (S.addLibraryCard forest S.bob (snd (S.addHandCard foliage S.bob g)))) lands (replicate copies ())
        pure (stocked, ours, yours)
      -- The attack declared and the game handed over AT the declare blockers
      -- step. S.runToStep stops when the phase first matches, BEFORE CR 509.1's
      -- turn-based action, so the answerer each leg CONTINUES with makes the
      -- declaration: every such answerer below carries `declaring` rather than
      -- Map.empty, which would silently unblock the attacker. No leg can cast
      -- Flash Foliage ahead of the declaration, its restriction reading
      -- Combat.blockersDeclared.
      atBlockers :: ObjectId.ObjectId -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
      atBlockers attacker blockers = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) (declaring attacker blockers)
      -- Declares `blockers`, casts every Flash Foliage bob can afford at
      -- `victim`, and pins CR 510.1c's division of `attacker`'s damage onto
      -- `wall`.
      --
      -- The offered target set is FILTERED rather than replaced, so a leg whose
      -- victim the card's own slot does not admit takes no target at all.
      --
      -- The division is pinned BY ID: S.identityAnswer would dump the
      -- attacker's whole point onto whichever recipient the Map surfaced first,
      -- and the 1/1 Saproling dies to it under every reading.
      casting :: ObjectId.ObjectId -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
      casting attacker blockers victim wall p = case p of
        Prompt.ChooseTargets _ _ _ sets -> fmap (\(_, rs) -> Set.filter (== Recipient.ToCreature victim) rs) sets
        Prompt.ChooseAction {} -> S.castAnswer p
        Prompt.AssignCombatDamage _ _ damager _ _ _ _
          | damager == attacker -> Map.singleton (Recipient.ToCreature wall) 1
        _ -> declaring attacker blockers p
      -- Scoped to rule 509.3e's CONDITION and not merely to Seifer: the card's
      -- other trigger (CR 508.3e) fires off the same declaration, so counting
      -- the source alone would count both.
      firedBy :: ObjectId.ObjectId -> GameState.GameState -> Int
      firedBy oid gs =
        Foldable.length
          ( filter
              ( \event -> case event of
                  GameEvent.AbilityTriggered record ->
                    AbilityTriggered.source record == TriggerSource.OfObject oid
                      && case TriggeredAbility.condition (AbilityTriggered.ability record) of
                        TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker _ (BlockCount.AtLeast {}) _ _ _) -> True
                        _ -> False
                  _ -> False
              )
              (S.eventsOf gs)
          )
   in Spec.describe s "CreatureBecomesBlockedByAtLeast" $ do
        -- The proving test and its control on ONE board: the same Elves, the same
        -- two Giants, the same Seifer, and only the size of the block differs. Two
        -- blockers clear rule 509.3e's floor and the Elves' one damage destroys a
        -- 3/3; one blocker does not, and nothing dies.
        Spec.it s "CR 509.3e whole card: blocked by two grants deathtouch, blocked by one does not" $ do
          (gs, mine, theirs) <- board ["Llanowar Elves", "Seifer, Balamb Rival"] ["Hill Giant", "Hill Giant"]
          case (mine, theirs) of
            ([elves, _], [first, second]) -> do
              Spec.assertEqWith
                s
                "a Giant dies to the 1/1 when two blocked, and none dies when one did"
                (giants (afterCombat elves [first, second] gs), giants (afterCombat elves [first] gs))
                (1, 2)
              -- The control leg really fought: the lone blocker took the Elves'
              -- damage and lived through it, so the leg above differs in CR
              -- 704.5h and not in whether combat happened.
              Spec.assertEqWith
                s
                "and the lone blocker was damaged rather than untouched"
                (S.damageOf first (afterCombat elves [first] gs))
                (Just 1)
            _ -> Spec.assertFailure s "fixture should give alice an Elves and a Seifer, and bob two Giants"
        -- Rule 509.3e's arity: ONE trigger for the declaration, not one per
        -- blocker. Deliberately counted off the event log rather than read at
        -- gameplay level, because this card cannot show the difference -- a
        -- second grant of deathtouch to the same creature is indistinguishable
        -- from the first. The falsifier is a match on the pairwise
        -- GameEvent.BecameBlocking, which is CR 509.3d's arity: that fires twice.
        Spec.it s "CR 509.3e two blockers fire it once, not once each" $ do
          (gs, mine, theirs) <- board ["Llanowar Elves", "Seifer, Balamb Rival"] ["Hill Giant", "Hill Giant"]
          case (mine, theirs) of
            ([elves, seifer], [first, second]) ->
              Spec.assertEqWith
                s
                "one trigger from Seifer"
                (firedBy seifer (afterCombat elves [first, second] gs))
                1
            _ -> Spec.assertFailure s "fixture should give alice an Elves and a Seifer, and bob two Giants"
        -- The floor really is a floor: the same arrival with NO declared
        -- blocker under it takes the count to one, not two, and nothing fires.
        -- The ONE difference from the case above is that bob declares nothing
        -- with the Hill Giant, so what fires the trigger there is the CROSSING
        -- and not the arrival.
        --
        -- Counted off the event log: the Elves' one point kills a 1/1 Saproling
        -- with or without deathtouch, so nothing on the board moves.
        Spec.it s "CR 509.3e a Saproling blocking an unblocked attacker leaves the floor uncrossed" $ do
          (gs, mine, theirs) <- foliageBoard 1 ["Llanowar Elves", "Seifer, Balamb Rival"] ["Hill Giant"]
          case (mine, theirs) of
            ([elves, seifer], [giant]) -> do
              let joined = S.runToStep (Phase.Combat CombatStep.CombatDamage) (casting elves [] elves giant) (atBlockers elves [] gs)
              Spec.assertEqWith
                s
                "one blocker is under rule 509.3e's floor of two, so Seifer never triggered"
                (firedBy seifer joined)
                0
              -- Anti-vacuity: the token really did arrive and really is blocking,
              -- so the silence is the count and not a spell that never resolved.
              Spec.assertEqWith
                s
                "and the Saproling is blocking the Elves all the same"
                (Combat.blockersOf elves joined)
                (Set.fromList (S.tokensOf joined))
            _ -> Spec.assertFailure s "fixture should give alice an Elves and a Seifer, and bob one Giant to leave undeclared"
        -- Once the floor HAS been crossed, a further arrival does not cross it
        -- again. Two Flash Foliages against one declared Hill Giant take the
        -- block from one to three, and the trigger fires exactly once.
        --
        -- Off the event log: a second grant of deathtouch moves nothing on any
        -- board.
        Spec.it s "CR 509.3e a further arrival past the floor does not cross it again" $ do
          (gs, mine, theirs) <- foliageBoard 2 ["Llanowar Elves", "Seifer, Balamb Rival"] ["Hill Giant"]
          case (mine, theirs) of
            ([elves, seifer], [giant]) -> do
              let joined = S.runToStep (Phase.Combat CombatStep.CombatDamage) (casting elves [giant] elves giant) (atBlockers elves [giant] gs)
              -- Anti-vacuity FIRST here, because the assertion under test is a
              -- count that a board where the second spell never resolved would
              -- also satisfy.
              Spec.assertEqWith
                s
                "both Saprolings arrived, so the Elves is blocked by three creatures"
                (Set.size (Combat.blockersOf elves joined))
                3
              Spec.assertEqWith
                s
                "and Seifer triggered once, on the arrival that took the count to two"
                (firedBy seifer joined)
                1
            _ -> Spec.assertFailure s "fixture should give alice an Elves and a Seifer, and bob one Giant"

-- CR 509.1h read from the UNBLOCKED side. The becomes-blocked branch is the
-- scenarios under data/scenarios/keyword-trigger/cr-509-3c-*.
--
-- Eternal of Harsh Truths 1/3 prints BOTH branches: afflict 2 (CR 702.130a, CR
-- 509.3c) and "whenever this creature attacks and isn't blocked, draw a card".
-- One board shows them excluding each other, by a life total on the defending
-- seat against a card in the attacking seat's hand.
--
-- THREE SEATS, for afflictSpec's reason.
--
-- Every number is distinct: afflict is 2, the Eternal's power is 1, and the
-- draw is 1 card. alice's library is stocked, or the draw would lose her the
-- game (CR 121.4) and show 0 cards in hand for a reason that is not the
-- trigger.
selfAttacksUnblockedSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
selfAttacksUnblockedSpec s registry =
  let -- Attacks `who` with everything and lets them block with everything.
      attacking :: PlayerId.PlayerId -> Prompt.Prompt r -> r
      attacking who p = case p of
        Prompt.ChooseDefender {} -> who
        Prompt.ChooseAttackTarget {} -> S.attackTo who p
        _ -> S.aggressiveAnswer p
      -- The same, with CR 509.1's declaration switched off -- the control leg,
      -- and the only difference between the two answerers.
      declining :: PlayerId.PlayerId -> Prompt.Prompt r -> r
      declining who p = case p of
        Prompt.DeclareBlockers {} -> Map.empty
        _ -> attacking who p
      stock piker gs = Foldable.foldl' (\g _ -> snd (S.addLibraryCard piker S.alice g)) gs [1 :: Int, 2, 3]
      board theirs others = do
        eternal <- S.printingOf s registry "Eternal of Harsh Truths"
        piker <- S.printingOf s registry "Goblin Piker"
        let (gs, ours, yours, hers) = S.threePlayerCombat [eternal] (fmap (const piker) theirs) (fmap (const piker) others)
        pure (stock piker gs, ours, yours, hers)
      -- All three life totals plus alice's hand as one reading, so no mutation
      -- can hide behind the order the assertions happen to be written in.
      state gs = (S.lifeOf S.alice gs, S.lifeOf S.bob gs, S.lifeOf S.carol gs, S.handSize S.alice gs)
   in Spec.describe s "CreatureAttacksUnblocked" $ do
        -- The proving test and its control, on ONE board differing only in the
        -- answer to Prompt.DeclareBlockers. Unblocked: alice draws, and bob takes
        -- the Eternal's 1. Blocked: alice draws nothing, and bob loses 2 to
        -- afflict instead of taking damage. Before this change the declaration
        -- recorded no event for an unblocked attacker at all, so the first leg
        -- read 0 cards.
        Spec.it s "CR 509.1h whole card: an unblocked Eternal of Harsh Truths draws a card, a blocked one does not" $ do
          (gs, _, yours, _) <- board [()] [()]
          let unblocked = S.runCombat (declining S.bob) gs
              blocked = S.runCombat (attacking S.bob) gs
          case yours of
            [piker] -> do
              Spec.assertEqWith s "unblocked: alice drew 1, bob took the Eternal's 1" (state unblocked) (Just 20, Just 19, Just 20, 1)
              Spec.assertEqWith s "blocked: no draw, and afflict 2 instead of damage" (state blocked) (Just 20, Just 18, Just 20, 0)
              Spec.assertBool s (S.onBattlefield piker unblocked) "the unblocked leg left bob's Piker alone"
            _ -> Spec.assertFailure s "fixture should give bob one Goblin Piker"

-- CR 702.85a's cascade, a keyword ability that functions on the STACK.
--
-- Bloodbraid Elf (mana value 4; Oracle text checked 2026-09-10) carries cascade
-- once. Apex Devastator (Oracle text checked 2026-09-14) carries it four times,
-- for CR 702.85c's per-instance clause, two cases below.
--
-- The library is stocked so that each conjunct of the walk is what stops or
-- fails to stop it: a Hill Giant of mana value 4 exactly (so "less than" and
-- not "no greater than" passes it by), a Mountain (mana value 0, but a LAND),
-- Russet Wolves at 4 again, and then the Goblin Piker at 2, which ends it.
-- Think Twice sits under the Piker and is never reached, which makes the walk's
-- stopping visible.
cascadeSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
cascadeSpec s _ = Spec.describe s "Cascade" $ do
  -- CR 702.85c: each instance triggers separately, so the mint is one ability per
  -- instance, poisonous' reading. The falsifier is a roster that mints it once.
  Spec.it s "CR 702.85a cascade is minted for a spell on the stack and nowhere else" $ do
    Spec.assertEqWith s "the stack roster mints it" (Keyword.stackTriggeredAbilitiesOf (Map.singleton Keyword.Type.Cascade 1)) [Keyword.cascade]
    Spec.assertEqWith s "and the battlefield roster does not" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Cascade 1)) []
    Spec.assertEqWith s "rule 702.85a's condition is the cast" (TriggeredAbility.condition Keyword.cascade) (TriggerCondition.SpellCast SpellCast.self)

-- CR 702.60a's ripple, on Surging Dementia {1}{B}, "Ripple 4 / Target player
-- discards a card" (Oracle text checked 2026-09-14). Its reminder text drops
-- the rule's "in any order"; the rule is what is transcribed.
--
-- The library is stocked so that the SAME-NAME filter picks the cards out and
-- not their position: two more Surging Dementias sit at the first and third
-- place of the top four, with a Goblin Piker and a Hill Giant between and after
-- them, which a filter admitting everything would put onto the battlefield.
-- Think Twices sit under the four and are never revealed, which makes the
-- reveal's DEPTH visible.
rippleSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
rippleSpec s registry =
  let -- The library, stocked bottom first (S.addLibraryCard puts each card ON
      -- TOP), under two Swamps for the printed {1}{B} and four cards in bob's
      -- hand for the discards to take.
      --
      -- `under` is the depth of Think Twices beneath the top four, which makes
      -- the COUNT of casts observable: a free cast's own ripple triggers again
      -- (CR 702.60a), and with fillers in between, a second Dementia left
      -- behind by a one-card offer and put on the BOTTOM is out of the next
      -- reveal's reach.
      board top under = do
        dementia <- S.printingOf s registry "Surging Dementia"
        think <- S.printingOf s registry "Think Twice"
        swamp <- S.printingOf s registry "Swamp"
        mountain <- S.printingOf s registry "Mountain"
        stock <- traverse (S.printingOf s registry) top
        let base = Setup.emptyGame S.bothPlayers
            g1 = Foldable.foldl' (\g _ -> snd (S.addLibraryCard think S.alice g)) base (replicate under ())
            g2 = Foldable.foldl' (\g printing -> snd (S.addLibraryCard printing S.alice g)) g1 (reverse stock)
            g3 = S.landsFor swamp S.alice 2 g2
            g4 = Foldable.foldl' (\g _ -> snd (S.addHandCard mountain S.bob g)) g3 (replicate 4 ())
            (oid, g5) = S.addHandCard dementia S.alice g4
        pure
          ( oid,
            g5
              { GameState.turn =
                  (GameState.turn g5)
                    { TurnRegisters.activePlayer = S.alice,
                      TurnRegisters.phase = Phase.PrecombatMain,
                      TurnRegisters.priority = Just S.alice
                    }
              }
          )
      -- alice casts the Dementia at bob and the stack is resolved down to empty,
      -- keeping the whole transcript: CR 401.4's arrangement is a RESPONSE and
      -- not a board, so nothing else can tell a stated order from a random one.
      runWith :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> ([Response.Response], GameState.GameState)
      runWith answer oid gs =
        let step (log_, g) action = let ((_, g'), more) = Replay.record answer g (action >> Engine.settleForPriority) in (log_ <> more, g')
            resolveAll acc = if Foldable.null (TurnRegisters.stack (GameState.turn (snd acc))) then acc else resolveAll (step acc Stack.resolveTop)
         in resolveAll (step ([], gs) (S.cast S.alice oid))
      run = runWith rippling
      namesIn zone pid gs = Maybe.mapMaybe (\oid -> fmap S.nameOf (Game.cardOf oid gs)) (Game.zoneMembers zone pid gs)
      named = CardName.MkCardName . Text.pack
      arrangements = Foldable.length . filter isArrangement
   in Spec.describe s "Ripple" $ do
        -- CR 702.60b: each instance triggers separately, so the mint is one
        -- ability per instance, cascade's reading. The falsifier is a roster that
        -- mints it once.
        Spec.it s "CR 702.60a ripple is minted for a spell on the stack and nowhere else" $ do
          Spec.assertEqWith s "the stack roster mints it" (Keyword.stackTriggeredAbilitiesOf (Map.singleton (Keyword.Type.Ripple 4) 1)) [Keyword.ripple 4]
          Spec.assertEqWith s "and the battlefield roster does not" (Keyword.triggeredAbilitiesOf (Map.singleton (Keyword.Type.Ripple 4) 1)) []
          Spec.assertEqWith s "CR 702.60b two printed instances are two abilities" (Keyword.stackTriggeredAbilitiesOf (Map.singleton (Keyword.Type.Ripple 4) 2)) [Keyword.ripple 4, Keyword.ripple 4]
          Spec.assertEqWith s "rule 702.60a's condition is the cast" (TriggeredAbility.condition (Keyword.ripple 4)) (TriggerCondition.SpellCast SpellCast.self)

        -- THE PROVING TEST.
        Spec.it s "CR 702.60a the reveal casts BOTH same-named cards free and bottoms the rest" $ do
          (oid, gs) <- board ["Surging Dementia", "Goblin Piker", "Surging Dementia", "Hill Giant"] 5
          let (_, after) = run oid gs
          Spec.assertEqWith
            s
            "both Surging Dementias among the four were cast, so bob discarded three cards in all"
            (S.handSize S.bob after)
            1
          Spec.assertEqWith
            s
            "and the two cards that do not share the spell's name were not cast, free or otherwise"
            (Set.fromList (namesIn Zone.Battlefield S.alice after))
            (Set.singleton (named "Swamp"))
          -- Proxies, AFTER the two behavioural assertions so neither can absorb a
          -- mutation: three Dementias finished in the graveyard, and only the
          -- first of them was paid for.
          Spec.assertEqWith s "three Surging Dementias reached the graveyard" (Foldable.length (filter (== named "Surging Dementia") (namesIn Zone.Graveyard S.alice after))) 3
          Spec.assertEqWith s "two Swamps paid the printed {1}{B} and nothing paid the two free casts" (S.tappedCount S.alice after) 2

        -- CR 702.60a's "YOU MAY reveal", the board above with ONE thing changed --
        -- the answer to that one question. Declining it is not the same as
        -- revealing and casting nothing: the four cards stay where they were,
        -- which is what a reveal that happened would not leave behind.
        Spec.it s "CR 702.60a declining the reveal leaves the top of the library where it was" $ do
          (oid, gs) <- board ["Surging Dementia", "Goblin Piker", "Surging Dementia", "Hill Giant"] 5
          let (log_, after) = runWith decliningTheReveal oid gs
          Spec.assertEqWith s "no card was revealed, so nothing was cast and bob discarded once" (S.handSize S.bob after) 3
          Spec.assertEqWith
            s
            "and the four cards are still on top in the order they were stocked"
            (take 4 (namesIn Zone.Library S.alice after))
            [named "Surging Dementia", named "Goblin Piker", named "Surging Dementia", named "Hill Giant"]
          -- A proxy, AFTER the behaviour: nothing reached the bottom, so CR
          -- 401.4 had nothing to arrange.
          Spec.assertEqWith s "CR 401.4 nothing was arranged" (arrangements log_) 0

        -- The negative, the board above with ONE thing changed -- which cards the
        -- top four are. Nothing shares the spell's name, so rule 702.60a's offer
        -- names nobody and all four go to the bottom.
        Spec.it s "CR 702.60a a reveal finding no same-named card casts nothing and bottoms all four" $ do
          (oid, gs) <- board ["Goblin Piker", "Hill Giant", "Russet Wolves", "Mountain"] 1
          let (log_, after) = run oid gs
          Spec.assertEqWith s "bob discarded to the one Dementia alice paid for and no other" (S.handSize S.bob after) 3
          Spec.assertEqWith
            s
            "the four revealed cards went under the card the reveal never reached"
            (take 1 (namesIn Zone.Library S.alice after), Foldable.length (namesIn Zone.Library S.alice after))
            ([named "Think Twice"], 5)
          -- CR 401.4, which is the whole of what rule 702.60a's "in any order"
          -- says differently from rule 702.85a's "in a random order": the owner
          -- arranges the batch, so exactly one arrangement was asked of alice. A
          -- LibraryPlacement.RandomOrder here would ask none.
          Spec.assertEqWith s "CR 401.4 alice was asked to arrange the four cards she bottomed" (arrangements log_) 1
          Spec.assertEqWith s "two Swamps paid the printed {1}{B} and nothing else was cast" (S.tappedCount S.alice after) 2

-- CR 702.40a's storm, on Grapeshot (Oracle text checked 2026-09-11), 1 damage
-- to any target.
--
-- The count is of spells cast BEFORE Grapeshot, by ANY player (Grapeshot's
-- rulings): alice and bob each cast one, then alice casts one more in response
-- to the storm trigger. Two copies is right. A count of alice's spells alone,
-- or a single copy whatever the count, makes one; a this-turn tally read at
-- resolution makes three.
stormSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
stormSpec s _ = Spec.describe s "Storm" $ do
  Spec.it s "CR 702.40a storm is minted for a spell on the stack and nowhere else" $ do
    Spec.assertEqWith s "the stack roster mints it" (Keyword.stackTriggeredAbilitiesOf (Map.singleton Keyword.Type.Storm 1)) [Keyword.storm]
    Spec.assertEqWith s "and the battlefield roster does not" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Storm 1)) []

-- CR 702.56a's replicate, on Pyromatics, "Replicate {1}{R}" and 1 damage to any
-- target (Oracle text checked on Scryfall, 2026-09-11).
--
-- Six Mountains: the printed {1}{R} and the replicate cost twice. Three damage
-- to bob is the original plus TWO copies; one copy whatever the count leaves
-- him at 18, and no trigger at all at 19.
replicateSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
replicateSpec s _ = Spec.describe s "Replicate" $ do
  Spec.it s "CR 702.56a replicate's trigger is minted for a spell on the stack and nowhere else" $ do
    let keyword = Keyword.Type.Replicate (Cost.MkCost Nothing [])
    Spec.assertEqWith s "the stack roster mints one" (Foldable.length (Keyword.stackTriggeredAbilitiesOf (Map.singleton keyword 1))) 1
    Spec.assertEqWith s "and the battlefield roster mints none" (Keyword.triggeredAbilitiesOf (Map.singleton keyword 1)) []

-- CR 702.153a's casualty, on Light 'Em Up, "Casualty 2" and 2 damage to target
-- creature or planeswalker (Oracle text checked on Scryfall, 2026-09-11).
--
-- Two boards differing in ONE answer: bob's Hill Giant is a 3/3, so the printed
-- 2 leaves it standing and the copy's second 2 kills it. Alice's sacrifice is
-- Jedit Ojanen, a 5/5, so no number in the board coincides with another.
casualtySpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
casualtySpec s _ = Spec.describe s "Casualty" $ do
  Spec.it s "CR 702.153a casualty's trigger is minted for a spell on the stack and nowhere else" $ do
    let keyword = Keyword.Type.Casualty (Casualty.MkCasualty (Just 2) Set.empty Nothing)
    Spec.assertEqWith s "the stack roster mints one" (Foldable.length (Keyword.stackTriggeredAbilitiesOf (Map.singleton keyword 1))) 1
    Spec.assertEqWith s "and the battlefield roster mints none" (Keyword.triggeredAbilitiesOf (Map.singleton keyword 1)) []

-- CR 702.69a's gravestorm, on Ominous Harvest, "Target player draws a card and
-- loses 1 life" (Oracle text checked on Scryfall, 2026-09-13).
--
-- Alice Bolts two of bob's Hill Giants before casting: two PERMANENTS reached a
-- graveyard FROM THE BATTLEFIELD, while the two Bolts reached one from the
-- STACK and do not count. Two copies, so bob draws three cards and loses three
-- life; a count of every card put into a graveyard makes it five and no trigger
-- at all makes it one.
gravestormSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
gravestormSpec s = Spec.describe s "Gravestorm" $ do
  Spec.it s "CR 702.69a gravestorm is minted for a spell on the stack and nowhere else" $ do
    Spec.assertEqWith s "the stack roster mints it" (Keyword.stackTriggeredAbilitiesOf (Map.singleton Keyword.Type.Gravestorm 1)) [Keyword.gravestorm]
    Spec.assertEqWith s "and the battlefield roster does not" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Gravestorm 1)) []

-- CR 702.144a's demonstrate, on Incarnation Technique, "Mill five cards, then
-- return a creature card from your graveyard to the battlefield" (Oracle text
-- checked on Scryfall, 2026-09-18).
--
-- THREE SEATS, so that "choose an opponent" is a choice rather than an elision:
-- alice picks bob, and carol shows the pick was read rather than assumed.
--
-- ONE creature card in each player's graveyard, each a different name, and
-- libraries of Swamps so the mill adds none: which card each resolution returns
-- is forced, and says WHOSE graveyard was consulted.
demonstrateSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
demonstrateSpec s _ = Spec.describe s "Demonstrate" $ do
  Spec.it s "CR 702.144a demonstrate is minted for a spell on the stack and nowhere else" $ do
    Spec.assertEqWith s "the stack roster mints it" (Keyword.stackTriggeredAbilitiesOf (Map.singleton Keyword.Type.Demonstrate 1)) [Keyword.demonstrate]
    Spec.assertEqWith s "and the battlefield roster does not" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Demonstrate 1)) []

-- CR 702.78a's conspire, on Burn Trail, red, 3 damage to any target (Oracle
-- text checked on Scryfall, 2026-09-13).
--
-- alice holds THREE untapped red Hill Giants, so the choice of two is a real
-- one rather than a set the prompt would elide, and one untapped GREEN Giant
-- Spider, which the cost's colour clause must keep out of the offer.
conspireSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
conspireSpec s _ = Spec.describe s "Conspire" $ do
  Spec.it s "CR 702.78a conspire's trigger is minted for a spell on the stack and nowhere else" $ do
    Spec.assertEqWith s "the stack roster mints one" (Foldable.length (Keyword.stackTriggeredAbilitiesOf (Map.singleton Keyword.Type.Conspire 1))) 1
    Spec.assertEqWith s "and the battlefield roster mints none" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Conspire 1)) []

-- Answer a ChooseTargets by FILTERING the offered set down to one recipient
-- (Parun.CopySpec's pinTarget).
pinTarget :: Recipient.Recipient -> Prompt.Prompt r -> r
pinTarget recipient p = case p of
  Prompt.ChooseTargets _ _ _ asked -> fmap (\(_, offered) -> Set.filter (== recipient) offered) asked
  _ -> S.identityAnswer p

-- alice takes rule 702.60a's "may reveal" (Prompt.ChooseOptional, whose default
-- is to decline), takes CR 608.2g's offer of every card it names, aims each
-- Dementia's "target player" at bob, and ROTATES CR 401.4's arrangement, so an
-- arrangement in the transcript is an answer alice gave rather than the
-- default.
rippling :: Prompt.Prompt r -> r
rippling p = case p of
  Prompt.ChooseOptional {} -> OptionalDecision.Exercises
  Prompt.OfferedCast {} -> OptionalDecision.Exercises
  Prompt.ArrangeLibraryArrivals _ _ _ ids -> case zipWith const [0 ..] ids of
    h : t -> t <> [h]
    [] -> []
  _ -> pinTarget (Recipient.ToPlayer S.bob) p

-- `rippling` with rule 702.60a's one "may" declined, and nothing else changed:
-- the two boards differ in that answer alone.
decliningTheReveal :: Prompt.Prompt r -> r
decliningTheReveal p = case p of
  Prompt.ChooseOptional {} -> OptionalDecision.Declines
  _ -> rippling p

-- CR 401.4's answer in a transcript: what says the owner was ASKED, where the
-- board says only where the cards ended up.
isArrangement :: Response.Response -> Bool
isArrangement response = case response of
  Response.ArrangedLibraryArrivals _ -> True
  _ -> False

-- Rule 702.30a's "unless you pay" answered yes for one seat --
-- Parun.CounterKeywordTriggerSpec's helper of the same name, duplicated rather
-- than hoisted. S.identityAnswer declines every CR 118.12 offer, and everything
-- else falls through to it, including the mana window the payment opens.
paysFor :: PlayerId.PlayerId -> Prompt.Prompt r -> r
paysFor who p = case p of
  Prompt.ChooseToPay (Decider.MkDecider d) player _ _ _ _
    | d == who && player == who ->
        PaymentDecision.Pays
  _ -> S.identityAnswer p

-- The pay-or-not answers in a transcript, in order -- duplicated for `paysFor`'s
-- reason. An EMPTY list is what says a choice was never put to the player, which
-- is the assertion rule 702.30a's window needs.
payResponses :: [Response.Response] -> [Response.Response]
payResponses = filter isPayResponse

isPayResponse :: Response.Response -> Bool
isPayResponse response = case response of
  Response.ChoseToPay _ -> True
  _ -> False

-- `paysFor` with ONE held card cast the moment CR 117.1 offers its holder
-- priority, aimed at the named permanent. The cast happens exactly once without
-- the answerer counting: the card leaves the hand, so no later round offers it.
--
-- The target is FILTERED out of the offered set rather than built, S.preferring's
-- posture: an answerer that searched for some other legal recipient -- Lightning
-- Bolt reaches a player too -- would repair the assertion a mutation broke.
respondingWith :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Prompt.Prompt r -> r
respondingWith inHand victim who p = case p of
  Prompt.ChooseAction _ _ actions -> Maybe.fromMaybe A.Pass (Foldable.find (S.isCastOf inHand) actions)
  Prompt.ChooseTargets _ _ _ offered -> S.preferring (\recipient -> Recipient.objectOf recipient == Just victim) offered
  _ -> paysFor who p

-- CR 702.30 echo, one upkeep trigger with a CLOCK: rule 702.30a's "if" is a
-- window and not a one-shot, so it opens again for a player who takes control
-- later. Parun.Types.Object.controlClock holds the window and
-- Parun.Engine.Engine.advanceControlClock turns it, one seat per upkeep.
--
-- Pouncing Jaguar 2/2 is "Echo {G}" alone. Uktabi Drake 2/1 has "Echo
-- {1}{G}{G}", which is NOT its mana cost, telling the keyword's payload apart
-- from a re-read of the card.
--
-- Driven through Engine.runStep and never a synthetic StepBegan: the clock
-- turns in Engine.startStep, so a fixture that only recorded CR 603.2b's event
-- would leave every permanent at ControlClock.Gained and each leg below would
-- pass for the wrong reason.
echoSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
echoSpec s registry =
  let upkeep = Phase.Beginning BeginningStep.Upkeep
      -- `pid`'s upkeep step, whole: CR 603.2b's event, the turn-based actions,
      -- the trigger gather and the priority round that resolves it. No untap
      -- step between two of them, deliberately -- alice's Forests stay tapped, so
      -- a second payment is visible as a second Forest rather than as the same
      -- one twice.
      atStepOf step pid gs =
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.phase = step,
                  TurnRegisters.activePlayer = pid,
                  TurnRegisters.priority = Just pid,
                  TurnRegisters.remaining = S.phasesAfter step
                }
          }
      atUpkeepOf = atStepOf upkeep
      ranUpkeep :: (forall r. Prompt.Prompt r -> r) -> PlayerId.PlayerId -> GameState.GameState -> (((), GameState.GameState), [Response.Response])
      ranUpkeep answer pid gs = Replay.record answer (atUpkeepOf pid gs) Engine.runStep
      jaguarBoard forests = do
        forest <- S.printingOf s registry "Forest"
        jaguar <- S.printingOf s registry "Pouncing Jaguar"
        pure (S.addPermanent jaguar S.alice (S.landsFor forest S.alice forests (Setup.emptyGame S.bothPlayers)))
   in Spec.describe s "Echo" $ do
        -- The proving test, and rule 702.30a's window in one board: the upkeep
        -- after the Jaguar arrived asks, and the one after that does not.
        Spec.it s "CR 702.30a the first of your upkeeps asks the cost and the next asks nothing" $ do
          (oid, gs) <- jaguarBoard 3
          let ((_, first), firstLog) = ranUpkeep (paysFor S.alice) S.alice gs
              ((_, second), secondLog) = ranUpkeep (paysFor S.alice) S.alice first
          Spec.assertEqWith s "CR 702.30a one Forest paid the echo cost" (S.tappedCount S.alice first) 1
          Spec.assertBool s (S.onBattlefield oid first) "so the Jaguar survived its first upkeep"
          Spec.assertEqWith s "and alice was offered it exactly once" (Foldable.length (payResponses firstLog)) 1
          -- The whole of rule 702.30a: by the next upkeep, control was gained
          -- longer ago than the last upkeep began, so nothing triggers and no
          -- choice is put to alice.
          Spec.assertEqWith s "CR 702.30a no second Forest went to a second upkeep" (S.tappedCount S.alice second) 1
          Spec.assertEqWith s "because nothing was offered at all" (payResponses secondLog) []
          Spec.assertBool s (S.onBattlefield oid second) "and the Jaguar is still there"
        -- Rule 702.30a says "YOUR upkeep" (CR 603.3a) and measures the window in
        -- YOUR upkeeps. Both halves are here: bob's upkeep neither triggers the
        -- Jaguar nor spends alice's window, which is what an
        -- Engine.advanceControlClock turning every seat's entry would break.
        Spec.it s "CR 603.3a bob's upkeep neither asks nor spends alice's window" $ do
          (oid, gs) <- jaguarBoard 3
          let ((_, bobs), bobLog) = ranUpkeep (paysFor S.alice) S.bob gs
              ((_, alices), aliceLog) = ranUpkeep (paysFor S.alice) S.alice bobs
          Spec.assertEqWith s "CR 603.3a bob's upkeep spent no mana of alice's" (S.tappedCount S.alice bobs) 0
          Spec.assertBool s (S.onBattlefield oid bobs) "and left the Jaguar untouched"
          Spec.assertEqWith s "CR 702.30a alice's own upkeep still asks, so bob's did not turn her clock" (S.tappedCount S.alice alices) 1
          Spec.assertEqWith s "the transcripts agreeing: nothing offered on bob's upkeep, one offer on alice's" (Foldable.length (payResponses bobLog), Foldable.length (payResponses aliceLog)) (0, 1)
        -- CR 702.30a prints no "if this permanent is on the battlefield", so a
        -- Jaguar bolted in response to its own echo trigger still owes alice
        -- the choice of CR 118.12a's "unless". CR 608.2a re-reads the "if"
        -- against CR 608.2h's record, where the deleted permanent's clock still
        -- is.
        --
        -- ONE thing differs from the first leg above: bob holds a Bolt and
        -- casts it.
        Spec.it s "CR 608.2a a Jaguar killed in response still asks its controller the cost" $ do
          (oid, gs0) <- jaguarBoard 3
          mountain <- S.printingOf s registry "Mountain"
          bolt <- S.printingOf s registry "Lightning Bolt"
          let (held, staged) = S.addHandCard bolt S.bob (S.landsFor mountain S.bob 1 gs0)
              ((_, after), log') = ranUpkeep (respondingWith held oid S.alice) S.alice staged
          Spec.assertBool s (not (S.onBattlefield oid after)) "the Bolt really killed the Jaguar before its echo resolved"
          Spec.assertEqWith s "CR 702.30a a Forest of alice's paid echo for a permanent already gone" (S.tappedCount S.alice after) 1
          Spec.assertEqWith s "she being offered it exactly once" (Foldable.length (payResponses log')) 1

-- CR 702.110 exploit: rule 702.110a's entry trigger, and rule 702.110b's "when
-- this creature exploits a creature", on Qarsi Sadist 1/3, "target opponent
-- loses 2 life and you gain 2 life".
--
-- THREE SEATS, so "target opponent" and "you" cannot collapse onto one player.
exploitSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
exploitSpec s registry =
  let -- Declines rule 702.110a's "may" and answers nothing else, so the negative
      -- leg differs from the positive one in exactly that answer.
      declining :: Prompt.Prompt r -> r
      declining p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Declines
        _ -> S.identityAnswer p
      -- Takes rule 702.110a's offer, sacrifices the first offered creature the
      -- predicate admits -- the Sadist is on the battlefield too, so a fixture
      -- taking the first would prove nothing about which creature the choice
      -- reached -- and aims rule 702.110b's trigger at bob.
      exploiting :: (ObjectId.ObjectId -> Bool) -> Prompt.Prompt r -> r
      exploiting wanted p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        Prompt.ChoosePermanent _ _ _ offered _ _ ->
          Maybe.fromMaybe (NonEmpty.head offered) (Foldable.find wanted (NonEmpty.toList offered))
        Prompt.ChooseTargets _ _ _ slots ->
          fmap (\(_, legal) -> Set.filter (== Recipient.ToPlayer S.bob) legal) slots
        _ -> S.identityAnswer p
      -- The Sadist on the stack over a board holding two other creatures of
      -- alice's, distinctly named so the sacrifice is readable by name, and
      -- carol seated so "target opponent" has two candidates.
      sadistBoard = do
        sadist <- S.printingOf s registry "Qarsi Sadist"
        piker <- S.printingOf s registry "Goblin Piker"
        giant <- S.printingOf s registry "Hill Giant"
        let base = Setup.emptyGame S.threePlayers
            (pikerId, withPiker) = S.addPermanent piker S.alice base
            (giantId, withGiant) = S.addPermanent giant S.alice withPiker
            (_, staged) = S.spellOnStack sadist S.alice withGiant
        pure (pikerId, giantId, staged)
      -- The Sadist resolves, its entry trigger goes on the stack and resolves,
      -- and whatever rule 702.110b's event then triggers goes on and resolves
      -- too. Engine.settleForPriority between them is what puts each trigger on
      -- the stack (CR 603.3).
      played :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      played answer staged =
        S.runPure
          answer
          staged
          ( Stack.resolveTop
              >> Engine.settleForPriority
              >> Stack.resolveTop
              >> Engine.settleForPriority
              >> Stack.resolveTop
          )
   in Spec.describe s "Exploit" $ do
        -- The proving test: rule 702.110a's sacrifice happened, and rule
        -- 702.110b's phrase fired the printed trigger off the back of it.
        Spec.it s "CR 702.110b taking the sacrifice fires the printed exploits trigger" $ do
          (_, giantId, staged) <- sadistBoard
          let after = played (exploiting (== giantId)) staged
          Spec.assertEqWith s "CR 702.110b bob lost 2 life to the exploits trigger" (S.lifeOf S.bob after) (Just 18)
          Spec.assertEqWith s "and alice gained 2" (S.lifeOf S.alice after) (Just 22)
          Spec.assertEqWith s "carol, the other opponent, was untouched" (S.lifeOf S.carol after) (Just 20)
          Spec.assertBool s (not (S.onBattlefield giantId after)) "CR 702.110a the Hill Giant alice chose was the creature sacrificed"
          Spec.assertEqWith s "and the Goblin Piker she did not choose stayed" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Goblin Piker")) S.alice after) 1
        -- The same board, differing in NOTHING but the answer to rule 702.110a's
        -- "may": no sacrifice means no rule 702.110b event, so the printed
        -- trigger never fires and nobody's life moves.
        Spec.it s "CR 702.110a declining the sacrifice fires nothing" $ do
          (_, giantId, staged) <- sadistBoard
          let after = played declining staged
          Spec.assertEqWith s "CR 702.110b bob lost nothing, the exploits trigger never firing" (S.lifeOf S.bob after) (Just 20)
          Spec.assertEqWith s "and alice gained nothing" (S.lifeOf S.alice after) (Just 20)
          Spec.assertBool s (S.onBattlefield giantId after) "CR 702.110a the Hill Giant stayed on the battlefield"

-- CR 702.72 champion, a PAIR of triggered abilities linked through the exile
-- pile (CR 702.72b, CR 607.2k), on Wanderwine Prophets, "Champion a Merfolk".
-- Its extra-turn combat-damage trigger is not driven here.
--
-- TWO BOARDS DIFFERING IN THE QUALITY ALONE: alice controls a Goblin Piker and
-- two more creatures, which are Merfolk on one board and not on the other. "The
-- Piker was not exiled" says the [object] filter narrowed rather than the entry
-- ability exiling whatever it found.
--
-- The champion'd Merfolk is BOB's card under alice's control, so rule 702.72a's
-- "under its owner's control" cannot collapse onto the controller that exiled
-- it.
championSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
championSpec s registry =
  let prophetsName = CardName.MkCardName $ Text.pack "Wanderwine Prophets"
      abolisherName = CardName.MkCardName $ Text.pack "Razorfin Abolisher"
      pikerName = CardName.MkCardName $ Text.pack "Goblin Piker"
      -- Takes rule 702.72a's offer and exiles the NAMED candidate, which is the
      -- second one offered -- a fixture taking the first would prove nothing
      -- about which permanent the choice reached.
      exiling :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      exiling victim p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        Prompt.ChoosePermanent _ _ _ offered _ _ ->
          Maybe.fromMaybe (NonEmpty.head offered) (Foldable.find (== victim) (NonEmpty.toList offered))
        _ -> S.identityAnswer p
      -- alice's Goblin Piker, alice's `first`, and bob's `second` under alice's
      -- control; the Prophets on the stack over them.
      prophetsBoard first second = do
        prophets <- S.printingOf s registry "Wanderwine Prophets"
        piker <- S.printingOf s registry "Goblin Piker"
        firstP <- S.printingOf s registry first
        secondP <- S.printingOf s registry second
        let base = Setup.emptyGame S.bothPlayers
            (_, withPiker) = S.addPermanent piker S.alice base
            (_, withFirst) = S.addPermanent firstP S.alice withPiker
            (secondId, withSecond) = S.addPermanent secondP S.bob withFirst
            lent = S.giveControl secondId S.alice withSecond
            (spell, staged) = S.spellOnStack prophets S.alice lent
        pure (spell, secondId, staged)
      -- The spell resolves, rule 702.72a's entry trigger is placed (CR 603.3) and
      -- resolves.
      played :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      played answer staged =
        S.runPure answer staged (Stack.resolveTop >> Engine.settleForPriority >> Stack.resolveTop)
      namesIn zone pid gs =
        Maybe.mapMaybe (\oid -> fmap Face.name (Game.faceOf oid gs)) (Game.zoneMembers zone pid gs)
      battlefieldNamed name pid gs =
        Foldable.find (\oid -> fmap Face.name (Game.faceOf oid gs) == Just name) (Game.zoneMembers Zone.Battlefield pid gs)
   in Spec.describe s "Champion" $ do
        -- The proving case: the Merfolk alice named goes to exile and the Prophet
        -- stays, which is rule 702.72a's "unless" taken.
        Spec.it s "CR 702.72a exiling another Merfolk keeps the Prophet on the battlefield" $ do
          (_, abolisherId, staged) <- prophetsBoard "Tidal Warrior" "Razorfin Abolisher"
          let after = played (exiling abolisherId) staged
          Spec.assertEqWith s "CR 702.72a the Prophet is on the battlefield" (S.countOnBattlefieldByName prophetsName S.alice after) 1
          Spec.assertBool s (Foldable.notElem prophetsName (namesIn Zone.Graveyard S.alice after)) "and not in the graveyard"
          Spec.assertEqWith s "CR 702.72a the Merfolk alice named is in its owner's exile" (namesIn Zone.Exile S.bob after) [abolisherName]
          Spec.assertBool s (Maybe.isNothing (battlefieldNamed abolisherName S.bob after)) "and off the battlefield"
          -- The other Merfolk she did not name, and the Piker the [object] filter
          -- never offered, both stay: one exile, and a narrowed one.
          Spec.assertEqWith s "the Tidal Warrior she did not name stayed" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Tidal Warrior")) S.alice after) 1
          Spec.assertEqWith s "and the Goblin Piker, which is no Merfolk, stayed" (S.countOnBattlefieldByName pikerName S.alice after) 1
        -- THE PAIR. The same board with the two companions' creature types
        -- changed and nothing else: with no other Merfolk there is nothing to
        -- exile, so rule 702.72a's sacrifice is what happens.
        Spec.it s "CR 702.72a with no other Merfolk to exile the Prophet is sacrificed" $ do
          (_, wolvesId, staged) <- prophetsBoard "Hill Giant" "Russet Wolves"
          let after = played (exiling wolvesId) staged
          Spec.assertEqWith s "CR 702.72a the Prophet is in its owner's graveyard" (filter (== prophetsName) (namesIn Zone.Graveyard S.alice after)) [prophetsName]
          Spec.assertEqWith s "and not on the battlefield" (S.countOnBattlefieldByName prophetsName S.alice after) 0
          Spec.assertEqWith s "CR 702.72a nothing was exiled" (namesIn Zone.Exile S.bob after) []
          Spec.assertEqWith s "the Russet Wolves alice would have exiled stayed" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Russet Wolves")) S.bob after) 1
          Spec.assertEqWith s "and so did the Goblin Piker" (S.countOnBattlefieldByName pikerName S.alice after) 1

-- CR 702.95 soulbond, on Wolfir Silverheart 4\/4, whose "each of those
-- creatures gets +4\/+4" makes the pairing OBSERVABLE. (Card checked against
-- api.scryfall.com 2026-09-20.)
--
-- Numbers all distinct: the Wolfir is 8\/8 paired, the Hill Giant 3\/3 and 7\/7
-- paired, and the Goblin Piker a 2\/1 that is never paired at all. The Piker is
-- on every board, which says the grant reached the PAIR rather than every
-- creature alice controls, and keeps rule 702.95a's choice a real one rather
-- than a prompt the engine could elide.
soulbondSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
soulbondSpec s registry =
  let wolfirName = CardName.MkCardName $ Text.pack "Wolfir Silverheart"
      -- Rule 702.95a's "you may", taken, and its partner named by identity. Pinned
      -- to the Giant rather than to the first option offered, so an answerer
      -- cannot repair a mutation by finding whatever is legal.
      pairingWith :: ObjectId.ObjectId -> Prompt.Prompt r -> r
      pairingWith partner p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        Prompt.ChoosePermanent _ _ _ offered _ _ ->
          Maybe.fromMaybe (NonEmpty.head offered) (Foldable.find (== partner) (NonEmpty.toList offered))
        _ -> S.identityAnswer p
      onBattlefield name gs =
        Foldable.find (\oid -> fmap Face.name (Game.faceOf oid gs) == Just name) (Game.zoneMembers Zone.Battlefield S.alice gs)
      -- alice's Hill Giant and Goblin Piker, with the Wolfir on the stack over
      -- them: rule 702.95a's FIRST ability is what fires when it enters.
      wolfirEntering = do
        wolfir <- S.printingOf s registry "Wolfir Silverheart"
        giant <- S.printingOf s registry "Hill Giant"
        piker <- S.printingOf s registry "Goblin Piker"
        let base = Setup.emptyGame S.bothPlayers
            (giantId, withGiant) = S.addPermanent giant S.alice base
            (pikerId, withPiker) = S.addPermanent piker S.alice withGiant
            (_, staged) = S.spellOnStack wolfir S.alice withPiker
        pure (giantId, pikerId, staged)
      -- The spell resolves, rule 702.95a's trigger is placed (CR 603.3) and
      -- resolves.
      played :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
      played answer staged =
        S.runPure answer staged (Stack.resolveTop >> Engine.settleForPriority >> Stack.resolveTop >> Engine.settleForPriority)
   in Spec.describe s "Soulbond" $ do
        -- The proving case for rule 702.95a's first ability and for the grant the
        -- pairing turns on.
        Spec.it s "CR 702.95a pairing on its own entry gives both creatures +4/+4" $ do
          (giantId, pikerId, staged) <- wolfirEntering
          let after = played (pairingWith giantId) staged
          case onBattlefield wolfirName after of
            Nothing -> Spec.assertFailure s "the Wolfir did not reach the battlefield"
            Just wolfirId -> do
              Spec.assertEqWith s "CR 702.95a the Wolfir is 8/8 while paired" (S.powerToughnessOf wolfirId after) (Just (8, 8))
              Spec.assertEqWith s "CR 702.95a and the creature alice paired it with is 7/7" (S.powerToughnessOf giantId after) (Just (7, 7))
              -- The other candidate, which the choice did not reach: the grant is
              -- the pair's and not every creature's.
              Spec.assertEqWith s "the Goblin Piker alice did not name is its printed 2/1" (S.powerToughnessOf pikerId after) (Just (2, 1))
        -- Rule 702.95e's third ending, off the same board: the partner leaves and
        -- the pairing goes with it, which the Wolfir's own size reports.
        Spec.it s "CR 702.95e the partner leaving the battlefield unpairs the Wolfir" $ do
          (giantId, _, staged) <- wolfirEntering
          let paired = played (pairingWith giantId) staged
          case onBattlefield wolfirName paired of
            Nothing -> Spec.assertFailure s "the Wolfir did not reach the battlefield"
            Just wolfirId -> do
              let after = S.runPure S.identityAnswer paired (Event.changeZone Settle.none giantId Zone.Graveyard >> Engine.settleForPriority)
              Spec.assertEqWith s "CR 702.95e the Wolfir is its printed 4/4 again" (S.powerToughnessOf wolfirId after) (Just (4, 4))
              Spec.assertEqWith s "CR 702.95e and it is paired with nothing" (Game.lookupObject wolfirId after >>= Object.paired) Nothing
        -- CR 702.95b's partner asked of a TARGET rather than of the source:
        -- Joint Assault's "If it's paired with a creature, that creature also
        -- gets +2/+2" (Oracle checked against api.scryfall.com 2026-12-07),
        -- Filter.IsPairedWith at the target's slot. alice's Hill Giant 3/3 is
        -- paired with her Goblin Piker 2/1, her Craw Wurm 6/4 with nothing, and
        -- bob's Grizzly Bears 2/2 with his Llanowar Elves 1/1, so neither
        -- "every paired creature" nor "every creature alice controls" is the
        -- partner.
        Spec.describe s "Joint Assault" $ do
          let jointAssaultAt n = do
                assault <- S.printingOf s registry "Joint Assault"
                forest <- S.printingOf s registry "Forest"
                giant <- S.printingOf s registry "Hill Giant"
                piker <- S.printingOf s registry "Goblin Piker"
                wurm <- S.printingOf s registry "Craw Wurm"
                bears <- S.printingOf s registry "Grizzly Bears"
                elves <- S.printingOf s registry "Llanowar Elves"
                let (giantId, g1) = S.addPermanent giant S.alice (S.landsInPlay forest 1)
                    (pikerId, g2) = S.addPermanent piker S.alice g1
                    (wurmId, g3) = S.addPermanent wurm S.alice g2
                    (bearsId, g4) = S.addPermanent bears S.bob g3
                    (elvesId, g5) = S.addPermanent elves S.bob g4
                    paired = Soulbond.pair S.bob bearsId elvesId (Soulbond.pair S.alice giantId pikerId g5)
                    (gs, assaultId) = S.handOne assault paired
                    ids = [giantId, pikerId, wurmId, bearsId, elvesId]
                    target = Maybe.listToMaybe (drop (n :: Int) ids)
                    -- The target pinned by identity among the offered recipients.
                    aiming :: Prompt.Prompt r -> r
                    aiming p = case p of
                      Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((==) target . Recipient.objectOf) . snd) sets
                      _ -> S.identityAnswer p
                    after = S.runPure aiming gs (S.cast S.alice assaultId >> Stack.resolveTop >> Engine.settleForPriority)
                pure (fmap (\oid -> S.powerToughnessOf oid after) ids)
          Spec.it s "CR 702.95b a paired target and its partner both get +2/+2" $ do
            sizes <- jointAssaultAt 0
            Spec.assertEqWith s "the Giant, its partner the Piker, and no one else grow" sizes (fmap Just [(5, 5), (4, 3), (6, 4), (2, 2), (1, 1)])
          Spec.it s "CR 702.95b targeting the partner reaches the Giant from the other side" $ do
            sizes <- jointAssaultAt 1
            Spec.assertEqWith s "the Piker and the Giant grow" sizes (fmap Just [(5, 5), (4, 3), (6, 4), (2, 2), (1, 1)])

-- CR 702.58 graft, a static ability and a triggered one. Two printings make
-- rule 702.58a's clauses observable:
--
-- - Llanowar Reborn, a land with "Graft 1", bears the ability while being no
--   creature itself, so the counter it hands over cannot come back to it.
--
-- - Simic Initiate 0/0, "Graft 1", is the ENTRANT, and being a graft permanent
--   itself is what tests "ANOTHER creature": its own entry must not fire its
--   own ability.
--
-- (Cards checked against api.scryfall.com 2026-09-17.)
--
-- Every permanent ENTERS rather than being placed: S.addPermanent would stock
-- the counter by fixture and leave rule 702.58a's CR 614.1c row unproven.
--
-- Numbers all distinct: the graft is 1, the Goblin Piker a printed 2/1, the
-- Hill Giant a 3/3, and the Initiate a 0/0 that holds 2 counters once the move
-- lands.
graftSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
graftSpec s registry =
  let newestOnBattlefield name gs =
        Maybe.listToMaybe (reverse (filter (\oid -> fmap Face.name (Game.faceOf oid gs) == Just name) (Game.zoneMembers Zone.Battlefield S.alice gs)))
      plusOnes oid gs = Map.findWithDefault 0 CounterKind.PlusOnePlusOne (maybe Map.empty Object.counters (Game.lookupObject oid gs))
      -- Rule 702.58a's "you may", taken and declined. Pinned to the decision
      -- rather than searched for, so a mutation cannot be repaired by an answerer
      -- looking for a legal move.
      taking :: Prompt.Prompt r -> r
      taking p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Exercises
        _ -> S.identityAnswer p
      declining :: Prompt.Prompt r -> r
      declining p = case p of
        Prompt.ChooseOptional {} -> OptionalDecision.Declines
        _ -> S.identityAnswer p
      -- alice's hand holds the two creatures and a Plains; the Reborn has already
      -- entered, so rule 702.58a's replacement has run and its counter is on the
      -- land rather than put there by hand.
      grafted = do
        land <- S.printingOf s registry "Llanowar Reborn"
        plains <- S.printingOf s registry "Plains"
        piker <- S.printingOf s registry "Goblin Piker"
        giant <- S.printingOf s registry "Hill Giant"
        initiate <- S.printingOf s registry "Simic Initiate"
        let (landCard, g0) = S.addHandCard land S.alice (Setup.emptyGame S.bothPlayers)
            (pikerCard, g1) = S.addHandCard piker S.alice g0
            (giantCard, g2) = S.addHandCard giant S.alice g1
            (plainsCard, g3) = S.addHandCard plains S.alice g2
            (initiateCard, g4) = S.addHandCard initiate S.alice g3
            entered = S.runPure S.identityAnswer g4 (Event.changeZone Settle.none landCard Zone.Battlefield)
            -- RE-FOUND rather than tracked: CR 400.7 makes the permanent a NEW
            -- object, so the hand card's id names nothing on the battlefield. The
            -- Reborn is the only permanent there, and the first assertion below
            -- reads its counter, so a wrong id fails loudly rather than quietly.
            landId = Maybe.fromMaybe landCard (Maybe.listToMaybe (Game.zoneMembers Zone.Battlefield S.alice entered))
        pure (landId, pikerCard, giantCard, plainsCard, initiateCard, entered)
      -- The entrant arrives, CR 603.3 places what it triggered, and the ability
      -- resolves. `placed` stops one step short, where the CR 603.4 "if" has
      -- already decided whether anything reached the stack at all.
      placed :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
      placed answer oid gs = S.runPure answer gs (Event.changeZone Settle.none oid Zone.Battlefield >> Engine.settleForPriority)
      entersUnder :: (forall r. Prompt.Prompt r -> r) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
      entersUnder answer oid gs = S.runPure answer (placed answer oid gs) Stack.resolveTop
   in Spec.describe s "Graft" $ do
        -- The proving case, and both halves of rule 702.58a at once: the land came
        -- in carrying the counter, and the counter leaves it for the creature that
        -- entered.
        Spec.it s "CR 702.58a the land enters with its counter and hands it to an entering creature" $ do
          (landId, pikerCard, _, _, _, board) <- grafted
          Spec.assertEqWith s "CR 702.58a the land entered with one +1/+1 counter" (plusOnes landId board) 1
          let after = entersUnder taking pikerCard board
          case newestOnBattlefield (CardName.MkCardName $ Text.pack "Goblin Piker") after of
            Nothing -> Spec.assertFailure s "the Goblin Piker did not reach the battlefield"
            Just pikerId -> do
              Spec.assertEqWith s "CR 702.58a the counter is on the creature that entered" (plusOnes pikerId after) 1
              Spec.assertEqWith s "CR 702.58a and off the land it was moved from" (plusOnes landId after) 0
              Spec.assertEqWith s "so the printed 2/1 is a 3/2" (Projection.powerOf pikerId after, Projection.toughnessOf pikerId after) (Just 3, Just 2)
        -- THE PAIR ON THE COUNTER. The same board once the counter has gone: rule
        -- 702.58a's intervening "if" has nothing to find, so a second creature
        -- entering takes nothing and the first keeps what it has.
        Spec.it s "CR 603.4 with no counter left a second creature entering takes nothing" $ do
          (landId, pikerCard, giantCard, _, _, board) <- grafted
          let once = entersUnder taking pikerCard board
              after = entersUnder taking giantCard once
          case (newestOnBattlefield (CardName.MkCardName $ Text.pack "Goblin Piker") after, newestOnBattlefield (CardName.MkCardName $ Text.pack "Hill Giant") after) of
            (Just pikerId, Just giantId) -> do
              Spec.assertEqWith s "CR 603.4 the Hill Giant got no counter" (plusOnes giantId after) 0
              Spec.assertEqWith s "so it is the printed 3/3" (Projection.powerOf giantId after, Projection.toughnessOf giantId after) (Just 3, Just 3)
              Spec.assertEqWith s "the Goblin Piker kept the one it took" (plusOnes pikerId after) 1
              Spec.assertEqWith s "and the land is still empty" (plusOnes landId after) 0
              -- The proxy, after the behaviour: the "if" is checked as the
              -- trigger would be PLACED, so nothing reached the stack to decline.
              Spec.assertEqWith s "CR 603.4 no trigger was placed at all" (Foldable.length (TurnRegisters.stack (GameState.turn (placed taking giantCard once)))) 0
            _ -> Spec.assertFailure s "both creatures should have reached the battlefield"
        -- THE PAIR ON THE ANSWER. The first board with alice's one decision
        -- changed and nothing else: rule 702.58a's "you may" declined leaves the
        -- counter where it was.
        Spec.it s "CR 702.58a declining the may leaves the counter on the land" $ do
          (landId, pikerCard, _, _, _, board) <- grafted
          let after = entersUnder declining pikerCard board
          case newestOnBattlefield (CardName.MkCardName $ Text.pack "Goblin Piker") after of
            Nothing -> Spec.assertFailure s "the Goblin Piker did not reach the battlefield"
            Just pikerId -> do
              Spec.assertEqWith s "CR 702.58a the creature got nothing" (plusOnes pikerId after) 0
              Spec.assertEqWith s "and the land kept its counter" (plusOnes landId after) 1
              Spec.assertEqWith s "the trigger still reached the stack -- a declined may is not a fizzle" (Foldable.length (TurnRegisters.stack (GameState.turn (placed declining pikerCard board)))) 1
        -- THE PAIR ON THE ENTRANT'S TYPE. The first board with a LAND entering
        -- instead of a creature: rule 702.58a says "another CREATURE".
        Spec.it s "CR 702.58a a land entering does not fire it" $ do
          (landId, _, _, plainsCard, _, board) <- grafted
          let after = entersUnder taking plainsCard board
          Spec.assertEqWith s "CR 702.58a the land kept its counter" (plusOnes landId after) 1
          Spec.assertEqWith s "and nothing was placed" (Foldable.length (TurnRegisters.stack (GameState.turn (placed taking plainsCard board)))) 0
        -- "ANOTHER" doing real work. The entrant is itself a graft permanent, so
        -- two abilities see one entry: the Reborn's fires, and the Initiate's own
        -- does not, it being no "another" to itself. The counters cannot tell
        -- those apart -- CR 122.5 forbids a move from an object to itself either
        -- way -- so the count of what alice was asked is the discriminator, and
        -- the board's reading of it is the 2/2.
        Spec.it s "CR 702.58a an entering graft permanent does not trigger its own ability" $ do
          (landId, _, _, _, initiateCard, board) <- grafted
          let after = entersUnder taking initiateCard board
          Spec.assertEqWith s "CR 702.58a exactly one ability triggered" (Foldable.length (TurnRegisters.stack (GameState.turn (placed taking initiateCard board)))) 1
          case newestOnBattlefield (CardName.MkCardName $ Text.pack "Simic Initiate") after of
            Nothing -> Spec.assertFailure s "the Simic Initiate did not reach the battlefield"
            Just initiateId -> do
              Spec.assertEqWith s "CR 702.58a it holds its own counter and the land's" (plusOnes initiateId after) 2
              Spec.assertEqWith s "so the printed 0/0 is a 2/2" (Projection.powerOf initiateId after, Projection.toughnessOf initiateId after) (Just 2, Just 2)
              Spec.assertEqWith s "and the land handed its one over" (plusOnes landId after) 0

-- CR 702.101a's extort, on Syndic of Tithes, whose whole text is extort, so
-- nothing else on the card can move a life total.
--
-- Its gameplay legs are data/scenarios/keyword-trigger/cr-702-101a-*.json.
extortSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
extortSpec s = Spec.describe s "Extort" $ do
  -- CR 702.101b: "If a permanent has multiple instances of extort, each
  -- triggers separately." Asked of the mint, as prowess' 702.108b is: no
  -- card here prints extort twice and nothing grants it.
  Spec.it s "CR 702.101b each instance of extort is its own ability" $ do
    Spec.assertEqWith s "extort held twice is two abilities" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Extort 2)) (fmap (Keyword.mintedTriggerBy Keyword.Type.Extort) [Keyword.extort, Keyword.extort])
    Spec.assertEqWith s "and held once is one" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Extort 1)) (fmap (Keyword.mintedTriggerBy Keyword.Type.Extort) [Keyword.extort])

-- CR 702.191a's increment, on Hungry Graffalon 3/4. The body makes the two
-- spells discriminating: FOUR mana clears the power and THREE clears neither,
-- so a comparison that read ">=" rather than rule 702.191a's ">" fires on both.
--
-- Boil, {3}{R}, is the four-mana spell and Trumpet Blast, {2}{R}, the
-- three-mana one. Neither moves anything an assertion here reads: nobody here
-- controls an Island and nobody is attacking.
incrementSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
incrementSpec s _ =
  Spec.describe s "Increment" $ do
    -- CR 702.191b: "If a creature has multiple instances of increment, each
    -- one triggers separately." Asked of the mint, as rule 702.101b's is.
    Spec.it s "CR 702.191b each instance of increment is its own ability" $ do
      Spec.assertEqWith s "increment held twice is two abilities" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Increment 2)) (fmap (Keyword.mintedTriggerBy Keyword.Type.Increment) [Keyword.increment, Keyword.increment])
      Spec.assertEqWith s "and held once is one" (Keyword.triggeredAbilitiesOf (Map.singleton Keyword.Type.Increment 1)) (fmap (Keyword.mintedTriggerBy Keyword.Type.Increment) [Keyword.increment])

-- CR 702.59a's recover, on Sun's Bounty, whose whole non-keyword text is one
-- GainLife.
--
-- Its gameplay legs are data/scenarios/keyword-trigger/cr-702-59a-*.json.
recoverSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
recoverSpec s = Spec.describe s "Recover" $ do
  -- The roster, asked directly: rule 702.59a states no per-instance clause,
  -- so the graveyard mint reads the DISTINCT keywords and a card holding
  -- recover once contributes one ability.
  Spec.it s "CR 702.59a the graveyard roster mints it" $ do
    let cost = Cost.MkCost Nothing []
    Spec.assertEqWith s "recover is on the graveyard roster" (Keyword.graveyardTriggeredAbilitiesOf Set.empty (Set.singleton (Keyword.Type.Recover cost))) [Keyword.recover cost]
    Spec.assertEqWith s "and on none of the others" (Keyword.handTriggeredAbilitiesOf (Set.singleton (Keyword.Type.Recover cost)) <> Keyword.exileTriggeredAbilitiesOf (Map.singleton (Keyword.Type.Recover cost) 1)) []

-- CR 702.62a / 113.2c: the exile roster mints suspend's pair once per
-- instance. Two instances of ONE keyword (two "it gains suspend" grants) are
-- one key held twice, which no board in data/cards/ reaches (Frie, Displaced
-- in Time, is absent); the printed-plus-granted board is
-- data/scenarios/suspend/cr-113-2c-two-suspends-on-one-card-each-tick-down-and-each-offer-the-cast.json.
suspendSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
suspendSpec s = Spec.describe s "Suspend" $ do
  Spec.it s "CR 113.2c a suspend held twice mints two pairs" $ do
    let granted = Keyword.Type.Suspend Nothing
        pair = [Keyword.timeCounterUpkeep, Keyword.suspendLastCounter granted]
    Spec.assertEqWith s "held once is one pair" (Keyword.exileTriggeredAbilitiesOf (Map.singleton granted 1)) pair
    Spec.assertEqWith s "held twice is two" (Keyword.exileTriggeredAbilitiesOf (Map.singleton granted 2)) (pair <> pair)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Event.Trigger" $ do
  cascadeSpec s registry
  rippleSpec s registry
  stormSpec s registry
  replicateSpec s registry
  casualtySpec s registry
  gravestormSpec s
  conspireSpec s registry
  demonstrateSpec s registry
  echoSpec s registry
  exploitSpec s registry
  championSpec s registry
  soulbondSpec s registry
  graftSpec s registry
  poisonousSpec s registry
  ingestSpec s registry
  annihilatorSpec s registry
  battleCrySpec s registry
  extortSpec s
  incrementSpec s registry
  recoverSpec s
  suspendSpec s
  selfBlocksSpec s registry
  selfBlocksAtLeastSpec s registry
  selfBlocksOneOrMoreSpec s registry
  creatureBecomesBlockedByAtLeastSpec s registry
  selfBlocksCreatureSpec s registry
  selfAttacksUnblockedSpec s registry
