{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Expiry and Parun.Types.Expiry: the printed Duration -> stored Expiry
-- arming (CR 611.2), and the sweeps that end a duration (CR 514.2, 500.5, 611.2a,
-- 611.2b). The whole-card cases (Master Thief, Hag of Inner Weakness, Garland,
-- Palace Jailer, Jade Statue with Desert, Brazen Cannonade, Dovin's -1 aimed at
-- an own permanent, Pearl Collector) are scenarios under data/scenarios/expiry,
-- as are Soulfire Eruption's and Titania's Song's.
--
-- Suspend Aggression's "until the end of their next turn" counted against a seat
-- a reference names, and the two floating-replacement durations (Dovin, Hand of
-- Control's -1 for CR 611.2a's turn-relative one, Old Fat Spider Can't See Me's
-- chapter II for CR 611.2b's conditional one), stay here at the bottom of the file.
module Parun.ExpirySpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as A
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AfterTurn as AfterTurn
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaidExpiry as PaidExpiry
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StepOfSeats as StepOfSeats
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone

-- Two distinct stand-in ids, named rather than spelled inline: nothing in this
-- file looks either object up, so the only thing that matters about them is that
-- they are not each other and not S.noSource.
effectSource :: ObjectId.ObjectId
effectSource = ObjectId.MkObjectId 998

effectTarget :: ObjectId.ObjectId
effectTarget = ObjectId.MkObjectId 997

-- A stored continuous effect with a chosen expiry, over a stand-in target.
effectWith :: Expiry.Type.Expiry -> GameState.GameState -> GameState.GameState
effectWith expiry gs =
  let (ts, gs1) = Game.freshTimestamp gs
      eff =
        ContinuousEffect.MkContinuousEffect
          { ContinuousEffect.source = effectSource,
            ContinuousEffect.timestamp = ts,
            ContinuousEffect.expiry = expiry,
            ContinuousEffect.modification = Modification.GainKeyword Keyword.Flying,
            ContinuousEffect.textBoxes = Nothing,
            ContinuousEffect.affected = Affected.TheseObjects (Set.singleton effectTarget)
          }
   in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored gs1)}}

-- A stand-in state for the three arms that consult neither source nor state --
-- only Duration.ForAsLongAs reads them. They pass S.noSource for the source
-- rather than a bare literal, which is what "not consulted" actually means here.
armGs :: GameState.GameState
armGs = Setup.emptyGame S.bothPlayers

armSpec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
armSpec s = Spec.describe s "Arm" $ do
  Spec.it s "CR 514.2 an until-end-of-turn duration arms to AtCleanup" $
    Spec.assertEqWith s "armed" (Expiry.arm Nothing Map.empty S.alice S.noSource Duration.UntilEndOfTurn armGs) (Just Expiry.Type.AtCleanup)
  Spec.it s "CR 611.2a an indefinite duration arms to Never" $
    Spec.assertEqWith s "armed" (Expiry.arm Nothing Map.empty S.alice S.noSource Duration.Indefinite armGs) (Just Expiry.Type.Never)
  Spec.it s "CR 611.2a / 109.5 'until your next turn' bakes the controller" $
    Spec.assertEqWith s "armed" (Expiry.arm Nothing Map.empty S.alice S.noSource (Duration.UntilNextTurnOf (PlayerRef.Relative PlayerRelation.You)) armGs) (Just (Expiry.Type.AtTurnOf S.alice))
  -- The turn number is sampled as well as the seat, and armGs is turn 1. Without
  -- it the sweep could not tell the controller's CURRENT turn from their next
  -- one, which is exactly the case the two phrasings disagree about.
  Spec.it s "CR 611.2a / 109.5 'until the end of your next turn' bakes the controller AND the turn" $
    Spec.assertEqWith s "armed" (Expiry.arm Nothing Map.empty S.alice S.noSource Duration.UntilEndOfYourNextTurn armGs) (Just (Expiry.Type.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just S.alice) 1)))

handoffSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
handoffSpec s = Spec.describe s "DropAtTurnOf" $ do
  Spec.it s "CR 611.2a an AtTurnOf effect ends as that player's turn begins, not before" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        -- alice is the active player; the effect ends at ALICE's next turn.
        armed = effectWith (Expiry.Type.AtTurnOf S.alice) gs0
        bobsTurn = S.runPure S.identityAnswer armed Engine.handoffTurn
        alicesTurn = S.runPure S.identityAnswer bobsTurn Engine.handoffTurn
    Spec.assertEqWith s "alice is active when it is created" (TurnRegisters.activePlayer (GameState.turn armed)) S.alice
    Spec.assertEqWith s "it survives the creating turn's handoff" (Foldable.length (StoredEffects.continuousEffects (GameState.stored bobsTurn))) 1
    Spec.assertEqWith s "bob is active" (TurnRegisters.activePlayer (GameState.turn bobsTurn)) S.bob
    Spec.assertEqWith s "it ends as alice's next turn begins" (StoredEffects.continuousEffects (GameState.stored alicesTurn)) []
  Spec.it s "CR 514.2 does not touch an AtTurnOf effect" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        armed = effectWith (Expiry.Type.AtTurnOf S.alice) gs0
    Spec.assertEqWith s "survives cleanup" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtCleanup armed))) 1
  Spec.it s "CR 611.2a the sweep is scoped to the player whose turn began" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        armed = effectWith (Expiry.Type.AtTurnOf S.bob) gs0
        bobsTurn = S.runPure S.identityAnswer armed Engine.handoffTurn
    Spec.assertEqWith s "bob's turn ends bob's effect" (StoredEffects.continuousEffects (GameState.stored bobsTurn)) []
  Spec.it s "CR 611.2a dropAtTurnOf ends the NAMED player's AtTurnOf effects, whoever is active" $ do
    -- alice is the active player throughout; the sweep is told to fire for
    -- BOB, and does. That divorce from TurnRegisters.activePlayer is the whole
    -- generalization -- it is what lets CR 800.4m fire at a seat whose turn
    -- never begins.
    let gs0 = S.threePlayerGame
        armed = effectWith (Expiry.Type.AtTurnOf S.alice) (effectWith (Expiry.Type.AtTurnOf S.bob) gs0)
        after = Expiry.dropAtTurnOf S.bob armed
    Spec.assertEqWith s "alice is still the active player" (TurnRegisters.activePlayer (GameState.turn after)) S.alice
    Spec.assertEqWith s "only alice's effect survives" (fmap ContinuousEffect.expiry (StoredEffects.continuousEffects (GameState.stored after))) [Expiry.Type.AtTurnOf S.alice]
  Spec.it s "CR 611.2a dropAtTurnOf touches no other expiry" $ do
    let gs0 = S.threePlayerGame
        armed = effectWith Expiry.Type.Never (effectWith Expiry.Type.AtCleanup (effectWith (Expiry.Type.AtTurnOf S.bob) gs0))
        after = Expiry.dropAtTurnOf S.bob armed
    Spec.assertEqWith s "Never and AtCleanup both survive" (Foldable.length (StoredEffects.continuousEffects (GameState.stored after))) 2
  Spec.it s "CR 800.4k/800.4m a departed seat is skipped, and its durations end there anyway" $ do
    -- alice, bob, carol. Bob departs, then alice's turn ends. CR 800.4k: bob's
    -- turn doesn't begin, so carol becomes active. CR 800.4m: bob's "until
    -- your next turn" effect ends AT BOB'S SEAT -- not immediately when he
    -- left, and not never.
    let gone = S.departs Departure.Type.Conceded S.bob S.threePlayerGame
        armed = effectWith (Expiry.Type.AtTurnOf S.bob) gone
        after = S.runPure S.identityAnswer armed Engine.handoffTurn
    Spec.assertEqWith s "it survived bob's departure itself" (Foldable.length (StoredEffects.continuousEffects (GameState.stored armed))) 1
    Spec.assertEqWith s "carol takes the turn, not bob" (TurnRegisters.activePlayer (GameState.turn after)) S.carol
    Spec.assertEqWith s "bob's effect ended at bob's seat" (StoredEffects.continuousEffects (GameState.stored after)) []
  Spec.it s "CR 800.4m the walk sweeps only the seats it passes" $ do
    -- Same board. The walk goes bob's seat -> carol's seat and STOPS. Alice's
    -- own AtTurnOf effect must survive: her seat was not passed. The
    -- activePlayer assertion is load-bearing (fix round 1, #87 review): without
    -- it this case cannot fail against the OLD single-step
    -- `dropAtTurnOf newActive` code, because with bob departed immediately
    -- after alice, newActive is ALSO bob, so the old code happened to sweep
    -- the same seat as the walk and left continuousEffects byte-identical.
    let gone = S.departs Departure.Type.Conceded S.bob S.threePlayerGame
        armed = effectWith (Expiry.Type.AtTurnOf S.alice) (effectWith (Expiry.Type.AtTurnOf S.bob) gone)
        after = S.runPure S.identityAnswer armed Engine.handoffTurn
    Spec.assertEqWith s "carol takes the turn, not bob" (TurnRegisters.activePlayer (GameState.turn after)) S.carol
    Spec.assertEqWith s "alice's survives, bob's does not" (fmap ContinuousEffect.expiry (StoredEffects.continuousEffects (GameState.stored after))) [Expiry.Type.AtTurnOf S.alice]
  Spec.it s "CR 800.4m the sweep reaches a seat the walk only passes through, not just the seat it lands next to" $ do
    -- alice, bob, carol; bob AND carol both departed, alice active. The walk
    -- passes bob's seat, then carol's seat, then begins alice's turn (wrapping
    -- around). CR 800.4m requires the sweep to fire at EVERY seat walked past,
    -- not just the one immediately after the active player -- carol's AtTurnOf
    -- effect must be gone even though carol's seat is two hops away, not one.
    -- This is the discriminating case fix round 1 added: the OLD single-step
    -- `dropAtTurnOf newActive` only ever swept the FIRST seat past the active
    -- player (bob here), so carol's effect survived under the old code. See
    -- the fix report for the RED proof.
    let gone =
          S.departs
            Departure.Type.Conceded
            S.carol
            (S.departs Departure.Type.Conceded S.bob S.threePlayerGame)
        armed = effectWith (Expiry.Type.AtTurnOf S.carol) gone
        after = S.runPure S.identityAnswer armed Engine.handoffTurn
    Spec.assertEqWith s "alice takes the turn (wrapping past both departed seats)" (TurnRegisters.activePlayer (GameState.turn after)) S.alice
    Spec.assertEqWith s "carol's effect ended at carol's seat, two hops past alice" (StoredEffects.continuousEffects (GameState.stored after)) []

