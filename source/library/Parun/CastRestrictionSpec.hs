{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Cast over restrictions on casting (CR 601.2, CR 601.3): printed
-- restrictions, flash timing, split cards and fuse, Victor Mancha, and the
-- cards from Drought to Shell of the Last Kappa. Split out of Parun.CastSpec,
-- which keeps the machinery.
module Parun.CastRestrictionSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.CastSpec as CastSpec
import qualified Parun.Engine.Action as Action
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as A
import qualified Parun.Types.AttackChoice as AttackChoice
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Response as Response
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

printedCastingRestrictionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
printedCastingRestrictionSpec s registry = Spec.describe s "PrintedCastingRestriction" $ do
  -- CR 508.6 on CR 500.1's span: "you've been attacked this step" asks about ONE
  -- STEP, and no printed card tells that from "this combat phase" -- Scryfall
  -- `o:"been attacked this step"`, 2026-08-21, returns fifteen cards and every
  -- one of them also prints "only during the declare attackers step", where the
  -- two spans coincide. So the discriminating card is Synthetic Belated Rally,
  -- Rally the Troops with the DuringPhase clause removed and nothing else
  -- changed; a printing that drops that clause would refute this and replace it.
  --
  -- The boundary is crossed by RUNNING the engine rather than by writing
  -- TurnRegisters.phase: what makes the answer flip is a
  -- reset at the end of every step (Parun.Engine.Combat.clearAttackedThisStep),
  -- which a hand-set phase never reaches.
  Spec.it s "CR 508.6 / 500.1 the record is empty in the declare blockers step" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    plains <- S.printingOf s registry "Plains"
    rally <- S.printingOf s registry "Rally the Troops"
    belated <- S.printingOf s registry "Synthetic Belated Rally"
    mountain <- S.printingOf s registry "Mountain"
    bolt <- S.printingOf s registry "Lightning Bolt"
    let (_, _, _, board) = CastSpec.rallyBoard piker plains rally
        (bobsBelated, withBelated) = S.addHandCard belated S.bob board
        (boltId, withBolt) = S.addHandCard bolt S.bob (snd (S.addPermanent mountain S.bob withBelated))
        attacked = S.runPure S.aggressiveAnswer withBolt (Combat.declareAttackers S.manaPerformer S.alice)
        later = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) S.aggressiveAnswer withBolt
    Spec.assertBool s (S.castable S.bob bobsBelated attacked) "castable in the step the attack was declared"
    Spec.assertEqWith s "the engine reached the next step" (TurnRegisters.phase (GameState.turn later)) (Phase.Combat CombatStep.DeclareBlockers)
    Spec.assertBool s (not (S.castable S.bob bobsBelated later)) "not castable once that step has ended"
    Spec.assertBool s (not (any (S.isCastOf bobsBelated) (Action.legalActions S.bob later))) "and not offered"
    -- What separates "the step ended" from "combat ended": the phase-scoped
    -- record still names bob, CR 511.3 emptying it only as the combat phase
    -- ends, so the answer changed because of the step and nothing else.
    Spec.assertBool s (Set.member (AttackTarget.OfPlayer S.bob) (Combat.Type.declaredAttacked (TurnRegisters.combat (GameState.turn later)))) "bob is still on the phase-scoped record"
    Spec.assertBool s (Set.null (Combat.Type.declaredAttackedThisStep (TurnRegisters.combat (GameState.turn later)))) "and off the step-scoped one"
    -- CR 117.1a: the step is not closed to bob.
    Spec.assertBool s (elem (A.Cast boltId (S.printingName bolt) Facing.FaceUp) (Action.legalActions S.bob later)) "bob's unrestricted instant is castable there"
  -- CR 508.4's last-but-one sentence: "Such creatures are 'attacking' but, for
  -- the purposes of trigger events and effects, they never 'attacked.'" The
  -- words that reach a printed casting restriction are "AND EFFECTS" -- a
  -- restriction is an effect, not a trigger. CR 508.3b works the same principle
  -- out for the trigger case ("Whenever [a player, planeswalker, or battle] is
  -- attacked" "won't trigger if a creature is put onto the battlefield attacking
  -- that player or permanent"), so it corroborates rather than governs.
  --
  -- So Rally's "only if you've been attacked this step" must NOT be satisfied by
  -- a creature that arrived attacking. A DIRECT call, the shape TurnSpec's CR
  -- 508.8 case takes for the same clause, so the rule is stated with no card in
  -- the way; the pool reaches it through Meandering Towershell, whose delayed
  -- ability returns it attacking on a turn its controller declares nothing.
  --
  -- The two records this separates are both live: CR 508.8's skip counts a
  -- creature put onto the battlefield attacking ("or put onto the battlefield
  -- attacking"), and this rule does not. Asserting both here is what keeps a fix
  -- from collapsing them again.
  Spec.it s "CR 508.4 a creature put onto the battlefield attacking never attacked, so Rally stays uncastable" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    plains <- S.printingOf s registry "Plains"
    rally <- S.printingOf s registry "Rally the Troops"
    let (bobsRally, _, _, board) = CastSpec.rallyBoard piker plains rally
        mine = Projection.controls S.alice board
        joined = S.runPure S.identityAnswer board (Foldable.traverse_ (Combat.putOntoBattlefieldAttacking AttackChoice.Any) mine)
        combat = TurnRegisters.combat (GameState.turn joined)
    Spec.assertEqWith s "nothing was DECLARED" (S.attackerDeclarationsOf joined) []
    -- CR 508.8's record does count it -- that is the rule's second clause, and
    -- the skip depends on it.
    Spec.assertBool s (Set.member (AttackTarget.OfPlayer S.bob) (Combat.Type.attacked combat)) "CR 508.8 counts it: something is attacking bob"
    -- CR 508.3b/508.4's record does not.
    Spec.assertBool s (not (Set.member (AttackTarget.OfPlayer S.bob) (Combat.Type.declaredAttacked combat))) "but bob was never DECLARED-attacked"
    Spec.assertBool s (not (S.castable S.bob bobsRally joined)) "so Rally is not castable"
    Spec.assertBool s (not (any (S.isCastOf bobsRally) (Action.legalActions S.bob joined))) "and not offered"
    -- The control twin: the SAME board with a real declaration makes it
    -- castable, so what the assertions above measure is the declaration and not
    -- something else about the fixture.
    let declared = S.runPure S.aggressiveAnswer board (Combat.declareAttackers S.manaPerformer S.alice)
    Spec.assertBool s (S.castable S.bob bobsRally declared) "declared instead, it IS castable"

  necrologiaSpec s registry

-- Necrologia {3}{B}{B} Instant: "Cast this spell only during your end step. As
-- an additional cost to cast this spell, pay X life. Draw X cards."
--
-- The card for the TURN axis of CastingRestriction.DuringPhase (CR 109.5's
-- "your"). Its end-step cases are scenarios (data/scenarios/cast-restriction/);
-- the cleanup step stays here, as no player receives priority in it (CR 514.3)
-- and a scenario cannot ask what is offered there.
--
-- alice holds Necrologia and a Lightning Bolt, with five Swamps and a Mountain
-- untapped and three cards in her library. The Bolt is the CONTROL on every
-- board below: an unrestricted instant in the same hand at the same moment, so a
-- board that refuses Necrologia for want of priority or mana refuses the Bolt
-- too, and the negative cases would not pass for that reason unnoticed.
necrologiaBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Phase.Phase -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
necrologiaBoard swamp mountain necrologia bolt ph =
  let (base, necrologiaId) = S.boltInHand swamp necrologia 5 ph
      (boltId, withBolt) = S.addHandCard bolt S.alice (snd (S.addPermanent mountain S.alice base))
      stocked = List.foldl' (\gs _ -> snd (S.addLibraryCard swamp S.alice gs)) withBolt [1 :: Int, 2, 3]
   in (necrologiaId, boltId, stocked)

necrologiaSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
necrologiaSpec s registry = Spec.describe s "Necrologia" $ do
  -- CR 512.1: the cleanup step is the OTHER step of the same phase, so a reader
  -- comparing PhaseSelector.EndingPhase rather than the step would admit it.
  -- This is the case that keeps Turn.inWindow's containment honest for a Step.
  Spec.it s "CR 512.1 not castable in the cleanup step of the same phase" $ do
    swamp <- S.printingOf s registry "Swamp"
    mountain <- S.printingOf s registry "Mountain"
    necrologia <- S.printingOf s registry "Necrologia"
    bolt <- S.printingOf s registry "Lightning Bolt"
    let (oid, boltId, board) = necrologiaBoard swamp mountain necrologia bolt (Phase.Ending EndingStep.Cleanup)
    Spec.assertBool s (not (S.castable S.alice oid board)) "a Step window names one step"
    Spec.assertBool s (S.castable S.alice boltId board) "though the control instant is castable"

-- The two names Wax // Wane prints (CR 709.4a). Neither of them is "Wax//Wane",
-- which is the combined view's stand-in and not a name the card has.
waxName, waneName :: CardName.CardName
waxName = CardName.MkCardName (Text.pack "Wax")
waneName = CardName.MkCardName (Text.pack "Wane")

-- The pool's first split card (CR 709.1), and so the first case here that
-- exercises CR 709.3-709.4 against a printed card rather than a fixture: Wax is
-- {G} "Target creature gets +2/+2 until end of turn", Wane is {W} "Destroy
-- target enchantment".
--
-- Every case names the half and calls Parun.Engine.Cast directly. S.cast and
-- S.castable route through S.soleFaceName, which errors on a card with more
-- than one castable half precisely so a split card cannot silently exercise
-- nothing here.
waxWaneSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
waxWaneSpec s registry = Spec.describe s "WaxWane" $ do
  -- The observer for CR 709.3a's half being part of the CR 601.2a MOVE rather
  -- than a stamp applied once the move has landed.
  --
  -- Synthetic Stack Interdiction is "If a green card would be put onto the stack,
  -- exile it instead" -- a CR 614.1a replacement of the one zone change CR 601.2a
  -- makes. Nothing printed watches that event: a sweep of Scryfall's oracle bulk
  -- data (38,542 cards) for "onto the stack" returns two, and neither replaces
  -- anything -- Grip of Chaos is a TRIGGER on the same moment, and Ertai's
  -- Meddling only says where a delayed card goes. So the redirect is synthetic
  -- while the split card it reads is a printing.
  --
  -- Two readings of the same card, one case:
  --
  --   * BEFORE the move, CR 616.1 asks the pattern about the card as it still
  --     sits in the hand, where CR 709.4 gives it both halves combined. The half
  --     being cast is WANE, which is white; the pattern names GREEN, which only
  --     Wax is. An engine reading CR 709.3b's chosen half here would find no
  --     green card, decline the redirect, and leave Wane on the stack.
  --   * AFTER it, the card is in EXILE and was never put onto the stack at all,
  --     so CR 709.3a ("only that half is considered to be put onto the stack")
  --     has nothing to say about it and CR 709.4's combined view is what it
  --     shows -- both names, and the colours of the combined mana cost (CR
  --     709.4b).
  --
  -- CR 614.6 is what makes the second reading follow from the first: the
  -- modified event is the event that happens, so the destination the CR 616.1
  -- loop settled on is the destination the move must answer for. Only a writer
  -- INSIDE the move can, which is what this proves -- restoring the pre-#781
  -- ordering (Event.changeZoneAttaching setting no face, Cast.castSpell stamping
  -- the chosen half onto whatever the move handed back) exiles a card named
  -- "Wane" whose only colour is white, and fails this case.
  Spec.it s "CR 709.4 a cast redirected off the stack keeps both halves" $ do
    plains <- S.printingOf s registry "Plains"
    ghostlyPrison <- S.printingOf s registry "Ghostly Prison"
    interdiction <- S.printingOf s registry "Synthetic Stack Interdiction"
    waxWane <- S.printingOf s registry "Wax"
    -- The Prison is Wane's target (CR 601.2c), so the cast does not rewind for
    -- want of one before it ever reaches the move.
    let (_, withPrison) = S.addPermanent ghostlyPrison S.alice (S.landsInPlay plains 1)
        (_, withInterdiction) = S.addPermanent interdiction S.alice withPrison
        (gs, oid) = S.handOne waxWane withInterdiction
        after = snd (Engine.runGamePure S.identityAnswer gs (Cast.castSpell S.manaPerformer S.alice oid waneName Facing.FaceUp))
    -- What CR 601.2b-i do afterwards is the next case's.
    Spec.assertEqWith s "the redirect fired, so nothing reached the stack" (length (TurnRegisters.stack (GameState.turn after))) 0
    case Game.zoneMembers Zone.Exile S.alice after of
      [exiled] -> do
        Spec.assertEqWith s "in exile, CR 709.4's combined view has both names" (Projection.namesOf exiled after) (Set.fromList [waxName, waneName])
        Spec.assertEqWith s "and CR 709.4b's combined colours" (Projection.colorsOf exiled after) (Set.fromList [Color.Green, Color.White])
      _ -> Spec.assertFailure s "expected the redirected card in exile"
  -- The same redirect, and what the cast does after it. Neither supported nor
  -- refuted by the rules: CR 601.2a's "a rule or effect moves it elsewhere"
  -- contemplates a spell LEAVING the stack, not one that never arrived, so no
  -- rule rewinds the cast (CR 601.2e is for illegal casts) and none completes
  -- it. The reading pinned here: only the arrival is replaced (CR 614.6), so
  -- CR 601.2b-i run on -- Wax's target chosen, its {G} paid -- and the spell
  -- WAS cast (CR 601.2i), which is what Young Pyromancer triggers on.
  Spec.it s "CR 601.2i a cast redirected off the stack is still a cast" $ do
    forest <- S.printingOf s registry "Forest"
    pyromancer <- S.printingOf s registry "Young Pyromancer"
    interdiction <- S.printingOf s registry "Synthetic Stack Interdiction"
    waxWane <- S.printingOf s registry "Wax"
    -- The Pyromancer is the only creature, so it is Wax's target (CR 601.2c).
    let (forestId, withForest) = S.addPermanent forest S.alice (S.landsInPlay forest 0)
        (_, withPyromancer) = S.addPermanent pyromancer S.alice withForest
        (_, withInterdiction) = S.addPermanent interdiction S.alice withPyromancer
        (gs, oid) = S.handOne waxWane (CastSpec.aliceOnTurn withInterdiction)
        cast = S.runPure S.identityAnswer gs (Cast.castSpell S.manaPerformer S.alice oid waxName Facing.FaceUp)
        after = S.runPure S.identityAnswer cast Engine.priorityLoop
        elemental = CardName.MkCardName (Text.pack "Elemental Token")
    Spec.assertEqWith s "the redirect fired, so nothing reached the stack" (length (TurnRegisters.stack (GameState.turn cast))) 0
    Spec.assertEqWith s "CR 601.2h the Forest paid Wax's {G}" (CastSpec.tapStateOf forestId cast) (Just TapState.Tapped)
    Spec.assertEqWith s "CR 601.2i Young Pyromancer saw a cast" (S.countOnBattlefieldByName elemental S.alice after) 1
    Spec.assertEqWith s "and the card stays in exile, never resolving" (length (Game.zoneMembers Zone.Exile S.alice after)) 1

-- Wear // Tear {1}{R} // {W}, the pool's first card with fuse (CR 702.102):
-- Wear is "Destroy target artifact", Tear is "Destroy target enchantment", and
-- both halves print "Fuse (You may cast one or both halves of this card from
-- your hand.)".
--
-- The card that tells a fused cast from either half: two halves that destroy
-- DIFFERENT permanents, so "both halves resolved" is a board no single half
-- reaches, and two mana costs of different colours, so rule 702.102c's combined
-- cost is a board too.
--
-- Every case casts by NAME, as the WaxWane group above does. The fused spell's
-- name is neither half's -- CR 709.4a's pair rendered, which
-- Parun.Engine.Card.merge2 joins and Parun.Engine.Game.resolveFace turns back into
-- the fused face.
wearName, tearName, fusedName :: CardName.CardName
wearName = CardName.MkCardName (Text.pack "Wear")
tearName = CardName.MkCardName (Text.pack "Tear")
fusedName = CardName.MkCardName (Text.pack "Wear//Tear")

sphereName, prisonName :: CardName.CardName
sphereName = CardName.MkCardName (Text.pack "Chromatic Sphere")
prisonName = CardName.MkCardName (Text.pack "Ghostly Prison")

wearTearSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
wearTearSpec s registry = Spec.describe s "WearTear" $ do
  -- The same card with fuse GRANTED: Synthetic Fusing Lens {2} Artifact,
  -- "Instant cards in your hand have fuse." CR 702.102a's permission is the
  -- ability's, and CR 613.1f grants it to a card in a hand as readily as it
  -- prints it there. The two boards differ only in the Lens, which is no
  -- enchantment, so Wane's one target is bob's Ghostly Prison on both.
  --
  -- The fused spell resolves BOTH halves although the grant is gone once the card
  -- leaves the hand: the Prison assertion comes first because it is the right
  -- half's, which a spell resolving the combined view's left-half payload skips.
  Spec.it s "CR 702.102a a fuse granted to a card in a hand offers the fused cast" $ do
    forest <- S.printingOf s registry "Forest"
    plains <- S.printingOf s registry "Plains"
    piker <- S.printingOf s registry "Goblin Piker"
    ghostlyPrison <- S.printingOf s registry "Ghostly Prison"
    lens <- S.printingOf s registry "Synthetic Fusing Lens"
    waxWane <- S.printingOf s registry "Wax"
    let (pikerId, withPiker) = S.addPermanent piker S.alice (S.landsFor plains S.alice 1 (S.landsInPlay forest 1))
        (_, withPrison) = S.addPermanent ghostlyPrison S.bob withPiker
        namesOffered board = Maybe.mapMaybe (\a -> case a of A.Cast _ n _ -> Just n; _ -> Nothing) (Action.legalActions S.alice board)
        (bare, _) = S.handOne waxWane withPrison
        (granted, oid) = S.handOne waxWane (snd (S.addPermanent lens S.alice withPrison))
        fusedWax = CardName.MkCardName (Text.pack "Wax//Wane")
        cast = snd (Engine.runGamePure S.identityAnswer granted (Cast.castSpell S.manaPerformer S.alice oid fusedWax Facing.FaceUp))
        resolved = snd (Engine.runGamePure S.identityAnswer cast Stack.resolveTop)
    Spec.assertEqWith s "the Lens offers the fused cast, and without it there are two offers" (namesOffered granted, namesOffered bare) ([waxName, waneName, fusedWax], [waxName, waneName])
    Spec.assertEqWith s "CR 702.102d Wane, the RIGHT half, destroys the Prison" (S.countOnBattlefieldByName prisonName S.bob resolved) 0
    Spec.assertEqWith s "and Wax, the left half, gives the Piker +2/+2" (S.powerToughnessOf pikerId resolved) (Just (4, 3))
  -- CR 702.102a's fuse on a split card with a MODAL half: Synthetic Fork Choice
  -- {1}{R} Instant, "Choose one -- Destroy target artifact; or destroy target
  -- creature. Fuse", and Synthetic Fork Chance {W} Instant, "Destroy target
  -- enchantment. Fuse". CR 700.2's choice is made for the fused spell as CR
  -- 601.2b makes it for any modal spell, and CR 702.102d then runs the chosen
  -- mode and the right half.
  --
  -- One board, cast twice with the mode pinned by index: alice's Chromatic Sphere
  -- is the only artifact, bob's Goblin Piker the only creature and alice's
  -- Ghostly Prison the only enchantment, so the targets are forced and the mode
  -- alone decides which of the Sphere and the Piker dies.
  Spec.it s "CR 702.102d a fused cast with a modal half runs the chosen mode and then the right half" $ do
    mountain <- S.printingOf s registry "Mountain"
    plains <- S.printingOf s registry "Plains"
    sphere <- S.printingOf s registry "Chromatic Sphere"
    piker <- S.printingOf s registry "Goblin Piker"
    ghostlyPrison <- S.printingOf s registry "Ghostly Prison"
    fork <- S.printingOf s registry "Synthetic Fork Choice"
    let board = S.landsFor mountain S.alice 2 (S.landsInPlay plains 1)
        (_, withSphere) = S.addPermanent sphere S.alice board
        (_, withPiker) = S.addPermanent piker S.bob withSphere
        (_, withPrison) = S.addPermanent ghostlyPrison S.alice withPiker
        (gs, oid) = S.handOne fork withPrison
        fusedFork = CardName.MkCardName (Text.pack "Synthetic Fork Choice//Synthetic Fork Chance")
        pikerName = CardName.MkCardName (Text.pack "Goblin Piker")
        choosing :: Natural.Natural -> Prompt.Prompt r -> r
        choosing mode p = case p of
          Prompt.ChooseModes {} -> Seq.singleton (ModeIndex.MkModeIndex mode)
          _ -> S.identityAnswer p
        castWith mode =
          let cast = snd (Engine.runGamePure (choosing mode) gs (Cast.castSpell S.manaPerformer S.alice oid fusedFork Facing.FaceUp))
           in snd (Engine.runGamePure S.identityAnswer cast Stack.resolveTop)
        survivors resolved = (S.countOnBattlefieldByName pikerName S.bob resolved, S.countOnBattlefieldByName sphereName S.alice resolved)
        namesOffered = Maybe.mapMaybe (\a -> case a of A.Cast _ n _ -> Just n; _ -> Nothing) (Action.legalActions S.alice gs)
    Spec.assertEqWith s "the creature mode destroys the Piker and spares the Sphere" (survivors (castWith 1)) (0, 1)
    Spec.assertEqWith s "the artifact mode destroys the Sphere and spares the Piker" (survivors (castWith 0)) (1, 0)
    Spec.assertEqWith s "and the right half destroys the Prison either way" (fmap (S.countOnBattlefieldByName prisonName S.alice . castWith) [0, 1]) [0, 0]
    Spec.assertBool s (elem fusedFork namesOffered) "the fused cast is offered beside both halves"

-- Synthetic Bounded Blaze {X}{R} // Synthetic Bounded Bounty {X}{W}, both halves
-- Instants with fuse
-- (data/cards/synthetic-bounded-blaze-synthetic-bounded-bounty.json): "X can't be
-- greater than the number of creatures you control. Synthetic Bounded Blaze deals
-- X damage to each opponent." // "X can't be greater than the number of artifacts
-- you control. You gain X life."
--
-- SYNTHETIC because no printing pairs fuse with X. Scryfall `keyword:fuse`,
-- 2026-09-01, returns seventeen cards and none of them prints an {X} anywhere;
-- `o:"X can't be greater than"` returns six and none of them is a split card. So
-- CR 709.4c's combined view of two halves that each bound X has no printing, and
-- CR 702.102b's fused split spell is the only cast that could be priced against
-- one.
--
-- The two ceilings count DIFFERENT things, and neither counts a land: the mana is
-- the same on every board below, so nothing here can pass because a cast was
-- unaffordable.
--
-- CR 101.2 is what makes both bind -- each sentence is a "can't" and beats the
-- permission on its own -- so the fused spell's ceiling is the lesser of them,
-- which Parun.Engine.Cost.maximumX takes.
blazeName, bountyName, boundedFusedName :: CardName.CardName
blazeName = CardName.MkCardName (Text.pack "Synthetic Bounded Blaze")
bountyName = CardName.MkCardName (Text.pack "Synthetic Bounded Bounty")
boundedFusedName = CardName.MkCardName (Text.pack "Synthetic Bounded Blaze//Synthetic Bounded Bounty")

-- Three seats, so "each opponent" is not the same set as "each player": an
-- PlayerRelation.AnyPlayer in the left half's place would take life from alice too.
--
-- Alice controls three Goblin Pikers -- the left half's ceiling, 3 -- and
-- `artifacts` Chromatic Spheres, which is the right half's. Eight lands, four of
-- each colour, pay {4}{R}{W} with room to spare, so every case below is affordable
-- at every X it announces.
boundedBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Int -> (ObjectId.ObjectId, GameState.GameState)
boundedBoard mountain plains piker sphere blaze artifacts =
  let withLands = S.landsFor plains S.alice 4 (S.landsFor mountain S.alice 4 S.threePlayerGame)
      place printing g = snd (S.addPermanent printing S.alice g)
      withCreatures = List.foldl' (\g _ -> place piker g) withLands [1 .. 3 :: Int]
      withArtifacts = List.foldl' (\g _ -> place sphere g) withCreatures [1 .. artifacts]
      (spellId, withSpell) = S.addHandCard blaze S.alice withArtifacts
   in ( spellId,
        withSpell
          { GameState.turn =
              (GameState.turn withSpell)
                { TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Announces this X and answers everything else the ordinary way.
answerBoundedX :: Natural.Natural -> Prompt.Prompt r -> r
answerBoundedX n p = case p of
  Prompt.ChooseX {} -> XDecision.Announces n
  _ -> S.identityAnswer p

boundedFuseXSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
boundedFuseXSpec s registry = Spec.describe s "BoundedFuseX" $ do
  -- The PROVING case, and the pair to the one below: two boards differing in
  -- exactly one Chromatic Sphere, so the refusal is the RIGHT half's ceiling and
  -- nothing else. An engine keeping only the left half's ceiling reads 3 here,
  -- permits the announcement, and deals two to each opponent.
  Spec.it s "CR 709.4c a fused cast is refused an X above the RIGHT half's ceiling" $ do
    mountain <- S.printingOf s registry "Mountain"
    plains <- S.printingOf s registry "Plains"
    piker <- S.printingOf s registry "Goblin Piker"
    sphere <- S.printingOf s registry "Chromatic Sphere"
    blaze <- S.printingOf s registry "Synthetic Bounded Blaze"
    let (spellId, board) = boundedBoard mountain plains piker sphere blaze 1
        after = S.runPure (answerBoundedX 2) board (do Cast.castSpell S.manaPerformer S.alice spellId boundedFusedName Facing.FaceUp; Stack.resolveTop)
    Spec.assertEqWith s "bob took nothing" (S.lifeOf S.bob after) (Just 20)
    Spec.assertEqWith s "carol took nothing" (S.lifeOf S.carol after) (Just 20)
    Spec.assertEqWith s "and alice gained nothing" (S.lifeOf S.alice after) (Just 20)
    -- CR 601.2e's rewind: the whole casting is undone, not just the half that
    -- broke its own ceiling.
    Spec.assertEqWith s "the card is still in alice's hand" (S.handSize S.alice after) 1
  -- The CONTROL. One more artifact makes the right half's ceiling 2, so the same
  -- announcement on the same mana is legal and both halves resolve.
  Spec.it s "CR 702.102b an X within both halves' ceilings is announced and both halves resolve" $ do
    mountain <- S.printingOf s registry "Mountain"
    plains <- S.printingOf s registry "Plains"
    piker <- S.printingOf s registry "Goblin Piker"
    sphere <- S.printingOf s registry "Chromatic Sphere"
    blaze <- S.printingOf s registry "Synthetic Bounded Blaze"
    let (spellId, board) = boundedBoard mountain plains piker sphere blaze 2
        after = S.runPure (answerBoundedX 2) board (do Cast.castSpell S.manaPerformer S.alice spellId boundedFusedName Facing.FaceUp; Stack.resolveTop)
    Spec.assertEqWith s "bob took two" (S.lifeOf S.bob after) (Just 18)
    Spec.assertEqWith s "carol took two" (S.lifeOf S.carol after) (Just 18)
    Spec.assertEqWith s "and alice gained two" (S.lifeOf S.alice after) (Just 22)
    Spec.assertEqWith s "the card left alice's hand" (S.handSize S.alice after) 0
  -- The other direction, on the board the first case refuses: CR 709.3b puts ONE
  -- half on the stack, so a cast of the left half alone is priced against the left
  -- half's ceiling and the right half's does not reach it.
  Spec.it s "CR 709.3b one half alone is bound by that half's ceiling only" $ do
    mountain <- S.printingOf s registry "Mountain"
    plains <- S.printingOf s registry "Plains"
    piker <- S.printingOf s registry "Goblin Piker"
    sphere <- S.printingOf s registry "Chromatic Sphere"
    blaze <- S.printingOf s registry "Synthetic Bounded Blaze"
    let (spellId, board) = boundedBoard mountain plains piker sphere blaze 1
        after = S.runPure (answerBoundedX 3) board (do Cast.castSpell S.manaPerformer S.alice spellId blazeName Facing.FaceUp; Stack.resolveTop)
    Spec.assertEqWith s "bob took three" (S.lifeOf S.bob after) (Just 17)
    Spec.assertEqWith s "carol took three" (S.lifeOf S.carol after) (Just 17)
    -- The right half was never cast, so its life gain never happened.
    Spec.assertEqWith s "and alice gained nothing" (S.lifeOf S.alice after) (Just 20)
    Spec.assertEqWith s "the card left alice's hand" (S.handSize S.alice after) 0
  -- The right half alone, for the same reason in the other half's favour: its
  -- ceiling is 1 on this board, so an X of 2 is refused where the fused cast's
  -- control above allowed it on a board with a second artifact.
  Spec.it s "CR 709.3b the right half alone is refused an X above its own ceiling" $ do
    mountain <- S.printingOf s registry "Mountain"
    plains <- S.printingOf s registry "Plains"
    piker <- S.printingOf s registry "Goblin Piker"
    sphere <- S.printingOf s registry "Chromatic Sphere"
    blaze <- S.printingOf s registry "Synthetic Bounded Blaze"
    let (spellId, board) = boundedBoard mountain plains piker sphere blaze 1
        castAt n = S.runPure (answerBoundedX n) board (do Cast.castSpell S.manaPerformer S.alice spellId bountyName Facing.FaceUp; Stack.resolveTop)
        after = castAt 2
        within = castAt 1
    Spec.assertEqWith s "alice gained nothing" (S.lifeOf S.alice after) (Just 20)
    Spec.assertEqWith s "and the card is still in her hand" (S.handSize S.alice after) 1
    -- The same board and the same half, one lower: the refusal above is the
    -- ceiling and not the mana, the timing or a missing action.
    Spec.assertEqWith s "an X of one is within the ceiling and gains one" (S.lifeOf S.alice within) (Just 21)

-- Dire Fleet Daredevil {1}{R}: "When this creature enters, exile target instant
-- or sorcery card from an opponent's graveyard. You may cast it this turn ..."
-- The board for CR 405.4's controller and CR 108.3's owner naming different
-- players, kept here for Parun.DepartureSpec; the gameplay cases are the
-- scenarios under data/scenarios/cast-restriction/.
daredevilName, renewedFaithName :: CardName.CardName
daredevilName = CardName.MkCardName (Text.pack "Dire Fleet Daredevil")
renewedFaithName = CardName.MkCardName (Text.pack "Renewed Faith")

-- Three seats, because "its controller" and "its owner" collapse onto the two
-- seats of a duel: carol holds nothing and is asked for nothing, so an engine
-- that credited the spell to any player but alice is visible whichever wrong
-- player it picked.
--
-- alice holds the Daredevil and five lands -- two Mountains for its {1}{R} and
-- three Plains for Renewed Faith's {2}{W}. Two Mountains is the whole answer to
-- the cast-gate vacuity trap: {R} can only come from a Mountain, so the worst
-- payment for the Daredevil leaves a Mountain and two Plains, which pays {2}{W}
-- on any split. bob's graveyard holds Renewed Faith ({2}{W} Instant, "You gain 6
-- life") and nothing else, so CR 603.3d's target choice is forced and
-- S.identityAnswer cannot re-find a different one after a mutation.
--
-- Returns the board with the Daredevil's enters trigger already resolved: the
-- Faith exiled, and alice permitted to cast it until end of turn.
daredevilExiled :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> GameState.GameState
daredevilExiled mountain plains daredevil faith =
  let lands = S.landsFor plains S.alice 3 (S.landsFor mountain S.alice 2 S.threePlayerGame)
      (_, stocked) = S.addGraveyardCard faith S.bob lands
      (handId, board) = S.addHandCard daredevil S.alice stocked
      cast = S.runPure S.identityAnswer board (Cast.castSpell S.manaPerformer S.alice handId daredevilName Facing.FaceUp)
      entered = S.runPure S.identityAnswer cast Stack.resolveTop
      -- CR 603.3b/603.3d: the enters trigger goes onto the stack the next time a
      -- player would receive priority, and its target is chosen there.
      placed = S.runPure S.identityAnswer entered Engine.settleForPriority
   in S.runPure S.identityAnswer placed Stack.resolveTop

-- The one object named `name` in the shared exile zone. Not Game.zoneMembers,
-- which files exile by OWNER -- the whole point of this board is that the owner
-- is not the player doing anything with the card.
exiledNamed :: CardName.CardName -> GameState.GameState -> [ObjectId.ObjectId]
exiledNamed name gs = filter (\o -> Projection.hasName name o gs) (Set.toList (GameState.exile gs))

-- daredevilExiled with the Faith cast and still on the stack: alice's SPELL off
-- bob's CARD. Exported because Parun.DepartureSpec wants the same board -- CR
-- 800.4a's fourth clause is about an object whose controller is not its owner,
-- and this one is on the stack.
daredevilFaithCast :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> GameState.GameState
daredevilFaithCast mountain plains daredevil faith =
  let exiled = daredevilExiled mountain plains daredevil faith
   in case exiledNamed renewedFaithName exiled of
        [exiledId] -> S.runPure S.identityAnswer exiled (Cast.castSpell S.manaPerformer S.alice exiledId renewedFaithName Facing.FaceUp)
        -- Left to the caller's own assertion about the stack: a board that never
        -- exiled the card is one where nothing was cast either.
        _ -> exiled

-- CR 601.2c's count above one, read at cast time. Hearts on Fire {1}{R} Instant
-- is "One or two target creatures each get +2/+1 until end of turn": the number
-- is a real question with two creatures to choose between and no question at all
-- with one, because "in some cases, the number of targets will be defined by the
-- spell's text" -- and here the board defines it just as firmly.
multiTargetCastSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
multiTargetCastSpec s registry = Spec.describe s "MultiTargetCast" $ do
  Spec.it s "CR 601.2c one candidate fixes the number, so nothing is announced" $ do
    (one_, _, spellId) <- heartsBoards s registry
    Spec.assertEqWith s "nothing asked" (announcedCounts spellId one_) []

-- One Hearts on Fire in alice's hand over two Mountains, on two boards that
-- differ only in whether bob has a second creature.
heartsBoards :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (GameState.GameState, GameState.GameState, ObjectId.ObjectId)
heartsBoards s registry = do
  mountain <- S.printingOf s registry "Mountain"
  piker <- S.printingOf s registry "Goblin Piker"
  rats <- S.printingOf s registry "Typhoid Rats"
  hearts <- S.printingOf s registry "Hearts on Fire"
  let (one_, spellId) = S.handOne hearts (snd (S.addPermanent piker S.bob (S.landsInPlay mountain 2)))
      (_, two) = S.addPermanent rats S.bob one_
  pure (one_, two, spellId)

-- Every number CR 601.2c's announcement carried while casting this spell.
announcedCounts :: (Stack.HasCallStack) => ObjectId.ObjectId -> GameState.GameState -> [Natural.Natural]
announcedCounts spellId gs = do
  counts <- do
    Response.AnnouncedTargets c <- snd (Replay.record S.identityAnswer gs (S.cast S.alice spellId))
    pure c
  Map.elems counts

-- Sen Triplets {2}{W}{U}{B} Legendary Artifact Creature -- Human Wizard 3/3 (ARB
-- 109): "At the beginning of your upkeep, choose target opponent. This turn, that
-- player can't cast spells or activate abilities and plays with their hand
-- revealed. You may play lands and cast spells from that player's hand this
-- turn."
--
-- The LAST sentence is the only thing in the pool that lets one player cast a
-- card out of another's hand, and it is what moved CR 601.3's owner test off
-- Parun.Engine.Cast.zoneCandidates and into the permission: that list now offers
-- every player's hand, and PlayerEffect.CastFrom's zone reference is what says
-- whose. See #2169.
--
-- The third clause, "plays with their hand revealed", is proven by
-- data/scenarios/visibility/cr-400-2-standing-grant-sen-triplets-reveals-the-target-s-hand-this-turn.json.
--
-- Think Twice {1}{U} Instant is the spell each seat holds, and an INSTANT so no
-- seat's cast turns on whose turn it is: the trigger resolves in alice's upkeep,
-- where CR 307.1 would refuse a sorcery under any implementation. SIX Islands per
-- seat, alice's opponents included, so no refusal below is for want of mana.
-- THREE seats, so "target opponent" is a real choice and carol is the seat the
-- grant does not name.
senTripletsBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
senTripletsBoard island thinkTwice triplets =
  let gs1 = S.landsFor island S.alice 6 S.threePlayerGame
      gs2 = S.landsFor island S.bob 6 gs1
      gs3 = S.landsFor island S.carol 6 gs2
      gs4 = snd (S.addPermanent triplets S.alice gs3)
      (bobSpell, gs5) = S.addHandCard thinkTwice S.bob gs4
      (carolSpell, gs6) = S.addHandCard thinkTwice S.carol gs5
      (aliceSpell, gs7) = S.addHandCard thinkTwice S.alice gs6
      -- A land beside his Think Twice, so his hand is not emptied by the cast.
      (_, gs8) = S.addHandCard island S.bob gs7
      -- CR 104.3c: Think Twice draws, and a seat drawing from an empty library
      -- loses before any assertion runs.
      stocked = List.foldl' (\g pid -> snd (S.addLibraryCard island pid g)) gs8 [S.alice, S.bob, S.carol]
   in (aliceSpell, bobSpell, carolSpell, CastSpec.aliceOnTurn stocked)

-- CR 603.3d: the trigger's target is chosen as it goes on the stack, so the
-- answerer is needed at the settle and not only at the resolution. bob is the
-- opponent named; carol is the one left out.
answerSenTriplets :: Prompt.Prompt r -> r
answerSenTriplets p = case p of
  Prompt.ChooseTargets _ _ _ sets -> S.preferring (Recipient.ToPlayer S.bob ==) sets
  _ -> S.identityAnswer p

-- alice's upkeep begins, the trigger goes on the stack naming bob, and it
-- resolves. Left in the UPKEEP, which is where the instant cases below want it.
senTripletsResolved :: GameState.GameState -> GameState.GameState
senTripletsResolved gs =
  let upkeep = Phase.Beginning BeginningStep.Upkeep
      begun =
        Event.recordEvent
          (GameEvent.StepBegan (StepBegan.MkStepBegan upkeep S.alice))
          ( gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.phase = upkeep
                    }
              }
          )
      onStack = snd (Engine.runGamePure answerSenTriplets begun Engine.settleForPriority)
   in S.runPure answerSenTriplets onStack Stack.resolveTop

-- CR 605.3a's offer, which Action.legalActions makes through its own constructor
-- because CR 605.3b keeps a mana ability off the stack. Enumerated rather than
-- wildcarded, so a new Action constructor is named by -Werror.
manaActivationOffer :: A.Action -> Bool
manaActivationOffer action = case action of
  A.ActivateManaAbility _ -> True
  A.Pass -> False
  A.Play {} -> False
  A.Cast {} -> False
  A.Activate {} -> False
  A.TurnFaceUp {} -> False
  A.Unlock {} -> False
  A.DiscardFromHand _ -> False
  A.PerformAsASorcery _ -> False
  A.TurnConspiracyFaceUp _ -> False
  A.Ignore _ _ -> False
  A.Plot {} -> False
  A.Foretell _ -> False
  A.Suspend _ -> False
  A.PutCompanionIntoHand -> False
  A.RollPlanarDie -> False
  A.RerollShownDie _ _ -> False
  A.EndEffect {} -> False
  A.MakeLaterPayment {} -> False
  A.PayLifeForMana _ _ -> False

-- Take ONE named action and pass at every other prompt. Pinned to the action
-- rather than to a kind of action, since this board offers alice a card of her
-- own beside the one in bob's hand -- and taken through the real priority loop,
-- so the OFFER is what the cast rests on: S.cast performs a cast without asking
-- Action.legalActions, which would leave the gameplay assertions green under a
-- mutation that removed the offer.
takeOnly :: A.Action -> Prompt.Prompt r -> r
takeOnly wanted p = case p of
  Prompt.ChooseAction _ _ actions -> if elem wanted actions then wanted else A.Pass
  _ -> S.identityAnswer p

senTripletsSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
senTripletsSpec s registry =
  let board = do
        island <- S.printingOf s registry "Island"
        thinkTwice <- S.printingOf s registry "Think Twice"
        triplets <- S.printingOf s registry "Sen Triplets"
        pure (senTripletsBoard island thinkTwice triplets, S.printingName thinkTwice)
   in Spec.describe s "Sen Triplets" $ do
        -- THE PROVING CASE. The control comes first: before the trigger resolves,
        -- the same board offers alice nothing out of bob's hand, so the offer
        -- below is the permission's rather than the widened candidate list's.
        Spec.it s "CR 601.3 alice casts a spell out of bob's hand, and the card goes to bob's graveyard" $ do
          ((_, bobSpell, _, open), name) <- board
          let after = senTripletsResolved open
              resolved =
                S.runPure
                  (takeOnly (A.Cast bobSpell name Facing.FaceUp))
                  ( after
                      { GameState.turn =
                          (GameState.turn after)
                            { TurnRegisters.priority = Just S.alice
                            }
                      }
                  )
                  Engine.priorityLoop
          -- The GAMEPLAY assertions first, so no offer count absorbs a mutation
          -- ahead of them. CR 601.2a: alice controls the spell, so Think Twice's
          -- draw is hers -- two cards, the one she held and the one she drew.
          Spec.assertEqWith s "alice drew the card" (length (Game.zoneMembers Zone.Hand S.alice resolved)) 2
          Spec.assertEqWith s "and bob's hand is one card lighter" (length (Game.zoneMembers Zone.Hand S.bob resolved)) 1
          -- CR 400.3: the card goes to its OWNER's graveyard, whoever cast it.
          Spec.assertEqWith s "the card is in bob's graveyard" (length (Game.zoneMembers Zone.Graveyard S.bob resolved)) 1
          Spec.assertEqWith s "and not in alice's" (Game.zoneMembers Zone.Graveyard S.alice resolved) []
          Spec.assertBool s (notElem (A.Cast bobSpell name Facing.FaceUp) (offeredTo S.alice open)) "before the trigger, bob's card is not offered to alice"
          Spec.assertBool s (elem (A.Cast bobSpell name Facing.FaceUp) (offeredTo S.alice after)) "with the grant, bob's card is offered to alice"
        -- #9687: castableSpells rules bob's card out for alice unprojected
        -- (Cast.unpermittedRowGated) only while no CastFrom row exists.
        Spec.it s "#9687 bob's card is ruled out for alice unprojected until the grant" $ do
          ((_, bobSpell, _, open), _) <- board
          Spec.assertEqWith s "before the trigger it is ruled out" (Cast.unpermittedRowGated (PlayerEffect.printedRows open) S.alice open bobSpell) True
          Spec.assertEqWith s "with the grant it is not" (Cast.unpermittedRowGated (PlayerEffect.printedRows (senTripletsResolved open)) S.alice (senTripletsResolved open) bobSpell) False
          Spec.assertEqWith s "nor for bob, its owner" (Cast.unpermittedRowGated (PlayerEffect.printedRows open) S.bob open bobSpell) False
        -- CR 109.5 / PlayerScope.Related You: the grant is alice's, and the hand it names
        -- is bob's. Two copies of one card in the two opponents' hands differ in
        -- nothing but whose hand they are in.
        Spec.it s "CR 601.3 the grant names bob's hand alone" $ do
          ((_, bobSpell, carolSpell, open), name) <- board
          let after = senTripletsResolved open
          Spec.assertBool s (notElem (A.Cast carolSpell name Facing.FaceUp) (offeredTo S.alice after)) "alice is not offered the identical card in carol's hand"
          Spec.assertBool s (notElem (A.Cast bobSpell name Facing.FaceUp) (offeredTo S.carol after)) "and carol is not offered the card in bob's"
        -- The FIRST clause, on the same board and the same object: bob may not
        -- cast the very card alice is offered. One card, two seats, two answers --
        -- and carol, whom the trigger did not name, still casts hers.
        Spec.it s "CR 601.3 bob can't cast spells this turn while carol still can" $ do
          ((_, bobSpell, carolSpell, open), name) <- board
          let after = senTripletsResolved open
          Spec.assertBool s (notElem (A.Cast bobSpell name Facing.FaceUp) (offeredTo S.bob after)) "bob may not cast his own card"
          Spec.assertBool s (elem (A.Cast bobSpell name Facing.FaceUp) (offeredTo S.bob open)) "though he may on the board where the trigger has not resolved"
          Spec.assertBool s (elem (A.Cast carolSpell name Facing.FaceUp) (offeredTo S.carol after)) "and carol, unnamed, casts hers"
        -- The SECOND clause. CR 605.1a makes an Island's "{T}: Add {U}" a mana
        -- ability, which CR 605.3b keeps off the stack -- so it is offered through
        -- Action.ActivateManaAbility rather than Action.Activate, and the
        -- prohibition has to reach that road too: CR 602.5 states no carve-out
        -- where CR 702.61b writes one for split second.
        Spec.it s "CR 602.5 bob can't activate abilities this turn, mana abilities included" $ do
          ((_, _, _, open), _) <- board
          let after = senTripletsResolved open
              manaOffers pid gs = filter manaActivationOffer (offeredTo pid gs)
          Spec.assertEqWith s "bob is offered no mana ability at all" (manaOffers S.bob after) []
          Spec.assertEqWith s "off six Islands he was offered six before the trigger" (length (manaOffers S.bob open)) 6
          Spec.assertEqWith s "and carol, unnamed, still has her six" (length (manaOffers S.carol after)) 6
        -- CR 514.2: the grant is stored with an until-end-of-turn expiry, so
        -- cleanup takes it and the same board refuses the same cast.
        Spec.it s "CR 514.2 the permission ends at cleanup" $ do
          ((_, bobSpell, _, open), name) <- board
          let after = senTripletsResolved open
              ended = S.runPure S.identityAnswer after (Engine.runTurnBasedActions (Phase.Ending EndingStep.Cleanup))
          Spec.assertBool s (notElem (A.Cast bobSpell name Facing.FaceUp) (offeredTo S.alice ended)) "alice is no longer offered bob's card"
          Spec.assertEqWith s "and nothing is stored" (StoredEffects.playerEffects (GameState.stored ended)) []

-- What this player is offered with priority in hand, the shape
-- the Damping Engine scenarios under data/scenarios/special-action/ use: legalActions answers for the
-- player holding priority, and every seat here is asked the same question.
offeredTo :: PlayerId.PlayerId -> GameState.GameState -> [A.Action]
offeredTo pid gs =
  Action.legalActions
    pid
    ( gs
        { GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.priority = Just pid
              }
        }
    )

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Cast" $ do
  waxWaneSpec s registry
  wearTearSpec s registry
  boundedFuseXSpec s registry
  printedCastingRestrictionSpec s registry
  multiTargetCastSpec s registry
  senTripletsSpec s registry
