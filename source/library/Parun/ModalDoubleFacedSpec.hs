{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers CR 712.11b's stays-in-its-zone test, Parun.Engine.Event.Move's
-- changeZoneEntering. The rest of CR 712.3's modal double-faced cards --
-- CR 712.6a's combined view, CR 712.8b's castable faces, CR 712.9's land faces,
-- CR 712.10's entering face, CR 712.6e's mana-value face and CR 712.7's
-- turned-over face -- are scenarios under data/scenarios/modal-double-faced.
--
-- This case stays in Haskell: it calls changeZoneEntering on a hand card, and a
-- scenario needs a card instructing one with an instant or sorcery front face
-- onto the battlefield. A grep of data/cards for "put ... card ... onto the
-- battlefield" found none (2026-12-13).
--
-- Zof Consumption // Zof Bloodbog -- a {4}{B}{B} Sorcery over a Land -- is the
-- shape CR 712.11b is about: a face that is a land where the front face is not
-- a permanent card at all. Birgi, God of Storytelling // Harnfel, Horn of
-- Bounty is the creature-fronted control that the same call does move.
module Parun.ModalDoubleFacedSpec where

import qualified Control.Monad as Monad
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- alice's precombat main phase with the stack empty -- CR 305.1's window, so a
-- land play is refused on these boards only by a rule and never by the timing.
readyForMain :: GameState.GameState -> GameState.GameState
readyForMain gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.activePlayer = S.alice,
            TurnRegisters.priority = Just S.alice
          }
    }

-- handBoard for the one-card case, which the cases that follow an id through a
-- move want without a list pattern in the way.
handBoardOne :: Printing.Printing -> (ObjectId.ObjectId, GameState.GameState)
handBoardOne printing =
  let (oid, gs) = S.addHandCard printing S.alice (Setup.emptyGame S.bothPlayers)
   in (oid, readyForMain gs)

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "ModalDoubleFaced" $ do
  -- CR 712.11b: "If a player is instructed to put a double-faced card onto the
  -- battlefield with an instant or sorcery face up, that card stays in its
  -- current zone."
  --
  -- Zof Consumption's front face is a sorcery, so the instruction does nothing.
  -- Birgi's is a creature, so the same instruction moves it -- which is what
  -- keeps this from passing for the reason "nothing is ever put onto the
  -- battlefield this way". The two run the SAME call against the same board
  -- shape, so the layout's front face is the only thing they differ by.
  --
  -- The surviving object is looked up by its ORIGINAL id, which is the sharper
  -- half of "stays in its current zone": CR 400.7 would have minted a new
  -- incarnation, so an id that still resolves is a card that never moved.
  Spec.it s "CR 712.11b a card whose front face is not a permanent stays in its zone" $ do
    zof <- S.printingOf s registry "Zof Consumption"
    birgi <- S.printingOf s registry "Birgi, God of Storytelling"
    let moveTo zone printing =
          let (oid, board) = handBoardOne printing
           in (oid, S.runPure S.identityAnswer board (Monad.void (Event.changeZoneEntering Settle.none oid zone LibraryPosition.defaultValue EntryRiders.defaultValue (Just S.alice))))
        (zofId, zofAfter) = moveTo Zone.Battlefield zof
        (_, birgiAfter) = moveTo Zone.Battlefield birgi
        (buriedId, buried) = moveTo Zone.Graveyard zof
    Spec.assertEqWith s "the sorcery-fronted card is the same object, still in hand" (fmap Object.zone (Game.lookupObject zofId zofAfter)) (Just Zone.Hand)
    Spec.assertEqWith s "so nothing entered the battlefield" (Set.toList (GameState.battlefield zofAfter)) []
    Spec.assertEqWith s "the creature-fronted card DOES enter" (length (Set.toList (GameState.battlefield birgiAfter))) 1
    Spec.assertEqWith s "and leaves the hand behind it" (S.handSize S.alice birgiAfter) 0
    -- CR 712.11b names ONE destination, so the very same card moved anywhere
    -- else is untouched by it. Without this the battlefield conjunct could be
    -- dropped and every assertion above would still hold, leaving a rule that
    -- pinned a modal double-faced card in its zone forever.
    Spec.assertEqWith s "and the same card moved to a GRAVEYARD is not refused" (fmap Object.zone (Game.lookupObject buriedId buried)) Nothing
    Spec.assertEqWith s "it left the hand for it" (S.handSize S.alice buried) 0
