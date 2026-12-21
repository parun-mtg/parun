{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Combat over attack targets other than a player (CR 508.1) and
-- the defending player they imply: planeswalkers, battles, shared blockers,
-- last-known and split defenders, Soul Snare and Meandering Towershell. Split out of Parun.CombatEffectSpec, which keeps the machinery.
module Parun.PlaneswalkerCombatSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.CombatEffectSpec as CombatEffectSpec
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- CR 508.4: "If a creature is put onto the battlefield attacking, its controller
-- chooses which defending player ... it's attacking ... Such creatures are
-- 'attacking' but, for the purposes of trigger events and effects, they never
-- 'attacked'."
--
-- Hanweir Garrison is the producer here: "Whenever this creature attacks,
-- create two 1/1 red Human creature tokens that are tapped and attacking."
putOntoBattlefieldAttackingSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
putOntoBattlefieldAttackingSpec s registry = Spec.describe s "PutOntoBattlefieldAttacking" $ do
  Spec.it s "CR 508.3a the tokens are attacking, and the attack trigger fired only for the Garrison" $ do
    -- THE discriminating case, and the one a naive implementation gets
    -- wrong: CR 508.3a's "such abilities won't trigger if a creature is put
    -- onto the battlefield attacking", and CR 508.4's "such creatures are
    -- 'attacking' but ... they never 'attacked'". An engine that put the
    -- tokens into combat by routing them through the declaration would
    -- record them here, and every "whenever a creature attacks" ability
    -- would then fire for the tokens as well.
    --
    -- Two Garrisons, so the assertion is a LIST and not a singleton: a
    -- declaration really does record one entry per creature, which is what
    -- makes the tokens' absence a fact about the tokens rather than about
    -- the shape of the log.
    garrison <- S.printingOf s registry "Hanweir Garrison"
    let (gs, mine, _) = S.combatBoardOf [garrison, garrison] []
        atBlockers = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) S.aggressiveAnswer gs
        tokens = S.tokensOf atBlockers
        attackers = Combat.Type.attackers (TurnRegisters.combat (GameState.turn atBlockers))
    Spec.assertEqWith s "each Garrison's trigger fired once: four tokens" (Foldable.length tokens) 4
    Spec.assertEqWith s "all six creatures are attacking" (Map.size attackers) 6
    Spec.assertEqWith s "but only the two Garrisons were DECLARED" (S.attackerDeclarationsOf atBlockers) mine
    Foldable.traverse_ (\oid -> Spec.assertBool s (Foldable.notElem oid (S.attackerDeclarationsOf atBlockers)) "no token was declared") tokens

-- CR 306.6 / CR 508.1b: attacking a planeswalker, through Jace Beleren.
--
-- Jace Beleren is the whole board on bob's side: {1}{U}{U} Legendary
-- Planeswalker -- Jace, with printed loyalty 3, which is what makes every
-- assertion here arithmetic rather than a threshold nobody can miss -- a 2/1
-- Goblin Piker takes two of the three (CR 306.8), and two of them take all three
-- and reach CR 704.5i.
--
-- PlaneswalkerSpec covers the card itself, including CR 306.5b's entry
-- replacement; the counters here are placed as a state fixture, because a
-- combat board cannot reach the sorcery-speed cast that would place them.
jaceBoard :: Printing.Printing -> [Printing.Printing] -> (GameState.GameState, [ObjectId.ObjectId], ObjectId.ObjectId)
jaceBoard jace mine =
  let (gs, ours, theirs) = S.combatBoardOf mine [jace]
   in case theirs of
        [jaceId] -> (S.addCounter CounterKind.Loyalty 3 jaceId gs, ours, jaceId)
        -- Unreachable (combatBoardOf returns one id per printing), and total
        -- rather than an `error`: S.noSource names no object, so a fixture that
        -- somehow got here fails the first assertion instead of the suite.
        _ -> (gs, ours, S.noSource)