-- One turn handoff, through the real Engine.handoffTurn -- the same idiom
-- handoffSpec above uses.
handoff :: GameState.GameState -> GameState.GameState
handoff gs = S.runPure S.identityAnswer gs Engine.handoffTurn

-- CR 611.2a's OTHER phrasing, swept at the cleanup step rather than at the
-- handoff. Stated against the AtTurnOf cases above, which are the reading this
-- one is not: every case here names the turn AtTurnOf would have ended on.
endOfNextTurnSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
endOfNextTurnSpec s = Spec.describe s "DropAtEndOfTurnOf" $ do
  -- THE case that separates the two readings. An AtTurnOf effect created on
  -- alice's own turn also survives here, so the assertion below is what makes
  -- this more than a repeat: it must still be alive at alice's NEXT turn.
  Spec.it s "CR 611.2a created on the controller's own turn, it survives that turn's cleanup and the opponent's" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        armed = effectWith (Expiry.Type.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just S.alice) 1)) gs0
        ownCleanup = Expiry.dropAtCleanup armed
        bobsTurn = Expiry.dropAtCleanup (handoff ownCleanup)
    Spec.assertEqWith s "alice is active on turn 1, the turn it was created on" (TurnRegisters.activePlayer (GameState.turn armed), TurnRegisters.turnNumber (GameState.turn armed)) (S.alice, 1)
    Spec.assertEqWith s "its own turn's cleanup leaves it" (Foldable.length (StoredEffects.continuousEffects (GameState.stored ownCleanup))) 1
    Spec.assertEqWith s "bob is active on turn 2" (TurnRegisters.activePlayer (GameState.turn bobsTurn), TurnRegisters.turnNumber (GameState.turn bobsTurn)) (S.bob, 2)
    Spec.assertEqWith s "and bob's cleanup leaves it too" (Foldable.length (StoredEffects.continuousEffects (GameState.stored bobsTurn))) 1
  Spec.it s "CR 611.2a it ends at the cleanup of the controller's next turn, not as that turn begins" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        armed = effectWith (Expiry.Type.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just S.alice) 1)) gs0
        alicesNext = handoff (handoff (Expiry.dropAtCleanup armed))
        ended = Expiry.dropAtCleanup alicesNext
    Spec.assertEqWith s "alice is active again on turn 3" (TurnRegisters.activePlayer (GameState.turn alicesNext), TurnRegisters.turnNumber (GameState.turn alicesNext)) (S.alice, 3)
    -- Where an AtTurnOf effect is already gone (handoffSpec above).
    Spec.assertEqWith s "it is still there as that turn begins" (Foldable.length (StoredEffects.continuousEffects (GameState.stored alicesNext))) 1
    Spec.assertEqWith s "and gone once that turn's cleanup runs" (StoredEffects.continuousEffects (GameState.stored ended)) []
  -- The mirror board: created on an OPPONENT's turn, so the controller's next
  -- turn is the very next one and the effect ends one cleanup sooner. Same
  -- expiry, same sweeps, different arming turn -- so a sweep that ignored the
  -- turn number would answer the same for both and this pair pins it.
  Spec.it s "CR 611.2a created on an opponent's turn, it ends at the controller's next turn's cleanup" $ do
    let gs0 = handoff (Setup.emptyGame S.bothPlayers)
        armed = effectWith (Expiry.Type.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just S.alice) 2)) gs0
        alicesNext = handoff (Expiry.dropAtCleanup armed)
        ended = Expiry.dropAtCleanup alicesNext
    Spec.assertEqWith s "bob is active on turn 2, the turn it was created on" (TurnRegisters.activePlayer (GameState.turn armed), TurnRegisters.turnNumber (GameState.turn armed)) (S.bob, 2)
    Spec.assertEqWith s "bob's cleanup leaves it" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtCleanup armed))) 1
    Spec.assertEqWith s "alice is active on turn 3" (TurnRegisters.activePlayer (GameState.turn alicesNext), TurnRegisters.turnNumber (GameState.turn alicesNext)) (S.alice, 3)
    Spec.assertEqWith s "and it ends at that turn's cleanup" (StoredEffects.continuousEffects (GameState.stored ended)) []
  Spec.it s "CR 611.2a another player's cleanup never ends it, whatever the turn number" $ do
    let gs0 = handoff S.threePlayerGame
        armed = effectWith (Expiry.Type.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just S.bob) 2)) gs0
        carolsTurn = handoff armed
    Spec.assertEqWith s "carol is active on turn 3, past bob's turn 2 it was armed on" (TurnRegisters.activePlayer (GameState.turn carolsTurn), TurnRegisters.turnNumber (GameState.turn carolsTurn)) (S.carol, 3)
    Spec.assertEqWith s "carol's cleanup is not bob's" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtCleanup carolsTurn))) 1
  Spec.it s "CR 611.2a the turn handoff leaves it alone: it ends at that turn's END" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        armed = effectWith (Expiry.Type.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just S.alice) 1)) gs0
        after = Expiry.dropAtTurnOf S.alice armed
    Spec.assertEqWith s "the sweep that ends an AtTurnOf effect keeps this one" (Foldable.length (StoredEffects.continuousEffects (GameState.stored after))) 1
  -- CR 800.4m, the exception to the case above: a departed player's turn never
  -- begins, so the cleanup that would end this never comes and the rule ends it
  -- at the point that turn would have begun instead.
  Spec.it s "CR 800.4m a departed controller's effect ends at the seat their turn would have begun at" $ do
    let gone = S.departs Departure.Type.Conceded S.bob S.threePlayerGame
        armed = effectWith (Expiry.Type.AtEndOfTurnOf (AfterTurn.MkAfterTurn (Just S.bob) 1)) gone
        after = handoff armed
    Spec.assertEqWith s "it survived bob's departure itself" (Foldable.length (StoredEffects.continuousEffects (GameState.stored armed))) 1
    Spec.assertEqWith s "carol takes the turn, not bob" (TurnRegisters.activePlayer (GameState.turn after)) S.carol
    Spec.assertEqWith s "bob's effect ended at bob's seat" (StoredEffects.continuousEffects (GameState.stored after)) []

