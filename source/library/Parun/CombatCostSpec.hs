{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Combat over costs and requirements to attack or block (CR 508.1,
-- CR 509.1): what the CR 734.1 note says when a declaration is asked again, and
-- the reveal and library cost cases. Split out of Parun.CombatEffectSpec, which
-- keeps the machinery. The card cases are scenarios under
-- data/scenarios/combat-cost.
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
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Goad as Goad
import qualified Parun.Extra.Int as Int
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LeftOut as LeftOut
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.Zone as Zone

-- CR 508.1h-508.1j's tolls to attack. The cases kept here assert the CR 734.1
-- note (Parun.Types.Undoing), which no scenario check kind reads; the Ghostly
-- Prison, Sphere of Safety, Curse and Oppressive Rays cases are scenarios under
-- data/scenarios/combat-cost.
attackCostSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
attackCostSpec s registry = Spec.describe s "AttackCosts" $ do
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
            pure (if Foldable.null earlier then candidates else take 1 candidates)
          p -> pure (S.aggressiveAnswer p)
        ((_, after), seen) = State.runState (Engine.runGameAsked answering gs (Combat.declareAttackers S.manaPerformer S.alice)) []
    Spec.assertEqWith s "the second ask says the toll was not paid" seen [Nothing, Just Undoing.UnpaidCost]
    Spec.assertEqWith s "the second declaration stands" (S.attackerDeclarationsOf after) (take 1 mine)
    Spec.assertEqWith s "and the note is gone once it is made" (Bookkeeping.undone (GameState.bookkeeping after)) Map.empty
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
          Prompt.OrderCostComponents _ _ parts -> pure (Maybe.mapMaybe (\oid -> Int.toNatural =<< List.elemIndex oid (fmap fst parts)) mine)
          _ -> pure (S.aggressiveAnswer p)
        after = snd (State.evalState (Engine.runGame answer board (Combat.declareAttackers S.manaPerformer S.alice)) 0)
        revealed = do
          GameEvent.Revealed r <- fmap LoggedEvent.event (Foldable.toList (TurnRegisters.events (GameState.turn after)))
          Monad.guard (Revealed.player r == S.alice)
          pure (Revealed.card r)
    Spec.assertBool s (Foldable.any (\x -> Foldable.elem x [first, second]) revealed) "CR 734.1 the reveal from alice's library stands"
    Spec.assertEqWith s "and so does the mill" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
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

blockersOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
blockersOf attacker gs = Map.findWithDefault Set.empty attacker (Combat.Type.blockers (TurnRegisters.combat (GameState.turn gs)))

-- CR 509.1d-509.1f's tolls to block, attackCostSpec's twin: the CR 734.1 note
-- case only, the other cases being scenarios under data/scenarios/combat-cost.
blockCostSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
blockCostSpec s registry = Spec.describe s "BlockCosts" $ do
  Spec.it s "CR 734.1 the block declaration asked again after an unpaid toll says why, until it is made" $ do
    -- Both Warriors owe a tap nobody can pay, then the first alone is paid for
    -- by the second (data/scenarios/combat-cost/cr-509-1-the-rewind-unwrites-the-declaration-a-failed-toll-named.json).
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
                  if Foldable.null earlier
                    then Map.fromList [(first, Set.singleton attacker), (second, Set.singleton attacker)]
                    else Map.singleton first (Set.singleton attacker)
              p -> pure (S.aggressiveAnswer p)
            attacked = S.runPure S.aggressiveAnswer gs (Combat.declareAttackers S.manaPerformer S.alice)
            ((_, after), seen) = State.runState (Engine.runGameAsked answering attacked (Combat.declareBlockers S.manaPerformer)) []
        Spec.assertEqWith s "the second ask says the toll was not paid" seen [Nothing, Just Undoing.UnpaidCost]
        Spec.assertEqWith s "the second declaration stands" (blockersOf attacker after) (Set.singleton first)
        Spec.assertEqWith s "and the note is gone once it is made" (Bookkeeping.undone (GameState.bookkeeping after)) Map.empty
      _ -> Spec.assertFailure s "fixture should have a Piker and two Warriors"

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
    Spec.assertEqWith s "the second ask says the declaration was illegal, naming the Berserkers it left home" seen [Nothing, Just (Undoing.IllegalDeclaration (LeftOut.MkLeftOut {LeftOut.declaration = CombatDeclaration.Attackers, LeftOut.creatures = Set.fromList (take 1 mine)}))]
    Spec.assertEqWith s "the second declaration stands" (Set.fromList (S.attackerDeclarationsOf after)) (Set.fromList mine)
    Spec.assertEqWith s "and the note is gone once it is made" (Bookkeeping.undone (GameState.bookkeeping after)) Map.empty
  Spec.it s "CR 734.1 the block declaration asked again after CR 509.1c says why, until it is made" $ do
    screen <- S.printingOf s registry "Razorgrass Screen"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, mine, theirs) = CombatEffectSpec.attacking [piker] [screen, piker]
    case mine of
      [attacker] -> do
        let ((_, after), (_, seen)) = State.runState (Engine.runGameAsked (notedAt S.bob declineThenBlockAnswer) gs (Combat.declareBlockers S.manaPerformer)) (0, [])
        Spec.assertEqWith s "the second ask says the declaration was illegal, naming the Screen it left home" seen [Nothing, Just (Undoing.IllegalDeclaration (LeftOut.MkLeftOut {LeftOut.declaration = CombatDeclaration.Blockers, LeftOut.creatures = Set.fromList (take 1 theirs)}))]
        Spec.assertEqWith s "the second declaration stands" (blockersOf attacker after) (Set.fromList theirs)
        Spec.assertEqWith s "and the note is gone once it is made" (Bookkeeping.undone (GameState.bookkeeping after)) Map.empty
      _ -> Spec.assertFailure s "fixture should have one attacker"
  Spec.it s "CR 734.1 the block declaration asked again after CR 509.1c names each creature a Lure says block that it left home" $ do
    lure <- S.printingOf s registry "Lure"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, theirs) = CombatEffectSpec.luring lure [piker] [piker, piker]
        -- The first Piker blocks alone the first time, every candidate the second.
        answer :: Prompt.Prompt r -> State.State Natural.Natural r
        answer p = case p of
          Prompt.DeclareBlockers _ _ candidates attackers -> do
            asked <- State.get
            State.put (asked + 1)
            pure (Map.fromList (take (if asked == 0 then 1 else Foldable.length candidates) (Foldable.concatMap (\(b, _) -> fmap (\a -> (b, Set.singleton a)) (take 1 attackers)) candidates)))
          _ -> pure (S.identityAnswer p)
        (_, (_, seen)) = State.runState (Engine.runGameAsked (notedAt S.bob answer) gs (Combat.declareBlockers S.manaPerformer)) (0, [])
    Spec.assertEqWith s "the second ask names the Piker the first left home, not the one that blocked" seen [Nothing, Just (Undoing.IllegalDeclaration (LeftOut.MkLeftOut {LeftOut.declaration = CombatDeclaration.Blockers, LeftOut.creatures = Set.fromList (drop 1 theirs)}))]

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

