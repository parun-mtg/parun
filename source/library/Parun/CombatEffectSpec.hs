{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Combat from the declaration outward: the set-shaped
-- declaration rules (CR 506.5, CR 508.1d bounds), the combat keywords that bite
-- after blockers (vigilance, first and double strike, trample), damage
-- assignment across planeswalkers and shared blockers, removal from combat (CR
-- 506.4), and the continuous effects that change control, type or text mid-combat.
-- The declaration and evasion half is Parun.CombatSpec, which describes under the
-- same name. Also Parun.Engine.AttackCost and Parun.Engine.BlockCost, whose only
-- consumer is Parun.Engine.Combat's CR 508.1d / CR 509.1c cost clause and CR
-- 508.1h / CR 509.1d total.
module Parun.CombatEffectSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- Declare attackers with everything, then hand back the state and the ids.
attacking :: [Printing.Printing] -> [Printing.Printing] -> (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId])
attacking mine theirs =
  let (gs, ours, yours) = S.combatBoardOf mine theirs
      after = snd (Engine.runGamePure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice))
   in (after, ours, yours)

-- An attacking board with a Lure attached to the first attacker.
luring :: Printing.Printing -> [Printing.Printing] -> [Printing.Printing] -> (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId])
luring lure mine theirs =
  let (gs, ours, yours) = attacking mine theirs
   in case ours of
        -- Unreachable: every caller passes at least one attacking printing.
        [] -> (gs, ours, yours)
        attacker : _ ->
          let (aura, withAura) = S.addPermanent lure S.alice gs
           in (S.attach aura attacker withAura, ours, yours)

-- A Curse of the Nightly Hunt attached to `who`, on a fresh combat board.
cursing :: Printing.Printing -> PlayerId.PlayerId -> [Printing.Printing] -> [Printing.Printing] -> (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId])
cursing curse who mine theirs =
  let (gs, ours, yours) = S.combatBoardOf mine theirs
   in (cursingBoard curse who gs, ours, yours)

-- The same Curse, attached to a board that already exists. What `cursing` is
-- built from, and what a board it cannot build -- `jaceBoard`'s, which needs its
-- planeswalker's loyalty counters placed first -- reaches for instead.
cursingBoard :: Printing.Printing -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
cursingBoard curse who gs =
  let (aura, withAura) = S.addPermanent curse S.alice gs
   in S.attachTo aura (Recipient.ToPlayer who) withAura

