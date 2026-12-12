{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Combat over costs and requirements to attack or block (CR 508.1,
-- CR 509.1): attack and block costs, entering blocking, Alluring Siren, a
-- random opponent, and the declaration retry. Split out of
-- Parun.CombatEffectSpec, which keeps the machinery.
module Parun.CombatCostSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.CombatEffectSpec as CombatEffectSpec
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Extra.Int as Int
import qualified Parun.PlaneswalkerCombatSpec as PlaneswalkerCombatSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ActiveAttackRequirement as ActiveAttackRequirement
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.Zone as Zone

-- CR 508.1d's cost clause and CR 508.1h-508.1j, proved by Ghostly Prison
-- ("Creatures can't attack you unless their controller pays {2} for each creature
-- they control that's attacking you") -- the pool's first cost to attack, and the
-- first board on which a legal declaration can leave the active player unable to
-- comply with CR 508.1 -- and by Sphere of Safety, which is the same sentence
-- widened to the planeswalkers its controller controls and with a {X} that counts
-- the board where the Prison has a constant.
--
-- Every MANA case here is arithmetic rather than a threshold: a Forest makes one
-- mana, so "how many Forests were tapped" reads the total cost off the board
-- directly. The non-mana cases at the end of the group read the same lands the
-- other way -- Exalted Dragon sacrifices one rather than tapping it (CR 508.1h),
-- so a land that is GONE is that toll's trace and a land that is TAPPED is the
-- other's.
attackCostSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
attackCostSpec s registry = Spec.describe s "AttackCosts" $ do
  Spec.it s "CR 508.1h/508.1j attacking under a Ghostly Prison costs {2}, and the mana is paid" $ do
    prison <- S.printingOf s registry "Ghostly Prison"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, forests) = CombatEffectSpec.imprisoning prison forest S.bob [piker] 2
        after = S.runPure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice)
    Spec.assertEqWith s "the Piker really was declared" (S.attackerDeclarationsOf after) mine
    Spec.assertBool s (PlaneswalkerCombatSpec.allTapped forests after) "CR 508.1j: both Forests paid for it"
  Spec.it s "CR 508.1j Hollow Warrior cannot tap a creature declared alongside it" $ do
    -- The attacking half of Hollow Warrior's criterion. It needs VIGILANCE to be
    -- observable at all: CR 508.1f taps every chosen creature before CR 508.1h-j
    -- determine and pay, so on a vanilla board Not IsTapped already excludes the
    -- co-attackers and the two readings of the criterion agree. Windseeker
    -- Centaur is a vanilla 2/2 with vigilance, so it is untapped at CR 508.1j and
    -- CR 508.1k has not yet made it attacking -- which is exactly the creature
    -- Not IsAttacking would wrongly admit.
    --
    -- The pair is the proof, not the first board alone: the SAME two creatures
    -- with only the Warrior declared must pay and attack, so the negative below
    -- cannot be an unpayable toll for some unrelated reason.
    warrior <- S.printingOf s registry "Hollow Warrior"
    centaur <- S.printingOf s registry "Windseeker Centaur"
    let (gs, mine, _) = S.combatBoardOf [warrior, centaur] []
    case mine of
      [hollow, vigilant] -> do
        let -- Declares the Warrior alone, leaving the Centaur home to pay.
            warriorOnly :: Prompt.Prompt r -> r
            warriorOnly p = case p of
              Prompt.DeclareAttackers {} -> [hollow]
              _ -> S.aggressiveAnswer p
            bothFought = S.runCombat S.aggressiveAnswer gs
            aloneFought = S.runCombat warriorOnly gs
            bothDeclared = S.runPure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice)
            aloneDeclared = S.runPure warriorOnly gs (Combat.declareAttackers S.manaPerformer S.alice)
        Spec.assertEqWith s "CR 508.1j: with both declared there is nobody left to tap, so neither attacks and bob takes nothing" (S.lifeOf S.bob bothFought) (Just 20)
        Spec.assertEqWith s "and the record agrees: nothing is attacking" (CombatEffectSpec.attackersOf bothDeclared) []
        Spec.assertBool s (PlaneswalkerCombatSpec.allUntapped [vigilant] bothDeclared) "CR 508.1j is all-or-nothing: the Centaur was not tapped for a declaration that failed"
        Spec.assertEqWith s "the control: the Centaur stays home, pays, and the Warrior's four go through" (S.lifeOf S.bob aloneFought) (Just 16)
        Spec.assertEqWith s "and only the Warrior attacked" (CombatEffectSpec.attackersOf aloneDeclared) [hollow]
        Spec.assertBool s (not (PlaneswalkerCombatSpec.allUntapped [vigilant] aloneDeclared)) "CR 701.26a: the Centaur is what paid the toll"
      _ -> Spec.assertFailure s "fixture should have a Warrior and a Centaur"
  Spec.it s "CR 508.1h the total scales with the declaration: two attackers owe {4}" $ do
    -- CR 508.1h totals the WHOLE declaration, which is what makes Ghostly Prison's
    -- "for each creature they control that's attacking you" a multiplication.
    -- Ghostly Prison's own Two-Headed Giant ruling states the same arithmetic from
    -- the other end: "you still only have to pay once per creature."
    prison <- S.printingOf s registry "Ghostly Prison"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, forests) = CombatEffectSpec.imprisoning prison forest S.bob [piker, piker] 4
        after = S.runPure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice)
    Spec.assertEqWith s "both Pikers were declared" (S.attackerDeclarationsOf after) mine
    Spec.assertBool s (PlaneswalkerCombatSpec.allTapped forests after) "CR 508.1h: all four Forests went"
  Spec.it s "CR 734.1 the declaration asked again after an unpaid toll says why, until it is made" $ do
    -- Two Pikers owe {4} and two Forests pay {2}, so the first declaration is
    -- reversed and asked again, and the one Piker declared then is paid for.
    prison <- S.printingOf s registry "Ghostly Prison"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = CombatEffectSpec.imprisoning prison forest S.bob [piker, piker] 2
        answering :: Asked.Asked GameState.GameState r -> State.State [Maybe Undoing.Undoing] r
        answering asked = case Asked.prompt asked of
          Prompt.DeclareAttackers _ _ candidates -> do
            earlier <- State.get
            State.put (earlier <> [Map.lookup S.alice (Bookkeeping.undone (GameState.bookkeeping (Asked.game asked)))])
            pure (if null earlier then candidates else take 1 candidates)
          p -> pure (S.aggressiveAnswer p)
        ((_, after), seen) = State.runState (Engine.runGameAsked answering gs (Combat.declareAttackers S.manaPerformer S.alice)) []
    Spec.assertEqWith s "the second ask says the toll was not paid" seen [Nothing, Just Undoing.UnpaidCost]
    Spec.assertEqWith s "the second declaration stands" (S.attackerDeclarationsOf after) (take 1 mine)
    Spec.assertEqWith s "and the note is gone once it is made" (Bookkeeping.undone (GameState.bookkeeping after)) Map.empty
  Spec.it s "Ghostly Prison's ruling: a creature that can't attack you can still attack a planeswalker you control" $ do
    -- "Unless some effect explicitly says otherwise, a creature that can't attack
    -- you can still attack a planeswalker you control" (Ghostly Prison, 2014-02-01).
    --
    -- ONE board, two interpreters: attacking Jace is free and attacking bob costs
    -- {2}. An engine that read the DEFENDING PLAYER rather than what each creature
    -- was announced as attacking could not produce both lines.
    prison <- S.printingOf s registry "Ghostly Prison"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    jace <- S.printingOf s registry "Jace Beleren"
    let (gs, mine, jaceId) = PlaneswalkerCombatSpec.jaceBoard jace [piker]
        withPrison = snd (S.addPermanent prison S.bob gs)
        (forests, board) = CombatEffectSpec.addForests forest 2 withPrison
        atJace = S.runPure CombatEffectSpec.attackThePlaneswalker board (Combat.declareAttackers S.manaPerformer S.alice)
        atBob = S.runPure S.aggressiveAnswer board (Combat.declareAttackers S.manaPerformer S.alice)
    Spec.assertEqWith
      s
      "attacking Jace: the record names the planeswalker"
      (Map.elems (Combat.Type.attackers (TurnRegisters.combat (GameState.turn atJace))))
      [AttackTarget.OfPlaneswalker jaceId]
    Spec.assertBool s (PlaneswalkerCombatSpec.allUntapped forests atJace) "attacking Jace: nothing was paid"
    Spec.assertEqWith s "attacking bob: the Piker was declared" (S.attackerDeclarationsOf atBob) mine
    Spec.assertBool s (PlaneswalkerCombatSpec.allTapped forests atBob) "attacking bob: the {2} was paid"
  Spec.it s "CR 306.6 Sphere of Safety taxes the attack on a planeswalker that Ghostly Prison lets through" $ do
    -- The contrast with the case directly above, on the same board shape: Sphere
    -- of Safety prints "you OR PLANESWALKERS YOU CONTROL", which is the "unless
    -- some effect explicitly says otherwise" that Ghostly Prison's own ruling
    -- leaves room for. bob controls one enchantment (the Sphere), so X = 1 and
    -- attacking Jace costs {1}.
    --
    -- The discriminating half is the POSITIVE one -- the Forest went -- because a
    -- creature refused an attack for an unrelated reason looks exactly like one
    -- refused by this gate. The record naming the planeswalker is asserted
    -- alongside it so that a Forest tapped for an attack on bob cannot pass.
    sphere <- S.printingOf s registry "Sphere of Safety"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    jace <- S.printingOf s registry "Jace Beleren"
    let (gs, _, jaceId) = PlaneswalkerCombatSpec.jaceBoard jace [piker]
        withSphere = snd (S.addPermanent sphere S.bob gs)
        (forests, board) = CombatEffectSpec.addForests forest 1 withSphere
        atJace = S.runPure CombatEffectSpec.attackThePlaneswalker board (Combat.declareAttackers S.manaPerformer S.alice)
    Spec.assertEqWith
      s
      "the record names the planeswalker"
      (Map.elems (Combat.Type.attackers (TurnRegisters.combat (GameState.turn atJace))))
      [AttackTarget.OfPlaneswalker jaceId]
    Spec.assertBool s (PlaneswalkerCombatSpec.allTapped forests atJace) "and the {X} was paid for it"
  Spec.it s "CR 508.1h Sphere of Safety's share is the enchantment count, not a constant" $ do
    -- ONE card, two boards differing by exactly one inert enchantment. Megrim is
    -- a bare {2}{B} Enchantment whose only ability triggers on a discard, so it
    -- changes the count and nothing else about the combat.
    --
    -- No constant can produce both lines: with the Sphere alone X = 1 and one
    -- Forest is the whole toll, and with Megrim beside it X = 2 and the same
    -- single Piker owes two. An engine that had kept a literal share would fail
    -- one line or the other whatever literal it picked.
    sphere <- S.printingOf s registry "Sphere of Safety"
    megrim <- S.printingOf s registry "Megrim"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    let (one, mine1, f1) = CombatEffectSpec.imprisoning sphere forest S.bob [piker] 1
        after1 = S.runPure S.aggressiveAnswer one (Combat.declareAttackers S.manaPerformer S.alice)
        (two0, mine2, f2) = CombatEffectSpec.imprisoning sphere forest S.bob [piker] 2
        two = snd (S.addPermanent megrim S.bob two0)
        after2 = S.runPure S.aggressiveAnswer two (Combat.declareAttackers S.manaPerformer S.alice)
    Spec.assertEqWith s "X = 1: the Piker was declared" (S.attackerDeclarationsOf after1) mine1
    Spec.assertBool s (PlaneswalkerCombatSpec.allTapped f1 after1) "X = 1: the one Forest paid"
    Spec.assertEqWith s "X = 2: the same Piker was declared" (S.attackerDeclarationsOf after2) mine2
    Spec.assertBool s (PlaneswalkerCombatSpec.allTapped f2 after2) "X = 2: both Forests paid"
  Spec.it s "CR 508.1d a Curse of the Nightly Hunt does not force an attack a Ghostly Prison taxes" $ do
    -- THE COST CLAUSE: "if a creature can't attack unless a player pays a cost,
    -- that player is not required to pay that cost, even if attacking with that
    -- creature would increase the number of requirements being obeyed."
    --
    -- Both worlds on one line each. Without the Prison the Curse makes declining
    -- illegal (that is AttackRequirements' first case); with it, declining is
    -- legal again, and the requirement has not gone anywhere -- attacking with the
    -- Piker is still a legal declaration, it is just no longer a forced one.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    prison <- S.printingOf s registry "Ghostly Prison"
    piker <- S.printingOf s registry "Goblin Piker"
    let (cursed, mine, _) = CombatEffectSpec.cursing curse S.alice [piker] []
        taxed = snd (S.addPermanent prison S.bob cursed)
    Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] cursed)) "without the Prison, declining is illegal"
    Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] taxed) "CR 508.1d: with the Prison, declining is legal"
    case mine of
      a : _ -> Spec.assertBool s (Combat.legalAttackDeclaration S.alice [a] taxed) "and attacking anyway is still legal"
      _ -> Spec.assertFailure s "fixture should have a creature"
  Spec.it s "CR 508.1d the cost clause excuses a requirement only when EVERY attack costs" $ do
    -- ANY free attack, not ALL attacks free. A creature that could attack Jace for
    -- nothing is not one that "can't attack unless a player pays a cost", so the
    -- Curse still forces it onto the battlefield's other side -- against Jace,
    -- since the free announcement is the only one the cost clause leaves in
    -- Combat.attackCeilingGiven's reach.
    --
    -- The two boards differ ONLY by the planeswalker, which is what makes this the
    -- test for that clause being applied per (creature, target) PAIR: with no
    -- planeswalker every announcement is taxed and the answers coincide.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    prison <- S.printingOf s registry "Ghostly Prison"
    piker <- S.printingOf s registry "Goblin Piker"
    jace <- S.printingOf s registry "Jace Beleren"
    let (withJace, _, _) = PlaneswalkerCombatSpec.jaceBoard jace [piker]
        (plain, _, _) = S.combatBoardOf [piker] []
        taxedWithJace = snd (S.addPermanent prison S.bob (CombatEffectSpec.cursingBoard curse S.alice withJace))
        taxedPlain = snd (S.addPermanent prison S.bob (CombatEffectSpec.cursingBoard curse S.alice plain))
    Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] taxedWithJace)) "the free attack on Jace keeps the requirement"
    Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] taxedPlain) "with no planeswalker every attack costs, so declining is legal"
  Spec.it s "CR 508.1d whole cards: the Curse forces the attack, and the Prison unforces it" $ do
    -- The gameplay-level case, run through Engine.runStep -- the priority loop and
    -- the CR 703.4i turn-based action, not a direct call -- with an interpreter
    -- that declines to attack. It has the mana to pay twice over, so the Forests
    -- are the discriminator rather than the affordability: WITH the Prison the
    -- engine must not reach for them.
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    prison <- S.printingOf s registry "Ghostly Prison"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    let (cursed, _, _) = CombatEffectSpec.cursing curse S.alice [piker] []
        (forests, forced) = CombatEffectSpec.addForests forest 2 cursed
        taxed = snd (S.addPermanent prison S.bob forced)
        declining :: Prompt.Prompt r -> r
        declining p = case p of
          Prompt.DeclareAttackers {} -> []
          _ -> S.aggressiveAnswer p
        forcedRun = S.runCombat declining forced
        taxedRun = S.runCombat declining taxed
    Spec.assertEqWith s "without the Prison the Curse forces the attack and bob takes two" (S.lifeOf S.bob forcedRun) (Just 18)
    Spec.assertBool s (PlaneswalkerCombatSpec.allUntapped forests forcedRun) "and it cost nothing"
    Spec.assertEqWith s "CR 508.1d: with the Prison, declining stands and bob takes nothing" (S.lifeOf S.bob taxedRun) (Just 20)
    Spec.assertEqWith s "nothing attacked" (S.attackerDeclarationsOf taxedRun) []
    Spec.assertBool s (PlaneswalkerCombatSpec.allUntapped forests taxedRun) "and no mana was spent"

  Spec.it s "CR 508.1c an Oppressive Rays taxes the attack whoever it is aimed at" $ do
    -- The third scope arm (Parun.Types.AttackCostScope). Oppressive Rays enchants
    -- the ATTACKING creature rather than protecting a player, so its {3} is owed
    -- on an attack against bob and on an attack against bob's Jace Beleren alike
    -- -- where Ghostly Prison's own ruling exempts the second, which is the pair
    -- of lines above.
    --
    -- The Aura goes under BOB, whose creature it is not on: the taxed player is
    -- the attacker's controller under this arm, never the source's.
    rays <- S.printingOf s registry "Oppressive Rays"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    jace <- S.printingOf s registry "Jace Beleren"
    let (gs, mine, jaceId) = PlaneswalkerCombatSpec.jaceBoard jace [piker]
    case mine of
      [attacker] -> do
        let (aura, withAura) = S.addPermanent rays S.bob gs
            (forests, board) = CombatEffectSpec.addForests forest 3 (S.attach aura attacker withAura)
            atJace = S.runPure CombatEffectSpec.attackThePlaneswalker board (Combat.declareAttackers S.manaPerformer S.alice)
            atBob = S.runPure S.aggressiveAnswer board (Combat.declareAttackers S.manaPerformer S.alice)
        Spec.assertEqWith
          s
          "attacking Jace: the record names the planeswalker"
          (Map.elems (Combat.Type.attackers (TurnRegisters.combat (GameState.turn atJace))))
          [AttackTarget.OfPlaneswalker jaceId]
        Spec.assertBool s (PlaneswalkerCombatSpec.allTapped forests atJace) "attacking Jace: the {3} was paid all the same"
        Spec.assertEqWith s "attacking bob: the Piker was declared" (S.attackerDeclarationsOf atBob) mine
        Spec.assertBool s (PlaneswalkerCombatSpec.allTapped forests atBob) "attacking bob: the {3} was paid"
      _ -> Spec.assertFailure s "fixture should have one attacker"

  Spec.it s "CR 734.1 a card revealed to attack stays revealed when a later toll fails" $ do
    -- alice pays Synthetic Tithe of Omens' reveal, then Synthetic Tithe of
    -- Memory's mill, then has one land for two Exalted Dragons' sacrifices:
    -- each Dragon's alone is payable, so both are offered. The mill
    -- makes the reversal compose around a kept stretch, which is the road that
    -- used to drop the reveal ahead of it. Pinned by index: the answerer names
    -- the order rather than searching for a legal one. Stateful so that the
    -- rewound declaration (CR 508.1's preamble) is made again as no attack,
    -- rather than the same one paid a second time.
    omens <- S.printingOf s registry "Synthetic Tithe of Omens"
    memory <- S.printingOf s registry "Synthetic Tithe of Memory"
    dragon <- S.printingOf s registry "Exalted Dragon"
    island <- S.printingOf s registry "Island"
    forest <- S.printingOf s registry "Forest"
    let (gs0, mine, _) = S.combatBoardOf [omens, memory, dragon, dragon] []
        (_, gs) = CombatEffectSpec.addForests forest 1 gs0
        (first, withFirst) = S.addLibraryCard island S.alice gs
        (second, board) = S.addLibraryCard island S.alice withFirst
        answer :: Prompt.Prompt r -> State.State Int r
        answer p = case p of
          Prompt.DeclareAttackers _ _ ids -> do
            asked <- State.get
            State.put (asked + 1)
            pure (if asked == 0 then ids else [])
          Prompt.OrderCombatTolls _ _ tags -> pure (Maybe.mapMaybe (\oid -> Int.toNatural =<< List.elemIndex oid tags) mine)
          _ -> pure (S.aggressiveAnswer p)
        after = snd (State.evalState (Engine.runGame answer board (Combat.declareAttackers S.manaPerformer S.alice)) 0)
        revealed = do
          GameEvent.Revealed r <- fmap LoggedEvent.event (Foldable.toList (TurnRegisters.events (GameState.turn after)))
          Monad.guard (Revealed.player r == S.alice)
          pure (Revealed.card r)
    Spec.assertBool s (any (\x -> elem x [first, second]) revealed) "CR 734.1 the reveal from alice's library stands"
    Spec.assertEqWith s "and so does the mill" (length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
    Spec.assertEqWith s "while the declaration is reversed" (Combat.Type.attackers (TurnRegisters.combat (GameState.turn after))) Map.empty
  Spec.it s "CR 118.3 an empty library cannot pay Synthetic Tithe of Omens' reveal" $ do
    -- The pair differs in the one library card: with it the Tithe attacks, and
    -- without it there is nothing to reveal and the attack is reversed.
    omens <- S.printingOf s registry "Synthetic Tithe of Omens"
    island <- S.printingOf s registry "Island"
    let (empty, _, _) = S.combatBoardOf [omens] []
        (_, stocked) = S.addLibraryCard island S.alice empty
        attackersAfter board = Map.size (Combat.Type.attackers (TurnRegisters.combat (GameState.turn (S.runPure S.aggressiveAnswer board (Combat.declareAttackers S.manaPerformer S.alice)))))
    Spec.assertEqWith s "CR 118.3 nothing to reveal, so nothing attacks" (attackersAfter empty) 0
    Spec.assertEqWith s "while one card pays and the Tithe attacks" (attackersAfter stocked) 1

-- `n` untapped Forests under `who`'s control, ids first. addForests with the
-- payer as an argument: CR 509.1f's payer is the DEFENDING player, where CR
-- 508.1j's is the active one, so a cost to block is paid out of bob's lands.
addForestsFor :: PlayerId.PlayerId -> Printing.Printing -> Int -> GameState.GameState -> ([ObjectId.ObjectId], GameState.GameState)
addForestsFor who forest n gs =
  let add (ids, g) _ = let (oid, g1) = S.addPermanent forest who g in (ids <> [oid], g1)
   in List.foldl' add ([], gs) [1 .. n]

-- An Oppressive Rays under ALICE's control attached to `victim`, which is bob's
-- creature. The Aura's controller is deliberately not the payer: CR 509.1a makes
-- every chosen blocker one the defending player controls, so "its controller
-- pays" resolves to bob however the Aura got there.
raying :: Printing.Printing -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
raying rays victim gs =
  let (aura, withAura) = S.addPermanent rays S.alice gs
   in S.attach aura victim withAura

-- Who is blocking `attacker`, as CR 509.1g's record states it.
-- Parun.Support.runCombat with a STATEFUL answerer, which the Hollow Warrior
-- rewind case below needs and a pure Prompt r -> r cannot give: CR 509.1's
-- preamble asks for a FRESH declaration, and an answerer that cannot tell the
-- second prompt from the first can only repeat itself into the CR 509.1c
-- degradation. The Int is the number of declare-blockers prompts answered.
runCombatCounting :: (forall r. Prompt.Prompt r -> State.State Int r) -> GameState.GameState -> GameState.GameState
runCombatCounting answer gs0 =
  let inCombat p = case p of
        Phase.Combat _ -> True
        _ -> False
      go n g =
        if n <= (0 :: Int) || Maybe.isJust (GameState.result g) || not (inCombat (TurnRegisters.phase (GameState.turn g)))
          then pure g
          else Engine.runGame answer g Engine.runStep >>= (go (n - 1) . snd)
   in State.evalState (go 24 gs0) 0

blockersOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
blockersOf attacker gs = Map.findWithDefault Set.empty attacker (Combat.Type.blockers (TurnRegisters.combat (GameState.turn gs)))

-- CR 509.1c's cost clause and CR 509.1d-509.1f, proved by Oppressive Rays
-- ("Enchanted creature can't attack or block unless its controller pays {3}") --
-- the pool's first cost to block, and the first board on which a legal
-- declaration can leave the defending player unable to comply with CR 509.1.
--
-- attackCostSpec's twin, and every mana case here reads the toll the same way: a
-- Forest makes one mana, so "how many Forests were tapped" is the total cost read
-- off the board. The non-mana cases at the end of the group read a land that is
-- GONE instead, CR 509.1d's list being as wide as CR 508.1h's.
--
-- Oppressive Rays' third line, "activated abilities of enchanted creature cost
-- {3} more to activate", is transcribed too; Parun.PlayerEffectSpec's Oppressive
-- Rays group is where it is proved.
blockCostSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
blockCostSpec s registry = Spec.describe s "BlockCosts" $ do
  Spec.it s "CR 509.1c whole cards: the Unicorn forces the block, and the Aura unforces it" $ do
    -- The gameplay-level case, run through Engine.runStep -- the priority loop and
    -- the CR 703.4j turn-based action, not a direct call -- with an interpreter
    -- that declines to block. bob has the mana to pay twice over, so the Forests
    -- are the discriminator rather than the affordability: WITH the Aura the
    -- engine must not reach for them.
    rays <- S.printingOf s registry "Oppressive Rays"
    prizedUnicorn <- S.printingOf s registry "Prized Unicorn"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = S.combatBoardOf [prizedUnicorn] [piker]
    case (mine, theirs) of
      ([unicorn], [blocker]) -> do
        let (forests, forced) = addForestsFor S.bob forest 6 gs
            taxed = raying rays blocker forced
            declining :: Prompt.Prompt r -> r
            declining p = case p of
              Prompt.DeclareBlockers {} -> Map.empty
              _ -> S.aggressiveAnswer p
            forcedRun = S.runCombat declining forced
            taxedRun = S.runCombat declining taxed
        Spec.assertEqWith s "without the Aura the Unicorn is blocked and bob takes nothing" (S.lifeOf S.bob forcedRun) (Just 20)
        Spec.assertBool s (PlaneswalkerCombatSpec.allUntapped forests forcedRun) "and the forced block cost nothing"
        Spec.assertEqWith s "CR 509.1c: with the Aura, declining stands and bob takes two" (S.lifeOf S.bob taxedRun) (Just 18)
        Spec.assertEqWith s "nothing blocked" (blockersOf unicorn taxedRun) Set.empty
        Spec.assertBool s (PlaneswalkerCombatSpec.allUntapped forests taxedRun) "and no mana was spent"
      _ -> Spec.assertFailure s "fixture should have a Unicorn and a blocker"

  Spec.it s "CR 509.1f Hollow Warrior cannot tap itself to pay for its own block" $ do
    -- Hollow Warrior: "This creature can't attack or block unless you tap an
    -- untapped creature you control not declared as an attacking or blocking
    -- creature this combat." Its 2004-10-04 ruling is this case in words: "You
    -- have to tap a different creature which is not being declared as an attacker
    -- or blocker."
    --
    -- bob's ONLY creature is the Warrior, and that is the discrimination rather
    -- than a convenience. CR 509 has no analogue of CR 508.1f's tapping, so the
    -- Warrior is untapped when CR 509.1f pays whatever the criterion says, and CR
    -- 509.1g has not yet made it a blocking creature. Written Not IsBlocking the
    -- criterion would therefore admit the Warrior ITSELF -- one candidate for one
    -- tap, so Cost.tapCandidates elides the choice -- and the block would stand.
    -- A second untapped creature under bob lets both readings pay, and collapses
    -- the case to green.
    --
    -- A 2/1 attacker so the life delta is unambiguous, and a 4/4 blocker so a
    -- block that stands really does stop it.
    warrior <- S.printingOf s registry "Hollow Warrior"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = S.combatBoardOf [piker] [warrior]
    case (mine, theirs) of
      ([attacker], [blocker]) -> do
        let fought = S.runCombat S.aggressiveAnswer gs
            declared = S.runPure S.aggressiveAnswer (S.runPure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice)) (Combat.declareBlockers S.manaPerformer)
        Spec.assertEqWith s "CR 509.1f: the toll cannot be paid, so nothing blocks and bob takes the Piker's two" (S.lifeOf S.bob fought) (Just 18)
        Spec.assertEqWith s "and the record says so: no blocker was declared" (blockersOf attacker declared) Set.empty
        Spec.assertBool s (PlaneswalkerCombatSpec.allUntapped [blocker] declared) "CR 509.1f is all-or-nothing: the Warrior did not tap itself"
      _ -> Spec.assertFailure s "fixture should have a Piker and a Warrior"
  Spec.it s "CR 509.1 the rewind unwrites the declaration a failed toll named" $ do
    -- The case that separates CR 509.1's preamble from a record that merely
    -- accumulates. bob's ONLY creatures are two Hollow Warriors, so the first
    -- declaration -- both of them -- owes two taps and has nobody to tap, and
    -- CR 509.1f leaves it unpaid. The preamble puts the game back to before it,
    -- which since #2024 includes unwriting Combat.declaredBlockers.
    --
    -- The second declaration is where that matters: with only the first Warrior
    -- blocking, the second is untapped and no longer declared, so it can pay.
    -- A rewind that left the first declaration's ids standing would exclude it,
    -- the toll would fail again, and CR 509.1c's degradation would end in no
    -- blocks at all.
    --
    -- A STATEFUL answerer, because a pure one cannot make a second, different
    -- declaration: it answers both prompts the same way and the case collapses.
    warrior <- S.printingOf s registry "Hollow Warrior"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = S.combatBoardOf [piker] [warrior, warrior]
    case (mine, theirs) of
      ([attacker], [first, second]) -> do
        let answering :: Prompt.Prompt r -> State.State Int r
            answering p = case p of
              Prompt.DeclareBlockers _ _ _ attackers -> do
                seen <- State.get
                State.put (seen + 1)
                pure $ case attackers of
                  [] -> Map.empty
                  a : _ ->
                    if seen == (0 :: Int)
                      then Map.fromList [(first, Set.singleton a), (second, Set.singleton a)]
                      else Map.singleton first (Set.singleton a)
              _ -> pure (S.aggressiveAnswer p)
            fought = runCombatCounting answering gs
            declared = State.evalState (fmap snd (Engine.runGame answering (S.runPure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice)) (Combat.declareBlockers S.manaPerformer))) 0
        Spec.assertEqWith s "CR 509.1: the second declaration pays and blocks, so bob takes nothing" (S.lifeOf S.bob fought) (Just 20)
        Spec.assertEqWith s "and the block that stands is the second declaration's, not the first" (blockersOf attacker declared) (Set.singleton first)
        Spec.assertBool s (not (PlaneswalkerCombatSpec.allUntapped [second] declared)) "CR 509.1f: the Warrior the rewind released is what paid"
      _ -> Spec.assertFailure s "fixture should have a Piker and two Warriors"

  Spec.it s "CR 734.1 the block declaration asked again after an unpaid toll says why, until it is made" $ do
    -- The rewind case's board: both Warriors owe a tap nobody can pay, then the
    -- first alone is paid for by the second.
    warrior <- S.printingOf s registry "Hollow Warrior"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = S.combatBoardOf [piker] [warrior, warrior]
    case (mine, theirs) of
      ([attacker], [first, second]) -> do
        let answering :: Asked.Asked GameState.GameState r -> State.State [Maybe Undoing.Undoing] r
            answering asked = case Asked.prompt asked of
              Prompt.DeclareBlockers {} -> do
                earlier <- State.get
                State.put (earlier <> [Map.lookup S.bob (Bookkeeping.undone (GameState.bookkeeping (Asked.game asked)))])
                pure $
                  if null earlier
                    then Map.fromList [(first, Set.singleton attacker), (second, Set.singleton attacker)]
                    else Map.singleton first (Set.singleton attacker)
              p -> pure (S.aggressiveAnswer p)
            attacked = S.runPure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice)
            ((_, after), seen) = State.runState (Engine.runGameAsked answering attacked (Combat.declareBlockers S.manaPerformer)) []
        Spec.assertEqWith s "the second ask says the toll was not paid" seen [Nothing, Just Undoing.UnpaidCost]
        Spec.assertEqWith s "the second declaration stands" (blockersOf attacker after) (Set.singleton first)
        Spec.assertEqWith s "and the note is gone once it is made" (Bookkeeping.undone (GameState.bookkeeping after)) Map.empty
      _ -> Spec.assertFailure s "fixture should have a Piker and two Warriors"