-- CR 508.1d beside a tax: the search for a declaration a player can pay for
-- doesn't tell apart creatures alike in cost, requirements and what they pay
-- with (Combat.attackKin). Every case but the last is a board that search
-- never finished on while it did; the last is one where it must.
taxedCrowdSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
taxedCrowdSpec s registry = Spec.describe s "TaxedCrowd" $ do
  let several n printing pid gs = Foldable.foldl' (\(oids, g) _ -> let (oid, g1) = S.addPermanent printing pid g in (oids <> [oid], g1)) ([], gs) [1 :: Int .. n]
      counted oids gs = Foldable.foldl' (flip (S.addCounter CounterKind.PlusOnePlusOne 1)) gs oids
      cursing curse gs = let (oid, g) = S.addPermanent curse S.alice gs in S.attachTo oid (Recipient.ToPlayer S.alice) g
      washing brainwash gs oid = let (auraId, g) = S.addPermanent brainwash S.bob gs in S.attach auraId oid g
      atBob oids = Map.fromList (fmap (\oid -> (oid, AttackTarget.OfPlayer S.bob)) oids)
  Spec.it s "CR 508.1d each of twelve taxed creatures can attack beside an older one that attacks for free" $ do
    nils <- S.printingOf s registry "Nils, Discipline Enforcer"
    bears <- S.printingOf s registry "Grizzly Bears"
    forest <- S.printingOf s registry "Forest"
    let (board, mine, _) = S.combatBoardOf (replicate 13 bears) [nils]
        gs = Foldable.foldl' (flip (Goad.goad S.bob)) (counted (drop 1 mine) (snd (several 6 forest S.alice board))) mine
    Spec.assertEqWith s "all thirteen" (Combat.couldAttack S.alice gs) (Set.fromList mine)
  Spec.it s "CR 508.1d the warning names the untaxed creatures of ten beside an Azorius Signet" $ do
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    bears <- S.printingOf s registry "Grizzly Bears"
    brainwash <- S.printingOf s registry "Brainwash"
    forest <- S.printingOf s registry "Forest"
    signet <- S.printingOf s registry "Azorius Signet"
    let (board, mine, _) = S.combatBoardOf (replicate 10 bears) []
        landed = snd (several 1 signet S.alice (snd (several 9 forest S.alice board)))
        gs = Foldable.foldl' (washing brainwash) (cursing curse landed) (take 6 mine)
    Spec.assertEqWith s "the four without a Brainwash" (Combat.attackersRequired S.alice gs) (Set.fromList (drop 6 mine))
  Spec.it s "CR 508.1d / 118.3 an attack paid for by the mana of five creatures left home is legal" $ do
    nils <- S.printingOf s registry "Nils, Discipline Enforcer"
    bears <- S.printingOf s registry "Grizzly Bears"
    elves <- S.printingOf s registry "Llanowar Elves"
    forest <- S.printingOf s registry "Forest"
    -- Whether bob's Angel is tapped changes nothing here.
    angel <- S.printingOf s registry "Pristine Angel"
    let (board, mine, _) = S.combatBoardOf (replicate 5 elves <> replicate 8 bears) [nils, angel]
        taxed = drop 5 mine
        landed n = Foldable.foldl' (flip (Goad.goad S.bob)) (counted taxed (snd (several n forest S.alice board))) mine
        allowed oids = Combat.attackProposalAllowed S.alice (atBob oids)
    Spec.assertBool s (allowed taxed (landed 3)) "three Forests and five Elves pay for eight"
    Spec.assertBool s (not (allowed taxed (landed 4))) "a fourth Forest frees an Elf to attack"
    Spec.assertBool s (allowed (drop 4 mine) (landed 4)) "and then one attacks"
  Spec.it s "CR 508.1d each of twelve creatures owing a different tax can attack beside two that attack for free" $ do
    nils <- S.printingOf s registry "Nils, Discipline Enforcer"
    bears <- S.printingOf s registry "Grizzly Bears"
    forest <- S.printingOf s registry "Forest"
    let (board, mine, _) = S.combatBoardOf (replicate 14 bears) [nils]
        taxing g (oid, n) = S.addCounter CounterKind.PlusOnePlusOne n oid g
        gs = Foldable.foldl' (flip (Goad.goad S.bob)) (Foldable.foldl' taxing (snd (several 14 forest S.alice board)) (zip (drop 2 mine) [1 ..])) mine
    Spec.assertEqWith s "all fourteen" (Combat.couldAttack S.alice gs) (Set.fromList mine)
  Spec.it s "CR 508.1d the warning names the untaxed creatures of thirteen beside an ability that asks what is tapped" $ do
    -- With Pristine Angel among them, only creatures alike in everything are
    -- one kind (Parun.Engine.TapRole.readsStatus).
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    woodlands <- S.printingOf s registry "Flooded Woodlands"
    bears <- S.printingOf s registry "Grizzly Bears"
    piker <- S.printingOf s registry "Goblin Piker"
    angel <- S.printingOf s registry "Pristine Angel"
    forest <- S.printingOf s registry "Forest"
    let (board, mine, _) = S.combatBoardOf (angel : replicate 4 piker <> replicate 8 bears) [woodlands]
        gs = cursing curse (snd (several 4 forest S.alice board))
    Spec.assertEqWith s "the Angel and the Pikers" (Combat.attackersRequired S.alice gs) (Set.fromList (take 5 mine))
  Spec.it s "CR 508.1d / 118.3 a creature that could pay for another is not taken for one that could not" $ do
    -- Each pays by being tapped where the Bears cannot: by its own ability, or
    -- by Relic of Legends'.
    nils <- S.printingOf s registry "Nils, Discipline Enforcer"
    bears <- S.printingOf s registry "Grizzly Bears"
    elves <- S.printingOf s registry "Llanowar Elves"
    isamaru <- S.printingOf s registry "Isamaru, Hound of Konda"
    relic <- S.printingOf s registry "Relic of Legends"
    signet <- S.printingOf s registry "Azorius Signet"
    let warned payer more = case S.combatBoardOf [payer, bears, bears] [nils] of
          (board, mine@[_, free, taxed], _) ->
            let gs = Foldable.foldl' (flip (Goad.goad S.bob)) (counted [taxed] (more board)) mine
             in Spec.assertEqWith s "the free Bears alone" (Combat.attackersRequired S.alice gs) (Set.singleton free)
          _ -> Spec.assertFailure s "fixture should give alice three creatures"
        beside printing gs = snd (S.addPermanent printing S.alice gs)
    warned elves (beside signet)
    warned isamaru (uncurry S.tapObject . S.addPermanent relic S.alice . beside signet)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Combat" $ do
  attackCostSpec s registry
  declarationRetrySpec s registry
  blockCostSpec s registry
  taxedCrowdSpec s registry