-- Record every CR 508.1b announcement the engine asks for -- the creature and the
-- options it was offered -- and answer it with the planeswalker. The prompt is
-- elided at one candidate, so an empty log is the assertion that nothing was
-- asked.
announcementLog :: Prompt.Prompt r -> State.State [(ObjectId.ObjectId, [AttackTarget.AttackTarget])] r
announcementLog p = case p of
  Prompt.ChooseAttackTarget _ _ oid options -> do
    State.modify' (\seen -> seen <> [(oid, NonEmpty.toList options)])
    pure (CombatEffectSpec.attackThePlaneswalker p)
  _ -> pure (CombatEffectSpec.attackThePlaneswalker p)

-- Declare attackers under the recording interpreter, keeping the log.
announcementsFor :: GameState.GameState -> [(ObjectId.ObjectId, [AttackTarget.AttackTarget])]
announcementsFor gs = State.execState (Engine.runGame announcementLog gs (Combat.declareAttackers S.manaPerformer S.alice)) []

planeswalkerAttackSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
planeswalkerAttackSpec s registry = Spec.describe s "AttackingAPlaneswalker" $ do
  -- The pair that makes the announcement a choice: ONE board, two interpreters,
  -- two different games. An engine that answered CR 508.1b for the player could
  -- not produce both lines.
  Spec.it s "CR 508.1b both answers are reachable: the same board, attacked the other way" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    jace <- S.printingOf s registry "Jace Beleren"
    let (gs, _, jaceId) = jaceBoard jace [piker]
        atJace = S.runCombat CombatEffectSpec.attackThePlaneswalker gs
        atBob = S.runCombat S.aggressiveAnswer gs
    Spec.assertEqWith s "attacking Jace: bob is untouched" (S.lifeOf S.bob atJace) (Just 20)
    Spec.assertEqWith s "attacking Jace: two counters gone" (S.counterOf CounterKind.Loyalty jaceId atJace) 1
    Spec.assertEqWith s "attacking bob: he takes two" (S.lifeOf S.bob atBob) (Just 18)
    Spec.assertEqWith s "attacking bob: Jace keeps all three" (S.counterOf CounterKind.Loyalty jaceId atBob) 3
  -- The regression guard, and the elision: CR 508.1b calls for no announcement
  -- when the defending player controls no planeswalker, so the engine must not
  -- ask -- and the board must play exactly as it did before the prompt existed.
  Spec.it s "CR 508.1b with no planeswalker the announcement is not asked at all" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, _) = S.combatBoardOf [piker, piker] []
    Spec.assertEqWith s "nothing was asked" (announcementsFor gs) []
    Spec.assertEqWith s "and the two Pikers still connect for 4" (S.lifeOf S.bob (S.runCombat CombatEffectSpec.attackThePlaneswalker gs)) (Just 16)

-- Run whole combat steps under a MONADIC interpreter, so an assignment prompt can
-- be recorded as well as answered. S.runCombat's interpreter is pure and cannot
-- report what it was offered, and what CR 702.19c is about is the shape of the
-- offer.
runCombatLogging ::
  (forall r. Prompt.Prompt r -> State.State [Map.Map Recipient.Recipient Natural.Natural] r) ->
  GameState.GameState ->
  (GameState.GameState, [Map.Map Recipient.Recipient Natural.Natural])
runCombatLogging answer gs0 =
  let go n g =
        if n <= (0 :: Int) || Maybe.isJust (GameState.result g) || not (S.inCombatPhase (TurnRegisters.phase (GameState.turn g)))
          then pure g
          else do
            (_, next) <- Engine.runGame answer g Engine.runStep
            go (n - 1) next
   in State.runState (go 24 gs0) []

-- Record every CR 702.19b/702.19c threshold map the engine offers, answering
-- with one pinned division PER ASSIGNING CREATURE, which is what a board with
-- two of them needs: a division picked by searching the offer for a
-- legal one would find another after the engine's check moved, and the case would
-- stay green while proving nothing. An unlisted creature is answered with the
-- empty division, which never totals its power and so assigns nothing.
-- `recorded` picks what is logged of each offer's thresholds and paid map:
-- `const` for the thresholds.
pinnedAssignments ::
  (Map.Map Recipient.Recipient Natural.Natural -> Map.Map Recipient.Recipient Natural.Natural -> Map.Map Recipient.Recipient Natural.Natural) ->
  (forall a. Prompt.Prompt a -> a) ->
  [(ObjectId.ObjectId, Map.Map Recipient.Recipient Natural.Natural)] ->
  Prompt.Prompt r ->
  State.State [Map.Map Recipient.Recipient Natural.Natural] r