-- CR 305.7 as the SIX readers in this module read it, which is one shared gate:
-- Parun.Engine.Projection.liveAfterLayers. Ashaya, Soul of the Wild makes its
-- controller's nontoken creatures Forest LANDS at layer 4, and Blood Moon then
-- depends on that (CR 613.8a) and SETS every nonbasic land's subtype to Mountain,
-- which by CR 305.7 takes the animated permanent's rules text -- its combat
-- sentence included.
--
-- What each case here discriminates is the gate's READING, not the strip: the gate
-- has to judge Blood Moon's "nonbasic land" against the FINISHED projection, which
-- CR 613.10 and CR 613.11 permit because every reader in this module runs after
-- the layers. Judged against BASE characteristics the animated creature is no land
-- at all and keeps its sentence, and that is the only difference the boards below
-- turn on.
--
-- FOUR boards a case, differing in nothing but which of the two permanents is
-- present, and each of the three controls is load-bearing. Ashaya alone ADDS a
-- land type, and CR 305.7's last sentence keeps the rules text of a land that
-- gains types in addition to its own; Blood Moon alone names no creature. Only
-- the conjunction strips.
--
-- ONE CASE PER READER, named in the case's own comment, because each reader keeps
-- its own copy of the `null setEffs || ...` guard: one case for the gate would
-- leave a change to any single copy regressing silently.
--
-- No reader in this module is left without one, Hollow Warrior having supplied
-- the last thing missing: a cost to block printed on a nontoken creature, which
-- is what Ashaya can animate. Parun.Engine.PlayerEffect's share is pinned in
-- Parun.PlayerEffectSpec and Parun.Engine.ObjectRestriction's in
-- data/scenarios/object-restriction/cr-305-7-an-animated-garland-set-to-mountain-prohibits-no-sacrifice.json.
--
-- A BOARD THAT CANNOT DISCRIMINATE, recorded because it looks like the obvious
-- one: Glacial Crasher ("this creature can't attack unless you control a
-- Mountain") is no witness for the restriction reader, since Blood Moon makes
-- every nonbasic land a Mountain and the gate is satisfied whether or not the
-- Crasher's own sentence survived. The block-cost case
-- (data/scenarios/combat-cost) has a second such trap of its own.
landSubtypeStripSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
landSubtypeStripSpec s registry = Spec.describe s "LandSubtypeStrip" $ do
  Spec.it s "CR 305.7 an animated Bonded Construct set to Mountain may attack alone" $ do
    -- Parun.Engine.CombatRestriction.inForce, whose `keepsAbilities` holds the gate
    -- for the rows `restricted` then selects from. The Construct is an ARTIFACT
    -- creature and Ashaya animates creatures, so the animation reaches it; a Silent
    -- Arbiter would do as well for the strip and worse for the reading, its
    -- sentence naming no creature to be judged.
    ashaya <- S.printingOf s registry "Ashaya, Soul of the Wild"
    bloodMoon <- S.printingOf s registry "Blood Moon"
    bondedConstruct <- S.printingOf s registry "Bonded Construct"
    let (base, mine, _) = S.combatBoardOf [bondedConstruct] []
        with extras = CombatEffectSpec.withPermanents S.alice extras base
    case mine of
      [construct] -> do
        let alone = Combat.legalAttackDeclaration S.alice [construct]
            stripped = with [ashaya, bloodMoon]
        Spec.assertEqWith
          s
          "attacking alone stays illegal until Ashaya and Blood Moon are both on the battlefield"
          (alone base, alone (with [ashaya]), alone (with [bloodMoon]), alone stripped)
          (False, False, False, True)
        -- Anchors, so a failure above says which half moved. Both readings of the
        -- gate agree about these -- they are the layer fold's answer, not the
        -- gate's -- so they cannot make the line above pass.
        Spec.assertBool s (Set.member Subtype.Mountain (Projection.subtypesOf construct stripped)) "the Construct is a Mountain"
        Spec.assertBool s (Projection.isCreatureOf construct stripped) "and still a creature (CR 305.7: setting a subtype removes no card type)"
      _ -> Spec.assertFailure s "fixture should have one Construct"
  Spec.it s "CR 305.7 animated Berserkers of Blood Ridge set to Mountain need not attack" $ do
    -- Parun.Engine.AttackRequirement.instances. Berserkers of Blood Ridge {4}{R}
    -- 4/4 says nothing but "this creature attacks each combat if able", and the
    -- gate needs the requirement printed on a CREATURE: Curse of the Nightly Hunt
    -- is an Aura, and Ashaya animates nontoken creatures, so the Curse can never
    -- reach this gate. Otarian Juggernaut prints the requirement on a creature
    -- too (conditionalAttackRequirementSpec below), but gates it on a threshold,
    -- so the Berserkers is still the one that isolates the strip.
    ashaya <- S.printingOf s registry "Ashaya, Soul of the Wild"
    bloodMoon <- S.printingOf s registry "Blood Moon"
    berserkers <- S.printingOf s registry "Berserkers of Blood Ridge"
    let (base, mine, _) = S.combatBoardOf [berserkers] []
        with extras = CombatEffectSpec.withPermanents S.alice extras base
    case mine of
      [required] -> do
        let declining = Combat.legalAttackDeclaration S.alice []
            stripped = with [ashaya, bloodMoon]
        Spec.assertEqWith
          s
          "declining stays illegal until Ashaya and Blood Moon are both on the battlefield"
          (declining base, declining (with [ashaya]), declining (with [bloodMoon]), declining stripped)
          (False, False, False, True)
        -- The anti-vacuity leg: attacking is still legal under the strip, so
        -- declining became legal because the requirement went away rather than
        -- because a Mountain creature-land may no longer attack.
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [required] stripped) "and attacking with them is still legal"
      _ -> Spec.assertFailure s "fixture should have one Berserkers"
  Spec.it s "CR 305.7 whole cards: the strip unforces the Berserkers' attack in a real declare attackers step" $ do
    -- The gameplay-level case for the same reader, through Engine.runStep -- the
    -- priority loop and CR 703.4i's turn-based action -- with an interpreter that
    -- declines to attack. Both worlds are read off bob's life: unstripped the
    -- rules force the 4/4 through, stripped the declination stands.
    ashaya <- S.printingOf s registry "Ashaya, Soul of the Wild"
    bloodMoon <- S.printingOf s registry "Blood Moon"
    berserkers <- S.printingOf s registry "Berserkers of Blood Ridge"
    let (base, mine, _) = S.combatBoardOf [berserkers] []
        stripped = CombatEffectSpec.withPermanents S.alice [ashaya, bloodMoon] base
        declining :: Prompt.Prompt r -> r
        declining p = case p of
          Prompt.DeclareAttackers {} -> []
          _ -> S.aggressiveAnswer p
        forced = S.runCombat declining base
        after = S.runCombat declining stripped
    Spec.assertEqWith s "unstripped, the requirement forces the attack and bob takes four" (S.lifeOf S.bob forced) (Just 16)
    Spec.assertEqWith s "and they really were declared" (S.attackerDeclarationsOf forced) mine
    Spec.assertEqWith s "stripped, bob takes nothing" (S.lifeOf S.bob after) (Just 20)
    Spec.assertEqWith s "and nothing was declared" (S.attackerDeclarationsOf after) []
  Spec.it s "CR 305.7 an animated Windborn Muse set to Mountain taxes nothing" $ do
    -- Parun.Engine.AttackCost.costsOn. Windborn Muse {3}{W} 2/3 prints Ghostly
    -- Prison's sentence on a CREATURE, which is what lets Ashaya animate it -- the
    -- Prison itself is an enchantment and can never reach this gate. Both go under
    -- BOB, since by CR 109.5 the cost's "you" is the Muse's own controller and only
    -- an attack on that player is taxed. alice's Forests are BASIC, so Blood Moon
    -- leaves the payment's source alone and the tax is the only thing that moves.
    --
    -- The tax is read off the board rather than asserted as a number: a Forest
    -- makes one mana and the tax is {2}, so "were the Forests tapped" is CR
    -- 508.1j's payment exactly.
    ashaya <- S.printingOf s registry "Ashaya, Soul of the Wild"
    bloodMoon <- S.printingOf s registry "Blood Moon"
    windbornMuse <- S.printingOf s registry "Windborn Muse"
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    let (board, mine, _) = S.combatBoardOf [piker] []
        (forests, base) = CombatEffectSpec.addForests forest 2 (snd (S.addPermanent windbornMuse S.bob board))
        with extras = CombatEffectSpec.withPermanents S.bob extras base
        declared b = S.runPure S.aggressiveAnswer b (Combat.declareAttackers S.manaPerformer S.alice)
        paid b = PlaneswalkerCombatSpec.allTapped forests (declared b)
        stripped = with [ashaya, bloodMoon]
    Spec.assertEqWith
      s
      "the {2} is paid until Ashaya and Blood Moon are both on the battlefield"
      (paid base, paid (with [ashaya]), paid (with [bloodMoon]), paid stripped)
      (True, True, True, False)
    -- Two anti-vacuity legs, and the first is the one that matters: nothing was
    -- paid because nothing was owed, not because the declaration was refused for
    -- want of mana (CR 508.1's preamble undoes an unpayable declaration whole).
    Spec.assertEqWith s "the Piker attacked anyway" (S.attackerDeclarationsOf (declared stripped)) mine
    Spec.assertBool s (PlaneswalkerCombatSpec.allUntapped forests (declared stripped)) "and not one Forest went"

-- alice attacks with one creature per printing in `mine`; bob defends with a
-- Goblin Piker, holds Curtain of Light and the two Plains that pay its {1}{W},
-- and has one card left in his library so the spell's draw is not a CR 104.3c
-- loss. Returns the attackers, the blocker and the spell.
curtainBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  [Printing.Printing] ->
  (GameState.GameState, [ObjectId.ObjectId], [ObjectId.ObjectId], ObjectId.ObjectId)
curtainBoard plains piker curtain mine =
  let (gs0, ours, yours) = S.combatBoardOf mine [piker]
      paid = snd (S.addPermanent plains S.bob (snd (S.addPermanent plains S.bob gs0)))
      (curtainId, withCard) = S.addHandCard curtain S.bob paid
      stocked = snd (S.addLibraryCard plains S.bob withCard)
   in (stocked, ours, yours, curtainId)

-- Decline every block, cast whatever is castable, and aim every target at
-- `victim`. The cast is bob's: Curtain of Light is the only card in his hand.
--
-- Blocks are DECLINED so that the only route into CR 509.1h's status is the
-- spell -- an aggressive block would confer it by declaration and hide the case.
castCurtain :: ObjectId.ObjectId -> Prompt.Prompt r -> r
castCurtain victim p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToCreature victim))) sets
  Prompt.ChooseAction {} -> S.castAnswer p
  Prompt.DeclareBlockers {} -> Map.empty
  _ -> S.aggressiveAnswer p

