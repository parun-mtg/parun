{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: CR 807's Grand Melee variant -- Parun.Engine.Setup.randomSeating,
-- Parun.Engine.GrandMelee, and its hooks in Parun.Engine.Engine and
-- Parun.Engine.Departure.
--
-- Seats are PlayerIds 0 to n-1 in turn order, seat 0 starting. Every seat has a
-- library of Forests, so turns can be played whole through Engine.runStep.
module Parun.GrandMeleeSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.GrandMelee as GrandMelee
import qualified Parun.Engine.Phasing as Phasing
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.EndTurnSignal as EndTurnSignal
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.History as History
import qualified Parun.Types.LoopTrail as LoopTrail
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.TurnMarker as TurnMarker
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnResume as TurnResume

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  let seat = PlayerId.MkPlayerId
      seats :: [Natural.Natural] -> [PlayerId.PlayerId]
      seats = fmap seat
      seated n = Setup.emptyGame (seat 0 :| fmap seat [1 .. n - 1])
      holders gs = fmap (PlayerId.unwrap . TurnMarker.holder) (GameState.turnMarkers gs)
      onMain gs =
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.priority = Just (seat 0)
                }
          }
   in Spec.describe s "GrandMelee" $ do
        -- CR 807.4a's example, and CR 807.4b's hand-out every fourth seat from the
        -- starting player.
        Spec.it s "CR 807.4a sixteen players have four markers and fifteen three" $ do
          Spec.assertEqWith s "CR 807.4a sixteen players" (holders (GrandMelee.setUp (seated 16))) [0, 4, 8, 12]
          Spec.assertEqWith s "CR 807.4a fifteen players" (holders (GrandMelee.setUp (seated 15))) [0, 4, 8]

        -- CR 807.4a gives three players no full four; the game keeps one marker
        -- (docs/decisions/whether-a-grand-melee-game-keeps-a-turn-marker.md),
        -- and seat 3 conceding from four players still leaves turns to take.
        Spec.it s "CR 807.4a fewer than four players keep one marker" $ do
          forest <- S.printingOf s registry "Forest"
          Spec.assertEqWith s "CR 807.4a three players" (holders (GrandMelee.setUp (seated 3))) [0]
          let conceded = S.departs Departure.Type.Conceded (seat 3) (melee forest 4)
          Spec.assertEqWith s "CR 807.4c the turns go on" (fmap fst (turnsAfter 3 conceded)) (seats [1, 2, 0])

        -- CR 807.3: five seats, each after seat 0 drawn at random as its last
        -- candidate, sit 0, 4, 3, 2, 1; the one marker then passes left (CR 807.4c)
        -- to seat 4.
        Spec.it s "CR 807.3 the players are seated at random" $ do
          forest <- S.printingOf s registry "Forest"
          let (started, drawnFrom) = S.newGameDrawingLast forest (GrandMelee.setUp (seated 5))
          Spec.assertEqWith s "CR 807.4c the marker passes to seat 4" (turnsAfter 1 started) [(seat 4, False)]
          Spec.assertEqWith s "CR 807.3 each seat drawn from the players not yet seated" drawnFrom (fmap seats [[1, 2, 3, 4], [1, 2, 3], [1, 2]])
          Spec.assertEqWith s "CR 807.3 the seating drawn" (GameState.seating started) (seats [0, 4, 3, 2, 1])

        -- CR 807.4b-d: seats 0 and 4 begin at once. Seat 0's marker passes to
        -- seat 1, which waits (seat 4 holds a marker within three seats) until
        -- seat 4's passes to seat 5, and the two begin together, in number
        -- order
        -- (docs/decisions/in-what-order-grand-melees-running-turns-are-asked.md).
        -- Each seat takes one turn in eight, seat 0's marker reaching seat 4 as
        -- seat 4's reaches seat 0.
        Spec.it s "CR 807.4d eight players take turns 0, 4, 1, 5, ..." $ do
          forest <- S.printingOf s registry "Forest"
          Spec.assertEqWith s "CR 807.4d the order" (fmap fst (turnsAfter 9 (melee forest 8))) (seats [4, 1, 5, 2, 6, 3, 7, 4, 0])
          Spec.assertEqWith s "CR 807.4b each turn its own number" (fmap ((TurnRegisters.turnNumber . GameState.turn) . snd) (turnStates 9 (melee forest 8))) [2 .. 10]

        -- CR 103.1 / 807.4b: seat 4's opening turn starts alongside seat 0's, but
        -- only the starting player's is the game's first (glossary, "Starting
        -- Player").
        Spec.it s "CR 103.1 only the starting player's opening turn is the game's first" $ do
          forest <- S.printingOf s registry "Forest"
          Spec.assertEqWith s "CR 103.1 seat 0's turn is the first" (Turn.isFirstTurnOfGame (melee forest 8)) True
          Spec.assertEqWith s "CR 807.4b seat 4's opening turn is not" (fmap (Turn.isFirstTurnOfGame . snd) (turnStates 1 (melee forest 8))) [False]

        -- CR 103.1 / 807.4b: what Impatient Iguana does, once the markers were
        -- handed out from seat 0.
        Spec.it s "CR 807.4b a new starting player is handed the first marker" $ do
          let changed = snd (Engine.runGamePure S.identityAnswer (GrandMelee.setUp (seated 9)) (Setup.changeStartingPlayer (seat 2)))
          Spec.assertEqWith s "CR 807.4b every fourth seat from seat 2" (holders changed) [2, 6]

        -- CR 807.4d over a departed seat: seat 2 concedes during seat 0's turn, so
        -- seat 1, given seat 0's marker, has seats 3, 4 and 5 as its three to the
        -- left and waits while seat 4's marker is at seat 5.
        Spec.it s "CR 807.4d a marker waits while another is within three seats on its left" $ do
          forest <- S.printingOf s registry "Forest"
          let conceded = S.departs Departure.Type.Conceded (seat 2) (melee forest 9)
          Spec.assertEqWith s "CR 807.4d seat 1 waits for seat 5" (fmap fst (turnsAfter 5 conceded)) (seats [4, 5, 1, 6, 3])
          Spec.assertEqWith s "CR 807.4b each turn its own number" (fmap ((TurnRegisters.turnNumber . GameState.turn) . snd) (turnStates 5 conceded)) [2 .. 6]

        -- CR 807.4c / 807.4e / 807.4h: seat 4 concedes before its turn begins, at
        -- seven players, so its marker goes to seat 5 at once and seat 0's, the
        -- nearest to seat 4's right, is designated for removal (CR 807.4g) and
        -- removed when seat 0's turn ends.
        Spec.it s "CR 807.4c a departing player's marker passes left at once" $ do
          forest <- S.printingOf s registry "Forest"
          let conceded = S.departs Departure.Type.Conceded (seat 4) (melee forest 8)
          Spec.assertEqWith
            s
            "CR 807.4c / 807.4e the markers"
            (fmap (\m -> (TurnMarker.holder m, TurnMarker.removals m)) (GameState.turnMarkers conceded))
            [(seat 0, 1), (seat 5, 0)]
          Spec.assertEqWith s "CR 807.4g seat 0's marker is removed" (fmap fst (turnsAfter 5 conceded)) (seats [5, 6, 7, 0, 1])
          -- CR 807.4h: seats 3 and 5 are not in each other's range until the next
          -- turn begins.
          Spec.assertEqWith s "CR 807.4h this turn" (Game.inRangeOf (seat 3) (seat 5) conceded) False
          Spec.assertEqWith s "CR 807.4h the next turn" (fmap (Game.inRangeOf (seat 3) (seat 5)) (Maybe.listToMaybe (fmap snd (turnStates 1 conceded)))) (Just True)

        -- CR 702.26n / 807.4c-d: of thirteen seats, seat 0 takes seat 1's Grizzly
        -- Bears with Ray of Command, phases them out with Reality Ripple, and
        -- concedes. Its marker passes to seat 1, which waits while seat 4 holds
        -- another (CR 807.4d); meanwhile seat 8's passes to seat 9, whose untap
        -- step runs. The Bears phase in at seat 1's untap step, after the turn
        -- seat 0's would have begun
        -- (docs/decisions/when-a-departed-grand-melee-players-turn-would-have-begun.md).
        Spec.it s "CR 702.26n a departed player's next turn would have begun as the marker's next turn begins" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          bears <- S.printingOf s registry "Grizzly Bears"
          command <- S.printingOf s registry "Ray of Command"
          ripple <- S.printingOf s registry "Reality Ripple"
          let (victim, withBears) = S.addPermanent bears (seat 1) (S.landsFor island (seat 0) 6 (melee forest 13))
              (commandId, withCommand) = S.addHandCard command (seat 0) withBears
              (rippleId, staged) = S.addHandCard ripple (seat 0) withCommand
              aimed :: Prompt.Prompt r -> r
              aimed p = case p of
                Prompt.ChooseTargets _ _ _ sets -> S.preferring ((== Just victim) . Recipient.objectOf) sets
                _ -> S.identityAnswer p
              castAt spell gs = S.runPure aimed gs (S.cast (seat 0) spell >> Monad.void Stack.resolveTop)
              gone = castAt rippleId (castAt commandId (untilPhase Phase.PrecombatMain staged))
              conceded = S.departs Departure.Type.Conceded (seat 0) gone
              drive n done =
                let go budget gs
                      | budget <= (0 :: Int) || done gs = gs
                      | otherwise = go (budget - 1) (S.runPure S.identityAnswer (Engine.workOn n gs) (Engine.runUnit False))
                 in go 400
              markerAt pid underWay gs = Foldable.any (\m -> TurnMarker.holder m == pid && TurnMarker.underWay m == underWay) (GameState.turnMarkers gs)
              upkeepOf pid gs = Foldable.any (\r -> TurnRegisters.activePlayer r == pid && TurnRegisters.phase r == Phase.Beginning BeginningStep.Upkeep) (Turn.runningRegisters gs)
              waiting = drive 1 (markerAt (seat 1) False) conceded
              nineUpkeep = drive 3 (upkeepOf (seat 9)) waiting
              oneBegun = fmap snd (filter ((== seat 1) . fst . fst) (turnStates 2 nineUpkeep))
              oneUpkeep = fmap (drive 1 (upkeepOf (seat 1))) oneBegun
          Spec.assertEqWith s "it phased out under seat 0" (Phasing.phasedOutStatus victim gone) (Just (PhasedOut.Directly (seat 0)))
          Spec.assertEqWith s "seat 1 owns it, so it stays when seat 0 concedes" (Phasing.isPhasedOut victim conceded) True
          Spec.assertEqWith s "CR 807.4d seat 1 waits with seat 0's marker while seat 4 holds one" (markerAt (seat 1) False waiting, markerAt (seat 4) True waiting) (True, True)
          Spec.assertEqWith s "seat 9 has untapped while seat 1 waits" (upkeepOf (seat 9) nineUpkeep, markerAt (seat 1) False nineUpkeep) (True, True)
          Spec.assertEqWith s "CR 702.26n the Bears stay phased out through seat 9's untap step" (Set.member victim (GameState.battlefield nineUpkeep)) False
          Spec.assertEqWith s "CR 702.26n the Bears phase in at seat 1's untap step" (fmap (Set.member victim . GameState.battlefield) oneUpkeep) [True]

        -- CR 807.4j's example: seat 0 casts Capture of Jingzhou ("Take an extra
        -- turn after this one."), then seat 1 concedes, which costs a marker, and
        -- seat 0's is designated (CR 807.4e). Seat 0's marker is removed as the turn
        -- ends, and the extra turn waits until just before seat 0's next turn,
        -- under seat 4's marker, whose turn is already under way (CR 807.4b).
        Spec.it s "CR 807.4j the extra turn waits for the player's next turn" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          capture <- S.printingOf s registry "Capture of Jingzhou"
          let (spellId, staged) = S.addHandCard capture (seat 0) (S.landsFor island (seat 0) 5 (melee forest 8))
              main = untilPhase Phase.PrecombatMain staged
              resolved = snd (Engine.runGamePure S.identityAnswer (S.runPure S.identityAnswer main (S.cast (seat 0) spellId)) Engine.priorityLoop)
              conceded = S.departs Departure.Type.Conceded (seat 1) resolved
          Spec.assertEqWith s "the extra turn is pending" (Foldable.length (GameState.extraTurns conceded)) 1
          Spec.assertEqWith
            s
            "CR 807.4j the extra turn comes just before seat 0's next turn"
            (turnsAfter 7 conceded)
            [(seat 5, False), (seat 6, False), (seat 7, False), (seat 0, True), (seat 0, False), (seat 2, False), (seat 3, False)]

        -- CR 500.11 / 614.10a: seat 0 casts Meditate ("You skip your next
        -- turn."), so when seat 4's marker reaches seat 0 the turn is skipped
        -- and the marker passes on to seat 1 as at the end of a turn
        -- (docs/decisions/where-a-skipped-grand-melee-turn-leaves-its-marker.md).
        -- Seat 1 then waits while seat 4, holding the other marker, takes its
        -- turn.
        Spec.it s "CR 500.11 a skipped turn passes its marker on" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          meditate <- S.printingOf s registry "Meditate"
          let (spellId, staged) = S.addHandCard meditate (seat 0) (S.landsFor island (seat 0) 3 (melee forest 8))
              main = untilPhase Phase.PrecombatMain staged
              resolved = snd (Engine.runGamePure S.identityAnswer (S.runPure S.identityAnswer main (S.cast (seat 0) spellId)) Engine.priorityLoop)
          Spec.assertEqWith s "CR 500.11 seat 0's turn is passed over" (fmap fst (turnsAfter 10 resolved)) (seats [1, 5, 2, 6, 3, 7, 4, 5, 1, 6])

        -- CR 807.4i / 614.10a: seat 0 casts Capture of Jingzhou, then Meditate, so
        -- seat 0 keeps its marker for the extra turn, seat 4's being four seats
        -- away, and that extra turn is the next turn Meditate skips (Magosi, the
        -- Waterveil's ruling). The kept marker then passes on to seat 1, which
        -- waits for seat 4's to move on.
        Spec.it s "CR 807.4i a kept marker's skipped extra turn passes it on" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          capture <- S.printingOf s registry "Capture of Jingzhou"
          meditate <- S.printingOf s registry "Meditate"
          let staged = captureAndMeditate forest island capture meditate 8 0
          Spec.assertEqWith s "the extra turn is pending" (Foldable.length (GameState.extraTurns staged)) 1
          Spec.assertEqWith s "CR 807.4i seat 0's extra turn is passed over" (turnsAfter 5 staged) (fmap (\n -> (seat n, False)) [1, 5, 2, 6, 3])

        -- CR 807.4i / 614.10: the same extra turn under seat 1's Stranglehold, which
        -- skips an opponent's extra turn as it would begin, so the kept marker passes
        -- on as it does for Meditate's skip above.
        Spec.it s "CR 807.4i Stranglehold skips a kept marker's extra turn" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          capture <- S.printingOf s registry "Capture of Jingzhou"
          stranglehold <- S.printingOf s registry "Stranglehold"
          let (_, held) = S.addPermanent stranglehold (seat 1) (melee forest 8)
              (captureId, withCapture) = S.addHandCard capture (seat 0) (S.landsFor island (seat 0) 5 held)
              staged = snd (Engine.runGamePure S.identityAnswer (S.runPure S.identityAnswer (untilPhase Phase.PrecombatMain withCapture) (S.cast (seat 0) captureId)) Engine.priorityLoop)
          Spec.assertEqWith s "the extra turn is pending" (Foldable.length (GameState.extraTurns staged)) 1
          Spec.assertEqWith s "CR 807.4i seat 0's extra turn is passed over" (turnsAfter 5 staged) (fmap (\n -> (seat n, False)) [1, 5, 2, 6, 3])

        -- CR 807.4i / 614.10a: the same cast by seat 4 on its first turn, which
        -- ends after seat 0's, seat 0's marker then waiting at seat 1, within three
        -- seats on seat 4's right. So seat 4 passes its marker on and takes the
        -- extra turn just before its next turn. Meditate skips that extra turn, and
        -- the marker it arrived on stays for the ordinary turn still owed.
        Spec.it s "CR 807.4i a skipped extra turn keeps the marker for the turn still owed" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          capture <- S.printingOf s registry "Capture of Jingzhou"
          meditate <- S.printingOf s registry "Meditate"
          let staged = captureAndMeditate forest island capture meditate 8 1
          Spec.assertEqWith s "the extra turn is pending" (Foldable.length (GameState.extraTurns staged)) 1
          Spec.assertEqWith
            s
            "CR 807.4i seat 4 passed its marker on, the extra turn waiting"
            (fmap (fmap ExtraTurn.taker . GameState.extraTurns . snd) (take 2 (turnStates 2 staged)))
            [[seat 4], [seat 4]]
          Spec.assertEqWith s "CR 807.4i seat 4's ordinary turn follows" (turnsAfter 8 staged) (fmap (\n -> (seat n, False)) [1, 5, 2, 6, 3, 7, 4, 0])

        -- CR 807.5a: on seat 0's turn only seats 7, 0 and 1 are within range of the
        -- marker. Once seat 1 has cast Shock, seat 2 is within range of an object's
        -- controller, so is asked too until it resolves.
        Spec.it s "CR 807.5a priority goes to players within range of the marker or of a stack object's controller" $ do
          forest <- S.printingOf s registry "Forest"
          mountain <- S.printingOf s registry "Mountain"
          shock <- S.printingOf s registry "Shock"
          let (shockId, staged) = S.addHandCard shock (seat 1) (S.landsFor mountain (seat 1) 1 (onMain (melee forest 8)))
              cast = S.runPure S.identityAnswer staged (S.cast (seat 1) shockId)
              asked gs = snd (State.execState (Engine.runGame recordAsked gs Engine.priorityLoop) ([], []))
              conceding gs = fst (State.execState (Engine.runGame recordAsked gs Engine.priorityLoop) ([], []))
          Spec.assertEqWith s "the empty stack" (asked staged) (seats [0, 1, 7])
          Spec.assertEqWith s "CR 807.5a Shock on the stack" (asked cast) (seats [0, 1, 2, 7, 0, 1, 7])
          -- CR 104.3a: every player is asked whether they concede before each
          -- priority decision, the holder first, those without priority among them.
          Spec.assertEqWith s "CR 104.3a the others are asked to concede" (conceding cast) (foldMap (\p -> p : filter (/= p) (seats [0 .. 7])) (asked cast))

        -- CR 807.4b / 807.5: in both turns' upkeeps, the questions go round the
        -- markers one priority decision at a time: seat 0's stack asks 0, 1 and
        -- 7, seat 4's asks 4, 5 and 3 (CR 807.5a), interleaved
        -- (docs/decisions/in-what-order-grand-melees-running-turns-are-asked.md).
        Spec.it s "CR 807.4b both running turns' questions alternate" $ do
          forest <- S.printingOf s registry "Forest"
          let units = Monad.replicateM_ 12 Engine.runStep
              asked = snd (State.execState (Engine.runGame recordAsked (melee forest 8) units) ([], []))
          Spec.assertEqWith s "CR 807.4b the asked seats" (take 6 asked) (seats [0, 4, 1, 5, 7, 3])

        -- CR 807.5 / 725.1b: seat 4 has Shock on its marker's stack when seat
        -- 0's Time Stop resolves on seat 0's. Only seat 0's stack is exiled and
        -- only seat 0's turn ends
        -- (docs/decisions/which-stack-and-turn-a-resolving-grand-melee-object-names.md).
        Spec.it s "CR 725.1b Time Stop ends only its own marker's turn" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          mountain <- S.printingOf s registry "Mountain"
          shock <- S.printingOf s registry "Shock"
          timeStop <- S.printingOf s registry "Time Stop"
          let main = untilPhase Phase.PrecombatMain (melee forest 8)
              (shockId, withShock) = S.addHandCard shock (seat 4) (S.landsFor mountain (seat 4) 1 main)
              onFour = S.runPure S.identityAnswer (Engine.workOn 2 withShock) (S.cast (seat 4) shockId)
              shocked = Engine.workOn 1 onFour
              (stopId, withStop) = S.addHandCard timeStop (seat 0) (S.landsFor island (seat 0) 6 shocked)
              cast = S.runPure S.identityAnswer withStop (S.cast (seat 0) stopId)
              resolved = snd (Engine.runGamePure S.identityAnswer cast Engine.priorityLoop)
              parked = Map.lookup 2 (GameState.parkedTurns resolved)
          Spec.assertEqWith s "CR 725.1 seat 0's turn ends" (TurnRegisters.endTurnSignal (GameState.turn resolved)) EndTurnSignal.Ended
          Spec.assertEqWith s "Shock is on seat 4's stack" (Foldable.length (TurnRegisters.stack (GameState.turn onFour))) 1
          Spec.assertEqWith s "CR 807.5 Shock stays on seat 4's stack" (fmap TurnRegisters.stack parked) (Just (TurnRegisters.stack (GameState.turn onFour)))
          Spec.assertEqWith s "CR 807.5 seat 4's turn runs on" (fmap TurnRegisters.endTurnSignal parked) (Just EndTurnSignal.Running)
          -- CR 807.4b: seat 4's own Time Stop ends turn 2 before seat 0's turn 1,
          -- and the turns that begin next are numbered past both.
          let (fourStop, withFourStop) = S.addHandCard timeStop (seat 4) (S.landsFor island (seat 4) 6 (Engine.workOn 2 main))
              fourCast = S.runPure S.identityAnswer withFourStop (S.cast (seat 4) fourStop)
              fourResolved = snd (Engine.runGamePure S.identityAnswer fourCast Engine.priorityLoop)
          Spec.assertEqWith s "CR 807.4b each turn its own number" (fmap (\((p, _), st) -> (p, TurnRegisters.turnNumber (GameState.turn st))) (turnStates 2 fourResolved)) [(seat 1, 3), (seat 5, 4)]

        -- CR 807.5b: a spell targets objects on its own stack only. Seat 2's Shock
        -- is on seat 0's marker's stack and seat 4's on seat 4's, so seat 3 has
        -- priority for both (CR 807.5a) and both controllers are in its range;
        -- its Counterspell, cast on seat 4's, is offered seat 4's Shock alone, so it
        -- takes it unasked (CR 601.2c).
        Spec.it s "CR 807.5b Counterspell is offered its own stack's spells" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          mountain <- S.printingOf s registry "Mountain"
          shock <- S.printingOf s registry "Shock"
          counterspell <- S.printingOf s registry "Counterspell"
          let main = untilPhase Phase.PrecombatMain (melee forest 8)
              (zeroShock, withZero) = S.addHandCard shock (seat 2) (S.landsFor mountain (seat 2) 1 main)
              zeroCast = S.runPure S.identityAnswer withZero (S.cast (seat 2) zeroShock)
              (fourShock, withFour) = S.addHandCard shock (seat 4) (S.landsFor mountain (seat 4) 1 (Engine.workOn 2 zeroCast))
              fourCast = S.runPure S.identityAnswer withFour (S.cast (seat 4) fourShock)
              (counterId, staged) = S.addHandCard counterspell (seat 3) (S.landsFor island (seat 3) 2 fourCast)
              ((_, countered), offered) = State.runState (Engine.runGame recordTargets staged (S.cast (seat 3) counterId)) []
              counterspells = filter (Set.member (CardName.MkCardName (Text.pack "Counterspell")) . (\x -> Projection.namesOf x countered)) (Game.allStacks countered)
              aimed = foldMap (Foldable.fold . (\x -> Slots.targetsOnStack x countered)) counterspells
          Spec.assertEqWith s "a Shock is on each stack" (fmap Foldable.length [TurnRegisters.stack (GameState.turn zeroCast), TurnRegisters.stack (GameState.turn fourCast), Game.allStacks staged]) [1, 1, 2]
          Spec.assertEqWith s "CR 807.5b nobody was asked for a target" offered []
          Spec.assertEqWith s "CR 807.5b the Counterspell aims at seat 4's Shock" aimed (Set.fromList (fmap Recipient.ToObject (TurnRegisters.stack (GameState.turn fourCast))))

        -- CR 807.5b: with Shocks on both markers' stacks as above, seat 3 holds
        -- priority in both windows. Reached on seat 0's, it is asked which stack it
        -- acts on, chooses seat 4's, and its Counterspell goes there.
        Spec.it s "CR 807.5b a player with priority for several stacks chooses one" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          mountain <- S.printingOf s registry "Mountain"
          shock <- S.printingOf s registry "Shock"
          counterspell <- S.printingOf s registry "Counterspell"
          let main = untilPhase Phase.PrecombatMain (melee forest 8)
              (zeroShock, withZero) = S.addHandCard shock (seat 2) (S.landsFor mountain (seat 2) 1 main)
              zeroCast = S.runPure S.identityAnswer withZero (S.cast (seat 2) zeroShock)
              (fourShock, withFour) = S.addHandCard shock (seat 4) (S.landsFor mountain (seat 4) 1 (Engine.workOn 2 zeroCast))
              fourCast = S.runPure S.identityAnswer withFour (S.cast (seat 4) fourShock)
              (_, withCounter) = S.addHandCard counterspell (seat 3) (S.landsFor island (seat 3) 2 fourCast)
              holds r = r {TurnRegisters.priority = Just (seat 3), TurnRegisters.turnResume = TurnResume.InWindow}
              staged =
                withCounter
                  { GameState.turn =
                      (GameState.turn withCounter)
                        { TurnRegisters.priority = Just (seat 3),
                          TurnRegisters.turnResume = TurnResume.InWindow
                        },
                    GameState.parkedTurns = Map.adjust holds 1 (GameState.parkedTurns withCounter)
                  }
              ((_, acted), asked) = State.runState (Engine.runGame chooseLast staged Engine.runStep) []
          Spec.assertEqWith s "seat 4's turn is worked" (Turn.workedMarker staged) (Just 2)
          Spec.assertEqWith s "CR 807.5b seat 3 is asked" asked [(seat 3, [1, 2])]
          Spec.assertEqWith s "CR 807.5b Counterspell is on seat 4's stack" (stackSizes acted) (Map.fromList [(1, 1), (2, 2)])

        -- CR 807.5b: seat 3 holds priority on seat 0's marker's stack while seat 4
        -- plays a Forest on its own turn, a special action and no stack object, so
        -- seat 3's Ankh of Mishra's trigger is placed on the stack seat 3 picks:
        -- seat 0's, whose standing passes restart (CR 117.4).
        Spec.it s "CR 807.5b a trigger's controller with priority for several stacks chooses one" $ do
          forest <- S.printingOf s registry "Forest"
          ankh <- S.printingOf s registry "Ankh of Mishra"
          let main = untilPhase Phase.PrecombatMain (melee forest 8)
              (_, withAnkh) = S.addPermanent ankh (seat 3) main
              (_, staged) = S.addHandCard forest (seat 4) (holdingTwoWindows (Engine.workOn 2 withAnkh))
              ((_, played), asked) = State.runState (Engine.runGame chooseLast staged (Engine.priorityDecision Nothing LoopTrail.empty)) []
          Spec.assertEqWith s "seat 4's turn is worked" (Turn.workedMarker staged) (Just 2)
          Spec.assertEqWith s "CR 807.5b seat 3 is asked" asked [(seat 3, [2, 1])]
          Spec.assertEqWith s "CR 807.5b the trigger is on seat 0's stack" (stackSizes played) (Map.fromList [(1, 1), (2, 0)])
          Spec.assertEqWith s "CR 117.4 seat 0's stack's passes restart" (fmap TurnRegisters.passed (Map.lookup 1 (GameState.parkedTurns played))) (Just Set.empty)

        -- CR 807.5b: as above, but what triggers seat 3's abilities is seat 4's
        -- Rampant Growth, cast and then resolved on seat 4's marker's stack, so
        -- Mogg Sentry's trigger and then Ankh of Mishra's go there unasked.
        Spec.it s "CR 807.5b a trigger a stack object caused goes on that stack" $ do
          forest <- S.printingOf s registry "Forest"
          ankh <- S.printingOf s registry "Ankh of Mishra"
          sentry <- S.printingOf s registry "Mogg Sentry"
          growth <- S.printingOf s registry "Rampant Growth"
          let main = untilPhase Phase.PrecombatMain (melee forest 8)
              (_, withAnkh) = S.addPermanent ankh (seat 3) main
              (_, withSentry) = S.addPermanent sentry (seat 3) withAnkh
              (_, staged) = S.addHandCard growth (seat 4) (S.landsFor forest (seat 4) 2 (holdingTwoWindows (Engine.workOn 2 withSentry)))
              ((_, cast), castAsked) = State.runState (Engine.runGame chooseLast staged (Engine.priorityDecision Nothing LoopTrail.empty)) []
              resolveTop = Stack.resolveTopWith Engine.playSubgame >> Engine.settleForPriority
              ((_, resolved), resolveAsked) = State.runState (Engine.runGame chooseLast cast (resolveTop >> resolveTop)) []
          Spec.assertEqWith s "CR 807.5b Mogg Sentry's trigger is on seat 4's stack, unasked" (castAsked, stackSizes cast) ([], Map.fromList [(1, 0), (2, 2)])
          Spec.assertEqWith s "a Forest entered" (Foldable.length (GameState.battlefield resolved) - Foldable.length (GameState.battlefield cast)) 1
          Spec.assertEqWith s "CR 807.5b Ankh of Mishra's trigger is on seat 4's stack, unasked" (resolveAsked, stackSizes resolved) ([], Map.fromList [(1, 0), (2, 1)])

        -- CR 102.1 / 807.4: seat 4's Gideon Blackblade is a 4/4 creature while
        -- seat 0's turn is worked, seat 4's turn running beside it; seat 2's,
        -- whose turn is not running, is not
        -- (docs/decisions/which-turn-a-grand-melee-read-of-the-active-player-means.md).
        Spec.it s "CR 807.4 it is your turn while your marker's turn runs" $ do
          forest <- S.printingOf s registry "Forest"
          gideon <- S.printingOf s registry "Gideon Blackblade"
          let main = untilPhase Phase.PrecombatMain (melee forest 8)
              (fours, withFours) = S.addPermanent gideon (seat 4) main
              (twos, staged) = S.addPermanent gideon (seat 2) withFours
          Spec.assertEqWith s "seat 0's turn is worked" (TurnRegisters.activePlayer (GameState.turn staged)) (seat 0)
          Spec.assertEqWith s "CR 807.4 seat 4's Gideon" (Projection.powerOf fours staged) (Just 4)
          Spec.assertEqWith s "CR 102.1 seat 2's Gideon" (Projection.powerOf twos staged) Nothing

        -- CR 102.1 / 807.4: the same for Angry Mob's "During your turn", its count
        -- of opponents' Swamps (two, seat 3's, in both seats' range, CR 801.11)
        -- read while seat 0's turn is worked: seat 4's is 4/4, seat 2's 2/2.
        Spec.it s "CR 807.4 Angry Mob counts on its controller's running turn" $ do
          forest <- S.printingOf s registry "Forest"
          swamp <- S.printingOf s registry "Swamp"
          mob <- S.printingOf s registry "Angry Mob"
          let main = S.landsFor swamp (seat 3) 2 (untilPhase Phase.PrecombatMain (melee forest 8))
              (fours, withFours) = S.addPermanent mob (seat 4) main
              (twos, staged) = S.addPermanent mob (seat 2) withFours
          Spec.assertEqWith s "seat 0's turn is worked" (TurnRegisters.activePlayer (GameState.turn staged)) (seat 0)
          Spec.assertEqWith s "CR 807.4 seat 4's and seat 2's Angry Mobs" (fmap (\o -> (Projection.powerOf o staged, Projection.toughnessOf o staged)) [fours, twos]) [(Just 4, Just 4), (Just 2, Just 2)]

        -- CR 608.2i / 807.4b: seat 0 casts two Divinations on its marker's turn, so
        -- its Gnarled Sage is 4/6 and its Brightspear Zealot 4/4; the Sage is dealt
        -- 5 damage. Once seat 4's turn is worked, "this turn" still reads seat 0's
        -- draws and casts, so the Sage survives state-based actions
        -- (docs/decisions/what-this-turn-and-last-turn-read-in-grand-melee.md).
        Spec.it s "CR 608.2i this turn reads every running Grand Melee turn" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          divination <- S.printingOf s registry "Divination"
          gnarledSage <- S.printingOf s registry "Gnarled Sage"
          zealot <- S.printingOf s registry "Brightspear Zealot"
          let main = S.landsFor island (seat 0) 6 (untilPhase Phase.PrecombatMain (melee forest 8))
              (sage, withSage) = S.addPermanent gnarledSage (seat 0) main
              (zealotId, withZealot) = S.addPermanent zealot (seat 0) withSage
              (first, withFirst) = S.addHandCard divination (seat 0) withZealot
              (second, staged) = S.addHandCard divination (seat 0) withFirst
              resolve gs = snd (Engine.runGamePure S.identityAnswer gs Engine.priorityLoop)
              castBoth = resolve (S.runPure S.identityAnswer (resolve (S.runPure S.identityAnswer staged (S.cast (seat 0) first))) (S.cast (seat 0) second))
              damaged = S.markDamage sage 5 castBoth
              onFour = S.settleSba (Engine.workOn 2 damaged)
          Spec.assertEqWith s "seat 0's turn is worked" (TurnRegisters.activePlayer (GameState.turn castBoth)) (seat 0)
          Spec.assertEqWith s "seat 0's Sage on its own turn" (Projection.toughnessOf sage castBoth) (Just 6)
          Spec.assertEqWith s "seat 4's turn is worked" (TurnRegisters.activePlayer (GameState.turn onFour)) (seat 4)
          Spec.assertEqWith s "CR 704.5g the Sage survives on seat 4's turn" (S.onBattlefield sage onFour) True
          Spec.assertEqWith s "CR 601.2i the Zealot counts seat 0's casts on seat 4's turn" (Projection.powerOf zealotId onFour) (Just 4)

        -- CR 503.1 / 805.4 / 807.4b: seat 4's Bears, enchanted by its Shape of
        -- the Wiitigo, attack seat 5 in seat 4's first turn. Seat 4's next turn
        -- begins just before seat 0's, beside it, so its upkeep is in progress
        -- once seat 0's has begun. It finds seat 4's own last upkeep, neither
        -- seat 0's nor the one in progress, and sees the attack: the Bears grow.
        Spec.it s "CR 503.1 since your last upkeep reads your own upkeep among running Grand Melee turns" $ do
          forest <- S.printingOf s registry "Forest"
          bears <- S.printingOf s registry "Grizzly Bears"
          wiitigo <- S.printingOf s registry "Shape of the Wiitigo"
          let (bearsId, withBears) = S.addPermanent bears (seat 4) (melee forest 8)
              (auraId, withAura) = S.addPermanent wiitigo (seat 4) withBears
              staged = S.attach auraId bearsId withAura
              secondTurn r = TurnRegisters.activePlayer r == seat 4 && TurnRegisters.turnNumber r > 2
              drawing gs = Foldable.any (\r -> secondTurn r && TurnRegisters.phase r == Phase.Beginning BeginningStep.DrawStep) (Turn.runningRegisters gs)
              go budget gs
                | budget <= (0 :: Int) || drawing gs = gs
                | otherwise = go (budget - 1) (S.runPure (S.attackTo (seat 5)) gs Engine.runStep)
              upkept = go 4000 staged
          Spec.assertEqWith s "seat 4's second turn has reached its draw step" (drawing upkept) True
          Spec.assertEqWith s "the Bears attacked seat 5 in seat 4's first turn" (S.lifeOf (seat 5) upkept) (Just 18)
          Spec.assertEqWith s "CR 503.1 the Bears grew" (Projection.powerOf bearsId upkept) (Just 3)

        -- CR 807.4b / Irencrag Feat's ruling (2019-10-04): seat 0 casts two Raging
        -- Goblins on marker 1's turn. Once that turn's cleanup has begun (so CR
        -- 514.2 has passed), seat 4's Irencrag Feat resolves on marker 2's turn, and
        -- then marker 1's turn closes, taking seat 0's casts out of "this turn".
        -- Seat 4 can still cast only one more spell.
        Spec.it s "Irencrag Feat counts the casts after it once another running turn closes" $ do
          forest <- S.printingOf s registry "Forest"
          mountain <- S.printingOf s registry "Mountain"
          goblin <- S.printingOf s registry "Raging Goblin"
          feat <- S.printingOf s registry "Irencrag Feat"
          let begun = S.landsFor mountain (seat 4) 6 (S.landsFor mountain (seat 0) 2 (S.runPure S.identityAnswer (melee forest 8) Engine.runStep))
              (zeroFirst, w1) = S.addHandCard goblin (seat 0) begun
              (zeroSecond, w2) = S.addHandCard goblin (seat 0) w1
              (featId, w3) = S.addHandCard feat (seat 4) w2
              (fourFirst, w4) = S.addHandCard goblin (seat 4) w3
              (fourSecond, staged) = S.addHandCard goblin (seat 4) w4
              resolve gs = snd (Engine.runGamePure S.identityAnswer gs Engine.priorityLoop)
              castOn pid oid gs = resolve (S.runPure S.identityAnswer gs (S.cast pid oid))
              inMain pid r = TurnRegisters.phase r == Phase.PrecombatMain && TurnRegisters.turnResume r == TurnResume.InWindow && TurnRegisters.priority r == Just pid
              fourMain = driveMarker 2 (inMain (seat 4)) staged
              zeroCast = castOn (seat 0) zeroSecond (castOn (seat 0) zeroFirst (driveMarker 1 (inMain (seat 0)) fourMain))
              cleaning = driveMarker 1 (\r -> TurnRegisters.phase r == Phase.Ending EndingStep.Cleanup && TurnRegisters.turnResume r == TurnResume.AtStepEnd) zeroCast
              zeroTurn = TurnRegisters.turnNumber (GameState.turn cleaning)
              featResolved = castOn (seat 4) featId (Engine.workOn 2 cleaning)
              closed = Engine.workOn 2 (S.runPure S.identityAnswer (Engine.workOn 1 featResolved) (Engine.runUnit False))
              oneMore = castOn (seat 4) fourFirst closed
              goblinName = S.printingName goblin
          Spec.assertEqWith s "seat 0's turn is in its cleanup step" (TurnRegisters.activePlayer (GameState.turn cleaning)) (seat 0)
          Spec.assertEqWith s "seat 0 cast two spells" (S.countOnBattlefieldByName goblinName (seat 0) cleaning) 2
          Spec.assertEqWith s "CR 807.4b seat 0's turn has closed" (Foldable.notElem zeroTurn (fmap fst (runningTurns closed))) True
          Spec.assertEqWith s "seat 4's turn is worked" (TurnRegisters.activePlayer (GameState.turn closed)) (seat 4)
          Spec.assertEqWith s "the Feat left seat 4's hand" (S.countByName (S.printingName feat) (seat 4) closed) 0
          Spec.assertEqWith s "seat 4 can cast one more spell" (S.castable (seat 4) fourFirst closed) True
          Spec.assertEqWith s "seat 4 cast it" (S.countOnBattlefieldByName goblinName (seat 4) oneMore) 1
          Spec.assertEqWith s "CR 601.3 seat 4 cannot cast a second" (S.castable (seat 4) fourSecond oneMore) False

        -- CR 608.2i / 807.4b: seat 4 casts a Raging Goblin on marker 2's turn;
        -- seat 0 casts nothing on marker 1's. Both turns close, in either order,
        -- before seat 1 and seat 5 begin theirs, and seat 5's Afflicted Deserter
        -- asks at its upkeep (CR 801.7) whether a spell was cast last turn: the
        -- turn that ended most recently
        -- (docs/decisions/what-this-turn-and-last-turn-read-in-grand-melee.md).
        Spec.it s "CR 608.2i last turn is the Grand Melee turn that ended most recently" $ do
          forest <- S.printingOf s registry "Forest"
          mountain <- S.printingOf s registry "Mountain"
          goblin <- S.printingOf s registry "Raging Goblin"
          deserter <- S.printingOf s registry "Afflicted Deserter"
          let begun = S.landsFor mountain (seat 4) 1 (S.runPure S.identityAnswer (melee forest 8) Engine.runStep)
              (goblinId, withGoblin) = S.addHandCard goblin (seat 4) begun
              inMain pid r = TurnRegisters.phase r == Phase.PrecombatMain && TurnRegisters.turnResume r == TurnResume.InWindow && TurnRegisters.priority r == Just pid
              zeroMain = driveMarker 1 (inMain (seat 0)) (driveMarker 2 (inMain (seat 4)) withGoblin)
              (deserterId, withDeserter) = S.addPermanent deserter (seat 5) zeroMain
              cast = snd (Engine.runGamePure S.identityAnswer (S.runPure S.identityAnswer (Engine.workOn 2 withDeserter) (S.cast (seat 4) goblinId)) Engine.priorityLoop)
              closeMarker n gs = S.runPure S.identityAnswer (driveMarker n (\r -> TurnRegisters.phase r == Phase.Ending EndingStep.Cleanup && TurnRegisters.turnResume r == TurnResume.AtStepEnd) gs) (Engine.runUnit False)
              drawing gs = Foldable.any (\r -> TurnRegisters.activePlayer r == seat 5 && TurnRegisters.phase r == Phase.Beginning BeginningStep.DrawStep) (Turn.runningRegisters gs)
              go budget gs
                | budget <= (0 :: Int) || drawing gs = gs
                | otherwise = go (budget - 1) (S.runPure S.identityAnswer gs Engine.runStep)
              zeroLast = closeMarker 1 (closeMarker 2 cast)
              fourLast = closeMarker 2 (closeMarker 1 cast)
              lastTaken gs = fmap PastTurn.activePlayers (Seq.lookup (Foldable.length (History.pastTurns (GameState.history gs)) - 1) (History.pastTurns (GameState.history gs)))
          Spec.assertEqWith s "seat 4 cast the Goblin" (S.countOnBattlefieldByName (S.printingName goblin) (seat 4) cast) 1
          Spec.assertEqWith s "CR 807.4b both turns have closed, seat 1's and seat 5's begun" (fmap runningTurns [zeroLast, fourLast]) (replicate 2 [(4, 2), (3, 1)])
          Spec.assertEqWith s "the turn that ended most recently" (fmap lastTaken [zeroLast, fourLast]) [Just [seat 0], Just [seat 4]]
          Spec.assertEqWith s "seat 5's turn has reached its draw step" (fmap (drawing . go 4000) [zeroLast, fourLast]) [True, True]
          Spec.assertEqWith s "CR 608.2i seat 0's turn ended last: the Deserter transforms" (Projection.powerOf deserterId (go 4000 zeroLast)) (Just 5)
          Spec.assertEqWith s "CR 608.2i seat 4's turn ended last: it does not" (Projection.powerOf deserterId (go 4000 fourLast)) (Just 3)

        -- CR 500.7 / 807.4i: seat 4 holds Medomai the Ageless and waits in its
        -- main phase while seat 0 casts Time Walk and, keeping its marker,
        -- begins the extra turn beside seat 4's. In seat 4's declare attackers
        -- step Medomai can't attack, though seat 4's own turn is not extra
        -- (Scryfall ruling: whose turn it is doesn't matter). The pair differs
        -- only in seat 0's turn being extra
        -- (docs/decisions/which-turn-a-grand-melee-read-of-the-active-player-means.md).
        Spec.it s "CR 807.4 Medomai can't attack while another marker's extra turn runs" $ do
          forest <- S.printingOf s registry "Forest"
          island <- S.printingOf s registry "Island"
          walk <- S.printingOf s registry "Time Walk"
          medomai <- S.printingOf s registry "Medomai the Ageless"
          let begun = S.landsFor island (seat 0) 2 (S.runPure S.identityAnswer (melee forest 8) Engine.runStep)
              (walkId, withWalk) = S.addHandCard walk (seat 0) begun
              (medomaiId, staged) = S.addPermanent medomai (seat 4) withWalk
              inMain pid r = TurnRegisters.phase r == Phase.PrecombatMain && TurnRegisters.turnResume r == TurnResume.InWindow && TurnRegisters.priority r == Just pid
              fourMain = driveMarker 2 (inMain (seat 4)) staged
              zeroMain = driveMarker 1 (inMain (seat 0)) fourMain
              walked = snd (Engine.runGamePure S.identityAnswer (S.runPure S.identityAnswer zeroMain (S.cast (seat 0) walkId)) Engine.priorityLoop)
              extra = driveMarker 1 (Maybe.isJust . TurnRegisters.extraTurnUnderWay) walked
              declaring = driveMarker 2 (\r -> TurnRegisters.phase r == Phase.Combat CombatStep.DeclareAttackers) extra
              ordinary = declaring {GameState.parkedTurns = fmap (\r -> r {TurnRegisters.extraTurnUnderWay = Nothing}) (GameState.parkedTurns declaring)}
          Spec.assertEqWith s "seat 0's extra turn runs beside seat 4's" (fmap (\r -> (TurnRegisters.activePlayer r, Maybe.isJust (TurnRegisters.extraTurnUnderWay r))) (Turn.runningRegisters declaring)) [(seat 4, False), (seat 0, True)]
          Spec.assertEqWith s "seat 4 is declaring attackers" (TurnRegisters.phase (GameState.turn declaring)) (Phase.Combat CombatStep.DeclareAttackers)
          Spec.assertEqWith s "CR 807.4 Medomai can't attack during seat 0's extra turn" (Foldable.elem medomaiId (Combat.legalAttackers (seat 4) declaring)) False
          Spec.assertEqWith s "Medomai can attack were seat 0's turn not extra" (Foldable.elem medomaiId (Combat.legalAttackers (seat 4) ordinary)) True

        -- CR 733.3 / 807.4b: each running turn's active player -- seats 0 and 4 --
        -- activates Synthetic Self Tapper, the seat to their left untaps it with
        -- Synthetic Rouser, and both stacks lap in step, one unit at a time. Once
        -- the game returns to a state seat 0's lap has left, seat 0 may not
        -- activate again: its turn's trail outlives the units between. Seat 4's
        -- next lap head follows seat 0's pass on the other stack, a state the game
        -- has not been in, so seat 4 still may.
        Spec.it s "CR 733.3 a fragmented loop is seen across Grand Melee units" $ do
          forest <- S.printingOf s registry "Forest"
          tapper <- S.printingOf s registry "Synthetic Self Tapper"
          rouser <- S.printingOf s registry "Synthetic Rouser"
          let main = untilPhase Phase.PrecombatMain (melee forest 8)
              (zeroTapper, withZero) = S.addPermanent tapper (seat 0) main
              (_, withOne) = S.addPermanent rouser (seat 1) withZero
              (fourTapper, withFour) = S.addPermanent tapper (seat 4) withOne
              (_, staged) = S.addPermanent rouser (seat 5) withFour
              laps = Map.fromList [(seat 0, (seat 1, zeroTapper)), (seat 4, (seat 5, fourTapper))]
              offers = lapUnits laps 400 staged
          Spec.assertEqWith s "CR 733.3 seat 0's activation is withheld where the state recurs" (Map.lookup (seat 0) offers) (Just [True, False])
          Spec.assertEqWith s "CR 733.3 seat 4's activation is offered where the other stack moved on" (Map.lookup (seat 4) offers) (Just [True, True])

-- The seat of `n` whose turn begins `turns` turns in casts Capture of
-- Jingzhou, then Meditate, in that turn's first main phase.
captureAndMeditate :: (Stack.HasCallStack) => Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Natural.Natural -> Int -> GameState.GameState
captureAndMeditate forest island capture meditate n turns =
  let begun :: GameState.GameState
      begun = Maybe.fromMaybe (melee forest n) (Maybe.listToMaybe (reverse (fmap snd (turnStates turns (melee forest n)))))
      caster = TurnRegisters.activePlayer (GameState.turn begun)
      (captureId, withCapture) = S.addHandCard capture caster (S.landsFor island caster 8 begun)
      (meditateId, staged) = S.addHandCard meditate caster withCapture
      resolve gs = snd (Engine.runGamePure S.identityAnswer gs Engine.priorityLoop)
      captured = resolve (S.runPure S.identityAnswer (untilPhase Phase.PrecombatMain staged) (S.cast caster captureId))
   in resolve (S.runPure S.identityAnswer captured (S.cast caster meditateId))

-- A Grand Melee game of `n` seats, each with ten Forests in their library.
melee :: (Stack.HasCallStack) => Printing.Printing -> Natural.Natural -> GameState.GameState
melee forest n =
  let pids = fmap PlayerId.MkPlayerId [0 .. n - 1]
      start = GrandMelee.setUp (Setup.emptyGame (PlayerId.MkPlayerId 0 :| drop 1 pids))
      stock :: (Stack.HasCallStack) => GameState.GameState -> PlayerId.PlayerId -> GameState.GameState
      stock gs pid = iterate (snd . S.addLibraryCard forest pid) gs !! 10
   in Foldable.foldl' stock start pids

-- Run scheduler units until this phase is the one to run next in
-- GameState.turn.
untilPhase :: Phase.Phase -> GameState.GameState -> GameState.GameState
untilPhase phase gs0 =
  let pid = TurnRegisters.activePlayer (GameState.turn gs0)
      go budget gs =
        if budget <= (0 :: Int) || (TurnRegisters.phase (GameState.turn gs) == phase && TurnRegisters.activePlayer (GameState.turn gs) == pid)
          then gs
          else go (budget - 1) (S.runPure S.identityAnswer gs Engine.runStep)
   in go 400 gs0

-- Run units of this marker's turn alone, worked, until its registers satisfy
-- `done`. Bounded at 400 units.
driveMarker :: Natural.Natural -> (TurnRegisters.TurnRegisters -> Bool) -> GameState.GameState -> GameState.GameState
driveMarker n done =
  let go budget gs
        | budget <= 0 || done (GameState.turn gs) = gs
        | otherwise = go (budget - 1) (Engine.workOn n (S.runPure S.identityAnswer gs (Engine.runUnit False)))
   in go (400 :: Int) . Engine.workOn n

-- Every running turn's number and marker, the worked one's first.
runningTurns :: GameState.GameState -> [(Natural.Natural, Natural.Natural)]
runningTurns gs =
  fmap (\w -> (TurnRegisters.turnNumber (GameState.turn gs), w)) (Maybe.maybeToList (Turn.workedMarker gs)) <> fmap (\(n, r) -> (TurnRegisters.turnNumber r, n)) (Map.toList (GameState.parkedTurns gs))

-- The next `n` turns to begin, in the order CR 807.4b numbers them, each with
-- the state as it begins, its turn worked. Bounded at 400 units a turn.
turnStates :: Int -> GameState.GameState -> [((PlayerId.PlayerId, Bool), GameState.GameState)]
turnStates n gs0 =
  let highest gs = Foldable.maximum (fmap fst (runningTurns gs))
      go k budget gs
        | k <= 0 || budget <= (0 :: Int) = []
        | otherwise =
            let next = S.runPure S.identityAnswer gs Engine.runStep
                begun = List.sortOn fst (filter ((> highest gs) . fst) (runningTurns next))
                states = fmap (\(_, marker) -> Engine.workOn marker next) begun
                entries = fmap (\st -> ((TurnRegisters.activePlayer (GameState.turn st), Maybe.isJust (TurnRegisters.extraTurnUnderWay (GameState.turn st))), st)) states
             in if Foldable.null begun
                  then go k (budget - 1) next
                  else take k entries <> go (k - Foldable.length entries) 400 next
   in go n 400 gs0

-- Who takes each of the next `n` turns, and whether it is an extra turn.
turnsAfter :: Int -> GameState.GameState -> [(PlayerId.PlayerId, Bool)]
turnsAfter n gs = fmap fst (turnStates n gs)

-- Records who is asked Prompt.Concede and who Prompt.ChooseAction, in order;
-- everything is answered as S.identityAnswer answers it.
recordAsked :: Prompt.Prompt r -> State.State ([PlayerId.PlayerId], [PlayerId.PlayerId]) r
recordAsked p = case p of
  Prompt.Concede pid -> do
    State.modify' (\(conceding, acting) -> (conceding <> [pid], acting))
    pure (S.identityAnswer p)
  Prompt.ChooseAction _ pid _ -> do
    State.modify' (\(conceding, acting) -> (conceding, acting <> [pid]))
    pure (S.identityAnswer p)
  _ -> pure (S.identityAnswer p)

-- Records who is asked Prompt.ChooseTurnMarker and what it offers, and
-- answers the last marker offered; finds what a search can, and casts as
-- S.castAnswer does.
chooseLast :: Prompt.Prompt r -> State.State [(PlayerId.PlayerId, [Natural.Natural])] r
chooseLast p = case p of
  Prompt.ChooseTurnMarker _ pid markers -> do
    State.modify' (<> [(pid, NonEmpty.toList markers)])
    pure (NonEmpty.last markers)
  Prompt.Search _ _ found most -> pure (List.genericTake most found)
  _ -> pure (S.castAnswer p)

-- How many objects are on each running turn's stack, by marker number.
stackSizes :: GameState.GameState -> Map.Map Natural.Natural Int
stackSizes gs = Map.insert (Maybe.fromMaybe 0 (Turn.workedMarker gs)) (Foldable.length (TurnRegisters.stack (GameState.turn gs))) (fmap (Foldable.length . TurnRegisters.stack) (GameState.parkedTurns gs))

-- Seat 4 holds priority in its worked marker 2's precombat main phase window
-- and seat 3 in parked marker 1's, where seat 2 has passed.
holdingTwoWindows :: GameState.GameState -> GameState.GameState
holdingTwoWindows gs =
  let holds r =
        r
          { TurnRegisters.priority = Just (PlayerId.MkPlayerId 3),
            TurnRegisters.turnResume = TurnResume.InWindow,
            TurnRegisters.passed = Set.singleton (PlayerId.MkPlayerId 2)
          }
   in gs
        { GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.phase = Phase.PrecombatMain,
                TurnRegisters.priority = Just (PlayerId.MkPlayerId 4),
                TurnRegisters.turnResume = TurnResume.InWindow
              },
          GameState.parkedTurns = Map.adjust holds 1 (GameState.parkedTurns gs)
        }

-- Records the target menu each Prompt.ChooseTargets offers, every slot's
-- recipients in one set; everything is answered as S.identityAnswer answers it.
recordTargets :: Prompt.Prompt r -> State.State [Set.Set Recipient.Recipient] r
recordTargets p = case p of
  Prompt.ChooseTargets _ _ _ slots -> do
    State.modify' (<> [foldMap snd slots])
    pure (S.identityAnswer p)
  _ -> pure (S.identityAnswer p)

-- Run up to `budget` scheduler units, each tapper in `laps` lapping as
-- `lapping` scripts it, until a running turn reaches combat, and answer each tapper's record of whether its activation was on the
-- menu at the head of a lap.
lapUnits :: Map.Map PlayerId.PlayerId (PlayerId.PlayerId, ObjectId.ObjectId) -> Int -> GameState.GameState -> Map.Map PlayerId.PlayerId [Bool]
lapUnits laps budget0 gs0 =
  let go budget gs lapped
        | budget <= 0 || Foldable.any inCombat (GameState.turn gs : Map.elems (GameState.parkedTurns gs)) = lapped
        | otherwise =
            let ((_, next), lapped') = State.runState (Engine.runGame (lapping laps) gs Engine.runStep) lapped
             in go (budget - 1) next lapped'
      inCombat registers = case TurnRegisters.phase registers of
        Phase.Combat _ -> True
        _ -> False
   in fmap (\(_, _, offered) -> offered) (go budget0 gs0 (fmap (const (0, 0, [])) laps))

-- One lap per tapper, in stages, as Parun.FragmentedSpec's `looping` scripts
-- it: 0, the tapper at the lap's head activates (three times at most) and the
-- offer is recorded; 1, the rouser passes on the ability; 2, they activate the
-- Rouser once it has resolved, aimed at the tapper; 3, the tapper passes on
-- it. Every other prompt passes or declines.
lapping :: Map.Map PlayerId.PlayerId (PlayerId.PlayerId, ObjectId.ObjectId) -> Prompt.Prompt r -> State.State (Map.Map PlayerId.PlayerId (Int, Int, [Bool])) r
lapping laps p =
  let activates oid action = case action of
        Action.Activate source _ -> source == oid
        _ -> False
   in case p of
        Prompt.ChooseAction _ pid actions -> do
          lapped <- State.get
          let activationsOf oid = filter (activates oid) actions
              own = do
                (tapping, (rousing, tapperId)) <- Map.toList laps
                Monad.guard (pid == tapping || pid == rousing)
                pure (tapping, tapperId)
          case own of
            (tapping, tapperId) : _ -> do
              let (stage, activations, offered) = Map.findWithDefault (0, 0, []) tapping lapped
                  rousing = maybe tapping fst (Map.lookup tapping laps)
                  put entry action = action <$ State.put (Map.insert tapping entry lapped)
                  rouses = do
                    action@(Action.Activate source _) <- actions
                    Monad.guard (source /= tapperId)
                    pure action
              case stage :: Int of
                0 | pid == tapping -> case activationsOf tapperId of
                  action : _ | activations < (3 :: Int) -> put (1, activations + 1, offered <> [True]) action
                  seen -> put (0, activations, offered <> [not (Foldable.null seen)]) Action.Pass
                1 | pid == rousing -> put (2, activations, offered) Action.Pass
                2 | pid == rousing -> case rouses of
                  action : _ -> put (3, activations, offered) action
                  [] -> pure Action.Pass
                3 | pid == tapping -> put (0, activations, offered) Action.Pass
                _ -> pure Action.Pass
            [] -> pure Action.Pass
        -- Each Rouser reaches only the tapper beside it (CR 807.2a).
        Prompt.ChooseTargets _ _ _ sets -> pure (fmap (Set.filter (\x -> Foldable.elem x (fmap (\(_, tapperId) -> Recipient.ToCreature tapperId) (Map.elems laps))) . snd) sets)
        _ -> pure (S.identityAnswer p)
