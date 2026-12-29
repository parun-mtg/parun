{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Phasing (CR 702.26 and the CR 502.1 / 703.4a turn-based
-- action), the GameState.phasedOut field that carries CR 702.26b's status, and
-- the arm of Parun.Engine.Engine.runTurnBasedActions that runs the action ahead
-- of CR 502.2's day/night check and CR 502.3's untap.
--
-- Sandbar Crocodile's ENTIRE text is "Phasing"; Goblin Piker stands beside it
-- as the falsifier for an action that phased out the board. The other fixtures
-- each reach one thing the untap step cannot:
--
-- \* Pacifism: CR 702.26g's indirect phasing, an Aura on a host.
-- \* Reality Ripple on Bonesplitter: CR 702.26i's DIRECTLY phased-out attachment,
--   without the Aura with phasing that has never been printed.
-- \* Ray of Command: CR 702.26n's owner and controller apart.
-- \* Clever Concealment: a permanent and its own Equipment in one announcement,
--   CR 702.26h's tie-break.
-- \* Synthetic Puppeteer's Yoke: the CR 613.1b fold's
--   Affected.AttachedPlayerControls, which names a permanent by its CONTROLLER
--   rather than by walking a zone.
-- \* Lurking Evil and Jinxed Idol: an effect naming its source through a group
--   slot, which only CR 702.26e keeps a phased-out source out of.
module Parun.PhasingSpec where

import qualified Control.Monad as Monad
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Phasing as Phasing
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseDirection as PhaseDirection
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- CR 502: the untap step's turn-based actions, run for `pid`. DaytimeSpec's
-- helper of the same shape, with the active player made explicit because the
-- whole of rule 502.1 turns on whose step it is.
untapStep :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
untapStep pid gs =
  S.runPure
    S.identityAnswer
    gs
      { GameState.turn =
          (GameState.turn gs)
            { TurnRegisters.activePlayer = pid
            }
      }
    (Engine.runTurnBasedActions (Phase.Beginning BeginningStep.Untap))

-- Is this permanent among the ones the game currently treats as existing? The
-- battlefield membership every other reader in the engine consults, asked
-- directly, because CR 702.26b's "treated as though it does not exist" is
-- exactly this bit.
onBattlefield :: ObjectId.ObjectId -> GameState.GameState -> Bool
onBattlefield oid gs = Set.member oid (GameState.battlefield gs)

attachedHostOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Recipient.Recipient
attachedHostOf oid gs = Game.lookupObject oid gs >>= Object.attachedTo

-- Aim every target slot at `oid`, and otherwise answer as S.aggressiveAnswer
-- does.
--
-- FILTERS the offered set rather than building a Recipient: a hand-built one
-- of a different shape than the pool offers is dropped by CR 608.2b's re-read
-- at resolution with no error to see. S.preferring takes the slot's announced
-- number, preferring the wanted candidate.
aimedAt :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimedAt oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> S.preferring ((== Just oid) . Recipient.objectOf) sets
  _ -> S.aggressiveAnswer p

-- alice casts `spell` at `victim` through the real cast path and resolves it.
rippleAt :: (Stack.HasCallStack) => ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
rippleAt victim spell gs =
  S.runPure (aimedAt victim) gs $ do
    S.cast S.alice spell
    Monad.void Stack.resolveTop

-- alice, with two Islands and a Reality Ripple in hand, plus whatever `stock`
-- adds. Two Islands is EXACTLY {1}{U}: a board that could not pay would leave the
-- spell on the stack or in hand and every assertion downstream would pass for the
-- wrong reason, which is why each case asserts the phased-in setup first.
rippleBoard ::
  Printing.Printing ->
  Printing.Printing ->
  (GameState.GameState -> (a, GameState.GameState)) ->
  (a, ObjectId.ObjectId, GameState.GameState)
rippleBoard island ripple stock =
  let (ids, stocked) = stock (S.landsFor island S.alice 2 (Setup.emptyGame S.bothPlayers))
      (board, spell) = S.handOne ripple stocked
   in (ids, spell, board)

-- CR 601.2c's whole announcement for Clever Concealment: as many targets as
-- `oids` names, and exactly those objects taken out of the offered set.
--
-- Not S.preferring: that takes the slot's ANNOUNCED number, so an announcement
-- that had degraded to one would silently pass without ever naming both
-- permanents. Filtering makes that a count mismatch the engine reacts to.
aimedAtAll :: Set.Set ObjectId.ObjectId -> Prompt.Prompt r -> r
aimedAtAll oids p = case p of
  Prompt.AnnounceTargets _ _ _ offers -> fmap (const (Natural.length oids)) offers
  Prompt.ChooseTargets _ _ _ sets ->
    fmap (\(_, legal) -> Set.filter (maybe False (\x -> Set.member x oids) . Recipient.objectOf) legal) sets
  _ -> S.aggressiveAnswer p

-- alice casts `spell` naming every one of `oids` and resolves it.
concealAll :: (Stack.HasCallStack) => Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
concealAll oids spell gs =
  S.runPure (aimedAtAll oids) gs $ do
    S.cast S.alice spell
    Monad.void Stack.resolveTop

-- alice's Goblin Piker with a Bonesplitter on it, four Plains (EXACTLY
-- {2}{W}{W}), and Clever Concealment in hand. The slot's filter is "nonland",
-- so the Piker and the Bonesplitter are the whole offer and announcing two is
-- announcing all of it.
concealBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  ((ObjectId.ObjectId, ObjectId.ObjectId), ObjectId.ObjectId, GameState.GameState)
concealBoard plains piker bonesplitter conceal =
  let base = S.landsFor plains S.alice 4 (Setup.emptyGame S.bothPlayers)
      (host, withHost) = S.addPermanent piker S.alice base
      (equip, withEquip) = S.addPermanent bonesplitter S.alice withHost
      (board, spell) = S.handOne conceal (S.attach equip host withEquip)
   in ((host, equip), spell, board)