-- castCurtain's paired control: the same declined blocks, and no cast. The ONE
-- difference between the two answerers is whether the spell is cast.
declineBlocks :: Prompt.Prompt r -> r
declineBlocks p = case p of
  Prompt.DeclareBlockers {} -> Map.empty
  _ -> S.aggressiveAnswer p

-- CR 509.1g's blocker-side event as a DECLARATION recorded it. CR 509.4's entry
-- records the same event under another producer, and the producer is exactly
-- what keeps CR 509.3b off it, so a test asking "was anything declared" has to
-- read the producer rather than the constructor.
blockerWasDeclared :: GameEvent.GameEvent -> Bool
blockerWasDeclared e = case e of
  GameEvent.BecameBlocking b -> BecameBlocking.producer b == BlockProducer.Declared
  _ -> False

-- Its complement: CR 509.4's own producer, which CR 509.3d fires off.
blockerEnteredBlocking :: GameEvent.GameEvent -> Bool
blockerEnteredBlocking e = case e of
  GameEvent.BecameBlocking b -> BecameBlocking.producer b == BlockProducer.PutOntoBattlefield
  _ -> False

-- CR 509.1h's escape clause: "an effect says that it becomes blocked". Curtain
-- of Light is the pool's producer -- {1}{W} INSTANT, "Cast this spell only
-- during combat after blockers are declared. Target unblocked attacking creature
-- becomes blocked. Draw a card."
--
-- Its window is CastingRestriction.AfterBlockersDeclared, read through
-- Turn.afterBlockersDeclared; data/scenarios/combat-cost/cr-506-8b-the-window-opens-at-the-declaration-and-runs-to-the-end-of-the-combat.json
-- proves CR 506.8b's boundary step by step.
--
-- Sacred Prey ("Whenever this creature becomes blocked, you gain 1 life") is the
-- observer for CR 509.3c, which says a "becomes blocked" ability triggers on the
-- effect exactly as it does on the declaration. Its 1 life and the Prey's 1
-- power are the two numbers every leg is read off, and they move different
-- players' totals.
--
-- THREE readings of the board are told apart, because two of them agree about
-- bob's life total: became blocked by the effect (blocked, nothing blocking it,
-- both creatures alive), blocked by the declaration (blocked, the Piker in its
-- history, both creatures dead), and never blocked (unblocked, bob down 1).
becomesBlockedSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
becomesBlockedSpec s registry = Spec.describe s "BecomesBlocked" $ do
  Spec.it s "CR 509.1h whole card: Curtain of Light blocks an unblocked attacker, with nothing blocking it" $ do
    plains <- S.printingOf s registry "Plains"
    piker <- S.printingOf s registry "Goblin Piker"
    prey <- S.printingOf s registry "Sacred Prey"
    curtain <- S.printingOf s registry "Curtain of Light"
    case curtainBoard plains piker curtain [prey] of
      (gs, [attacker], [blocker], _) -> do
        let atBlockers = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) S.aggressiveAnswer gs
            cast = CombatEffectSpec.runToEndOfCombat (castCurtain attacker) atBlockers
            -- The control: the same board, the same declined blocks, nothing
            -- cast. The Prey is unblocked and bob takes its 1.
            uncast = CombatEffectSpec.runToEndOfCombat declineBlocks atBlockers
            -- The other reading: blocked by the DECLARATION rather than by the
            -- effect. Same board again, and the only change is that bob blocks.
            declared = CombatEffectSpec.runToEndOfCombat S.aggressiveAnswer atBlockers
        Spec.assertEqWith s "the leg hands over at the declare blockers step, so the spell is cast after the declaration" (TurnRegisters.phase (GameState.turn atBlockers)) (Phase.Combat CombatStep.DeclareBlockers)
        -- The discriminating assertions: blocked, and blocked by NOTHING.
        Spec.assertBool s (Combat.isBlocked attacker cast) "CR 509.1h: the effect made it a blocked creature"
        Spec.assertEqWith s "and no creature is blocking it" (Combat.blockersOf attacker cast) Set.empty
        Spec.assertEqWith s "CR 510.1c: so it assigns no combat damage and bob takes nothing" (S.lifeOf S.bob cast) (Just 20)
        Spec.assertEqWith s "CR 509.3c: the Prey's becomes-blocked trigger fired" (S.lifeOf S.alice cast) (Just 21)
        Spec.assertBool s (S.onBattlefield attacker cast && S.onBattlefield blocker cast) "nothing was dealt damage either way"
        Spec.assertEqWith s "and bob drew the card the spell says to draw" (length (Game.zoneMembers Zone.Library S.bob cast)) 0
        -- CR 509.3d: "it won't trigger if the creature becomes blocked by an
        -- effect rather than a creature". The event that condition reads is the
        -- one the declaration leg below does record, so this pair is what says
        -- the effect records the attacking side and only that.
        Spec.assertBool s (not (any (blockerWasDeclared . LoggedEvent.event) (TurnRegisters.events (GameState.turn cast)))) "no blocker was declared for it"
        -- Never blocked: the trigger is silent and the Prey connects.
        Spec.assertBool s (not (Combat.isBlocked attacker uncast)) "control: with no spell the attacker is unblocked"
        Spec.assertEqWith s "control: so bob takes the Prey's 1" (S.lifeOf S.bob uncast) (Just 19)
        Spec.assertEqWith s "control: and alice gains nothing" (S.lifeOf S.alice uncast) (Just 20)
        Spec.assertEqWith s "control: bob's library is untouched" (length (Game.zoneMembers Zone.Library S.bob uncast)) 1
        -- Blocked by the declaration: the same status from the other writer,
        -- and the board tells them apart by CR 509.1h's history (Combat.blockedBy;
        -- the Piker's death prunes it from Combat.blockers, CR 506.4) and by who
        -- is left alive.
        Spec.assertBool s (Combat.isBlocked attacker declared) "declaration leg: blocked as well"
        Spec.assertEqWith s "declaration leg: but the Piker is what blocked it" (Map.lookup attacker (Combat.Type.blockedBy (TurnRegisters.combat (GameState.turn declared)))) (Just (Set.singleton blocker))
        Spec.assertEqWith s "declaration leg: the same trigger fires" (S.lifeOf S.alice declared) (Just 21)
        Spec.assertBool s (not (S.onBattlefield attacker declared) && not (S.onBattlefield blocker declared)) "declaration leg: and the two creatures trade"
        Spec.assertBool s (any (blockerWasDeclared . LoggedEvent.event) (TurnRegisters.events (GameState.turn declared))) "declaration leg: and CR 509.3d's event IS recorded there"
      _ -> Spec.assertFailure s "fixture should have one attacker and two blockers"

