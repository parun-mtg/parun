{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Replacement over damage prevention (CR 615) and the prevention
-- shields' referents (CR 609.7): what no scenario under data/scenarios/prevention/
-- can express. Split out of
-- Parun.ReplacementSpec, which keeps the machinery.
module Parun.PreventionSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Extra.Int as Int
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementEntry as ReplacementEntry
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- Every answer the engine asked for, in order -- so a test can assert that a
-- prompt WAS raised (the engine did not decide) or was NOT (the choice was
-- indistinguishable and correctly elided).
answersFor :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> Game.Type.Game a -> [Response.Response]
answersFor answer gs game = snd (Replay.record answer gs game)

-- The single activated ability of a printing (Drudge Skeletons and Liquimetal
-- Coating each have exactly one). Total: the empty-ability fallback is
-- unreachable in this fixture.
-- Same shape as ActivateSpec.theAbility -- duplicated per this test suite's
-- existing convention of group-local helpers rather than centralizing a helper
-- this small in Support.
theAbility :: Printing.Printing -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
theAbility p = case Face.activatedAbilities (S.combinedFace p) of
  ab : _ -> ab
  [] -> ActivatedAbility.MkActivatedAbility (Cost.Type.MkCost (Just (ManaCost.MkManaCost [])) []) [] [] Nothing (Mint.oneModeOf Map.empty Seq.empty) [] (Activator.Related PlayerRelation.You) Nothing Nothing Nothing Copyability.Copyable Nothing

wasAskedToReplace :: [Response.Response] -> Bool
wasAskedToReplace responses =
  let isReplacement r = case r of
        Response.ChoseReplacement _ -> True
        _ -> False
   in Foldable.any isReplacement responses

wasAskedForEntryOption :: [Response.Response] -> Bool
wasAskedForEntryOption responses =
  let isEntryOption r = case r of
        Response.ChoseEntryOption _ -> True
        _ -> False
   in Foldable.any isEntryOption responses

-- Aim every target slot at `victim`, and answer a CR 616.1 race by picking the
-- candidate whose SOURCE is `preferred` -- by id, so the assertion does not
-- depend on the engine's canonical candidate order.
raceAnswer :: ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
raceAnswer preferred victim p = case p of
  Prompt.ChooseReplacement _ _ entries -> maybe 0 Int.toNaturalSaturating (List.findIndex ((== preferred) . ReplacementEntry.source) entries)
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToCreature victim))) sets
  _ -> S.identityAnswer p

-- Aim every target slot at one object. Recipient.ToObject, not ToCreature as
-- raceAnswer above uses: both slots this answers -- Liquimetal Coating's and
-- Skilled Animator's -- are Pool.Permanents, and a recipient tagged for the wrong
-- pool is not in the legal set at all.
aimObject :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimObject oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToObject oid))) sets
  _ -> S.identityAnswer p

-- The damage CR 615.5's rider dealt to `pid`, ONE ENTRY PER EVENT rather than
-- summed. What tells CR 615.13's one application apart from one application per
-- recipient: both throw the same total back, and only the number of events
-- differs.
riderHits :: PlayerId.PlayerId -> GameState.GameState -> [Natural.Natural]
riderHits pid gs =
  fmap DamageEvent.amount (filter (\de -> DamageEvent.target de == Recipient.ToPlayer pid) (S.damageEventsOf gs))

-- The CR 615.13 records a board holds, in the order Parun.Engine.Damage wrote
-- them. One per applying instance, whatever the batch was addressed to.
preventionsRecorded :: GameState.GameState -> [DamagePrevented.DamagePrevented]
preventionsRecorded gs =
  let pick event = case event of
        GameEvent.DamagePrevented prevented -> Just prevented
        _ -> Nothing
   in Maybe.mapMaybe pick (S.eventsOf gs)

-- Was CR 615.7's batch-order question raised at all? The elision half of every
-- group below asserts the negative of this, so the boards that ask nothing are
-- told apart from the boards that ask.
wasAskedToOrderDamage :: [Response.Response] -> Bool
wasAskedToOrderDamage =
  let isOrder r = case r of
        Response.OrderedDamage _ -> True
        _ -> False
   in Foldable.any isOrder

-- Was CR 615.7's batch-division question raised at all? The order question's
-- twin, for the countdowns counted in points rather than in whole events.
wasAskedToAllocateDamage :: [Response.Response] -> Bool
wasAskedToAllocateDamage =
  let isAllocation r = case r of
        Response.AllocatedDamage _ -> True
        _ -> False
   in Foldable.any isAllocation