-- Three seats, bob with two Goblin Pikers, and alice holding a Ray of Command
-- and two Reality Ripples with the mana for all three: {3}{U} and {1}{U} twice
-- is EXACTLY eight Islands. Three seats because CR 800.1 ends a two-player
-- game the moment one player leaves, and CR 800.4a never runs.
--
-- Returns bob's two Pikers, then the three spells in alice's hand.
borrowedBoard ::
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  Printing.Printing ->
  ( ObjectId.ObjectId,
    ObjectId.ObjectId,
    ObjectId.ObjectId,
    ObjectId.ObjectId,
    ObjectId.ObjectId,
    GameState.GameState
  )
borrowedBoard island piker ripple command =
  let base = S.landsFor island S.alice 8 (Setup.emptyGame S.threePlayers)
      (victim, withOne) = S.addPermanent piker S.bob base
      (bystander, withTwo) = S.addPermanent piker S.bob withOne
      (borrow, withCommand) = S.addHandCard command S.alice withTwo
      (first, withFirst) = S.addHandCard ripple S.alice withCommand
      (second, board) = S.addHandCard ripple S.alice withFirst
   in (victim, bystander, borrow, first, second, board)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Phasing" $ do
  nonexistenceSpec s registry
  departureSpec s registry
  attachedSpec s registry

nonexistenceSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
nonexistenceSpec s registry = Spec.describe s "Nonexistence" $ do
  -- CR 702.26b at the CR 613.1b layer-2 control fold. CR 702.26e is NOT the
  -- citation: this grant is a static ability, whose set CR 611.3a re-derives
  -- at every moment.
  --
  -- Synthetic Puppeteer's Yoke ("You control all permanents enchanted player
  -- controls") is the pool's only static control grant reached through a
  -- PLAYER, so its affected set would name a permanent by its controller
  -- rather than by walking a zone, but for
  -- Parun.Engine.Projection.View.controlNames bounding it by the battlefield.
  Spec.it s "CR 702.26b a phased-out permanent leaves a control grant reached through its controller" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    ripple <- S.printingOf s registry "Reality Ripple"
    yoke <- S.printingOf s registry "Synthetic Puppeteer's Yoke"
    let ((victim, bystander), spell, board) =
          rippleBoard island ripple $ \gs ->
            let (a, g1) = S.addPermanent piker S.bob gs
                (b, g2) = S.addPermanent piker S.bob g1
                (aura, g3) = S.addPermanent yoke S.alice g2
             in ((a, b), S.attachTo aura (Recipient.ToPlayer S.bob) g3)
        after = rippleAt victim spell board
        back = untapStep S.alice after
    Spec.assertEqWith s "setup: the Yoke had taken both of bob's Pikers" (fmap (\oid -> Projection.controllerOf oid board) [victim, bystander]) [Just S.alice, Just S.alice]
    Spec.assertEqWith s "phased out, the Yoke cannot reach it and bob has it back" (Projection.controllerOf victim after) (Just S.bob)
    Spec.assertEqWith s "while the Piker still on the battlefield stays alice's" (Projection.controllerOf bystander after) (Just S.alice)
    -- CR 702.26c: it exists again, so the set names it again -- CR 611.3a's live
    -- half, which a frozen set could not do. It phased out under alice, whose
    -- untap step is therefore the one that brings it back (CR 702.26a).
    Spec.assertEqWith s "and it comes back under the Yoke's controller" (Projection.controllerOf victim back) (Just S.alice)

departureSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
departureSpec s registry = Spec.describe s "Departure" $ do
  -- CR 702.26k: CR 800.4a's sweep has to name GameState.phasedOut and not only
  -- the battlefield. Three seats, because CR 800.1 ends a two-player game the
  -- moment one of them leaves.
  --
  -- Without the deletion in Game.removeFromZones the object is gone from
  -- GameState.objects while its id still sits in `phasedOut`.
  --
  -- CR 702.26k's SECOND sentence, that this causes no zone-change ability to
  -- trigger, is asserted in Parun.DepartureSpec.
  Spec.it s "CR 702.26k a phased-out permanent leaves the game with its owner" $ do
    crocodile <- S.printingOf s registry "Sandbar Crocodile"
    let (crocId, board) = S.addPermanent crocodile S.alice (Setup.emptyGame S.threePlayers)
        gone = untapStep S.alice board
        after = S.runPure S.identityAnswer gone (Departure.leaveGame Departure.Type.Conceded S.alice)
    Spec.assertEqWith s "it was phased out under alice" (Phasing.phasedOutUnder crocId gone) (Just S.alice)
    Spec.assertEqWith s "the game continued without her" (GameState.result after) Nothing
    Spec.assertEqWith s "the object is gone" (Maybe.isJust (Game.lookupObject crocId after)) False
    Spec.assertEqWith s "and so is its phased-out row" (Phasing.isPhasedOut crocId after) False
  -- CR 702.26n's second sentence. alice borrows bob's Piker with Ray of
  -- Command, phases it out with Reality Ripple while she controls it, and
  -- concedes. CR 800.4a reaches it by neither clause (bob owns it, and the
  -- control effect ends first), so the row survives, keyed to a player CR
  -- 800.4k gives no further turn.
  --
  -- The MINIMAL PAIR is bob's own untap step before and after alice's seat is
  -- walked past, which tells CR 702.26n's schedule from "orphan it at the
  -- departure" and from "any untap step brings back any row".
  --
  -- bob's SECOND Piker is the positive control, phased out under bob himself
  -- in the same event: it comes back at the first of those untap steps.
  Spec.it s "CR 702.26n a held orphaned row waits out the hold" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    ripple <- S.printingOf s registry "Reality Ripple"
    command <- S.printingOf s registry "Ray of Command"
    let (victim, _, borrow, first, _, board) = borrowedBoard island piker ripple command
        row =
          ActiveObjectProhibition.MkActiveObjectProhibition
            { ActiveObjectProhibition.source = victim,
              ActiveObjectProhibition.controller = S.bob,
              ActiveObjectProhibition.timestamp = Timestamp.MkTimestamp 0,
              ActiveObjectProhibition.expiry = Expiry.Never,
              ActiveObjectProhibition.what = Prohibition.Phase PhaseDirection.In,
              ActiveObjectProhibition.affected = RestrictedCreatures.Named victim
            }
        gone = rippleAt victim first (rippleAt victim borrow board)
        held = gone {GameState.stored = (GameState.stored gone) {StoredEffects.objectProhibitions = [row]}}
        left = S.runPure S.identityAnswer held (Departure.leaveGame Departure.Type.Conceded S.alice)
        handoff gs = S.runPure S.identityAnswer gs Engine.handoffTurn
        walked = handoff (handoff (handoff left))
        released = walked {GameState.stored = (GameState.stored walked) {StoredEffects.objectProhibitions = []}}
    Spec.assertEqWith s "the row is on rule 702.26n's schedule" (Phasing.phasedOutStatus victim walked) (Just (PhasedOut.Orphaned S.alice))
    Spec.assertEqWith s "the hold keeps it out of that untap step" (onBattlefield victim (untapStep S.bob walked)) False
    Spec.assertEqWith s "the same untap step takes it once the hold is gone" (onBattlefield victim (untapStep S.bob released)) True