pinnedAssignments recorded base answers p = case p of
  Prompt.AssignCombatDamage _ _ source thresholds paid _ _ -> do
    State.modify' (\seen -> seen <> [recorded thresholds paid])
    pure (Maybe.fromMaybe Map.empty (List.lookup source answers))
  _ -> pure (base p)

-- CR 702.19c / CR 702.19e / CR 702.19f: trample over planeswalkers, through
-- Thrasta, Tempest's Roar -- the only card that prints it.
--
-- A 7/7 into a 3-loyalty Jace Beleren, so the three numbers the rule turns on --
-- power, loyalty, and the 4 that spills past it -- are all distinct and no two
-- readings of CR 702.19c land on the same board.
--
-- "That planeswalker's controller" and "the defending player" are one seat on the
-- two-seat boards, which is what keeps the arithmetic above about CR 702.19c and
-- nothing else. The last case is the three-seat board where they come apart, and
-- CR 802.2a is the rule it reads.
--
-- Thrasta's cost reduction is implemented and dormant here: nothing is cast on
-- these boards, so CR 601.2f is never reached. Parun.CostSpec is where it is
-- proved.
--
-- Its hexproof clause is dormant for a different reason:
-- S.combatBoardOf puts Thrasta onto the battlefield without a zone change, so
-- Quantity.EnteredThisTurn reads 0 and the CR 604.2 gate is shut. Parun.ConditionSpec
-- is where the clause is proved.
trampleOverPlaneswalkersSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
trampleOverPlaneswalkersSpec s registry = Spec.describe s "TrampleOverPlaneswalkers" $ do
  -- Replay.defaultAnswer with no blocker offered: all 7 onto Jace, the first
  -- gate, which is well formed and clears it, so nothing is asked again and
  -- nothing spills to bob.
  Spec.it s "CR 510.1e the default division of an unblocked Thrasta is a legal one" $ do
    thrasta <- S.printingOf s registry "Thrasta, Tempest's Roar"
    jace <- S.printingOf s registry "Jace Beleren"
    let (gs, _, jaceId) = jaceBoard jace [thrasta]
        defaulting :: Prompt.Prompt a -> a
        defaulting p = case p of
          Prompt.AssignCombatDamage {} -> Replay.defaultAnswer p
          _ -> CombatEffectSpec.attackThePlaneswalker p
        after = S.runCombat defaulting gs
    Spec.assertBool s (not (Set.member jaceId (GameState.battlefield after))) "Jace took the default's 7 and is buried"
    Spec.assertEqWith s "and bob took none of it" (S.lifeOf S.bob after) (Just 20)

-- CR 702.19b's last sentence, the twin of CR 702.19c's above: "when checking for
-- assigned lethal damage, take into account damage already marked on the creature
-- and damage from other creatures that's being assigned during the same combat
-- damage step". The second half needs ONE creature blocking TWO attackers, which
-- is Palace Guard's "can block any number of creatures" (CR 509.1a, through
-- Parun.Engine.BlockPermission).
--
-- Two cases, for the rule's two consumers: the CHECK on a division (below) and
-- the elision that decides whether a division is asked for at all (after it).
blockingAll :: [ObjectId.ObjectId] -> Prompt.Prompt a -> a
blockingAll attackers = blockingAs (const (Set.fromList attackers))

-- Each blocker blocking the attackers `blocks` names for it.
blockingAs :: (ObjectId.ObjectId -> Set.Set ObjectId.ObjectId) -> Prompt.Prompt a -> a
blockingAs blocks p = case p of
  Prompt.DeclareBlockers _ _ blockers _ -> Map.fromList (fmap (\(b, _) -> (b, blocks b)) blockers)
  _ -> S.aggressiveAnswer p

sharedBlockerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
sharedBlockerSpec s registry = Spec.describe s "SharedBlocker" $ do
  -- CR 702.2c inside CR 702.19b's last sentence: the OTHER creature's damage is
  -- deathtouch damage, so it counts toward the shared Guard's bar as LETHAL and
  -- not as its face value of 1. Typhoid Rats (1/1 deathtouch) and Panglacial Wurm
  -- (9/5 trample) into the 1/4 Guard: the Rats' 1 is all the bar the Wurm has to
  -- wait on, so the Wurm's whole 9 may spill past.
  --
  -- The pair is ONE difference -- whether the first attacker has deathtouch --
  -- with Llanowar Elves as the 1/1 that does not (its mana ability is out of
  -- reach: an attacking creature is tapped). Same seats, same blocks, the same
  -- pinned division for the Wurm, and the same offer asserted on both, so what
  -- moves is the CHECK.
  --
  -- The two readings differ by exactly the Guard's remaining toughness: 9 through
  -- against 6, since without deathtouch the Wurm owes the Guard 4 - 1 = 3 first.
  -- The third board below spends that 3 to show it, so the negative's 20 is not
  -- the only thing separating them and no board is a coincidence of the others.
  Spec.it s "CR 702.2c another creature's deathtouch damage is lethal on the shared blocker" $ do
    rats <- S.printingOf s registry "Typhoid Rats"
    elves <- S.printingOf s registry "Llanowar Elves"
    wurm <- S.printingOf s registry "Panglacial Wurm"
    guard <- S.printingOf s registry "Palace Guard"
    let board first =
          let (gs, mine, theirs) = S.combatBoardOf [first, wurm] [guard]
              (firstId, wurmId) = case mine of [f, w] -> (f, w); _ -> (S.noSource, S.noSource)
              guardId = case theirs of [g] -> g; _ -> S.noSource
           in (gs, firstId, wurmId, guardId)
        (deadly, ratsId, deadlyWurm, deadlyGuard) = board rats
        (plain, elvesId, plainWurm, plainGuard) = board elves
        -- Nothing at all on the Guard from the Wurm: with the bar met by the
        -- Rats' deathtouch there is no floor left to pay, which is the whole
        -- difference between the readings.
        spillItAll wurmId guardId =
          [ (wurmId, Map.fromList [(Recipient.ToCreature guardId, 0), (Recipient.ToPlayer S.bob, 9)]),
            -- CR 510.1d: the Guard's own 1 power, pinned onto the Wurm, which
            -- survives it either way -- so the Guard is the only creature whose
            -- fate the boards can disagree about.
            (guardId, Map.singleton (Recipient.ToCreature wurmId) 1)
          ]
        -- The same board, paying the bar down by the numbers instead: 1 + 3 is the
        -- Guard's whole 4 and 6 is what is left to spill.
        payTheBar =
          [ (plainWurm, Map.fromList [(Recipient.ToCreature plainGuard, 3), (Recipient.ToPlayer S.bob, 6)]),
            (plainGuard, Map.singleton (Recipient.ToCreature plainWurm) 1)
          ]
        -- Both divisions the step asks for, in the order it asks them: the Wurm
        -- over the Guard and bob (CR 702.19b), then the Guard's own 1 over the two
        -- creatures it blocks (CR 510.1d).
        offers firstId wurmId guardId =
          [ Map.fromList [(Recipient.ToCreature guardId, 4), (Recipient.ToPlayer S.bob, 0)],
            Map.fromList [(Recipient.ToCreature firstId, 0), (Recipient.ToCreature wurmId, 0)]
          ]
        (withDeathtouch, deadlyOffered) =
          runCombatLogging (pinnedAssignments const (blockingAll [ratsId, deadlyWurm]) (spillItAll deadlyWurm deadlyGuard)) deadly
        (without, plainOffered) =
          runCombatLogging (pinnedAssignments const (blockingAll [elvesId, plainWurm]) (spillItAll plainWurm plainGuard)) plain
        (paid, _) = runCombatLogging (pinnedAssignments const (blockingAll [elvesId, plainWurm]) payTheBar) plain
    -- The OFFER is unchanged: a threshold is the blocker's own toughness-minus-
    -- marked bar (Damage.lethalFrom), and CR 702.2c reaches the CHECK, which
    -- is not settled until the whole step is announced.
    Spec.assertEqWith
      s
      "the Wurm is offered the Guard's whole bar of 4"
      deadlyOffered
      (offers ratsId deadlyWurm deadlyGuard)
    -- Without deathtouch the Wurm's division is illegal, so CR 510.1e asks it
    -- again before the Guard's.
    Spec.assertEqWith
      s
      "and the same offer without deathtouch, asked again"
      plainOffered
      (take 1 (offers elvesId plainWurm plainGuard) <> offers elvesId plainWurm plainGuard)
    Spec.assertEqWith s "CR 702.2c: the Rats' 1 is lethal, so all 9 reach bob" (S.lifeOf S.bob withDeathtouch) (Just 11)
    Spec.assertBool s (not (Set.member deadlyGuard (GameState.battlefield withDeathtouch))) "CR 704.5h: the Guard took deathtouch damage"
    Spec.assertBool s (Set.member ratsId (GameState.battlefield withDeathtouch)) "the Rats took none of the Guard's damage and live"
    -- Without deathtouch that 1 is a plain 1, the Guard is 3 short, and the
    -- Wurm's division, repeated when asked again, assigns nothing at all.
    Spec.assertEqWith s "1 of plain damage leaves the bar unmet, so the Wurm assigns nothing" (S.lifeOf S.bob without) (Just 20)
    Spec.assertBool s (Set.member plainGuard (GameState.battlefield without)) "and the Guard survives on 1 damage"
    -- The same board paying that 3: the most that can reach bob without deathtouch.
    Spec.assertEqWith s "paying the bar by the numbers costs the Wurm exactly 3" (S.lifeOf S.bob paid) (Just 14)
    Spec.assertBool s (not (Set.member plainGuard (GameState.battlefield paid))) "CR 704.5g: 1 + 3 is the Guard's whole toughness"