-- The newest battlefield object whose printed card has this name.
newestNamed :: CardName.CardName -> GameState.GameState -> Maybe ObjectId.ObjectId
newestNamed wanted gs =
  let named oid = fmap Face.name (Game.faceOf oid gs) == Just wanted
   in Maybe.listToMaybe (List.sortOn Ord.Down (filter named (Set.toList (GameState.battlefield gs))))

-- Leyline of the Void's redirect, as a floating replacement: any card headed for
-- an OPPONENT's graveyard is exiled instead. CR 400.3 makes that graveyard the
-- card's OWNER's, which is what Replacement.matchesZoneOwner tests.
leylineShape :: ObjectId.ObjectId -> Timestamp.Timestamp -> ActiveReplacement.ActiveReplacement
leylineShape src ts =
  ActiveReplacement.MkActiveReplacement
    { ActiveReplacement.effect =
        ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR (ZoneChangePattern.MkZoneChangePattern (Just Zone.Graveyard) (ControllerRelation.Related PlayerRelation.Opponent) (Filter.Type.And []) Nothing Nothing False) Zone.Exile False False LibraryPosition.defaultValue False Nothing Seq.empty),
      ActiveReplacement.source = src,
      ActiveReplacement.controller = S.alice,
      ActiveReplacement.timestamp = ts,
      ActiveReplacement.expiry = Expiry.Never,
      ActiveReplacement.uses = Uses.Unlimited,
      ActiveReplacement.origin = ReplacementOrigin.Other,
      ActiveReplacement.spellExile = Nothing,
      ActiveReplacement.condition = Nothing,
      ActiveReplacement.rider = Nothing,
      ActiveReplacement.slots = Map.empty,
      ActiveReplacement.choices = SourceChoices.MkSourceChoices Map.empty Set.empty Nothing Nothing Nothing Acquisition.Own Nothing
    }

-- Aim every target slot at one player. The player-side twin of `aimObject`
-- above; Fatigue's slot is Pool.Players, so a recipient tagged for any other
-- pool is not in its legal set at all.
aimPlayer :: PlayerId.PlayerId -> Prompt.Prompt r -> r
aimPlayer pid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToPlayer pid))) sets
  _ -> S.identityAnswer p