-- alice attacks with a Spined Thopter and a Sacred Prey; bob defends with NO
-- creature at all, holds Flash Foliage and the three Forests that pay its
-- {2}{G}, and has one card left in his library so the spell's draw is not a CR
-- 104.3c loss. Returns the two attackers and the spell.
--
-- No blocker for bob is the point: it removes the declaration route entirely, so
-- nothing on this board can confer blocking status except the spell.
foliageBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  (GameState.GameState, [ObjectId.ObjectId], ObjectId.ObjectId)
foliageBoard forest thopter prey foliage =
  let (gs0, ours, _) = S.combatBoardOf [thopter, prey] []
      lands = List.foldl' (\g _ -> snd (S.addPermanent forest S.bob g)) gs0 [1 :: Int, 2, 3]
      (foliageId, withCard) = S.addHandCard foliage S.bob lands
      stocked = snd (S.addLibraryCard forest S.bob withCard)
   in (stocked, ours, foliageId)

-- foliageBoard with ONE attacker of the caller's choosing and everything else
-- held fixed: the three Forests that pay {2}{G}, Flash Foliage in hand, a card
-- left in the library for its draw, and no creature for bob, so the token's
-- arrival is the only way anything becomes a blocking creature. Returns the
-- attacker.
soloFoliageBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  (GameState.GameState, [ObjectId.ObjectId])
soloFoliageBoard forest attacker foliage =
  let (gs0, ours, _) = S.combatBoardOf [attacker] []
      lands = List.foldl' (\g _ -> snd (S.addPermanent forest S.bob g)) gs0 [1 :: Int, 2, 3]
      (_, withCard) = S.addHandCard foliage S.bob lands
      stocked = snd (S.addLibraryCard forest S.bob withCard)
   in (stocked, ours)