-- CR 611.2a's WINDOW, the one arm that states a beginning as well as an end. It
-- ends exactly where DropAtEndOfTurnOf above ends -- same pair, same reading --
-- so every case here is about the half no sweep can answer: Parun.Engine.Expiry.begun,
-- which is False for the whole stretch between the arming and the turn the pair
-- names. A reader that asks only whether the row was swept sees it from the
-- moment it is stored, and data/scenarios/combat/'s CR 611.2a Wall of Dust
-- scenarios are where that is observable at the gameplay level.
windowSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
windowSpec s = Spec.describe s "DuringTurnOf" $ do
  Spec.it s "CR 611.2a the window is shut on the arming turn and on every turn before the one it names" $ do
    let gs0 = S.threePlayerGame
        window = Expiry.Type.DuringTurnOf (AfterTurn.MkAfterTurn (Just S.alice) 1)
        armed = effectWith window gs0
        bobsTurn = handoff (Expiry.dropAtCleanup armed)
        carolsTurn = handoff (Expiry.dropAtCleanup bobsTurn)
        alicesNext = handoff (Expiry.dropAtCleanup carolsTurn)
    Spec.assertEqWith s "alice is active on turn 1, the turn it was armed on" (TurnRegisters.activePlayer (GameState.turn armed), TurnRegisters.turnNumber (GameState.turn armed)) (S.alice, 1)
    Spec.assertBool s (not (Expiry.begun armed window)) "alice's own turn 1 is not the turn it names"
    Spec.assertEqWith s "bob is active on turn 2" (TurnRegisters.activePlayer (GameState.turn bobsTurn), TurnRegisters.turnNumber (GameState.turn bobsTurn)) (S.bob, 2)
    Spec.assertBool s (not (Expiry.begun bobsTurn window)) "nor is bob's"
    Spec.assertEqWith s "carol is active on turn 3" (TurnRegisters.activePlayer (GameState.turn carolsTurn), TurnRegisters.turnNumber (GameState.turn carolsTurn)) (S.carol, 3)
    Spec.assertBool s (not (Expiry.begun carolsTurn window)) "nor carol's"
    Spec.assertEqWith s "alice is active again on turn 4" (TurnRegisters.activePlayer (GameState.turn alicesNext), TurnRegisters.turnNumber (GameState.turn alicesNext)) (S.alice, 4)
    Spec.assertBool s (Expiry.begun alicesNext window) "and the window is open on alice's next turn"
    -- Which is the point of the arm: the row was there for all four turns and
    -- only the last one may read it.
    Spec.assertEqWith s "the row survived every cleanup in between" (Foldable.length (StoredEffects.continuousEffects (GameState.stored alicesNext))) 1
  Spec.it s "CR 514.2 the window closes at the cleanup of the turn it named" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        window = Expiry.Type.DuringTurnOf (AfterTurn.MkAfterTurn (Just S.alice) 1)
        armed = effectWith window gs0
        alicesNext = handoff (handoff (Expiry.dropAtCleanup armed))
        ended = Expiry.dropAtCleanup alicesNext
    Spec.assertEqWith s "alice is active again on turn 3" (TurnRegisters.activePlayer (GameState.turn alicesNext), TurnRegisters.turnNumber (GameState.turn alicesNext)) (S.alice, 3)
    Spec.assertBool s (Expiry.begun alicesNext window) "the window is open while that turn runs"
    Spec.assertEqWith s "and the row is gone once its cleanup has run" (StoredEffects.continuousEffects (GameState.stored ended)) []
  -- Where the turn handoff leaves an AtEndOfTurnOf row alone, it ends this one
  -- for the same reason it ends that one at a departed seat: a turn that never
  -- begins is a window that never opens.
  Spec.it s "CR 800.4m a departed seat's window ends at the point their turn would have begun" $ do
    let gone = S.departs Departure.Type.Conceded S.bob S.threePlayerGame
        window = Expiry.Type.DuringTurnOf (AfterTurn.MkAfterTurn (Just S.bob) 1)
        armed = effectWith window gone
        after = handoff armed
    Spec.assertEqWith s "it survived bob's departure itself" (Foldable.length (StoredEffects.continuousEffects (GameState.stored armed))) 1
    Spec.assertEqWith s "carol takes the turn, not bob" (TurnRegisters.activePlayer (GameState.turn after)) S.carol
    Spec.assertEqWith s "and bob's window ended at bob's seat" (StoredEffects.continuousEffects (GameState.stored after)) []
  Spec.it s "CR 611.2a a seat still in the game keeps their window as their turn begins" $ do
    let window = Expiry.Type.DuringTurnOf (AfterTurn.MkAfterTurn (Just S.bob) 1)
        armed = effectWith window S.threePlayerGame
        bobsTurn = handoff armed
    Spec.assertEqWith s "bob is active" (TurnRegisters.activePlayer (GameState.turn bobsTurn)) S.bob
    Spec.assertEqWith s "and the sweep that ends an AtTurnOf row keeps this one" (Foldable.length (StoredEffects.continuousEffects (GameState.stored bobsTurn))) 1
    Spec.assertBool s (Expiry.begun bobsTurn window) "with its window now open"

cleanupSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
cleanupSpec s registry = Spec.describe s "DropAtCleanup" $ do
  Spec.it s "CR 514.2 cleanup drops an AtCleanup continuous effect and keeps a Never one" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        gs1 = effectWith Expiry.Type.Never (effectWith Expiry.Type.AtCleanup gs0)
        after = Expiry.dropAtCleanup gs1
    Spec.assertEqWith s "two stored before" (Foldable.length (StoredEffects.continuousEffects (GameState.stored gs1))) 2
    Spec.assertEqWith s "one survives" (fmap ContinuousEffect.expiry (StoredEffects.continuousEffects (GameState.stored after))) [Expiry.Type.Never]
  Spec.it s "CR 514.2 the same sweep drops an AtCleanup floating replacement" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let gs0 = Setup.emptyGame S.bothPlayers
        (oid, gs1) = S.addPermanent piker S.alice gs0
        shielded = S.addRegenShield oid gs1
        after = Expiry.dropAtCleanup shielded
    Spec.assertEqWith s "one shield before" (Foldable.length (StoredEffects.replacements (GameState.stored shielded))) 1
    Spec.assertEqWith s "none after" (fmap ActiveReplacement.expiry (StoredEffects.replacements (GameState.stored after))) []

-- A stored continuous effect whose expiry is a live condition over `src`,
-- affecting `target`. The Master Thief shape, hand-built so the sweep can be
-- tested before the card exists.
whileEffect :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
whileEffect src target you gs =
  let (ts, gs1) = Game.freshTimestamp gs
      eff =
        ContinuousEffect.MkContinuousEffect
          { ContinuousEffect.source = src,
            ContinuousEffect.timestamp = ts,
            ContinuousEffect.expiry = Expiry.Type.While (While.MkWhile you S.youControlSource Nothing WhileLimit.Unlimited),
            ContinuousEffect.modification = Modification.SetController you,
            ContinuousEffect.textBoxes = Nothing,
            ContinuousEffect.affected = Affected.TheseObjects (Set.singleton target)
          }
   in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored gs1)}}

-- Event.stateHolds's retired (you, source, cond, gs) shape, over the FULL
-- projection (outside the layer fold, per Parun.Engine.Condition's spec) and the one
-- Condition S.youControlSource replaces StateCondition.YouControlSource with.
holdsYouControlSource :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
holdsYouControlSource you source gs =
  Condition.holds (Projection.fullView gs) (Filter.contextFor Teams.none (Just you) (Just source)) gs source S.youControlSource

-- The Master Thief shape (piker source, War Mammoth target), built from the
-- two loaded printings each test case supplies.
board :: Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
board piker warMammoth =
  let gs0 = Setup.emptyGame S.bothPlayers
      (srcId, gs1) = S.addPermanent piker S.alice gs0
      (targetId, gs2) = S.addPermanent warMammoth S.bob gs1
   in (srcId, targetId, whileEffect srcId targetId S.alice gs2)

conditionalSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
conditionalSpec s registry = Spec.describe s "Conditional" $ do
  Spec.it s "CR 611.2b YouControlSource holds while the source is controlled" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    warMammoth <- S.printingOf s registry "War Mammoth"
    let (srcId, _, gs) = board piker warMammoth
    Spec.assertBool s (holdsYouControlSource S.alice srcId gs) "holds"
  Spec.it s "CR 613.1b it stops holding when another player gains control of the source" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    warMammoth <- S.printingOf s registry "War Mammoth"
    let (srcId, _, gs) = board piker warMammoth
        stolen = S.giveControl srcId S.bob gs
    Spec.assertBool s (not (holdsYouControlSource S.alice srcId stolen)) "no longer holds"
  Spec.it s "CR 400.7 it stops holding when the source leaves the battlefield" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    warMammoth <- S.printingOf s registry "War Mammoth"
    let (srcId, _, gs) = board piker warMammoth
        gone = S.runPure S.identityAnswer gs (Event.destroy Settle.none Regenerability.Regenerable [srcId])
    Spec.assertBool s (not (holdsYouControlSource S.alice srcId gone)) "no longer holds"
  Spec.it s "CR 611.2b arm returns Nothing when the condition is already false" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    warMammoth <- S.printingOf s registry "War Mammoth"
    let (srcId, _, gs) = board piker warMammoth
        gone = S.runPure S.identityAnswer gs (Event.destroy Settle.none Regenerability.Regenerable [srcId])
    Spec.assertEqWith
      s
      "never starts"
      (Expiry.arm Nothing Map.empty S.alice srcId (Duration.ForAsLongAs S.youControlSource WhileLimit.Unlimited) gone)
      Nothing
  Spec.it s "CR 611.2b arm returns a While when the condition holds now" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    warMammoth <- S.printingOf s registry "War Mammoth"
    let (srcId, _, gs) = board piker warMammoth
    Spec.assertEqWith
      s
      "starts"
      (Expiry.arm Nothing Map.empty S.alice srcId (Duration.ForAsLongAs S.youControlSource WhileLimit.Unlimited) gs)
      (Just (Expiry.Type.While (While.MkWhile S.alice S.youControlSource Nothing WhileLimit.Unlimited)))
  Spec.it s "CR 611.2b the sweep DELETES the effect once the condition fails" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    warMammoth <- S.printingOf s registry "War Mammoth"
    let (srcId, targetId, gs) = board piker warMammoth
        gone = S.runPure S.identityAnswer gs (Event.destroy Settle.none Regenerability.Regenerable [srcId])
        (changed, swept) = Engine.runGamePure S.identityAnswer gone (Expiry.sweepConditional Nothing)
    Spec.assertEqWith s "alice held it while the source stood" (Projection.controllerOf targetId gs) (Just S.alice)
    Spec.assertBool s changed "the sweep reports a change"
    Spec.assertEqWith s "the effect is gone, not masked" (StoredEffects.continuousEffects (GameState.stored swept)) []
    Spec.assertEqWith s "control reverted" (Projection.controllerOf targetId swept) (Just S.bob)
  Spec.it s "CR 611.2b a sweep that changes nothing reports False" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    warMammoth <- S.printingOf s registry "War Mammoth"
    let (_, _, gs) = board piker warMammoth
        (changed, _) = Engine.runGamePure S.identityAnswer gs (Expiry.sweepConditional Nothing)
    Spec.assertBool s (not changed) "no change"
  -- A pair of boards differing only in whether the copy row's source still
  -- exists. Parun.Engine.Interchangeable reads every stored row's timestamp, so
  -- a row that can never end again must not outlive its source (CR 400.7).
  Spec.it s "CR 611.2a a copy lasting until its source turns face down is dropped once that source is gone" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    warMammoth <- S.printingOf s registry "War Mammoth"
    let (srcId, targetId, gs) = board piker warMammoth
        (ts, gs1) = Game.freshTimestamp gs
        stored = gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.copyEffects = [ActiveCopy.MkActiveCopy srcId ts (Expiry.Type.OnEvent (EventExpiry.MkEventExpiry S.alice DurationEvent.SourceTurnedFaceDown)) (CopyCoverage.These (Set.singleton srcId)) (Projection.project targetId gs) Nothing Nothing]}}
        gone = S.runPure S.identityAnswer stored (Event.destroy Settle.none Regenerability.Regenerable [srcId])
        (keptChanged, kept) = Engine.runGamePure S.identityAnswer stored (Expiry.sweepConditional Nothing)
        (goneChanged, swept) = Engine.runGamePure S.identityAnswer gone (Expiry.sweepConditional Nothing)
    Spec.assertEqWith s "the source gone, the row is dropped" (Foldable.length (StoredEffects.copyEffects (GameState.stored swept))) 0
    Spec.assertBool s goneChanged "and the sweep reports it"
    Spec.assertEqWith s "the source standing, the row stays" (Foldable.length (StoredEffects.copyEffects (GameState.stored kept))) 1
    Spec.assertBool s (not keptChanged) "and the sweep reports nothing"
  Spec.it s "CR 704.3 settleForPriority runs the sweep" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    warMammoth <- S.printingOf s registry "War Mammoth"
    let (srcId, targetId, gs) = board piker warMammoth
        gone = S.runPure S.identityAnswer gs (Event.destroy Settle.none Regenerability.Regenerable [srcId])
        settled = S.runPure S.identityAnswer gone Engine.settleForPriority
    Spec.assertEqWith s "control reverted at the settle" (Projection.controllerOf targetId settled) (Just S.bob)