-- Run whole steps until `done` holds of the board, the game ends, or the bound
-- runs out. The bound is three turns' worth of steps, so a skip that dropped
-- more of the schedule than it should still terminates and fails an assertion
-- rather than hanging.
runUntil :: (GameState.GameState -> Bool) -> (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
runUntil done answer gs0 =
  let go n g =
        if n <= (0 :: Int) || done g || Maybe.isJust (GameState.result g)
          then g
          else go (n - 1) (snd (Engine.runGamePure answer g Engine.runStep))
   in go 40 gs0

-- Run whole steps until the turn hands off, leaving the board at the first step
-- of the next turn.
nextTurn :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
nextTurn answer gs = runUntil ((/= TurnRegisters.turnNumber (GameState.turn gs)) . (TurnRegisters.turnNumber . GameState.turn)) answer gs

-- Which sources CR 609.7a's prompt was answered with, in order. The proxy half
-- of the group below: it says a choice was MADE, where the damage assertions say
-- the shield watches what was chosen.
chosenSourcesIn :: [Response.Response] -> [ObjectId.ObjectId]
chosenSourcesIn =
  let chosen r = case r of
        Response.ChoseDamageSource oid -> Just oid
        _ -> Nothing
   in Maybe.mapMaybe chosen

-- CR 118.12's gate PAID, with its sacrifice pinned to one permanent: the delayed
-- trigger case below runs on a board where alice controls four creatures, so the
-- offered set is a real choice and a default answer would eat the Fire-Eater the
-- case is about. FILTERED rather than hand-built, the posture every
-- choose-don't-target answerer in this file takes.
payingGate :: ObjectId.ObjectId -> Prompt.Prompt r -> r
payingGate fodder p = case p of
  Prompt.ChooseToPay {} -> PaymentDecision.Pays
  Prompt.ChooseSacrifices _ _ _ offered _ _ -> Set.fromList (filter (== fodder) offered)
  _ -> S.identityAnswer p

-- Answer CR 609.7a's source choice with `src` and aim every target slot at one
-- PLAYER. FILTERED, not built: the id is taken from the offered set, so a `src`
-- the prompt never offered falls back to the head of the pool, which is the
-- observable the group below reads.
choosePlayerAndSource :: PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt.Prompt r -> r
choosePlayerAndSource pid src p = case p of
  Prompt.ChooseDamageSource _ _ _ candidates ->
    Maybe.fromMaybe (NonEmpty.head candidates) (Foldable.find (== src) (NonEmpty.toList candidates))
  _ -> aimPlayer pid p

-- CR 609.7a's chosen source on the UNBOUNDED shield, whose producer is Auriok
-- Replica ({3} Artifact Creature -- Cleric, 2/2: "{W}, Sacrifice this creature:
-- Prevent all damage a source of your choice would deal to you this turn"), with
-- Ghitu Fire-Eater ({T}, Sacrifice this creature: "It deals damage equal to its
-- power to any target") supplying the damage. The rest of the rule's classes are
-- scenarios under data/scenarios/prevention/; this case's waiting entry is a
-- state no sequence of moves holds.
auriokReplicaSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
auriokReplicaSpec s registry = Spec.describe s "Auriok Replica (CR 609.7a)" $ do
  -- CR 609.7a's binding-reading carrier: "any object referred to by ... a
  -- delayed triggered ability that's waiting to trigger". Effect.ArmDelayedTrigger
  -- captures the resolving object's whole binding environment (CR 603.7c), so an
  -- activated ability that arms one leaves its OWN id (Binding.thisAbility) in the
  -- entry -- and the ability has ceased by then, which is exactly the
  -- parenthetical case "even if that object is no longer in the zone it used to
  -- be in" and so is not filtered out anywhere downstream.
  --
  -- Grist, the Hunger Tide's -2 is an activated ability that arms a
  -- delayed trigger ("You may sacrifice a creature. When you do, destroy target
  -- creature or planeswalker"), and the entry is still armed once the -2 has
  -- resolved -- the reflexive ability is placed at the next gather, which this
  -- case deliberately does not run.
  --
  -- alice names the ceased ability, the answerer falls back to the head of the
  -- ascending pool when that id is not offered, and the Fire-Eater is placed
  -- FIRST so the head is the one source whose damage this shield can prevent.
  -- Offering the ability installs a shield over an object no damage event
  -- carries and alice takes the 2.
  Spec.it s "CR 609.7a an activated ability a waiting delayed trigger still names is not offered as a source" $ do
    plains <- S.printingOf s registry "Plains"
    replica <- S.printingOf s registry "Auriok Replica"
    ghitu <- S.printingOf s registry "Ghitu Fire-Eater"
    grist <- S.printingOf s registry "Grist, the Hunger Tide"
    pikerPrinting <- S.printingOf s registry "Goblin Piker"
    -- The Fire-Eater FIRST, so its id is the ascending pool's head and the
    -- fallback lands on it; the Piker LAST among the creatures, so Grist's CR
    -- 118.12 gate has exactly one candidate to eat.
    let (fireEater, g1) = S.addPermanent ghitu S.alice (Setup.emptyGame S.bothPlayers)
        (replicaId, g2) = S.addPermanent replica S.alice g1
        (gristId, g3) = S.addPermanent grist S.alice g2
        g4 = S.addCounter CounterKind.Loyalty 3 gristId g3
        (fodder, g5) = S.addPermanent pikerPrinting S.alice g4
        (decoy, g6) = S.addPermanent pikerPrinting S.bob g5
        board = S.landsFor plains S.alice 1 g6
        -- The card file's second ability, after the +1.
        minusTwo = case Face.activatedAbilities (S.combinedFace grist) of
          _ : ab : _ -> ab
          _ -> theAbility grist
        -- Grist's -2 alone, paid, so the delayed trigger is armed and its
        -- captured environment holds the ability's own id. Its reflexive trigger
        -- is left unplaced, which is what keeps the entry WAITING.
        armed = S.runPure (payingGate fodder) board (Activate.activateAbility S.alice gristId minusTwo >> Stack.resolveTop)
        -- The id the entry still names, read off the stack while the -2 is on it
        -- rather than guessed.
        onStack = S.runPure (payingGate fodder) board (Activate.activateAbility S.alice gristId minusTwo)
        abilityId = case TurnRegisters.stack (GameState.turn onStack) of
          oid : _ -> oid
          [] -> gristId
        rest =
          Activate.activateAbility S.alice fireEater (theAbility ghitu)
            >> Activate.activateAbility S.alice replicaId (theAbility replica)
            >> Stack.resolveTop
            >> Stack.resolveTop
        after src = S.runPure (choosePlayerAndSource S.alice src) armed rest
    -- THE gameplay assertion: naming the ceased ability gets alice the FALLBACK,
    -- and the fallback prevents the Fire-Eater's 2. An engine that let the
    -- delayed trigger's captured environment offer the ability would shield an
    -- object that deals no damage and leave alice on 18.
    Spec.assertEqWith s "the ability the delayed trigger names was not offered, so the fallback shielded the Fire-Eater" (S.lifeOf S.alice (after abilityId)) (Just 20)
    -- Its twin, differing in the ANSWER alone and naming something the rule DOES
    -- admit through this very carrier: the departed Fire-Eater, which the waiting
    -- ability on the stack refers to. So the 20 above is not "nothing was
    -- offered at all".
    Spec.assertEqWith s "naming the departed Fire-Eater, which IS offered, prevents the same 2" (S.lifeOf S.alice (after fireEater)) (Just 20)
    -- And the reading that separates them: aim the shield at bob's Piker -- an
    -- ordinary permanent, offered by CR 609.7a's first class, that deals no damage
    -- here -- and the 2 lands, so neither 20 above is "everything was prevented".
    Spec.assertEqWith s "aiming it at bob's Piker, which shields nothing that happens here, leaves the 2 landing" (S.lifeOf S.alice (after decoy)) (Just 18)
    -- The proxies, after the behaviour.
    Spec.assertEqWith s "setup: the -2 armed a delayed trigger and it is still waiting" (Foldable.length (StoredEffects.delayedTriggers (GameState.stored armed))) 1
    Spec.assertBool s (Maybe.isNothing (Game.lookupObject abilityId armed)) "setup: CR 608.2m the -2's ability object has ceased, so only the entry still names it"
    Spec.assertBool s (abilityId /= gristId && abilityId /= fireEater) "setup: the id named is the ability object, not Grist and not the Fire-Eater"
    Spec.assertBool s (decoy /= replicaId && decoy /= fireEater) "setup: the id the twin names is bob's Piker"
    Spec.assertBool s (Maybe.isNothing (Game.lookupObject fodder armed) && Set.member fireEater (GameState.battlefield armed)) "setup: the gate ate the spare Piker and left the Fire-Eater standing"
    Spec.assertEqWith s "the answer recorded is the fallback, not the ability alice named" (chosenSourcesIn (answersFor (choosePlayerAndSource S.alice abilityId) armed rest)) [fireEater]

-- CR 611.2c's LIVE recipient set on the UNBOUNDED shield, whose producer is Pack
-- Leader ({1}{W} Creature -- Dog, 2/2: "Other Dogs you control get +1/+1.
-- Whenever this creature attacks, prevent all combat damage that would be dealt
-- this turn to Dogs you control."). The shield DESCRIBES its recipients, so a Dog
-- that comes under alice's control after it resolved is covered too.
--
-- Only this half stays here: the scenario
-- data/scenarios/prevention/cr-611-2c-the-shield-covers-whatever-matches-its-description-when-the-damage-would-happen.json
-- holds the rest, and cannot express this one, because no Dog can be dealt
-- combat damage after the declare attackers step it entered in (no check kind
-- or move puts a Dog into an attack already declared).
packLeaderSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
packLeaderSpec s registry = Spec.describe s "Pack Leader (CR 611.2c)" $ do
  Spec.it s "CR 611.2c the Dog that entered after the shield resolved is covered too" $ do
    leader <- S.printingOf s registry "Pack Leader"
    tracker <- S.printingOf s registry "Ainok Tracker"
    piker <- S.printingOf s registry "Goblin Piker"
    kinGuard <- S.printingOf s registry "Fortress Kin-Guard"
    let (gs, mine, theirs) = S.combatBoardOf [leader, tracker, piker] [tracker, piker]
        atBlockers = S.runToStep (Phase.Combat CombatStep.DeclareBlockers) S.aggressiveAnswer gs
        (latecomer, board) = S.addPermanent kinGuard S.alice atBlockers
        hit src recipient n =
          DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing DamageKind.Combat False
        strike src oid n = S.damageOf oid (S.runPure S.identityAnswer board (Damage.applyDamage Settle.none [hit src (Recipient.ToCreature oid) n]))
    case (mine, theirs) of
      (_ : _, theirPiker : _) ->
        Spec.assertEqWith s "CR 611.2c the Dog that entered after the shield resolved is covered too" (strike theirPiker latecomer 5) (Just 0)
      _ -> Spec.assertFailure s "fixture should have attackers for alice and a creature for bob"

-- What each COUNTDOWN shield on the board has left (CR 615.7), read off the
-- floating rows themselves. An empty list is a shield spent to 0 and dropped,
-- which is why the count of rows would not say the same thing; a Fog-shaped or
-- counter-backed prevention does not appear here at all, having no amount on its
-- row to report.
shieldsLeft :: GameState.GameState -> [Natural.Natural]
shieldsLeft gs =
  let remaining re = case re of
        ReplacementEffect.DamageR (DamageR.MkDamageR _ (DamageRewrite.PreventNext n) _ _ _) -> Just n
        _ -> Nothing
   in Maybe.mapMaybe (remaining . ActiveReplacement.effect) (StoredEffects.replacements (GameState.stored gs))

countersOn :: CounterKind.CounterKind Keyword.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Natural.Natural
countersOn kind oid gs =
  maybe 0 (Map.findWithDefault 0 kind . Object.counters) (Game.lookupObject oid gs)

castAndResolve :: (Stack.HasCallStack) => (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
castAndResolve answer gs spellId =
  S.runPure answer gs (S.cast S.alice spellId >> Stack.resolveTop)

-- Apply one damage batch under a given interpreter. Top-level rather than a
-- local binding because the answer is rank-2 and GHC will not infer it.
settleDamage :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> [DamageEvent.DamageEvent] -> GameState.GameState
settleDamage answer gs batch = S.runPure answer gs (Damage.applyDamage Settle.none batch)

-- Aim every target slot at one creature. Mending Hands' slot is Pool.AnyTarget
-- (CR 115.4), whose creature members are tagged ToCreature.
aimCreature :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimCreature oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (const (Set.singleton (Recipient.ToCreature oid))) sets
  _ -> S.identityAnswer p

-- How many UNBOUNDED shields (CR 615.1 / 615.3) are on the board.
preventAllRows :: GameState.GameState -> Int
preventAllRows gs =
  let isPreventAll re = case re of
        ReplacementEffect.DamageR (DamageR.MkDamageR _ DamageRewrite.PreventAll _ _ _) -> True
        _ -> False
   in Foldable.length (filter (isPreventAll . ActiveReplacement.effect) (StoredEffects.replacements (GameState.stored gs)))

-- Attacks with everything and blocks with NOTHING, so an attack's damage reaches
-- the defending player.
attackNoBlock :: Prompt.Prompt r -> r
attackNoBlock p = case p of
  Prompt.DeclareAttackers _ _ ids -> ids
  Prompt.DeclareBlockers {} -> Map.empty
  _ -> S.identityAnswer p

-- Put a board at declare attackers with BOB active and alice defending -- the
-- mirror of testOfFaithSpec's `atCombat`, since a shield over "you" is over the
-- player who activated it and it takes combat damage only when that player is
-- the one being attacked.
bobAttacks :: GameState.GameState -> GameState.GameState
bobAttacks gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.activePlayer = S.bob,
            TurnRegisters.phase = Phase.Combat CombatStep.DeclareAttackers,
            -- CR 703.4h has already happened on this board, so the defending player is
            -- stated rather than derived (S.combatBoardOf's posture).
            TurnRegisters.combat = Combat.emptyCombat {Combat.Type.defenders = [S.alice]},
            TurnRegisters.remaining =
              Seq.fromList
                [ Phase.Combat CombatStep.DeclareBlockers,
                  Phase.Combat CombatStep.CombatDamage,
                  Phase.Combat CombatStep.EndOfCombat,
                  Phase.PostcombatMain
                ]
          }
    }

-- Aim every target slot at one creature by FILTERING the offered set rather than
-- building a recipient, so a candidate the card's filter excludes cannot be
-- smuggled back in: an illegal aim leaves the slot empty instead of silently
-- becoming a legal one.
onlyCreature :: ObjectId.ObjectId -> Prompt.Prompt r -> r
onlyCreature oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (Set.filter (== Recipient.ToCreature oid) . snd) sets
  _ -> S.identityAnswer p

-- CR 307.1: hand a player their own precombat main phase, so a sorcery they hold
-- is castable. `bobAttacks` above for the combat half.
inMainPhase :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
inMainPhase pid gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.activePlayer = pid,
            TurnRegisters.phase = Phase.PrecombatMain
          }
    }

-- Put one player at an exact life total, so a board can be built where the very
-- next event would carry them past Worship's floor.
atLife :: PlayerId.PlayerId -> Integer -> GameState.GameState -> GameState.GameState
atLife pid n gs = gs {GameState.players = Map.adjust (\p -> p {Player.life = n}) pid (GameState.players gs)}

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Replacement" $ do
  auriokReplicaSpec s registry
  packLeaderSpec s registry