-- Decline every block -- bob has nothing to declare anyway -- cast whatever is
-- castable, and aim the target at `victim`. The offered set is FILTERED rather
-- than replaced, so a leg whose target the card's own slot does not admit takes
-- no target at all instead of quietly succeeding on a hand-built recipient.
castFoliage :: ObjectId.ObjectId -> Prompt.Prompt r -> r
castFoliage victim p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (\(_, rs) -> Set.filter (== Recipient.ToCreature victim) rs) sets
  Prompt.ChooseAction {} -> S.castAnswer p
  Prompt.DeclareBlockers {} -> Map.empty
  _ -> S.aggressiveAnswer p

-- The creatures currently blocking an attacker, as a list. CR 506.4 removes a
-- permanent from combat as it leaves the battlefield, and Game.ceaseCombat
-- prunes its id from the set as it goes.
liveBlockersOf :: ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
liveBlockersOf attacker gs = Set.toList (Combat.blockersOf attacker gs)

-- alice attacks with a Palace Guard (1/4) and a Foriysian Brigade (2/4); bob
-- defends with NO creature and holds Mirror Match plus the six Islands that pay
-- its {4}{U}{U}. Returns the two attackers.
--
-- No blocker for bob removes the declaration route, so nothing on this board can
-- confer blocking status except the spell -- foliageBoard's reason. Both
-- attackers have TOUGHNESS ABOVE POWER, which is what keeps the tokens alive
-- through the combat damage step: a copy blocking its own original trades equal
-- damage in both directions, and a 1/4 or a 2/4 survives it. A token that died
-- in combat would make the end-of-combat exile unobservable (CR 111.7).
--
-- DIFFERENT POWER (1 and 2), so bob's life at end of combat tells every partial
-- reading apart: 20 with both attackers blocked, 19 with only the Brigade
-- blocked, 18 with only the Guard, 17 with neither.
mirrorMatchBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  (GameState.GameState, [ObjectId.ObjectId])
mirrorMatchBoard island guard brigade mirror =
  let (gs0, ours, _) = S.combatBoardOf [guard, brigade] []
      lands = List.foldl' (\g _ -> snd (S.addPermanent island S.bob g)) gs0 [1 :: Int, 2, 3, 4, 5, 6]
      (_, withCard) = S.addHandCard mirror S.bob lands
   in (withCard, ours)