-- CR 726.2: the monarch's inherent end-step draw -- a triggered ability that
-- belongs to NO object. The falsifier: no permanents on the battlefield at all,
-- so the draw cannot hang on a bearer.
monarchSettle :: GameState.GameState -> GameState.GameState
monarchSettle gs = S.runPure S.identityAnswer gs Engine.settleForPriority

monarchResolveAll :: GameState.GameState -> GameState.GameState
monarchResolveAll gs = S.runPure S.identityAnswer gs Engine.priorityLoop

monarchSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
monarchSpec s registry = Spec.describe s "Monarch" $ do
  Spec.it s "CR 726.2 the monarch draws at the beginning of their own end step" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (_, gs0) = S.addLibraryCard piker S.alice (S.withMonarch S.alice (Setup.emptyGame S.bothPlayers))
        began = S.withEvents [GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Ending EndingStep.EndStep) S.alice)] gs0
        after = monarchResolveAll (monarchSettle began)
    Spec.assertEqWith s "alice drew (one card now in hand)" (Foldable.length (Game.zoneMembers Zone.Hand S.alice after)) 1

-- CR 500.5's whole moment, and the duration that fills its first clause.
--
-- Jade Statue ({4} Artifact, Arabian Nights): "{2}: This artifact becomes a 3/6
-- Golem artifact creature until end of combat. Activate only during combat."
-- The card is the producer for BOTH halves -- Duration.UntilEndOfCombat and
-- ActivationRestriction.DuringPhase's whole-phase window -- which is why the two
-- landed together.
untilEndOfCombatSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
untilEndOfCombatSpec s registry = Spec.describe s "UntilEndOfCombat" $ do
  -- CR 500.5a: "Effects that last 'until end of combat' expire at the end of the
  -- combat PHASE, not at the beginning of the end of combat step." So the
  -- printed duration arms to the PHASE window and never to the step, and the two
  -- are different values of the same type -- which is what makes the sweep's
  -- equality test able to tell them apart at all.
  Spec.it s "CR 500.5a an until-end-of-combat duration arms to the end of the combat PHASE" $
    Spec.assertEqWith
      s
      "armed"
      (Expiry.arm Nothing Map.empty S.alice S.noSource Duration.UntilEndOfCombat armGs)
      (Just (Expiry.Type.AtEndOf PhaseSelector.CombatPhase))
  -- The unit-level half of CR 500.5a, and the sharpest statement of it: the end
  -- of combat STEP ending does not reach the effect, and the combat PHASE ending
  -- does. A containment test in place of the equality would fail this, and so
  -- would arming to PhaseSelector.Step.
  Spec.it s "CR 500.5a the end of combat STEP ending does not expire it; the PHASE ending does" $ do
    let armed = effectWith (Expiry.Type.AtEndOf PhaseSelector.CombatPhase) (Setup.emptyGame S.bothPlayers)
        stepEnded = Expiry.dropAtEndOf (PhaseSelector.Step (Phase.Combat CombatStep.EndOfCombat)) armed
        phaseEnded = Expiry.dropAtEndOf PhaseSelector.CombatPhase armed
    Spec.assertEqWith s "the end of combat step's own end leaves it alone" (Foldable.length (StoredEffects.continuousEffects (GameState.stored stepEnded))) 1
    Spec.assertEqWith s "an earlier combat step's end leaves it alone too" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtEndOf (PhaseSelector.Step (Phase.Combat CombatStep.BeginningOfCombat)) armed))) 1
    Spec.assertEqWith s "and the combat phase's end takes it" (StoredEffects.continuousEffects (GameState.stored phaseEnded)) []
  -- The window is compared by equality, so a DIFFERENT phase's end is not this
  -- one's -- CR 500.1 fixes the set of phases and the beginning phase's end is
  -- not the combat phase's.
  Spec.it s "CR 500.1 dropAtEndOf is scoped to the window that ended" $ do
    let armed = effectWith (Expiry.Type.AtEndOf PhaseSelector.CombatPhase) (Setup.emptyGame S.bothPlayers)
    Spec.assertEqWith s "the ending phase's end is not the combat phase's" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtEndOf PhaseSelector.EndingPhase armed))) 1
  -- The other three sweeps own other rules, and none of them owns this one: CR
  -- 514.2's cleanup, CR 611.2a's turn handoff and CR 611.2b's condition check
  -- all leave an AtEndOf entry alone. The mirror of "dropAtTurnOf touches no
  -- other expiry" above.
  Spec.it s "CR 514.2 / 611.2a no other sweep touches an AtEndOf effect" $ do
    let armed = effectWith (Expiry.Type.AtEndOf PhaseSelector.CombatPhase) (Setup.emptyGame S.bothPlayers)
    Spec.assertEqWith s "cleanup keeps it" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtCleanup armed))) 1
    Spec.assertEqWith s "the turn handoff keeps it" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtTurnOf S.alice armed))) 1
    Spec.assertEqWith s "and so does the CR 611.2b sweep" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (S.runPure S.identityAnswer armed (Expiry.sweepConditional Nothing)))) 1
  -- CR 500.5's ORDER, which no other test can reach: "those effects expire. THEN
  -- any unspent mana left in a player's mana pool empties."
  --
  -- PlayerEffect.DontLoseUnspentMana (Upwelling's, CR 106.4) is read LIVE by
  -- Mana.emptiedManaPools, so an entry that expires as the combat phase ends keeps
  -- nothing, while the same entry swept AFTERWARDS would keep the pool for a
  -- phase it no longer covers. That is the whole of the ordering, made visible.
  --
  -- The stored effect is installed directly rather than printed by a card. The
  -- card that joins an end-of-combat duration to mana retention -- Avatar Roku,
  -- Firebender, CR 702.189a firebending's shape spelled out -- carries it on the
  -- UNIT (Parun.Types.ManaRetention), which Parun.ManaSpec's group of that name
  -- proves and which is a different carrier from the CR 613.11 player axis this
  -- case installs. Scryfall o:"unspent mana" o:"end of combat", 2026-08-23: no
  -- hit; a card printing Upwelling's template scoped to the combat phase would
  -- refute this. The Never-scoped control in the same test is what keeps this
  -- from passing for the wrong reason.
  Spec.it s "CR 500.5 an end-of-combat retention effect expires BEFORE the pool empties" $ do
    mountain <- S.printingOf s registry "Mountain"
    let staged expiry =
          let gs0 = Setup.emptyGame S.bothPlayers
              (mtn, gs1) = S.addPermanent mountain S.alice gs0
              floated = S.runPure S.identityAnswer gs1 (S.tapForMana mtn)
           in S.addPlayerEffect
                expiry
                (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer))
                (PlayerEffect.DontLoseUnspentMana ManaFilter.Any Nothing)
                S.alice
                floated
                  { GameState.turn =
                      (GameState.turn floated)
                        { TurnRegisters.activePlayer = S.alice,
                          TurnRegisters.phase = Phase.Combat CombatStep.EndOfCombat,
                          TurnRegisters.remaining = Seq.fromList [Phase.PostcombatMain, Phase.Ending EndingStep.EndStep, Phase.Ending EndingStep.Cleanup]
                        }
                  }
        expiring = staged (Expiry.Type.AtEndOf PhaseSelector.CombatPhase)
        permanent = staged Expiry.Type.Never
    Spec.assertEqWith s "alice floated one mana" (poolSize S.alice expiring) 1
    Spec.assertEqWith s "which the engine foretells losing only where the retention expires" (fmap (Foldable.length . Mana.emptying S.alice) [expiring, permanent]) [1, 0]
    Spec.assertEqWith
      s
      "the retention expired with the phase, so the pool emptied"
      (poolSize S.alice (S.runPure S.identityAnswer expiring Engine.runStep))
      0
    Spec.assertEqWith
      s
      "and a retention that does NOT expire keeps it across the same boundary"
      (poolSize S.alice (S.runPure S.identityAnswer permanent Engine.runStep))
      1