-- CR 702.26i, the DIRECTLY phased-out attachment: Reality Ripple reaches
-- Bonesplitter as an artifact (CR 301.5), so no Aura or Equipment carrying the
-- phasing keyword is needed. Clever Concealment reaches CR 702.26h's
-- tie-break, which needs a permanent and its own Equipment named together.
attachedSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
attachedSpec s registry = Spec.describe s "Attached" $ do
  -- CR 702.26h: an object that would phase out DIRECTLY and INDIRECTLY "just
  -- phases out indirectly". The MINIMAL PAIR is the case above, on the same
  -- Piker-and-Bonesplitter board: there the Equipment is dragged only, here it
  -- is dragged AND named.
  --
  -- This case does NOT prove the two rows' RETURN SCHEDULES: Clever
  -- Concealment's "you control" makes both rows store alice, so the two
  -- readings return together. The Indirect group's "CR 702.26g an indirectly
  -- phased-out Aura does not phase in on its own controller's schedule" proves
  -- them apart.
  Spec.it s "CR 702.26h an object named AND dragged phases out indirectly" $ do
    plains <- S.printingOf s registry "Plains"
    piker <- S.printingOf s registry "Goblin Piker"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    conceal <- S.printingOf s registry "Clever Concealment"
    let ((host, equip), spell, board) = concealBoard plains piker bonesplitter conceal
        both = concealAll (Set.fromList [host, equip]) spell board
    -- Asserted before the outcome, so a version that never cast or never resolved
    -- fails here rather than passing below by never having moved anything.
    Spec.assertEqWith s "setup: equipped, the Piker is 4/1" (Projection.powerOf host board) (Just 4)
    -- CR 702.26h itself, and the only assertion in the file that turns on WHICH of
    -- the two ways an object came to be in `leaving`.
    Spec.assertEqWith s "the Equipment, named AND dragged, phased out INDIRECTLY" (Phasing.phasedOutStatus equip both) (Just (PhasedOut.Indirectly S.alice))
    Spec.assertEqWith s "the host, named only, directly" (Phasing.phasedOutStatus host both) (Just (PhasedOut.Directly S.alice))
    Spec.assertEqWith s "and both left the battlefield" (fmap (\x -> onBattlefield x both) [host, equip]) [False, False]
    -- CR 702.26c: both come back at alice's untap step, which is what says the
    -- Indirectly row is rule 702.26g's ride-along and not a dead row.
    let back = untapStep S.alice both
    Spec.assertEqWith s "both phase in" (fmap (\x -> onBattlefield x back) [host, equip]) [True, True]
    Spec.assertEqWith s "still attached" (attachedHostOf equip back) (Just (Recipient.ToCreature host))
    Spec.assertEqWith s "and the Piker is 4/1 again" (Projection.powerOf host back) (Just 4)
