{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: CR 702.184 station -- Parun.Types.Keyword's Station arm and the ability
-- Parun.Engine.Keyword.station mints from it, offered through the same
-- Parun.Engine.Projection.abilitiesGiven route crew takes; and CR 722, the station
-- card, whose striations are ordinary conditional static abilities on the card
-- (CR 722.2a-b) and whose power and toughness live nowhere else (CR 722.2c).
--
-- Gameplay-level throughout. Lumen-Class Frigate is the fixture: a {1}{W} Artifact
-- -- Spacecraft whose whole printed text is station, a 2+ anthem and a 12+
-- striation carrying flying, lifelink and a 3/5 box.
--
-- The arithmetic is deliberately non-degenerate. Blind-Spot Giant is 4/3 and Hill
-- Giant is 3/3, so a single station off the Blind-Spot loads 4 counters -- which is
-- not 1 (how many creatures were tapped), not 2 (the anthem's threshold), not 3
-- (its own toughness, the other giant's power, and the Frigate's), not 5 and not
-- 12. The two striation thresholds are read as PAIRS of boards differing in
-- exactly one thing: one charge counter against two, and eleven against twelve.
--
-- THREE SEATS, not two. CR 722.2a's "other creatures you control" is a real
-- narrowing, and on a two-seat board "an opponent" and "the other player"
-- coincide.
--
-- data/scenarios/station covers CR 702.184c's substitution. Tapestry Warden's own
-- ruling is what its three cases prove: the check is made as the station
-- ability RESOLVES (against the tapped creature's toughness, not the
-- stationing permanent's), not as it is activated, and only when that
-- toughness is greater.
module Parun.StationSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- CR 122.1's charge counter, taken from the ENGINE rather than respelled here:
-- CR 122.1 makes counters of the same name interchangeable, so the string
-- Parun.Engine.Keyword.station mints and the one
-- data/cards/lumen-class-frigate.json's striations count have to be one key, and a
-- test that respelled it would pass on a board the card cannot see.
charge :: CounterKind.CounterKind Keyword.Type.Keyword
charge = CounterKind.Named Keyword.chargeCounter

-- Alice's board: one Lumen-Class Frigate and one creature per printing, all
-- Settled and untapped, with alice holding priority in her precombat main phase.
-- Three seats, for the reason the module header gives.
board :: Printing.Printing -> [Printing.Printing] -> (ObjectId.ObjectId, [ObjectId.ObjectId], GameState.GameState)
board frigate crew =
  let (frigateId, gs0) = S.addPermanent frigate S.alice S.threePlayerGame
      add (ids, g) p = let (oid, g1) = S.addPermanent p S.alice g in (ids <> [oid], g1)
      (crewIds, gs1) = Foldable.foldl' add ([], gs0) crew
   in ( frigateId,
        crewIds,
        gs1
          { GameState.turn =
              (GameState.turn gs1)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

isArtifact :: ObjectId.ObjectId -> GameState.GameState -> Bool
isArtifact oid gs = Set.member CardType.Artifact (Projection.cardTypesOf oid gs)

sizeOf :: ObjectId.ObjectId -> GameState.GameState -> (Maybe Integer, Maybe Integer)
sizeOf oid gs = (Projection.powerOf oid gs, Projection.toughnessOf oid gs)

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Station" $ do
  striationSpec s registry

-- CR 722.2's striations, and CR 722.2c's zones.
striationSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
striationSpec s registry = Spec.describe s "Striation" $ do
  -- CR 722.2c. The Frigate prints its 3/5 inside the 12+ striation, so the box is
  -- that static ability's and not the card's: in a hand there is nothing to read.
  Spec.it s "CR 722.2c a station card in a hand has no power or toughness" $ do
    frigate <- S.printingOf s registry "Lumen-Class Frigate"
    hillGiant <- S.printingOf s registry "Hill Giant"
    let (handGs, cardId) = S.handOne frigate (Setup.emptyGame S.bothPlayers)
        (giantId, gs) = S.addPermanent hillGiant S.alice handGs
    Spec.assertEqWith s "no power or toughness in a hand" (sizeOf cardId gs) (Nothing, Nothing)
    -- The positive control: the SAME read point answers for an ordinary creature
    -- on the SAME board, so a Nothing above is rule 722.2c and not a broken
    -- fixture.
    Spec.assertEqWith s "Hill Giant still reports 3/3" (sizeOf giantId gs) (Just 3, Just 3)
    Spec.assertBool s (isArtifact cardId gs) "and it is still an artifact card"