-- Decline every block -- bob has nothing to declare -- and cast whatever is
-- castable, which on this board is Mirror Match alone. The spell takes no
-- target, so nothing here pins a recipient.
castMirrorMatch :: Prompt.Prompt r -> r
castMirrorMatch p = case p of
  Prompt.ChooseAction {} -> S.castAnswer p
  Prompt.DeclareBlockers {} -> Map.empty
  _ -> S.aggressiveAnswer p

-- CR 509.4: "If a creature is put onto the battlefield blocking, its controller
-- chooses which attacking creature it's blocking as it enters the battlefield
-- (unless the effect that put it onto the battlefield specifies what it's
-- blocking). A creature put onto the battlefield this way is 'blocking' but, for
-- the purposes of trigger events and effects, it never 'blocked'."
--
-- Flash Foliage is the pool's Create-side producer -- {2}{G} INSTANT, "Cast this spell only
-- during combat after blockers are declared. / Create a 1/1 green Saproling
-- creature token that's blocking target creature attacking you. / Draw a card."
-- It is CR 509.4's parenthetical case: the effect specifies what the token
-- blocks, so nothing is prompted.
--
-- THE FLIER IS THE RULE, not decoration. A 1/1 Saproling has neither flying nor
-- reach, so CR 702.9b makes it an illegal blocker for the Spined Thopter and CR
-- 509.1b would throw out any declaration naming that pair -- which the pair of
-- legalBlockDeclaration readings below asserts on the very board where the token
-- IS blocking it. That is CR 509.4b ("A creature that's put onto the battlefield
-- blocking isn't affected by requirements or restrictions that apply to the
-- declaration of blockers") made observable.
--
-- The two attackers have DIFFERENT POWER (2 and 1), so bob's life at end of
-- combat is the discriminating quantity: 19 correct, 17 both when the rider is
-- dropped and when the entry is routed through CR 509.1's legality. Those two
-- are told apart by the second leg, which the legality reading leaves green (its
-- attacker has no flying) and the dropped rider reddens at alice-21.
--
-- The second leg is also what catches an implementation that IGNORES the slot
-- and attaches the token to some other attacker: measured against
-- Map.lookupMin of Combat.attackers it leaves leg one green, the Thopter
-- holding the lower object id, and reddens leg two's alice-21.
--
-- Sacred Prey ("Whenever this creature becomes blocked, you gain 1 life") is CR
-- 509.3c's observer, and its trigger is what proves the THIRD producer of
-- GameEvent.AttackerBlocked: an attacker that was unblocked becomes blocked when
-- a creature is put onto the battlefield blocking it.
putOntoBattlefieldBlockingSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
putOntoBattlefieldBlockingSpec s registry = Spec.describe s "PutOntoBattlefieldBlocking" $ do
  Spec.it s "CR 509.4 whole card: Flash Foliage's Saproling blocks the flier it could never have been declared against" $ do
    forest <- S.printingOf s registry "Forest"
    thopter <- S.printingOf s registry "Spined Thopter"
    prey <- S.printingOf s registry "Sacred Prey"
    foliage <- S.printingOf s registry "Flash Foliage"
    case foliageBoard forest thopter prey foliage of
      (gs, [flier, ground], _) -> do
        let atBlockers = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) S.aggressiveAnswer gs
            -- The same answerer twice: once stopped before combat damage, where
            -- the token is still alive and the combat record can be read against
            -- it, and once run to the end, where the life totals are.
            blocking = S.runToStep (Phase.Combat CombatStep.CombatDamage) (castFoliage flier) atBlockers
            atEnd = CombatEffectSpec.runToEndOfCombat (castFoliage flier) atBlockers
        Spec.assertEqWith s "the leg hands over at the declare blockers step, so the spell is cast after the declaration" (TurnRegisters.phase (GameState.turn atBlockers)) (Phase.Combat CombatStep.DeclareBlockers)
        -- GAMEPLAY FIRST: the Thopter's 2 never reached bob, so the token really
        -- did block it, and only the Prey's 1 got through.
        Spec.assertEqWith s "CR 510.1c: the Thopter's 2 was assigned to the token, so bob takes only the Prey's 1" (S.lifeOf S.bob atEnd) (Just 19)
        -- Identity, still at gameplay level: the Prey is the OTHER attacker, and
        -- its becomes-blocked trigger stayed silent, so the token attached to
        -- the attacker the target slot named rather than to whichever came first.
        Spec.assertEqWith s "and the Prey was not the one blocked, so its CR 509.3c trigger never fired" (S.lifeOf S.alice atEnd) (Just 20)
        case S.tokensOf blocking of
          [saproling] -> do
            Spec.assertEqWith s "CR 509.4: the Saproling is blocking the Thopter" (Combat.blockersOf flier blocking) (Set.singleton saproling)
            Spec.assertEqWith s "and nothing is blocking the Prey" (Combat.blockersOf ground blocking) Set.empty
            -- CR 509.4b, on the very board the token is blocking the flier on.
            -- The pair differs in exactly one thing: which attacker the
            -- hypothetical declaration names.
            Spec.assertBool s (not (Combat.legalBlockDeclaration S.bob (Map.singleton saproling (Set.singleton flier)) blocking)) "CR 702.9b / CR 509.1b: declaring that same Saproling as a blocker for the flier would have been illegal"
            Spec.assertBool s (Combat.legalBlockDeclaration S.bob (Map.singleton saproling (Set.singleton ground)) blocking) "control: and legal against the attacker without flying, so the refusal above is the flying"
            Spec.assertEqWith s "CR 506.4: the token joined combat under bob" (Map.lookup saproling (Combat.Type.joinedUnder (TurnRegisters.combat (GameState.turn blocking)))) (Just S.bob)
            Spec.assertEqWith s "CR 509.4b: and it is not tapped, CR 509.1a's condition belonging to the declaration" (CombatEffectSpec.tapStateOf saproling blocking) (Just TapState.Untapped)
          other -> Spec.assertFailure s ("expected exactly one token, got " <> show (length other))
        -- CR 509.3a and CR 509.3b's last sentence, at event level: the entry
        -- records no declaration.
        Spec.assertBool s (not (any (blockerWasDeclared . LoggedEvent.event) (TurnRegisters.events (GameState.turn atEnd)))) "CR 509.3a / CR 509.3b: no blocker was declared"
        -- Both traded: the Thopter's 1 toughness took the Saproling's 1, and the
        -- Saproling's 1 toughness took the Thopter's 2. That is CR 510.1c damage
        -- being assigned in both directions, which only a real blocker gets.
        Spec.assertBool s (not (S.onBattlefield flier atEnd)) "CR 510.1c: the Thopter took the Saproling's 1 and died"
        Spec.assertBool s (S.onBattlefield ground atEnd) "and the unblocked Prey is untouched"
        Spec.assertEqWith s "and bob drew the card the spell says to draw" (length (Game.zoneMembers Zone.Library S.bob atEnd)) 0
      _ -> Spec.assertFailure s "fixture should have two attackers"
  Spec.it s "CR 509.3c the attacker it is put onto the battlefield blocking becomes blocked" $ do
    -- The same board and the same answerer; the ONE difference is which
    -- attacker the target slot names. Now the Prey is the one blocked, so CR
    -- 509.3c's third producer fires and alice gains 1.
    forest <- S.printingOf s registry "Forest"
    thopter <- S.printingOf s registry "Spined Thopter"
    prey <- S.printingOf s registry "Sacred Prey"
    foliage <- S.printingOf s registry "Flash Foliage"
    case foliageBoard forest thopter prey foliage of
      (gs, [flier, ground], _) -> do
        let atBlockers = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) S.aggressiveAnswer gs
            blocking = S.runToStep (Phase.Combat CombatStep.CombatDamage) (castFoliage ground) atBlockers
            atEnd = CombatEffectSpec.runToEndOfCombat (castFoliage ground) atBlockers
            -- The control: the same board, the same declined blocks, nothing
            -- cast. Both attackers connect.
            uncast = CombatEffectSpec.runToEndOfCombat declineBlocks atBlockers
        Spec.assertEqWith s "CR 509.3c: the Prey was an unblocked creature and a creature put onto the battlefield blocking it made it blocked" (S.lifeOf S.alice atEnd) (Just 21)
        Spec.assertEqWith s "CR 510.1c: so the Prey's 1 was assigned to the token and bob takes only the Thopter's 2" (S.lifeOf S.bob atEnd) (Just 18)
        Spec.assertEqWith s "CR 509.4: the Saproling is blocking the Prey" (Combat.blockersOf ground blocking) (Set.fromList (S.tokensOf blocking))
        Spec.assertEqWith s "and nothing is blocking the Thopter" (Combat.blockersOf flier blocking) Set.empty
        Spec.assertBool s (not (any (blockerWasDeclared . LoggedEvent.event) (TurnRegisters.events (GameState.turn atEnd)))) "CR 509.3a / CR 509.3b: no blocker was declared here either"
        Spec.assertBool s (S.onBattlefield flier atEnd) "the unblocked Thopter is untouched"
        Spec.assertBool s (not (S.onBattlefield ground atEnd)) "and the Prey traded with the Saproling"
        -- The control leg, differing from the first only in whether the spell is
        -- cast: nothing is blocked, nothing triggers, and both attackers connect.
        Spec.assertEqWith s "control: with no spell bob takes 2 and 1" (S.lifeOf S.bob uncast) (Just 17)
        Spec.assertEqWith s "control: and the Prey's trigger is silent" (S.lifeOf S.alice uncast) (Just 20)
        Spec.assertEqWith s "control: nothing is blocking anything" (Combat.Type.blockers (TurnRegisters.combat (GameState.turn uncast))) Map.empty
        Spec.assertEqWith s "control: bob's library is untouched" (length (Game.zoneMembers Zone.Library S.bob uncast)) 1
      _ -> Spec.assertFailure s "fixture should have two attackers"
  -- CR 509.3d's third sentence -- "In addition, it will trigger if a creature is
  -- put onto the battlefield blocking that creature" -- the one form of CR 509.3
  -- that CR 509.4's "never blocked" leaves standing. Rules 509.3a and 509.3b
  -- each end "It won't trigger if the creature is put onto the battlefield
  -- blocking", and this rule says the opposite in as many words.
  --
  -- CR 702.25a's flanking is the observer, and Benalish Cavalry {1}{W} 2/2
  -- carries it and nothing else. The control is Parun.KeywordTriggerSpec's own:
  -- Icehide Golem, the same 2/2 without the keyword, so the pair differs in
  -- exactly one thing -- and both boards are the DECLARATION-free one, bob
  -- holding no creature to declare, so what fires the trigger can only be the
  -- entry.
  --
  -- Read at the combat damage step, before damage is dealt: CR 509.2a resolves
  -- these triggers in the declare blockers step, so a dead Saproling there is
  -- flanking's and never combat's.
  Spec.it s "CR 509.3d a creature put onto the battlefield blocking it triggers the attacker's becomes-blocked-by ability" $ do
    forest <- S.printingOf s registry "Forest"
    cavalry <- S.printingOf s registry "Benalish Cavalry"
    golem <- S.printingOf s registry "Icehide Golem"
    foliage <- S.printingOf s registry "Flash Foliage"
    case (soloFoliageBoard forest cavalry foliage, soloFoliageBoard forest golem foliage) of
      ((flankerBoard, [flanker]), (plainBoard, [plain])) -> do
        let toDamage victim board =
              S.runToStep
                (Phase.Combat CombatStep.CombatDamage)
                (castFoliage victim)
                (S.runToStep (Phase.Combat CombatStep.DeclareBlockers) S.aggressiveAnswer board)
            struck = toDamage flanker flankerBoard
            control = toDamage plain plainBoard
        -- GAMEPLAY FIRST, and the two legs read the same way: what the token is
        -- worth on the board. The flanker's Saproling took CR 702.25a's -1/-1,
        -- went to 0/0 and CR 704.5f buried it; the control's is untouched.
        Spec.assertEqWith s "CR 509.3d: flanking fired off the entry, so the 1/1 Saproling is gone before damage" (fmap (\x -> S.powerToughnessOf x struck) (S.tokensOf struck)) []
        Spec.assertEqWith s "control: the same token, blocking the same 2/2 without flanking, is untouched" (fmap (\x -> S.powerToughnessOf x control) (S.tokensOf control)) [Just (1, 1)]
        -- Anti-vacuity: the token did enter blocking on the leg where it is
        -- gone, so its absence is the trigger rather than a spell that fizzled.
        -- CR 509.1h keeps the attacker blocked with its blocker gone.
        Spec.assertBool s (Combat.isBlocked flanker struck) "CR 509.1h: the flanker is a blocked creature, so a token really did block it"
        Spec.assertBool s (Combat.isBlocked plain control) "and so is the control's attacker"
        -- CR 509.4's two roads, told apart on the board that took the second: no
        -- creature was DECLARED here, and the event CR 509.3d matched carries the
        -- flag that keeps CR 509.3b off it.
        -- The same split on the STATE, read on the leg where the token survives
        -- to be read at all: CR 509.1g's blocking creature, and not CR 509.1a's
        -- declared one.
        Spec.assertEqWith s "CR 509.1g: the surviving token is blocking the control's attacker" (Combat.blockersOf plain control) (Set.fromList (S.tokensOf control))
        Spec.assertEqWith s "CR 509.4b: and it is in no declaration, so it is blocking without ever having blocked" (Combat.Type.declaredBlockers (TurnRegisters.combat (GameState.turn control))) Set.empty
        Spec.assertBool s (not (any (blockerWasDeclared . LoggedEvent.event) (TurnRegisters.events (GameState.turn struck)))) "CR 509.4: nothing was declared as a blocker on this board"
        Spec.assertBool s (any (blockerEnteredBlocking . LoggedEvent.event) (TurnRegisters.events (GameState.turn struck))) "and the event that fired the trigger is the entry's own"
      _ -> Spec.assertFailure s "fixture should have one attacker per board"
  -- CR 509.4 over Effect.CreateCopy rather than Effect.Create, and CR 608.2f's
  -- loop over the whole batch, on one board.
  --
  -- Mirror Match {4}{U}{U} INSTANT -- "Cast this spell only during the declare
  -- blockers step. / For each creature attacking you or a planeswalker you
  -- control, create a token that's a copy of that creature and that's blocking
  -- that creature. / Exile those tokens at end of combat." (Scryfall,
  -- 2026-09-12.)
  --
  -- TWO attackers is the rule, not decoration. The blocking rider is read per
  -- iteration and the slot it names is the loop's own member, so one attacker
  -- would not tell the rider from a token attached to whatever came first --
  -- and "those tokens" is a reference to the whole batch, which one token
  -- cannot distinguish from one iteration's own.
  Spec.it s "CR 509.4 / 608.2f whole card: Mirror Match blocks every attacker with its own copy, and exiles them all" $ do
    island <- S.printingOf s registry "Island"
    guardP <- S.printingOf s registry "Palace Guard"
    brigadeP <- S.printingOf s registry "Foriysian Brigade"
    mirror <- S.printingOf s registry "Mirror Match"
    case mirrorMatchBoard island guardP brigadeP mirror of
      (gs, [guard, brigade]) -> do
        let atBlockers = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) S.aggressiveAnswer gs
            -- The same answerer three times: stopped before combat damage, where
            -- the tokens are alive and the combat record reads against them; at
            -- the end of combat step, where the life totals are; and past it,
            -- where the delayed ability has resolved.
            blocking = S.runToStep (Phase.Combat CombatStep.CombatDamage) castMirrorMatch atBlockers
            atEnd = CombatEffectSpec.runToEndOfCombat castMirrorMatch atBlockers
            after = S.runToStep Phase.PostcombatMain castMirrorMatch atBlockers
            liveTokens g = filter (\x -> S.onBattlefield x g) (S.tokensOf g)
        Spec.assertEqWith s "the leg hands over at the declare blockers step, which is the only window the spell may be cast in" (TurnRegisters.phase (GameState.turn atBlockers)) (Phase.Combat CombatStep.DeclareBlockers)
        -- GAMEPLAY FIRST: neither attacker's damage reached bob, so BOTH
        -- iterations put their token onto the battlefield blocking the creature
        -- that iteration copied.
        Spec.assertEqWith s "CR 509.4 / 510.1c: both attackers were blocked by their own copy, so neither the Guard's 1 nor the Brigade's 2 reached bob" (S.lifeOf S.bob atEnd) (Just 20)
        -- CR 608.2f's batch, at gameplay level: the delayed ability named EVERY
        -- token the loop minted, not the last iteration's alone.
        Spec.assertEqWith s "CR 603.7 / 608.2f: \"those tokens\" is the whole batch, so the end of combat step leaves none of them on the battlefield" (length (liveTokens after)) 0
        -- Anti-vacuity for the exile: the tokens were alive going into the end
        -- of combat step, so their absence after it is the delayed ability
        -- rather than CR 704.5g or a spell that minted nothing.
        Spec.assertEqWith s "both tokens survived combat damage, so the exile is what removed them" (length (liveTokens atEnd)) 2
        Spec.assertEqWith s "CR 707.1: one copy per attacker, and no more" (length (liveTokens blocking)) 2
        Spec.assertEqWith s "CR 509.4: the Guard is blocked by exactly one creature" (length (liveBlockersOf guard blocking)) 1
        Spec.assertEqWith s "and so is the Brigade, by a different one" (length (liveBlockersOf brigade blocking)) 1
        Spec.assertEqWith s "CR 509.4: and between them the blockers are the two tokens, so neither token blocks both" (Set.fromList (liveBlockersOf guard blocking <> liveBlockersOf brigade blocking)) (Set.fromList (liveTokens blocking))
        -- CR 509.4b: nothing was declared, on the board the tokens are blocking.
        Spec.assertBool s (not (any (blockerWasDeclared . LoggedEvent.event) (TurnRegisters.events (GameState.turn atEnd)))) "CR 509.4: no blocker was declared on this board"
        Spec.assertBool s (S.onBattlefield guard atEnd && S.onBattlefield brigade atEnd) "and both attackers survived their copy's damage, which is what keeps the tokens alive to be exiled"
      _ -> Spec.assertFailure s "fixture should have two attackers"