-- Casts THAT object whenever the engine offers it, and passes otherwise. Pinned
-- to one id rather than "the first legal cast": an answerer that searched for
-- something castable would repair the assertion by playing a land or a card from
-- hand instead, and the test would stay green with the permission broken.
castingFromExile :: ObjectId.ObjectId -> Prompt.Prompt r -> r
castingFromExile oid p = case p of
  Prompt.ChooseAction _ _ actions -> Maybe.fromMaybe A.Pass (Foldable.find (S.isCastOf oid) actions)
  _ -> S.identityAnswer p

-- Whole steps, through the real turn machinery, until that turn number begins or
-- the game ends. Bounded so a rules bug cannot hang the suite rather than fail.
runToTurn :: (forall r. Prompt.Prompt r -> r) -> Natural.Natural -> GameState.GameState -> GameState.GameState
runToTurn answer turn =
  let go budget gs =
        if budget <= 0 || TurnRegisters.turnNumber (GameState.turn gs) >= turn || Maybe.isJust (GameState.result gs)
          then gs
          else go (budget - 1) (S.runPure answer gs Engine.runStep)
   in go (128 :: Int)

-- CR 601.3's permission, as the player it names.
permissionOn :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
permissionOn oid gs = fmap ExilePlayPermission.player (Game.lookupObject oid gs >>= Maybe.listToMaybe . Object.playPermissions)

-- Brazen Cannonade {3}{R} Enchantment (data/cards/brazen-cannonade.json; name,
-- cost, type line and Oracle text checked against api.scryfall.com) -- "Raid --
-- At the beginning of each of your postcombat main phases, if you attacked this
-- turn, exile the top card of your library. Until end of combat on your next
-- turn, you may play that card." The pool's one duration of "until end of
-- combat" armed outside a combat phase.
cannonadeSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
cannonadeSpec s = Spec.describe s "BrazenCannonade" $ do
  Spec.it s "CR 611.2a the duration arms against the controller and the current turn" $
    Spec.assertEqWith
      s
      "armed"
      (Expiry.arm Nothing Map.empty S.alice S.noSource Duration.UntilEndOfCombatOnYourNextTurn armGs)
      (Just (Expiry.Type.AtEndOfCombatOn (AfterTurn.MkAfterTurn (Just S.alice) 1)))
  Spec.it s "CR 500.5a / 500.8 only a combat PHASE of a later turn of that player ends it" $ do
    let armed = effectWith (Expiry.Type.AtEndOfCombatOn (AfterTurn.MkAfterTurn (Just S.alice) 1)) (Setup.emptyGame S.bothPlayers)
        bobsTurn = handoff armed
        alicesNext = handoff bobsTurn
        combatEnds = Expiry.dropAtEndOf PhaseSelector.CombatPhase
        count = Foldable.length . (StoredEffects.continuousEffects . GameState.stored)
    Spec.assertEqWith s "a combat phase added to its own turn leaves it" (count (combatEnds armed)) 1
    Spec.assertEqWith s "bob's combat phase leaves it" (count (combatEnds bobsTurn)) 1
    Spec.assertEqWith s "the end of combat STEP of alice's next turn leaves it" (count (Expiry.dropAtEndOf (PhaseSelector.Step (Phase.Combat CombatStep.EndOfCombat)) alicesNext)) 1
    Spec.assertEqWith s "and that turn's combat phase takes it" (count (combatEnds alicesNext)) 0
  Spec.it s "CR 611.2a a next turn with no combat phase takes it at its cleanup" $ do
    let armed = effectWith (Expiry.Type.AtEndOfCombatOn (AfterTurn.MkAfterTurn (Just S.alice) 1)) (Setup.emptyGame S.bothPlayers)
        count = Foldable.length . (StoredEffects.continuousEffects . GameState.stored)
    Spec.assertEqWith s "its own turn's cleanup leaves it" (count (Expiry.dropAtCleanup armed)) 1
    Spec.assertEqWith s "bob's cleanup leaves it" (count (Expiry.dropAtCleanup (handoff armed))) 1
    Spec.assertEqWith s "alice's next cleanup takes it" (count (Expiry.dropAtCleanup (handoff (handoff armed)))) 0
  Spec.it s "CR 800.4m a departed player's duration ends where their turn would have begun" $ do
    let gone = S.departs Departure.Type.Conceded S.bob S.threePlayerGame
        armed = effectWith (Expiry.Type.AtEndOfCombatOn (AfterTurn.MkAfterTurn (Just S.bob) 1)) gone
    Spec.assertEqWith s "it ended at bob's seat" ((StoredEffects.continuousEffects . GameState.stored) (handoff armed)) []
  -- CR 800.4m names "that player's next turn": "the next end step" (Niko,
  -- Light of Hope) names every seat, so one departing ends it only with the rest.
  Spec.it s "CR 800.4m a step of several seats' turns outlives one of them departing" $ do
    let gone = S.departs Departure.Type.Conceded S.bob S.threePlayerGame
        endStep = Phase.Ending EndingStep.EndStep
        armed seats = effectWith (Expiry.Type.AtStepOf (StepOfSeats.MkStepOfSeats endStep (Set.fromList seats) Nothing)) gone
        remaining = Foldable.length . StoredEffects.continuousEffects . GameState.stored . handoff . armed
    Spec.assertEqWith s "bob's alone ends at his seat" (remaining [S.bob]) 0
    Spec.assertEqWith s "every seat's survives it" (remaining [S.alice, S.bob, S.carol]) 1

-- Suspend Aggression {1}{R}{W} Instant (Secrets of Strixhaven,
-- data/cards/suspend-aggression.json; name, cost, type line and Oracle text
-- checked against api.scryfall.com) -- "Exile target nonland permanent and the
-- top card of your library. For each of those cards, its owner may play it
-- until the end of their next turn."
--
-- The pool's producer of CR 611.2a's window counted against a seat a REFERENCE
-- names, which Soulfire Eruption (data/scenarios/expiry) is the exact contrast
-- for: that card's "until the end of YOUR next turn" is CR 109.5's controller
-- and can only ever be the caster's, where this one is the exiled card's owner
-- and so is bob's on the leg alice aims at him.
--
-- "Its owner" is written as PlayerRef.HolderOfBound Owner. Bob owns and controls
-- the permanent here; the scenario
-- suspend-aggression-lets-a-stolen-creatures-owner-play-it-until-the-end-of-their-next-turn
-- has the two come apart (CR 608.2h).
--
-- ALICE CASTS ON BOB'S TURN, which is what makes the two readings disagree at
-- gameplay level. The spell resolves on turn 2, so the window is bob's turn 4
-- under the printed reading and alice's turn 3 under a reading that took CR
-- 109.5's "you" -- and bob's own sorcery-speed cast of the exiled creature is
-- offered on turn 4 under the first and never under the second.
--
-- TWO EXILED CARDS with DIFFERENT owners, which is the whole of what the
-- reference buys: one Effect.ForEach over the slot the single exile bound
-- grants bob the permission on one card and alice on the other, the grant and
-- its Duration reading each card's owner through the loop's own slot.
suspendAggressionBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
suspendAggressionBoard s registry = do
  mountain <- S.printingOf s registry "Mountain"
  plains <- S.printingOf s registry "Plains"
  suspend <- S.printingOf s registry "Suspend Aggression"
  piker <- S.printingOf s registry "Goblin Piker"
  wraith <- S.printingOf s registry "Bog Wraith"
  let stockedWith printing pid gs = Foldable.foldl' (\g _ -> snd (S.addLibraryCard printing pid g)) gs [1 :: Int .. 9]
      -- {1}{R}{W} for alice, and {2}{R} for the Goblin Piker bob recasts out of
      -- exile on turn 4.
      g1 = S.landsFor plains S.alice 2 (S.landsFor mountain S.alice 2 (Setup.emptyGame S.bothPlayers))
      g2 = S.landsFor mountain S.bob 3 g1
      -- TWO nonland permanents for bob, so CR 601.2c's choice is a real one
      -- rather than a prompt elided for having exactly as many candidates as it
      -- needs. The Bog Wraith is never targeted and stays on the battlefield,
      -- which is what the creature counts below are stated against.
      (targetId, g3) = S.addPermanent piker S.bob g2
      (_, g4) = S.addPermanent wraith S.bob g3
      g5 = stockedWith mountain S.bob (stockedWith mountain S.alice g4)
      (withSpell, spell) = S.handOne suspend g5
      -- BOB'S TURN, so the window the reference names is a different turn from
      -- the one CR 109.5's "you" would have named.
      bobsTurn = runToTurn S.identityAnswer 2 withSpell
      cast = S.runPure (aimedAtObject targetId) bobsTurn (S.cast S.alice spell)
      resolved = S.runPure (aimedAtObject targetId) cast Engine.priorityLoop
  pure
    ( case Game.zoneMembers Zone.Exile S.bob resolved of
        [oid] -> oid
        oids -> error ("Parun.ExpirySpec: expected one card exiled from bob, got " <> show (Foldable.length oids)),
      case Game.zoneMembers Zone.Exile S.alice resolved of
        [oid] -> oid
        oids -> error ("Parun.ExpirySpec: expected one card exiled from alice, got " <> show (Foldable.length oids)),
      resolved
    )

suspendAggressionSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
suspendAggressionSpec s registry = Spec.describe s "SuspendAggression" $ do
  -- The proving case. Turn 3 is alice's and is played out with nothing cast, so
  -- the card bob plays is played on HIS next turn and not on the caster's.
  Spec.it s "CR 611.2a the window is counted against the seat the reference names, and that player plays the card on their next turn" $ do
    (pikerId, _, resolved) <- suspendAggressionBoard s registry
    let bobsNext = runToTurn S.identityAnswer 4 resolved
        played = runToTurn (castingFromExile pikerId) 5 bobsNext
    -- The behaviour first: a window armed against alice instead is already over
    -- by here, and bob is offered no cast at all.
    Spec.assertEqWith s "bob played the exiled card during his next turn, beside the Bog Wraith he kept" (S.creaturesInPlay S.bob played) 2
    Spec.assertEqWith s "so it is no longer in exile" (Game.zoneMembers Zone.Exile S.bob played) []
    -- Proxies, after the behaviour so neither can absorb a mutation ahead of it.
    Spec.assertEqWith s "turn 4 is bob's" (TurnRegisters.activePlayer (GameState.turn bobsNext), TurnRegisters.turnNumber (GameState.turn bobsNext)) (S.bob, 4)
    Spec.assertEqWith s "and the permission that survived into it is his" (permissionOn pikerId bobsNext) (Just S.bob)
  -- CR 514.2: the same window ends at the end of that turn, and no later turn of
  -- bob's reopens it. The same board and the same answerer as the case above,
  -- differing only in which turn the cast is attempted on.
  Spec.it s "CR 611.2a / 514.2 it ends as that player's next turn ends" $ do
    (pikerId, _, resolved) <- suspendAggressionBoard s registry
    let afterwards = runToTurn S.identityAnswer 5 resolved
        later = runToTurn (castingFromExile pikerId) 7 afterwards
    Spec.assertEqWith s "bob cannot play it on turn 6 either, and the card is untouched" (S.creaturesInPlay S.bob later, Game.zoneMembers Zone.Exile S.bob later) (1, [pikerId])
    Spec.assertEqWith s "turn 5 began, so bob's next turn is over" (TurnRegisters.activePlayer (GameState.turn afterwards), TurnRegisters.turnNumber (GameState.turn afterwards)) (S.alice, 5)
    Spec.assertEqWith s "the permission is gone" (permissionOn pikerId afterwards) Nothing
  -- ONE clause, TWO seats: the reference is read per loop member, so the
  -- iteration over the card alice exiled from her own library names her and
  -- the one over bob's permanent names him. A grant that took CR 109.5's "you"
  -- would name alice on both, and one read over the whole slot would name two
  -- seats and so grant nothing.
  Spec.it s "CR 108.4a each leg names the owner of its own exiled card" $ do
    (pikerId, mineId, resolved) <- suspendAggressionBoard s registry
    Spec.assertEqWith s "bob's permanent is bob's to play" (permissionOn pikerId resolved) (Just S.bob)
    Spec.assertEqWith s "and the card off alice's library is hers" (permissionOn mineId resolved) (Just S.alice)

-- Dovin, Hand of Control ({2}{W/U} Legendary Planeswalker -- Dovin, loyalty 5,
-- War of the Spark; name, cost, type line and Oracle text checked against
-- api.scryfall.com): "Artifact, instant, and sorcery spells your opponents cast
-- cost {1} more to cast." / "-1: Until your next turn, prevent all damage that
-- would be dealt to and dealt by target permanent an opponent controls."
--
-- The pool's producer of a turn-relative duration on a floating REPLACEMENT:
-- every other Effect.Replace in data/cards/ arms to AtCleanup or Never, so
-- CR 611.2a's sweep over StoredEffects.replacements was reached only by hand before
-- this card. The Hag above is the same duration on the other carrier, which is
-- the contrast that makes this group worth its own board.
--
-- The printed clause states BOTH directions, and parun's card writes one
-- Effect.PreventAllDamage per direction over the one target slot: the "dealt to"
-- half bakes the target into DamagePattern.whichRecipient, and the "dealt by"
-- half bakes it into whichSource and names no recipient at all. The last two
-- cases below are the two halves, and the by-direction one is what proves the
-- second row watches a source rather than a recipient.
dovinAbility :: Printing.Printing -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
dovinAbility p = take 1 (Face.activatedAbilities (S.combinedFace p))

-- Fill every target slot with the offered candidates that name `oid`, FILTERING
-- the pool's own set rather than building a recipient: Pool.Permanents tags its
-- members ToObject, and a hand-built ToCreature of the same permanent is a
-- different recipient that CR 608.2b would silently drop.
aimedAtObject :: ObjectId.ObjectId -> Prompt.Prompt r -> r
aimedAtObject oid p = case p of
  Prompt.ChooseTargets _ _ _ sets -> fmap (\(_, candidates) -> Set.filter (\r -> Recipient.objectOf r == Just oid) candidates) sets
  _ -> S.identityAnswer p

-- alice casts Dovin off three Plains and activates the -1 at bob's Goblin Piker.
-- Returns the shielded permanent, bob's War Mammoth, alice's own Piker, and the
-- board.
--
-- bob's War Mammoth earns its place twice: it is the SECOND candidate the CR
-- 601.2c choice picks between (CR 602.2b routes an ability's targets through
-- that rule), so the prompt is a real choice rather than one
-- elided for having exactly as many candidates as it needs, and it is the
-- unshielded recipient every batch below hits alongside the shielded one -- the
-- control leg, on the same board, differing from it in nothing but the shield.
--
-- Dovin is CAST rather than placed: CR 306.5b's replacement is what puts the
-- five loyalty counters on him, and the -1 cannot be paid without one.
dovinBoard :: (Stack.HasCallStack) => Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
dovinBoard plains piker warMammoth dovin =
  let (shielded, gs1) = S.addPermanent piker S.bob (S.landsInPlay plains 3)
      (control, gs2) = S.addPermanent warMammoth S.bob gs1
      (attacker, gs3) = S.addPermanent piker S.alice gs2
      (gs4, handId) = S.handOne dovin gs3
      cast :: GameState.GameState
      cast = S.runPure S.identityAnswer gs4 (do S.cast S.alice handId; Stack.resolveTop)
      -- CR 400.7 mints a new object as the spell moves, so the planeswalker is
      -- the id the battlefield gained rather than the one that was in hand.
      dovinId = case Set.toList (Set.difference (GameState.battlefield cast) (GameState.battlefield gs4)) of
        oid : _ -> oid
        [] -> S.noSource
      activated = case dovinAbility dovin of
        ability : _ -> S.runPure (aimedAtObject shielded) cast (do Activate.activateAbility S.alice dovinId ability; Stack.resolveTop)
        [] -> cast
   in (shielded, control, attacker, activated)

dovinSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
dovinSpec s registry = Spec.describe s "DovinHandOfControl" $ do
  let withBoard act = do
        plains <- S.printingOf s registry "Plains"
        piker <- S.printingOf s registry "Goblin Piker"
        warMammoth <- S.printingOf s registry "War Mammoth"
        dovin <- S.printingOf s registry "Dovin, Hand of Control"
        act (dovinBoard plains piker warMammoth dovin)
      hit src recipient n = DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      amounts gs = fmap DamageEvent.amount (S.damageEventsOf gs)
      settleDamage gs batch = S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none batch)
  -- TWO rows for the one printed clause: parun installs a shield per relation, so
  -- "dealt to" and "dealt by" are a row each over the same target, and both are
  -- armed to the one duration the clause states.
  Spec.it s "CR 611.2a / 615.3 the -1 installs a shield per direction, each armed to its controller's next turn"
    . withBoard
    $ \(_, _, _, gs) -> do
      Spec.assertEqWith s "one floating replacement per direction" (Foldable.length (StoredEffects.replacements (GameState.stored gs))) 2
      Spec.assertEqWith s "CR 611.2a / 109.5: both end at alice's next turn" (fmap ActiveReplacement.expiry (StoredEffects.replacements (GameState.stored gs))) [Expiry.Type.AtTurnOf S.alice, Expiry.Type.AtTurnOf S.alice]
  Spec.it s "CR 615.1 the shielded permanent takes none of the batch, and bob's other creature takes all of its own"
    . withBoard
    $ \(shielded, control, attacker, gs) -> do
      -- The two amounts DIFFER, so a board that had the two events backwards
      -- could not satisfy both readings.
      let after = settleDamage gs [hit attacker (Recipient.ToCreature shielded) 2, hit attacker (Recipient.ToCreature control) 3]
      Spec.assertEqWith s "nothing is marked on the shielded permanent" (S.damageOf shielded after) (Just 0)
      Spec.assertEqWith s "the unshielded creature takes its whole 3" (S.damageOf control after) (Just 3)
      Spec.assertEqWith s "and only its event happened at all" (amounts after) [3]
  Spec.it s "CR 514.2 / 611.2a neither cleanup nor the handoff into bob's turn reaches it"
    . withBoard
    $ \(shielded, _, attacker, gs) -> do
      let bobsTurn = S.runPure S.identityAnswer gs Engine.handoffTurn
          after = settleDamage bobsTurn [hit attacker (Recipient.ToCreature shielded) 2]
      -- The behaviour first and the stored row second: a sweep that wrongly ate
      -- the shield has to be reported as the damage it let through, not as a
      -- count of StoredEffects.replacements absorbing the mutation ahead of it.
      Spec.assertEqWith s "bob's turn began" (TurnRegisters.activePlayer (GameState.turn bobsTurn)) S.bob
      Spec.assertEqWith s "the same damage is still prevented" (S.damageOf shielded after) (Just 0)
      Spec.assertEqWith s "cleanup leaves both rows alone" (Foldable.length ((StoredEffects.replacements . GameState.stored) (Expiry.dropAtCleanup gs))) 2
      Spec.assertEqWith s "and so does the handoff" (Foldable.length (StoredEffects.replacements (GameState.stored bobsTurn))) 2
  Spec.it s "CR 611.2a it ends as alice's next turn begins, and the same damage then lands"
    . withBoard
    $ \(shielded, _, attacker, gs) -> do
      let nextSeat g = S.runPure S.identityAnswer g Engine.handoffTurn
          alicesNext = nextSeat (nextSeat gs)
          after = settleDamage alicesNext [hit attacker (Recipient.ToCreature shielded) 2]
      Spec.assertEqWith s "alice is active again" (TurnRegisters.activePlayer (GameState.turn alicesNext)) S.alice
      -- Ordered as the case above is, and for the same reason.
      Spec.assertEqWith s "the whole 2 is marked now" (S.damageOf shielded after) (Just 2)
      Spec.assertEqWith s "and the event happened" (amounts after) [2]
      Spec.assertEqWith s "the row is gone, not masked" (fmap ActiveReplacement.expiry (StoredEffects.replacements (GameState.stored alicesNext))) []
  -- The printed clause's OTHER direction, "and dealt by". One batch carries all
  -- three legs, so the shielded permanent's own damage and the control leg are
  -- read off one board: the shielded permanent's 3 and the unshielded attacker's
  -- 2 land on the same creature, which is what makes the two readings of the
  -- rule disagree about a single number.
  Spec.it s "CR 615.1 damage the shielded permanent DEALS is prevented too, to permanent and player alike"
    . withBoard
    $ \(shielded, control, attacker, gs) -> do
      let after = settleDamage gs [hit shielded (Recipient.ToCreature control) 3, hit attacker (Recipient.ToCreature control) 2, hit shielded (Recipient.ToPlayer S.alice) 4]
      Spec.assertEqWith s "only the unshielded attacker's 2 reaches bob's other creature" (S.damageOf control after) (Just 2)
      -- The shield names no recipient at all in this direction, so a PLAYER is
      -- covered by it as much as a permanent is.
      Spec.assertEqWith s "and alice takes none of the 4 aimed at her" (S.lifeOf S.alice after) (Just 20)
      Spec.assertEqWith s "so one event of the three happened" (amounts after) [2]

-- Old Fat Spider Can't See Me {2}{U} Enchantment -- Saga (The Hobbit; name,
-- cost, type line and Oracle text checked against api.scryfall.com): "I --
-- Target creature you control gains hexproof for as long as this Saga remains on
-- the battlefield." / "II -- Prevent all damage that would be dealt by up to one
-- target creature for as long as this Saga remains on the battlefield." / "III,
-- IV -- Draw a card."
--
-- The pool's producer of CR 611.2b's conditional duration on a floating
-- REPLACEMENT: every other Effect.PreventAllDamage in data/cards/ arms to end of
-- turn or to a turn boundary, so Expiry.While reached StoredEffects.replacements
-- only through a hand-built fixture before this card, and no card at all walked
-- Resolve.installDamageRow into Expiry.arm. Chapter I is the same duration off
-- the same source on the CONTINUOUS-EFFECT carrier, which is the contrast the
-- group's last case reads.
--
-- CR 715.4's sacrifice after the final chapter is what gives the condition an
-- ending inside one game, and the card supplies it itself: the shield goes up at
-- chapter II and the Saga is gone two chapters later, so both halves of CR
-- 611.2b -- the duration holding, and the duration over -- are read off one
-- board and one batch of damage.
--
-- "III, IV --" is CR 715.2c's shorthand for two abilities sharing one effect, so
-- parun's card writes the two entries that rule says it means.

-- One precombat main phase of alice's: CR 505.4 / 715.3c's turn-based action puts
-- the next lore counter on, and the priority loop resolves the chapter that
-- counter crossed.
advanceSaga :: (forall r. Prompt.Prompt r -> r) -> GameState.GameState -> GameState.GameState
advanceSaga answer gs =
  let atMain =
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      advanced = S.runPure answer atMain (Engine.runTurnBasedActions Phase.PrecombatMain)
   in S.runPure answer advanced Engine.priorityLoop

-- Whether a stored expiry is CR 611.2b's conditional one, without spelling out
-- the condition the card printed.
isWhile :: Expiry.Type.Expiry -> Bool
isWhile expiry = case expiry of
  Expiry.Type.While {} -> True
  _ -> False

-- alice's Saga at one lore counter, bob's two creatures, and a library to draw
-- chapters III and IV from (CR 104.3c). Returns the Saga, the creature chapter II
-- shields, bob's other creature, and the board one precombat main phase on --
-- that phase is what puts the second lore counter on and fires chapter II.
--
-- bob's War Mammoth earns its place twice, Dovin's board's reasons: it is the
-- SECOND candidate chapter II's target choice picks between (CR 603.3d puts a
-- triggered ability's targets through CR 601.2c), so the prompt is a real choice
-- rather than one elided for offering exactly what it needs, and it is the
-- unshielded dealer every batch below runs alongside the shielded one -- the
-- control leg, on the same board, differing in nothing but the shield.
--
-- The Saga is PLACED with its first lore counter rather than cast, so chapter I
-- never fires and the hexproof grant is not also standing; the last case casts it
-- instead, which is where chapter I is read.
spiderBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
spiderBoard island piker warMammoth spider =
  let (sagaId, gs1) = S.addPermanent spider S.alice (Setup.emptyGame S.bothPlayers)
      (shielded, gs2) = S.addPermanent piker S.bob gs1
      (control, gs3) = S.addPermanent warMammoth S.bob gs2
      stocked = stockLibrary island gs3
      withCounter = S.addCounter CounterKind.Lore 1 sagaId stocked
   in (sagaId, shielded, control, advanceSaga (aimedAtObject shielded) withCounter)

-- CR 104.3c: chapters III and IV each draw, and a decked alice would lose before
-- any assertion below ran.
stockLibrary :: Printing.Printing -> GameState.GameState -> GameState.GameState
stockLibrary printing gs = Foldable.foldl' (\g _ -> snd (S.addLibraryCard printing S.alice g)) gs [1 .. 4 :: Int]

oldFatSpiderSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
oldFatSpiderSpec s registry = Spec.describe s "OldFatSpiderCantSeeMe" $ do
  let withBoard act = do
        island <- S.printingOf s registry "Island"
        piker <- S.printingOf s registry "Goblin Piker"
        warMammoth <- S.printingOf s registry "War Mammoth"
        spider <- S.printingOf s registry "Old Fat Spider Can't See Me"
        act (spiderBoard island piker warMammoth spider)
      hit src recipient n = DamageEvent.MkDamageEvent src recipient n 0 False False False 0 Nothing Nothing mempty False mempty mempty mempty mempty Nothing mempty mempty mempty Nothing Nothing DamageKind.Noncombat False
      amounts gs = fmap DamageEvent.amount (S.damageEventsOf gs)
      settleDamage gs events = S.runPure S.identityAnswer gs (Damage.applyDamage Settle.none events)
      -- The two dealers hit the SAME player for DIFFERENT amounts, so a board
      -- that had the two events backwards could not satisfy both readings.
      batch shielded control = [hit shielded (Recipient.ToPlayer S.alice) 4, hit control (Recipient.ToPlayer S.alice) 3]
  Spec.it s "CR 615.1 / 611.2b damage the shielded creature would DEAL is prevented while the Saga stands"
    . withBoard
    $ \(sagaId, shielded, control, gs) -> do
      let after = settleDamage gs (batch shielded control)
      Spec.assertEqWith s "only the unshielded creature's 3 reaches alice" (S.lifeOf S.alice after) (Just 17)
      Spec.assertEqWith s "so one event of the two happened at all" (amounts after) [3]
      Spec.assertBool s (S.onBattlefield sagaId gs) "and the Saga is still telling its story"
  -- The OTHER half of CR 611.2b, and the one an expiring duration exists for: the
  -- same board, the same batch, after the condition has stopped holding.
  Spec.it s "CR 611.2b / 715.4 the Saga tells the rest of its story, is sacrificed, and the same damage then lands"
    . withBoard
    $ \(sagaId, shielded, control, gs) -> do
      let told = advanceSaga S.identityAnswer (advanceSaga S.identityAnswer gs)
          after = settleDamage told (batch shielded control)
      Spec.assertBool s (not (S.onBattlefield sagaId told)) "CR 704.5s has taken the Saga, its final chapter told"
      -- The behaviour first and the stored row second: a sweep that failed to eat
      -- the shield has to be reported as the damage it wrongly prevented, not as
      -- a count of StoredEffects.replacements absorbing the mutation ahead of it.
      Spec.assertEqWith s "the whole 7 lands now" (S.lifeOf S.alice after) (Just 13)
      Spec.assertEqWith s "and both events happened" (amounts after) [4, 3]
      Spec.assertEqWith s "the row is gone, not masked" (StoredEffects.replacements (GameState.stored told)) []
  Spec.it s "CR 611.2b / 514.2 the shield is armed to a condition, which the cleanup sweep does not reach"
    . withBoard
    $ \(_, _, _, gs) -> do
      Spec.assertEqWith s "one floating replacement" (Foldable.length (StoredEffects.replacements (GameState.stored gs))) 1
      Spec.assertBool s (Foldable.all (isWhile . ActiveReplacement.expiry) (StoredEffects.replacements (GameState.stored gs))) "armed to a While, not to a turn or a cleanup"
      Spec.assertEqWith s "CR 514.2's cleanup leaves it alone" (Foldable.length ((StoredEffects.replacements . GameState.stored) (Expiry.dropAtCleanup gs))) 1

poolSize :: PlayerId.PlayerId -> GameState.GameState -> Int
poolSize pid gs = case Game.poolOf pid gs of
  Mana.Type.MkMana units -> Foldable.length units

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Expiry" $ do
  armSpec s
  cleanupSpec s registry
  handoffSpec s
  conditionalSpec s registry
  untilEndOfCombatSpec s registry
  whenPaidSpec s
  perpetualSpec s
  monarchSpec s registry
  endOfNextTurnSpec s
  windowSpec s
  cannonadeSpec s
  suspendAggressionSpec s registry
  dovinSpec s registry
  oldFatSpiderSpec s registry

-- CR 116.2c's duration, which no sweep of this module ends: the unit-level half
-- of the Gliding Licid pair, Parun.AuraSpec's and data/scenarios/aura's. The
-- offer that DOES end it is Parun.Engine.EndEffect's, and it is proved there at
-- gameplay level.
--
-- The cost {U} is arbitrary here and is asserted to travel unchanged, since the
-- price is what the offer later quotes. What arming DOES decide is the seat: CR
-- 109.5's "you" for an activated ability is the player who activated it, so it is
-- baked once here rather than re-read off the source's controller.
whenPaidSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
whenPaidSpec s = Spec.describe s "WhenPaid" $ do
  Spec.it s "CR 611.2a / 116.2c a pay-to-end duration arms to WhenPaid, carrying the price and CR 109.5's seat" $ do
    Spec.assertEqWith
      s
      "armed"
      (Expiry.arm Nothing Map.empty S.alice S.noSource (Duration.UntilPaid (UntilPaid.MkUntilPaid (PlayerRef.Relative PlayerRelation.You) blueCost)) armGs)
      (Just (Expiry.Type.WhenPaid (blueOfferTo S.alice)))
    -- The seat comes from the CONTROLLER argument for "you": the same
    -- duration off the same source arms to a different offer for a different
    -- activator (CR 109.5).
    Spec.assertEqWith
      s
      "armed for the other seat"
      (Expiry.arm Nothing Map.empty S.bob S.noSource (Duration.UntilPaid (UntilPaid.MkUntilPaid (PlayerRef.Relative PlayerRelation.You) blueCost)) armGs)
      (Just (Expiry.Type.WhenPaid (blueOfferTo S.bob)))
  -- All four time sweeps, on one board. Never answers True in all four too, so
  -- this case does not distinguish the two arms -- what does is that a WhenPaid
  -- entry can be FOUND, which the case below asserts and Never could not satisfy.
  Spec.it s "CR 116.2c no sweep of the turn's structure ends it" $ do
    let armed = effectWith (Expiry.Type.WhenPaid (blueOfferTo S.alice)) (Setup.emptyGame S.bothPlayers)
        conditional = S.runPure S.identityAnswer armed (Expiry.sweepConditional Nothing)
    Spec.assertEqWith s "cleanup leaves it" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtCleanup armed))) 1
    Spec.assertEqWith s "a turn handoff leaves it" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtTurnOf S.alice armed))) 1
    Spec.assertEqWith s "the end of a phase leaves it" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtEndOf PhaseSelector.CombatPhase armed))) 1
    Spec.assertEqWith s "and the conditional sweep leaves it" (Foldable.length (StoredEffects.continuousEffects (GameState.stored conditional))) 1
  -- The IDENTITY the arm exists for, and the reason Expiry.Never is not it: the
  -- effect is findable by its source, so a payment knows what to end.
  Spec.it s "CR 116.2c the stored effect is findable by its source, with its price" $ do
    let armed = effectWith (Expiry.Type.WhenPaid (blueOfferTo S.alice)) (Setup.emptyGame S.bothPlayers)
        never = effectWith Expiry.Type.Never (Setup.emptyGame S.bothPlayers)
    Spec.assertEqWith s "the offer names the source, the price and the seat" (Expiry.paidExpiries armed) [(effectSource, blueOfferTo S.alice)]
    Spec.assertEqWith s "an indefinite effect from the same source offers nothing" (Expiry.paidExpiries never) []
    Spec.assertEqWith s "and paying ends it" ((StoredEffects.continuousEffects . GameState.stored) (Expiry.sweep (Expiry.PaidFor S.noSource) armed)) []
    Spec.assertEqWith s "and paying for another resolution does not" (Expiry.paidExpiries (Expiry.sweep (Expiry.PaidFor effectSource) armed)) [(effectSource, blueOfferTo S.alice)]

-- {U}, the price every Licid prints.
blueCost :: Cost.Type.Cost Keyword.Keyword
blueCost = Cost.Type.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Blue)])) []

-- That price, offered to one seat -- CR 109.5's "you" as Expiry.arm bakes it.
blueOfferTo :: PlayerId.PlayerId -> PaidExpiry.PaidExpiry
blueOfferTo pid = PaidExpiry.MkPaidExpiry pid blueCost S.noSource

-- Alchemy's "perpetually", which no rule of the CR names --
-- the printed sentence is the authority. What the rules DO settle is the default
-- it overrides: CR 400.7 makes the object that arrives from a zone change a new
-- object with no memory of the old one, so every other stored effect is left
-- naming an id nothing answers to. Expiry.Perpetual is the mark
-- Parun.Engine.Event.Carry.perpetuate looks for, and the reason it is not Expiry.Never
-- is IDENTITY rather than lifetime -- whenPaidSpec's reason above.
perpetualSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
perpetualSpec s = Spec.describe s "Perpetual" $ do
  Spec.it s "a perpetual duration arms to an expiry no sweep of the turn's structure ends" $ do
    let armed = effectWith (Expiry.Type.Perpetual EventGroup.first) (Setup.emptyGame S.bothPlayers)
        conditional = S.runPure S.identityAnswer armed (Expiry.sweepConditional Nothing)
    Spec.assertEqWith s "armed" (Expiry.arm Nothing Map.empty S.alice S.noSource Duration.Perpetual armGs) (Just (Expiry.Type.Perpetual EventGroup.first))
    Spec.assertEqWith s "cleanup leaves it" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtCleanup armed))) 1
    Spec.assertEqWith s "a turn handoff leaves it" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtTurnOf S.alice armed))) 1
    Spec.assertEqWith s "the end of a phase leaves it" (Foldable.length ((StoredEffects.continuousEffects . GameState.stored) (Expiry.dropAtEndOf PhaseSelector.CombatPhase armed))) 1
    Spec.assertEqWith s "and the conditional sweep leaves it" (Foldable.length (StoredEffects.continuousEffects (GameState.stored conditional))) 1
  -- The IDENTITY the arm exists for, and the reason Expiry.Never is not it: a
  -- zone change has to be able to tell the two apart.
  Spec.it s "CR 400.7 only a perpetual duration follows its objects across a zone change" $ do
    Spec.assertBool s (Expiry.follows (Expiry.Type.Perpetual EventGroup.first)) "a perpetual effect follows its objects"
    Spec.assertBool s (not (Expiry.follows Expiry.Type.Never)) "a rest-of-the-game one does not"
    Spec.assertBool s (not (Foldable.any Expiry.follows [Expiry.Type.AtCleanup, Expiry.Type.AtTurnOf S.alice, Expiry.Type.AtEndOf PhaseSelector.CombatPhase, Expiry.Type.WhenPaid (blueOfferTo S.alice)])) "and neither does any duration the turn's structure ends"