-- Aim a spell's every target slot at one object, whatever Recipient arm names it.
-- The filter rather than a built Recipient, so the answer is drawn from what the
-- engine offered.
aimedAtObject :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimedAtObject oid p = case p of
  Prompt.ChooseTargets _ _ _ sets ->
    fmap (\(_, candidates) -> Set.filter (\r -> Recipient.objectOf r == Just oid) candidates) sets
  _ -> S.identityAnswer p

-- CR 802.2a: alice attacks CAROL's Jace Beleren with a Bog Wraith at three seats,
-- with both opponents defending (CR 802.2, the default option). bob is FIRST in CR
-- 802.4's APNAP order, so an engine folding "a defending player" onto the group's
-- head answers bob where the rule answers carol.
--
-- Bog Wraith is "Creature -- Wraith 3/3, Swampwalk" and nothing else, so CR 702.14c
-- is exactly an ability of an attacking creature referring to a defending player
-- and no other text is in play. `bobsLand` and `carolsLand` are the ONE thing the
-- two cases below differ in.
splitDefenderJaceBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  String ->
  String ->
  m (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
splitDefenderJaceBoard s registry bobsLand carolsLand = do
  bogWraith <- S.printingOf s registry "Bog Wraith"
  piker <- S.printingOf s registry "Goblin Piker"
  jace <- S.printingOf s registry "Jace Beleren"
  bobs <- S.printingOf s registry bobsLand
  carols <- S.printingOf s registry carolsLand
  let (gs0, ours, _, hers) = S.threePlayerCombat [bogWraith] [piker, bobs] [jace, carols, piker]
  case (ours, hers) of
    ([wraith], [jaceId, _, blocker]) -> do
      let staged = S.addCounter CounterKind.Loyalty 3 jaceId gs0
          settled = S.runPure S.identityAnswer staged (Engine.runTurnBasedActions (Phase.Combat CombatStep.BeginningOfCombat))
       in pure (S.runPure CombatEffectSpec.attackThePlaneswalker settled (Combat.declareAttackers S.manaPerformer S.alice), wraith, blocker, jaceId)
    _ -> Spec.assertFailure s "fixture should give alice a Wraith and carol a Jace and a blocker"

-- CR 802.2a: with several defending players, "a defending player" is resolved per
-- attacking creature from what that creature is attacking -- never off the head of
-- the group. The planeswalker arm is what this proves; Parun.BattleSpec's own
-- "CR 802.2a" pair is the battle arm's.
splitDefenderSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
splitDefenderSpec s registry = Spec.describe s "SplitDefendingPlayer" $ do
  let blocks blocker wraith = Combat.legalBlockDeclaration S.carol (Map.singleton blocker (Set.singleton wraith))
      blockOf pid blocker attacker = Combat.legalBlockDeclaration pid (Map.singleton blocker (Set.singleton attacker))
  Spec.it s "CR 802.2a the swampwalking attacker reads the planeswalker's controller, not the first defending player" $ do
    -- bob holds the Swamp and carol the Island. Carol controls the attacked
    -- Jace, so CR 702.14c asks about HER lands and the block is legal; an engine
    -- answering bob finds his Swamp and calls it illegal.
    (gs, wraith, blocker, jaceId) <- splitDefenderJaceBoard s registry "Swamp" "Island"
    Spec.assertBool s (blocks blocker wraith gs) "CR 702.14c carol has no Swamp, so her block is legal"
    -- The premises, after the gameplay assertion so neither can absorb a
    -- mutation of it: two defending players with bob at the head, and the Wraith
    -- really attacking carol's Jace.
    Spec.assertEqWith s "CR 802.2 both opponents defend, bob first" (Combat.Type.defenders (TurnRegisters.combat (GameState.turn gs))) [S.bob, S.carol]
    Spec.assertEqWith
      s
      "and the Wraith is attacking carol's Jace"
      (Map.lookup wraith (Combat.Type.attackers (TurnRegisters.combat (GameState.turn gs))))
      (Just (AttackTarget.OfPlaneswalker jaceId))
    Spec.assertEqWith s "which carol controls" (Projection.controllerOf jaceId gs) (Just S.carol)
  Spec.it s "CR 702.14c and the same board with the lands swapped stops that block" $ do
    -- THE FALSIFIER, differing in one thing: carol now holds the Swamp. Without
    -- it the case above would pass on an engine that had lost swampwalk
    -- altogether rather than one that reads the right seat.
    (gs, wraith, blocker, _) <- splitDefenderJaceBoard s registry "Island" "Swamp"
    Spec.assertBool s (not (blocks blocker wraith gs)) "CR 702.14c carol's own Swamp stops her block"
  -- CR 506.4c's creature at three seats: Jace is buried after the declaration,
  -- so the Piker "continues to be an attacking creature, although it is not
  -- attacking any player, planeswalker, or battle. It may be blocked." By whom
  -- is CR 802.2a -- the controller of the planeswalker it was attacking before
  -- the removal -- and CR 802.4a then bars everyone else. Before that reading
  -- the engine offered the creature to EVERY defending player, so bob's block
  -- here judged legal; an engine offering it to nobody fails carol's.
  --
  -- bob's block is judged FIRST: it is the assertion the fold-onto-everyone
  -- reading fails, and carol's would pass under it.
  Spec.it s "CR 802.4a once the planeswalker is gone, only ITS controller may block the creature attacking nothing" $ do
    (gs, attacker, bobs, carols, jaceId) <- removedJaceBlockBoard s registry True
    Spec.assertBool s (not (blockOf S.bob bobs attacker gs)) "CR 802.4a: the Piker is attacking neither bob, a planeswalker he controls nor a battle he protects, so his block is illegal"
    Spec.assertBool s (blockOf S.carol carols attacker gs) "CR 506.4c / CR 802.2a: carol controlled the Jace it was attacking, so her block is legal"
    -- The premises, after the gameplay assertions so neither can absorb a
    -- mutation of them.
    Spec.assertBool s (not (S.onBattlefield jaceId gs)) "CR 704.5i: the Bolt's 3 took all of Jace's loyalty"
    Spec.assertBool s (Map.member attacker (Combat.Type.attackers (TurnRegisters.combat (GameState.turn gs)))) "CR 506.4c: still an attacking creature"
    Spec.assertEqWith s "CR 802.2 both opponents defend, bob first" (Combat.Type.defenders (TurnRegisters.combat (GameState.turn gs))) [S.bob, S.carol]
    Spec.assertEqWith s "CR 802.4b: the Piker is on carol's list alone" (fmap (\d -> Combat.attackersOn d gs) [S.bob, S.carol]) [[], [attacker]]

-- CR 506.4c at three seats: alice attacks CAROL's Jace Beleren with a Goblin
-- Piker, both opponents defend (CR 802.2, the default option), and each holds a
-- Goblin Piker to block with. With `bolted`, alice's Lightning Bolt buries Jace
-- after the declaration -- CR 506.4's "leaves the battlefield", by CR 704.5i --
-- so the attacker is attacking nothing. `bolted` is the ONE thing the two cases
-- above differ in.
--
-- Plain Pikers on every side, so no ability of the attacker refers to a
-- defending player and the block is judged on CR 802.4a alone.
removedJaceBlockBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  Bool ->
  m (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
removedJaceBlockBoard s registry bolted = do
  piker <- S.printingOf s registry "Goblin Piker"
  mountain <- S.printingOf s registry "Mountain"
  jace <- S.printingOf s registry "Jace Beleren"
  bolt <- S.printingOf s registry "Lightning Bolt"
  let (gs0, ours, yours, hers) = S.threePlayerCombat [piker, mountain] [piker] [jace, piker]
  case (ours, yours, hers) of
    ([attacker, _], [bobs], [jaceId, carols]) -> do
      let (boltId, gs1) = S.addHandCard bolt S.alice gs0
          staged = S.addCounter CounterKind.Loyalty 3 jaceId gs1
          settled =
            Game.overTurn
              ( \registers ->
                  registers
                    { TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
                      TurnRegisters.priority = Just S.alice
                    }
              )
              (S.runPure S.identityAnswer staged (Engine.runTurnBasedActions (Phase.Combat CombatStep.BeginningOfCombat)))

          declared = S.runPure CombatEffectSpec.attackThePlaneswalker settled (Combat.declareAttackers S.manaPerformer S.alice)
          burned = S.settleSba (S.runPure (aimedAtObject jaceId) declared (do S.cast S.alice boltId; Stack.resolveTop))
      pure (if bolted then burned else declared, attacker, bobs, carols, jaceId)
    _ -> Spec.assertFailure s "fixture should give alice a Piker and a Mountain, bob a Piker, and carol a Jace and a Piker"

-- CR 508.4 / CR 508.3a / CR 508.8, through the one card in the pool that puts a
-- creature onto the battlefield attacking WITHOUT anything having been declared.
--
-- Meandering Towershell {3}{G}{G} -- Creature -- Turtle 5/9: "Islandwalk.
-- Whenever this creature attacks, exile it. Return it to the battlefield under
-- your control tapped and attacking at the beginning of the declare attackers
-- step on your next turn."
--
-- Hanweir Garrison, the group above, cannot reach either of the two rules these
-- cases are about. Its tokens arrive only because the Garrison itself was
-- declared, so CR 508.8's second clause is never in question there; and a token
-- can never fire a GARRISON's own attack trigger, so CR 508.3a's "including its
-- own triggered ability" has no falsifier there either. The Towershell is both:
-- it returns on a turn its controller declares nothing, and the ability that
-- must not fire is its own.
towershellSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
towershellSpec s registry = Spec.describe s "MeanderingTowershell" $ do
  let boardWith theirs = do
        towershell <- S.printingOf s registry "Meandering Towershell"
        island <- S.printingOf s registry "Island"
        pure (towershellBoard towershell island theirs)
      boardOf = boardWith []
      towershellName = CardName.MkCardName $ Text.pack "Meandering Towershell"
  Spec.it s "CR 508.3a whole card: attacking exiles it, so CR 506.4 leaves it dealing no damage" $ do
    (gs, ours) <- boardOf
    let atBlockers = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) S.aggressiveAnswer gs
    Spec.assertEqWith s "it was declared as an attacker" (S.attackerDeclarationsOf atBlockers) [ours]
    Spec.assertEqWith s "and its own trigger exiled it" (S.countOnBattlefieldByName towershellName S.alice atBlockers) 0
    Spec.assertEqWith s "it is the one card in exile" (Set.size (GameState.exile atBlockers)) 1
    -- CR 508.8's FIRST clause is historical (CR 508.1k), so the two steps stay
    -- even though the attacker is gone -- the same fact TurnSpec's Ray of
    -- Command case pins, reached here by the card exiling itself.
    Spec.assertEqWith s "the declare blockers step was reached anyway" (TurnRegisters.phase (GameState.turn atBlockers)) (Phase.Combat CombatStep.DeclareBlockers)
    Spec.assertEqWith s "and one delayed ability is waiting" (Foldable.length (StoredEffects.delayedTriggers (GameState.stored atBlockers))) 1
    -- CR 506.4: the exiled Towershell left the battlefield, so it is no longer a
    -- live combat participant and deals no combat damage. The stale entry stays
    -- in the record on purpose (see Parun.Engine.Projection's filterReads); every
    -- combat-damage read filters it out by zone instead (Damage.onBattlefield).
    let afterDamage = runToTurnStep 1 Phase.PostcombatMain S.aggressiveAnswer gs
    Spec.assertEqWith s "a 5/9 that left combat deals nobody 5" (S.lifeOf S.bob afterDamage) (Just 20)

-- alice at her declare attackers step with one Meandering Towershell and bob
-- defending, both players holding a small library so the draw steps of the turns
-- these tests run through do not empty one (CR 104.3c).
--
-- The library cards are Islands, which is deliberate rather than filler: an
-- Island is the only land in the pool the Towershell's own islandwalk (CR
-- 702.14) reads, and a library is not the battlefield, so CR 702.14c's "the
-- defending player controls at least one land with the specified land type"
-- cannot see one there. A case that wants the evasion says so by putting an
-- Island in `theirs`, which is bob's BATTLEFIELD.
towershellBoard :: Printing.Printing -> Printing.Printing -> [Printing.Printing] -> (GameState.GameState, ObjectId.ObjectId)
towershellBoard towershell island theirs =
  let (base, ours, _) = S.combatBoardOf [towershell] theirs
      stock pid g = Foldable.foldl' (\h _ -> snd (S.addLibraryCard island pid h)) g [1 :: Int .. 6]
      gs = stock S.bob (stock S.alice base)
   in case ours of
        [oid] -> (gs, oid)
        -- Unreachable (combatBoardOf returns one id per printing), and total
        -- rather than an `error`: S.noSource names no object, so a fixture that
        -- somehow got here fails the first assertion instead of the whole suite.
        _ -> (gs, S.noSource)

-- runToStep's multi-turn twin: run whole steps until the board is at `phase` on
-- turn `turn`, WITHOUT running that step. Bounded so a bug cannot loop forever,
-- and it stops on a finished game so an empty library ends the run rather than
-- spinning.
runToTurnStep :: Natural.Natural -> Phase.Phase -> (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
runToTurnStep turn phase answer gs0 =
  let go n g =
        if n <= (0 :: Int)
          || Maybe.isJust (GameState.result g)
          || (TurnRegisters.turnNumber (GameState.turn g) == turn && TurnRegisters.phase (GameState.turn g) == phase)
          then g
          else go (n - 1) (snd (Engine.runGamePure answer g Engine.runStep))
   in go 64 gs0

-- How many of these permanents are still on the battlefield. What a test asks of
-- the lands to see a NON-MANA payment: a sacrificed land is gone (CR 701.21a),
-- where a spent Forest is merely tapped, so the two tolls leave different traces.
stillThere :: [ObjectId.ObjectId] -> GameState.GameState -> Int
stillThere oids gs = Foldable.length (filter (\oid -> Set.member oid (GameState.battlefield gs)) oids)

-- Set a seat's life directly, so a toll's life route can be priced against a
-- total the fixture chose. Parun.CoinSpec's `atLife`, duplicated rather than
-- hoisted.
atLife :: PlayerId.PlayerId -> Integer -> GameState.GameState -> GameState.GameState
atLife pid n gs =
  gs {GameState.players = Map.adjust (\p -> p {Player.life = n}) pid (GameState.players gs)}

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Combat" $ do
  putOntoBattlefieldAttackingSpec s registry
  towershellSpec s registry
  planeswalkerAttackSpec s registry
  trampleOverPlaneswalkersSpec s registry
  sharedBlockerSpec s registry
  splitDefenderSpec s registry