-- CR 508.1d's OBJECT axis -- what a required creature has to attack, rather than
-- merely that it must attack -- proved by Alluring Siren ("{T}: Target creature
-- an opponent controls attacks you this turn if able"). The subject-only shape is
-- Curse of the Nightly Hunt's, in attackCostSpec above and in Parun.CombatSpec;
-- publicEnemySpec below is this axis on the PRINTED carrier.
--
-- bob controls a Jace Beleren, so CR 508.1b offers alice's attacker TWO
-- announcements and the narrowing has something to narrow. That is the Siren's
-- own ruling: "if the targeted creature would be able to attack either you or a
-- planeswalker you control, it must attack you, not the planeswalker."
--
-- alice also controls a second creature the Siren never touched, which is what
-- makes the target prompt a real choice (one candidate would short-circuit it)
-- and what keeps "every creature must attack bob" from passing for the answer.
alluringSirenSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
alluringSirenSpec s registry = Spec.describe s "AlluringSiren" $ do
  Spec.it s "CR 508.1d the requirement is obeyed by attacking bob and not by attacking bob's Jace" $ do
    siren <- S.printingOf s registry "Alluring Siren"
    jace <- S.printingOf s registry "Jace Beleren"
    piker <- S.printingOf s registry "Goblin Piker"
    centaur <- S.printingOf s registry "Windseeker Centaur"
    case sirenBoard siren jace piker centaur of
      Nothing -> Spec.assertFailure s "fixture should build"
      Just (control, lured, free, jaceId, activated) -> do
        -- THE OBJECT AXIS. Attacking Jace is a declaration that attacks with the
        -- required creature and still disobeys the requirement, which is the one
        -- thing the subject-only carrier could not say.
        Spec.assertBool
          s
          (not (Combat.legalAttackDeclarationAs S.alice [(lured, AttackTarget.OfPlaneswalker jaceId)] activated))
          "CR 508.1d: announcing Jace does not obey 'attacks you if able'"
        Spec.assertBool
          s
          (Combat.legalAttackDeclarationAs S.alice [(lured, AttackTarget.OfPlayer S.bob)] activated)
          "announcing bob does"
        -- The subject axis, still live: declining is illegal under the same
        -- requirement.
        Spec.assertBool s (not (Combat.legalAttackDeclaration S.alice [] activated)) "declining to attack obeys nothing"
        -- The creature the Siren never named is unconstrained on both axes, so
        -- "attacking Jace is illegal" is about the requirement rather than about
        -- the board.
        Spec.assertBool
          s
          (Combat.legalAttackDeclarationAs S.alice [(lured, AttackTarget.OfPlayer S.bob), (free, AttackTarget.OfPlaneswalker jaceId)] activated)
          "and the unnamed creature may still attack Jace alongside it"
        -- The control board differs in exactly one thing: the Siren's ability
        -- never resolved.
        Spec.assertBool
          s
          (Combat.legalAttackDeclarationAs S.alice [(lured, AttackTarget.OfPlaneswalker jaceId)] control)
          "without the Siren's ability, that same creature may attack Jace"
        Spec.assertBool s (Combat.legalAttackDeclaration S.alice [] control) "and may decline altogether"
  Spec.it s "CR 514.2 the stored requirement lasts exactly the turn" $ do
    -- "This turn" is Duration.UntilEndOfTurn, which Expiry.arm turns into
    -- Expiry.AtCleanup -- so the cleanup step's sweep is what has to drop the
    -- stored row. Read off the store, since a second declare attackers step in
    -- the same turn is the only other place it would show, and this fixture has
    -- none.
    siren <- S.printingOf s registry "Alluring Siren"
    jace <- S.printingOf s registry "Jace Beleren"
    piker <- S.printingOf s registry "Goblin Piker"
    centaur <- S.printingOf s registry "Windseeker Centaur"
    case sirenBoard siren jace piker centaur of
      Nothing -> Spec.assertFailure s "fixture should build"
      Just (control, lured, _, _, activated) -> do
        Spec.assertEqWith s "stored once the ability has resolved" (fmap ActiveAttackRequirement.attacker (StoredEffects.attackRequirements (GameState.stored activated))) [RestrictedCreatures.Named lured]
        Spec.assertEqWith s "and gone at cleanup (CR 514.2)" ((StoredEffects.attackRequirements . GameState.stored) (Expiry.dropAtCleanup activated)) []
        Spec.assertEqWith s "nothing was stored without the ability" (StoredEffects.attackRequirements (GameState.stored control)) []

-- CR 601.2c: aim the Siren's ability at one particular creature. The offered set
-- is FILTERED rather than rebuilt, so the target the engine re-reads at
-- resolution (CR 608.2b) is the one it offered.
aimingAt :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimingAt oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter ((==) (Just oid) . Recipient.objectOf) . snd) sets
  _ -> S.identityAnswer p