-- CR 508.1c read through CR 506.5, proved by Bonded Construct ("{1} Artifact
-- Creature -- Construct 2/1, This creature can't attack alone") -- the attacking
-- side's SET-SHAPED restriction, and the twin of menace's CR 702.111b scenarios in
-- data/scenarios/combat across the combat phase.
--
-- What makes it a different KIND of restriction from Pacifism's, and not merely a
-- narrower one: there is no answer to "may this creature attack?" at all. The
-- Construct may attack in some declarations and not in others, so it stays on CR
-- 508.1a's candidate list and the illegality is a property of the declaration.
-- The first assertion of every case below is that it is still offered, because
-- "the attack was refused" is also what a bug that drops it from the candidate
-- list produces -- and that bug would pass every negative assertion here.
--
-- The requirement cases are the subtle half. CR 508.1d's maximum is "the maximum
-- possible number of requirements that could be obeyed WITHOUT DISOBEYING ANY
-- RESTRICTIONS", and before this card no attacking restriction could take a
-- required creature's declaration away, so the maximum was always every
-- requirement at once. Under a Curse of the Nightly Hunt a lone Construct is
-- required to attack and forbidden to attack alone, and the maximum is zero.
attacksAloneSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
attacksAloneSpec s registry = Spec.describe s "AttacksAlone" $ do
  Spec.it s "CR 506.5 whole cards: a lone Construct sits out a real declare attackers step" $ do
    -- The gameplay-level case, through the priority loop and CR 703.4i's
    -- turn-based action rather than a direct call, with the interpreter that
    -- attacks with everything it is offered.
    --
    -- THREE boards, because two would not be enough. The Construct with a Piker
    -- connects for 4; the Construct alone is refused and bob takes nothing; the
    -- PIKER alone connects for 2, which is what rules out "a lone attacker never
    -- gets through" as the explanation of the middle board.
    bondedConstruct <- S.printingOf s registry "Bonded Construct"
    piker <- S.printingOf s registry "Goblin Piker"
    let (pair, mine, _) = S.combatBoardOf [bondedConstruct, piker] []
        (lone, _, _) = S.combatBoardOf [bondedConstruct] []
        (lonePiker, _, _) = S.combatBoardOf [piker] []
        after = S.runCombat S.aggressiveAnswer pair
        refused = S.runCombat S.aggressiveAnswer lone
        control = S.runCombat S.aggressiveAnswer lonePiker
    Spec.assertEqWith s "with company, bob takes four" (S.lifeOf S.bob after) (Just 16)
    Spec.assertEqWith s "and both were declared" (S.attackerDeclarationsOf after) mine
    Spec.assertEqWith s "alone, bob takes nothing" (S.lifeOf S.bob refused) (Just 20)
    Spec.assertEqWith s "and nothing was declared" (S.attackerDeclarationsOf refused) []
    Spec.assertEqWith s "while a lone PIKER connects for two" (S.lifeOf S.bob control) (Just 18)

-- CR 508.1c and CR 509.1b, proved by Silent Arbiter ("{4} Artifact Creature --
-- Construct 1/5, No more than one creature can attack each combat. No more than
-- one creature can block each combat.") -- the restriction that forbids a
-- declaration for its SIZE, and the third shape of combat restriction after
-- Pacifism's per-creature one and Bonded Construct's set-shaped one. Caverns of
-- Despair is the same restriction at a bound of TWO, which is the smallest bound
-- that makes CR 508.1d choose WHICH creatures rather than merely how many.
--
-- What makes it a different kind again from Bonded Construct's: that one NAMES
-- creatures and asks what the declaration holds, so a board of two of them
-- allows a two-creature attack (CR 508.1c's Example). This one names no creature
-- at all, so no Affected could carry it and no candidate list can hide it -- and
-- it is not scoped to its controller either, which the cases below prove by
-- putting the Arbiter on the DEFENDING player's battlefield and holding the
-- attacking player to one attacker.
--
-- The first assertion of every case is that the creatures are still OFFERED, on
-- attacksAloneSpec's terms: "the attack was refused" is also what a bug that
-- subtracted them from CR 508.1a's or CR 509.1a's candidate list produces, and
-- that bug would pass every negative assertion here.
--
-- The empty declaration is asserted LEGAL wherever no requirement is in force,
-- because "no more than one" is a ceiling and not a quota: a reading of the bound
-- as "exactly one" passes every other assertion in the first case.
--
-- The Crawlspace cases are CR 802.3a's OTHER sentence: a bound scoped to one
-- seat, which every case before them is the unscoped counterpart of. Those
-- naming carol need three seats, and say why at the site.
-- The Tomik cases scope it to one planeswalker.
--
-- The Charging Rhino cases are the blocking side's scope: a bound counted
-- separately against each attacker it names.
boundedDeclarationSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
boundedDeclarationSpec s registry = Spec.describe s "BoundedDeclaration" $ do
  Spec.it s "CR 508.1c the bound is GLOBAL: bob's Arbiter holds ALICE to one attacker" $ do
    -- Silent Arbiter's sentence says "no more than one creature", not "no more
    -- than one creature you control". A reader that scoped the bound to its
    -- source's controller passes every other attacking case in this group, since
    -- the Arbiter sits on alice's side in all of them.
    silentArbiter <- S.printingOf s registry "Silent Arbiter"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [piker, piker] [silentArbiter]
        (control, _, _) = S.combatBoardOf [piker, piker] [piker]
    case mine of
      [first, second] -> do
        Spec.assertEqWith s "both of alice's are offered" (Combat.legalAttackers S.alice gs) [first, second]
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [first] gs) "one of them may attack"
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [first, second] gs)) "but not both"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [first, second] control) "and with a plain Piker there instead, both may"
      _ -> Spec.assertFailure s "fixture should have two attackers"
  Spec.it s "CR 509.1b the same Arbiter holds bob to one BLOCKER" $ do
    -- The blocking half of the same card, and the same anti-vacuity shape: both
    -- of bob's Pikers are offered, either may block alone, and the pair is
    -- refused. Alice attacks with one creature because the Arbiter's first
    -- sentence already holds her to one -- which is the attacking half's global
    -- reach, observed again.
    silentArbiter <- S.printingOf s registry "Silent Arbiter"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = attacking [piker] [silentArbiter, piker, piker]
        (control, plain, others) = attacking [piker] [piker, piker]
    case (mine, theirs, plain, others) of
      ([a], [arbiter, first, second], [b], [x, y]) -> do
        Spec.assertEqWith s "all three of bob's are offered" (Combat.legalBlockers S.bob gs) [arbiter, first, second]
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.singleton first (Set.singleton a)) gs) "one blocker is legal"
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.singleton second (Set.singleton a)) gs) "either one of them"
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.fromList [(first, Set.singleton a), (second, Set.singleton a)]) gs)) "two are not"
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob Map.empty gs) "and declining stays legal"
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.fromList [(x, Set.singleton b), (y, Set.singleton b)]) control) "two Pikers double block without the Arbiter"
      _ -> Spec.assertFailure s "fixture should have one attacker and bob's blockers"
  Spec.it s "CR 508.1d's own Example: the required creature attacks, and nothing else does" $ do
    -- Verbatim: "A player controls two creatures: one that 'attacks if able' and
    -- one with no abilities. An effect states 'No more than one creature can
    -- attack each turn.' The only legal attack is for just the creature that
    -- 'attacks if able' to attack. It's illegal to attack with the other
    -- creature, attack with both, or attack with neither."
    --
    -- Built as: a Kormus Bell animating alice's Swamp into a 1/1, a Synthetic
    -- Wetland Frenzy requiring Swamps to attack, and a Goblin Piker that is not a
    -- Swamp -- so exactly ONE requirement instance is minted, which is what the
    -- Example needs and what a Curse of the Nightly Hunt could not give. The
    -- Arbiter is bob's, so "an effect states" is the global sentence the Example
    -- describes rather than something alice's own board says.
    --
    -- The control on the same board WITHOUT the Arbiter is what proves the Frenzy
    -- is live independently of the bound: there attacking with both is legal and
    -- declining is not.
    silentArbiter <- S.printingOf s registry "Silent Arbiter"
    (gs, swampId, pikerId) <- exampleBoard s registry [silentArbiter]
    (control, controlSwamp, controlPiker) <- exampleBoard s registry []
    Spec.assertEqWith s "both of alice's creatures are offered" (Combat.legalAttackers S.alice gs) [swampId, pikerId]
    Spec.assertBool s (Combat.legalAttackDeclaration S.alice [swampId] gs) "the required Swamp alone is the only legal attack"
    Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [pikerId] gs)) "attacking with the other creature is illegal"
    Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [swampId, pikerId] gs)) "with both is illegal"
    Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] gs)) "with neither is illegal"
    Spec.assertBool s (Combat.legalAttackDeclaration S.alice [controlSwamp, controlPiker] control) "without the Arbiter both may attack"
    Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] control)) "and the Frenzy still forbids declining, so it is live on its own"
  Spec.it s "CR 508.1c whole cards: an over-large attack is refused in a real declare attackers step" $ do
    -- The gameplay-level attacking case, through the priority loop and CR 703.4i's
    -- turn-based action, with the interpreter that attacks with everything it is
    -- offered.
    --
    -- THREE boards, on attacksAloneSpec's terms, and no two share an observable:
    -- the Arbiter beside a Piker is refused outright and bob takes nothing; a lone
    -- Piker connects for two, which rules out "a lone attacker never gets
    -- through"; the Arbiter attacking by ITSELF connects for one, which rules out
    -- "the Arbiter is never a legal attacker".
    silentArbiter <- S.printingOf s registry "Silent Arbiter"
    piker <- S.printingOf s registry "Goblin Piker"
    let (pair, _, _) = S.combatBoardOf [silentArbiter, piker] []
        (lonePiker, _, _) = S.combatBoardOf [piker] []
        (loneArbiter, _, _) = S.combatBoardOf [silentArbiter] []
        refused = S.runCombat S.aggressiveAnswer pair
        connects = S.runCombat S.aggressiveAnswer lonePiker
        alone = S.runCombat S.aggressiveAnswer loneArbiter
    Spec.assertEqWith s "two offered, none declared" (S.attackerDeclarationsOf refused) []
    Spec.assertEqWith s "so bob takes nothing" (S.lifeOf S.bob refused) (Just 20)
    Spec.assertEqWith s "a lone Piker connects for two" (S.lifeOf S.bob connects) (Just 18)
    Spec.assertEqWith s "and the Arbiter by itself connects for one" (S.lifeOf S.bob alone) (Just 19)
  Spec.it s "CR 509.1b whole cards: an over-large block is refused in a real declare blockers step" $ do
    -- The gameplay-level blocking case, run through Combat.declareBlockers as
    -- the CR 702.111b scenarios in data/scenarios/combat run their own. S.aggressiveAnswer blocks with everything, which
    -- on the first board is two creatures and therefore illegal, so
    -- declareBlockers falls back to the forced declaration -- the empty one, not
    -- a block repaired down to one creature.
    --
    -- THREE boards again: two candidate blockers under the Arbiter (nobody
    -- blocks), ONE candidate blocker under the same Arbiter (it blocks, so the
    -- Arbiter does not forbid blocking as such), and two candidates with no
    -- Arbiter (both block, so two blockers are not refused as such).
    silentArbiter <- S.printingOf s registry "Silent Arbiter"
    piker <- S.printingOf s registry "Goblin Piker"
    let (crowded, mine, theirs) = attacking [piker] [silentArbiter, piker]
        (single, mineToo, theirsToo) = attacking [piker] [silentArbiter]
        (plain, mineThree, theirsThree) = attacking [piker] [piker, piker]
    case (mine, theirs, mineToo, theirsToo, mineThree, theirsThree) of
      ([a], [arbiter, other], [b], [loneArbiter], [c], [x, y]) -> do
        Spec.assertEqWith s "both of bob's are offered" (Combat.legalBlockers S.bob crowded) [arbiter, other]
        let refused = S.runPure S.aggressiveAnswer crowded (Combat.declareBlockers S.manaPerformer)
            blocked = S.runPure S.aggressiveAnswer single (Combat.declareBlockers S.manaPerformer)
            doubled = S.runPure S.aggressiveAnswer plain (Combat.declareBlockers S.manaPerformer)
        Spec.assertEqWith s "nobody blocks" (Combat.blockersOf a refused) Set.empty
        Spec.assertEqWith s "the lone Arbiter does block" (Combat.blockersOf b blocked) (Set.singleton loneArbiter)
        Spec.assertEqWith s "and without one, two Pikers do" (Combat.blockersOf c doubled) (Set.fromList [x, y])
      _ -> Spec.assertFailure s "fixture should have one attacker on each board"
  Spec.it s "CR 509.1c a Lure on Charging Rhino: the maximum is ONE blocker" $ do
    -- Lure's requirement on each of bob's three Pikers against the Rhino's
    -- bound of one blocker: CR 509.1c counts the most requirements obeyable
    -- WITHOUT disobeying a restriction, which is one. The forced declaration
    -- the search returns blocks with exactly one. The Lured Piker control is
    -- the same board without the bound.
    lure <- S.printingOf s registry "Lure"
    rhino <- S.printingOf s registry "Charging Rhino"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = luring lure [rhino] [piker, piker, piker]
        (control, plain, others) = luring lure [piker] [piker, piker, piker]
    case (mine, theirs, plain, others) of
      ([a], [first, second, _], [b], [x, y, z]) -> do
        let forced = S.runPure S.aggressiveAnswer gs (Combat.declareBlockers S.manaPerformer)
        Spec.assertEqWith s "exactly one Piker blocks the Rhino" (Set.size (Combat.blockersOf a forced)) 1
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob Map.empty gs)) "declining is illegal under the Lure"
        Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.singleton second (Set.singleton a)) gs) "one blocker attains the maximum"
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.fromList [(first, Set.singleton a), (second, Set.singleton a)]) gs)) "two are over the bound"
        Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.singleton x (Set.singleton b)) control)) "without the bound one blocker no longer attains it"
        Spec.assertEqWith s "and all three block the Lured Piker" (Combat.blockersOf b (S.runPure S.aggressiveAnswer control (Combat.declareBlockers S.manaPerformer))) (Set.fromList [x, y, z])
      _ -> Spec.assertFailure s "fixture should have one attacker and bob's blockers"

-- CR 508.1d's Example board: alice controls a Kormus Bell animating her Swamp
-- into a 1/1, a Synthetic Wetland Frenzy requiring Swamps to attack, and a Goblin
-- Piker that is not a Swamp -- so the Swamp is the Example's creature that
-- "attacks if able" and the Piker is its creature with no abilities. `theirs` is
-- bob's side, which is where the Example's "an effect states" goes.
--
-- Named rather than inlined because both the Example and its no-Arbiter control
-- need it, and the two must differ in nothing else.
exampleBoard ::
  (Stack.HasCallStack, Monad m) =>
  Spec.Spec m n ->
  Registry.Registry m ->
  [Printing.Printing] ->
  m (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId)
exampleBoard s registry theirs = do
  bell <- S.printingOf s registry "Kormus Bell"
  swamp <- S.printingOf s registry "Swamp"
  piker <- S.printingOf s registry "Goblin Piker"
  frenzy <- S.printingOf s registry "Synthetic Wetland Frenzy"
  let (gs0, ours, _) = S.combatBoardOf [bell, swamp, piker] theirs
      gs1 = snd (S.addPermanent frenzy S.alice gs0)
  case ours of
    [_, swampId, pikerId] -> pure (gs1, swampId, pikerId)
    _ -> Spec.assertFailure s "fixture should have the Bell, the Swamp and the Piker"

combatLegalitySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
combatLegalitySpec s registry = Spec.describe s "CombatLegality" $ do
  Spec.it s "a Settled untapped creature may attack" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoard piker 1 0
    case mine of
      [] -> Spec.assertFailure s "fixture should have an attacker"
      oid : _ -> Spec.assertBool s (Combat.canAttack S.alice oid gs) "may attack"
  Spec.it s "CR 302.6 a summoning sick creature may not attack" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoard piker 1 0
    case mine of
      [] -> Spec.assertFailure s "fixture should have an attacker"
      oid : _ ->
        let sick = gs {GameState.objects = Map.adjust (\o -> o {Object.sickness = Sickness.Sick}) oid (GameState.objects gs)}
         in Spec.assertBool s (not (Combat.canAttack S.alice oid sick)) "may not attack"
  Spec.it s "CR 508.1a a tapped creature may not attack" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoard piker 1 0
    case mine of
      [] -> Spec.assertFailure s "fixture should have an attacker"
      oid : _ ->
        let tapped = gs {GameState.objects = Map.adjust (\o -> o {Object.tapped = TapState.Tapped}) oid (GameState.objects gs)}
         in Spec.assertBool s (not (Combat.canAttack S.alice oid tapped)) "may not attack"
  Spec.it s "a land may not attack" $ do
    mountain <- S.printingOf s registry "Mountain"
    let gs =
          (S.landsInPlay mountain 1)
            { GameState.turn =
                (GameState.turn (S.landsInPlay mountain 1))
                  { TurnRegisters.activePlayer = S.alice
                  }
            }
    case Game.zoneMembers Zone.Battlefield S.alice gs of
      [] -> Spec.assertFailure s "fixture should have one Mountain"
      oid : _ -> Spec.assertBool s (not (Combat.canAttack S.alice oid gs)) "may not attack"
  Spec.it s "you may not attack with a creature you do not control" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, theirs) = S.combatBoard piker 1 1
    case theirs of
      [] -> Spec.assertFailure s "fixture should have a blocker"
      oid : _ -> Spec.assertBool s (not (Combat.canAttack S.alice oid gs)) "not alice's"
  -- CR 302.6 restricts attacking and tap abilities. It says NOTHING about
  -- blocking, and getting this wrong is the classic beginner bug.
  Spec.it s "CR 302.6 a summoning sick creature MAY block" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, theirs) = S.combatBoard piker 1 1
    case theirs of
      [] -> Spec.assertFailure s "fixture should have a blocker"
      oid : _ ->
        let sick = gs {GameState.objects = Map.adjust (\o -> o {Object.sickness = Sickness.Sick}) oid (GameState.objects gs)}
         in Spec.assertBool s (Combat.canBlock S.bob oid sick) "may block"
  Spec.it s "CR 509.1a a tapped creature may not block" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, theirs) = S.combatBoard piker 1 1
    case theirs of
      [] -> Spec.assertFailure s "fixture should have a blocker"
      oid : _ ->
        let tapped = gs {GameState.objects = Map.adjust (\o -> o {Object.tapped = TapState.Tapped}) oid (GameState.objects gs)}
         in Spec.assertBool s (not (Combat.canBlock S.bob oid tapped)) "may not block"
  Spec.it s "legalAttackers lists exactly the active player's creatures" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoard piker 2 3
    Spec.assertEqWith s "two" (Combat.legalAttackers S.alice gs) mine
  Spec.it s "CR 508.1a a player can attack with a creature they control but do not own" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, base) = S.addPermanent piker S.bob (Setup.emptyGame S.bothPlayers)
        gs0 = S.giveControl oid S.alice base
    Spec.assertBool s (Foldable.elem oid (Combat.legalAttackers S.alice gs0)) "alice may attack with it"
    Spec.assertBool s (Foldable.notElem oid (Combat.legalAttackers S.bob gs0)) "bob may not (not the controller, not active)"
  Spec.it s "combat starts empty and clears" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoard piker 1 0
        busy = case mine of
          [] -> gs
          oid : _ ->
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.combat =
                        Combat.Type.MkCombat
                          { Combat.Type.attackers = Map.singleton oid (AttackTarget.OfPlayer S.bob),
                            Combat.Type.blockers = Map.empty,
                            Combat.Type.struckFirst = Nothing,
                            -- CR 802.2a: the seat each attack names, which is what a
                            -- declaration would have recorded.
                            Combat.Type.attackedUnder = Map.singleton oid S.bob,
                            Combat.Type.attackedControlledBy = Map.empty,
                            Combat.Type.attackedProtectedBy = Map.empty,
                            Combat.Type.joinedUnder = Map.singleton oid S.alice,
                            Combat.Type.attacked = Set.singleton (AttackTarget.OfPlayer S.bob),
                            Combat.Type.declaredAttacked = Set.singleton (AttackTarget.OfPlayer S.bob),
                            Combat.Type.declaredAttackedBy = Map.singleton S.alice (Set.singleton (AttackTarget.OfPlayer S.bob)),
                            -- Empty, because this board stands after the declare attackers
                            -- step ended: CR 500.1 scopes this half to the step, and
                            -- Combat.clearAttackedThisStep empties it as one ends.
                            Combat.Type.declaredAttackedThisStep = Set.empty,
                            -- CR 508.1a / 509.1a: this board is hand-built rather
                            -- than declared, so nothing was declared on it.
                            Combat.Type.declaredAttackers = Set.empty,
                            Combat.Type.hadToAttack = Set.empty,
                            Combat.Type.declaredBlockers = Set.empty,
                            Combat.Type.blockersDeclared = True,
                            Combat.Type.attackingNothing = Set.empty,
                            Combat.Type.blockingNothing = Set.empty,
                            Combat.Type.removedDefending = Map.empty,
                            Combat.Type.defenders = [S.bob],
                            Combat.Type.barred = [],
                            Combat.Type.bands = [],
                            Combat.Type.pileBlocks = Nothing,
                            Combat.Type.blockedBy = Map.empty
                          }
                    }
              }
    Spec.assertEqWith s "starts empty" (Combat.Type.attackers (TurnRegisters.combat (GameState.turn gs))) Map.empty
    Spec.assertEqWith s "clears" (Combat.Type.attackers (TurnRegisters.combat (GameState.turn (Combat.clearCombat busy)))) Map.empty
    -- CR 511.3 on the two CR 508.1a / 509.1a records too, which is what scopes
    -- Filter.DeclaredAttackerThisCombat to THIS combat rather than the turn:
    -- CR 506.8c's second combat phase asks the question from empty.
    Spec.assertEqWith
      s
      "CR 511.3 clears the declared-attacker record"
      ( Combat.Type.declaredAttackers
          ( TurnRegisters.combat
              ( GameState.turn
                  ( Combat.clearCombat
                      busy
                        { GameState.turn =
                            (GameState.turn busy)
                              { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn busy)) {Combat.Type.declaredAttackers = Set.fromList mine}
                              }
                        }
                  )
              )
          )
      )
      Set.empty
    Spec.assertEqWith
      s
      "CR 511.3 clears the declared-blocker record"
      ( Combat.Type.declaredBlockers
          ( TurnRegisters.combat
              ( GameState.turn
                  ( Combat.clearCombat
                      busy
                        { GameState.turn =
                            (GameState.turn busy)
                              { TurnRegisters.combat = (TurnRegisters.combat (GameState.turn busy)) {Combat.Type.declaredBlockers = Set.fromList mine}
                              }
                        }
                  )
              )
          )
      )
      Set.empty
    -- CR 506.8c: the CR 511.3 reset re-arms CR 506.8b's boundary, so a CR 500.8
    -- second combat phase gets its own window rather than inheriting this one's.
    Spec.assertBool s (Turn.afterBlockersDeclared busy) "CR 506.8b's boundary is up while combat is live"
    Spec.assertBool s (not (Turn.afterBlockersDeclared (Combat.clearCombat busy))) "and down again once combat clears"

keywordSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
keywordSpec s registry = Spec.describe s "Keyword" $ do
  let gs0 = Setup.emptyGame S.bothPlayers
      -- Each M2a printing carries exactly its one keyword and no other.
      carriesOnly :: (Stack.HasCallStack) => (String, Keyword.Keyword) -> n ()
      carriesOnly (name, keyword) =
        Spec.it s (name <> " carries exactly " <> show keyword) $ do
          printing <- S.printingOf s registry name
          let (oid, gs) = S.addPermanent printing S.alice gs0
          Spec.assertEqWith s "keywords" (Projection.keywordsOf oid gs) (Map.singleton keyword 1)
          Spec.assertBool s (Projection.hasKeyword keyword oid gs) "hasKeyword"
  Foldable.traverse_ carriesOnly S.m2aKeywords
  Spec.it s "a Piker has no keywords" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (oid, gs) = S.addPermanent piker S.alice gs0
    Spec.assertEqWith s "none" (Projection.keywordsOf oid gs) Map.empty
    Spec.assertBool s (not (Projection.hasKeyword Keyword.Flying oid gs)) "no flying"
  Spec.it s "a Mountain has no keywords" $ do
    mountain <- S.printingOf s registry "Mountain"
    let gs = S.landsInPlay mountain 1
    case Game.zoneMembers Zone.Battlefield S.alice gs of
      [] -> Spec.assertFailure s "fixture should have one Mountain"
      oid : _ -> Spec.assertEqWith s "none" (Projection.keywordsOf oid gs) Map.empty
  Spec.it s "an unknown id has no keywords" $
    Spec.assertEqWith s "none" (Projection.keywordsOf (ObjectId.MkObjectId 999) gs0) Map.empty