-- alice's two creatures against bob's Jace and bob's Siren, returned twice: once
-- untouched, and once with the Siren's ability resolved on alice's FIRST creature.
-- The two differ in that resolution and what paying for it did to bob's own side
-- (the Siren is tapped); nothing on alice's side of the board moves, which is
-- what every paired assertion below rests on.
sirenBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Maybe (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
sirenBoard siren jace piker centaur =
  let (gs0, mine, theirs) = S.combatBoardOf [piker, centaur] [jace, siren]
   in case (mine, theirs, Face.activatedAbilities (S.combinedFace siren)) of
        ([lured, free], [jaceId, sirenId], ability : _) ->
          let control = S.addCounter CounterKind.Loyalty 3 jaceId gs0
              ready =
                control
                  { GameState.turn =
                      (GameState.turn control)
                        { TurnRegisters.priority = Just S.bob
                        }
                  }
              activated = snd (Engine.runGamePure (aimingAt lured) ready (Activate.activateAbility S.bob sirenId ability))
           in Just (control, lured, free, jaceId, snd (Engine.runGamePure (aimingAt lured) activated Stack.resolveTop))
        _ -> Nothing

-- Declines CR 508.1a's declaration the first time and declares everything the
-- second, counting the asks. The first answer is ILLEGAL rather than
-- unaffordable, which is CR 508.1's preamble reached through CR 508.1d instead of
-- through CR 508.1j.
declineThenAttackAnswer :: Prompt.Prompt r -> State.State Natural.Natural r
declineThenAttackAnswer p = case p of
  Prompt.DeclareAttackers _ _ candidates -> do
    asked <- State.get
    State.put (asked + 1)
    pure (if asked == 0 then [] else candidates)
  _ -> pure (S.identityAnswer p)

-- declineThenAttackAnswer's twin for CR 509.1a: no blocks the first time, every
-- candidate on the first attacker the second.
declineThenBlockAnswer :: Prompt.Prompt r -> State.State Natural.Natural r
declineThenBlockAnswer p = case p of
  Prompt.DeclareBlockers _ _ mine attackers -> do
    asked <- State.get
    State.put (asked + 1)
    pure $ case attackers of
      [] -> Map.empty
      a : _ ->
        if asked == 0
          then Map.empty
          else Map.fromList (fmap (\(b, _) -> (b, Set.singleton a)) mine)
  _ -> pure (S.identityAnswer p)

-- CR 508.1's and CR 509.1's preambles reached through the ILLEGAL-declaration
-- clauses (CR 508.1c/508.1d, CR 509.1b/509.1c) rather than through the payment
-- clauses -- both end "the declaration ... is illegal", so both take the same
-- rewind, and attackCostSpec's and blockCostSpec's retry cases are the payment
-- half of the same behaviour.
--
-- Each board is chosen so the ceiling's own declaration is SMALLER than the one
-- the player then makes: a requirement over one creature leaves several
-- declarations attaining CR 508.1d's maximum, and forcedAttackDeclaration takes
-- the smallest. An engine that substituted the ceiling rather than asking again
-- would send one creature where two were declared.
declarationRetrySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
declarationRetrySpec s registry = Spec.describe s "DeclarationRetry" $ do
  Spec.it s "CR 734.1 the declaration asked again after CR 508.1d says why, until it is made" $ do
    berserkers <- S.printingOf s registry "Berserkers of Blood Ridge"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, _) = S.combatBoardOf [berserkers, piker] []
        ((_, after), (_, seen)) = State.runState (Engine.runGameAsked (notedAt S.alice declineThenAttackAnswer) gs (Combat.declareAttackers S.manaPerformer S.alice)) (0, [])
    Spec.assertEqWith s "the second ask says the declaration was illegal" seen [Nothing, Just Undoing.IllegalDeclaration]
    Spec.assertEqWith s "the second declaration stands" (Set.fromList (S.attackerDeclarationsOf after)) (Set.fromList mine)
    Spec.assertEqWith s "and the note is gone once it is made" (Bookkeeping.undone (GameState.bookkeeping after)) Map.empty
  Spec.it s "CR 734.1 the block declaration asked again after CR 509.1c says why, until it is made" $ do
    screen <- S.printingOf s registry "Razorgrass Screen"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = CombatEffectSpec.attacking [piker] [screen, piker]
    case mine of
      [attacker] -> do
        let ((_, after), (_, seen)) = State.runState (Engine.runGameAsked (notedAt S.bob declineThenBlockAnswer) gs (Combat.declareBlockers S.manaPerformer)) (0, [])
        Spec.assertEqWith s "the second ask says the declaration was illegal" seen [Nothing, Just Undoing.IllegalDeclaration]
        Spec.assertEqWith s "the second declaration stands" (blockersOf attacker after) (Set.fromList theirs)
        Spec.assertEqWith s "and the note is gone once it is made" (Bookkeeping.undone (GameState.bookkeeping after)) Map.empty
      _ -> Spec.assertFailure s "fixture should have one attacker"

-- `answer`, recording beside its count the CR 734.1 note `pid` holds at each
-- declaration of attackers or blockers it is asked.
notedAt :: PlayerId.PlayerId -> (Prompt.Prompt r -> State.State Natural.Natural r) -> Asked.Asked GameState.GameState r -> State.State (Natural.Natural, [Maybe Undoing.Undoing]) r
notedAt pid answer asked = do
  (n, seen) <- State.get
  let prompt = Asked.prompt asked
      (reply, n') = State.runState (answer prompt) n
      isDeclaration = case prompt of
        Prompt.DeclareAttackers {} -> True
        Prompt.DeclareBlockers {} -> True
        _ -> False
      noted = Monad.guard isDeclaration *> [Map.lookup pid (Bookkeeping.undone (GameState.bookkeeping (Asked.game asked)))]
  State.put (n', seen <> noted)
  pure reply

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Combat" $ do
  landSubtypeStripSpec s registry
  becomesBlockedSpec s registry
  putOntoBattlefieldBlockingSpec s registry
  attackCostSpec s registry
  alluringSirenSpec s registry
  declarationRetrySpec s registry
  blockCostSpec s registry