isPlaneswalkerTarget :: AttackTarget.AttackTarget -> Bool
isPlaneswalkerTarget target = case target of
  AttackTarget.OfPlaneswalker _ -> True
  AttackTarget.OfPlayer _ -> False
  AttackTarget.OfBattle _ -> False

-- Announce every attack at the first planeswalker offered, and answer everything
-- else aggressively. The counterpart of S.aggressiveAnswer, which takes the head
-- of the same list and so always attacks the defending player: the pair is what
-- makes CR 508.1b's announcement a REAL choice here rather than a prompt whose
-- answer the engine could have supplied itself.
--
-- Falls back to the head when no planeswalker is offered, which keeps it total
-- and makes it the same interpreter as S.aggressiveAnswer on a board without one.
attackThePlaneswalker :: Prompt.Prompt r -> r
attackThePlaneswalker p = case p of
  Prompt.ChooseAttackTarget _ _ _ options -> case filter isPlaneswalkerTarget (NonEmpty.toList options) of
    target : _ -> target
    [] -> NonEmpty.head options
  _ -> S.aggressiveAnswer p

-- `n` untapped Forests under alice's control, ids first. Not S.landsInPlay, which
-- builds a whole fresh game: these go onto a board that already exists.
addForests :: Printing.Printing -> Int -> GameState.GameState -> ([ObjectId.ObjectId], GameState.GameState)
addForests forest n gs =
  let add (ids, g) _ = let (oid, g1) = S.addPermanent forest S.alice g in (ids <> [oid], g1)
   in Foldable.foldl' add ([], gs) [1 .. n]

-- A declare-attackers board with a real taxing permanent -- Ghostly Prison, or
-- Sphere of Safety -- under `who`'s control and `lands` untapped Forests under
-- alice's. `cursing`'s twin on the cost side of CR 508.1d: alice is active with
-- one creature per printing in `mine`, and the taxing permanent's controller is
-- the only thing that decides whether her attacks are taxed at all.
--
-- The Forests are real Forests, so CR 305.6's intrinsic ability is what pays. A
-- fixture that seeded a mana pool instead would prove nothing about CR 508.1i's
-- window -- the whole of what that rule gives the player is the chance to make
-- the mana -- and would not survive the step boundary in the gameplay-level case
-- (CR 500.5). Their ids come back so a test can read the payment off the board.
imprisoning :: Printing.Printing -> Printing.Printing -> PlayerId.PlayerId -> [Printing.Printing] -> Int -> (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId])
imprisoning prison forest who mine lands =
  let (gs, ours, _) = S.combatBoardOf mine []
      (forests, board) = addForests forest lands (snd (S.addPermanent prison who gs))
   in (board, ours, forests)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Combat" $ do
  combatLegalitySpec s registry
  keywordSpec s registry
  attacksAloneSpec s registry
  boundedDeclarationSpec s registry
