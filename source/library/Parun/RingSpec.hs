{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Ring (CR 701.54, "the Ring tempts you"), the two fields it
-- writes -- Parun.Types.Object's ringBearerFor and Parun.Types.Player's
-- ringTemptations -- and Parun.Engine.Resolve's Effect.TemptWithTheRing arm.
--
-- Gameplay-level throughout: every case casts Birthday Escape ({U} Sorcery, "Draw
-- a card. The Ring tempts you.") through the stack rather than calling `tempt`
-- directly, so what is asserted is the whole path from card JSON to designation.
module Parun.RingSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- The objects carrying this player's Ring-bearer designation, read straight off
-- the field rather than through Ring.isRingBearerOf. The two differ exactly where
-- CR 701.54e's control clause bites, and the Act of Treason case below turns on
-- telling "the mark is gone" from "the mark is merely unreadable".
markedFor :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
markedFor pid gs =
  filter
    (\oid -> fmap Object.ringBearerFor (Game.lookupObject oid gs) == Just (Just pid))
    (Map.keys (GameState.objects gs))

-- Cast the spell and resolve it, settling afterwards so CR 701.54a's
-- control-change sample (Ring.endOnControlChange) has run.
castAndResolve :: (Stack.HasCallStack) => (forall r. Prompt.Prompt r -> r) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
castAndResolve answer pid spellId gs =
  let cast :: GameState.GameState
      cast = S.runPure answer gs (S.cast pid spellId)
   in S.runPure answer cast (Stack.resolveTop >> Engine.settleForPriority)

-- CR 205.4: is this object legendary? Read off the PROJECTION, which is where CR
-- 613.1d's layer 4 writes a granted supertype -- never off the printed type line,
-- which for the two cases below says nothing about it either way.
isLegendary :: ObjectId.ObjectId -> GameState.GameState -> Bool
isLegendary oid gs = Set.member Supertype.Legendary (Projection.supertypesOf oid gs)

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Ring" $ do
  -- CR 701.54e's SECOND conjunct, "under your control", which
  -- Ring.theRingIsLegendary spells as a HeldBy Controller You beside the designation
  -- atom. The only window in which that conjunct is observable at all: after the
  -- control change and BEFORE Ring.endOnControlChange's settle-loop sample lifts the
  -- mark. Once the sample has run there is no designation left for the conjunct to
  -- reject, which is why this case resolves Act of Treason WITHOUT settling
  -- afterwards -- every other case here goes through castAndResolve, which settles.
  --
  -- What it pins: dropping the conjunct makes alice's stolen creature legendary FOR
  -- ALICE here, and CR 701.54e says it is not hers to read at all once bob controls
  -- it. The three assertions above the claim are the anti-vacuity set -- the grant
  -- has to have been there to begin with, the mark has to still be there, and
  -- control has to have actually moved, or "not legendary" is true for a reason that
  -- is not the control clause.
  Spec.it s "CR 701.54e a stolen Ring-bearer is not legendary while its mark survives" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    escape <- S.printingOf s registry "Birthday Escape"
    treason <- S.printingOf s registry "Act of Treason"
    mountain <- S.printingOf s registry "Mountain"
    let (_, withLibrary) = S.addLibraryCard piker S.alice (S.landsInPlay island 1)
        (bearer, g1) = S.addPermanent piker S.alice withLibrary
        withBobsLands = Foldable.foldl' (\g _ -> snd (S.addPermanent mountain S.bob g)) g1 [1 .. (3 :: Int)]
        (g2, escapeId) = S.handOne escape withBobsLands
        (treasonId, g3) = S.addHandCard treason S.bob g2
        designated = castAndResolve S.identityAnswer S.alice escapeId g3
        bobsTurn =
          designated
            { GameState.turn =
                (GameState.turn designated)
                  { TurnRegisters.activePlayer = S.bob,
                    TurnRegisters.priority = Just S.bob
                  }
            }
        cast = S.runPure S.identityAnswer bobsTurn (S.cast S.bob treasonId)
        unsettled = S.runPure S.identityAnswer cast Stack.resolveTop
    Spec.assertBool s (isLegendary bearer designated) "alice's Ring-bearer is legendary before the theft"
    Spec.assertEqWith s "the mark has not been lifted yet" (markedFor S.alice unsettled) [bearer]
    Spec.assertEqWith s "but bob controls it already (CR 613.1b)" (Projection.controllerOf bearer unsettled) (Just S.bob)
    Spec.assertBool s (not (isLegendary bearer unsettled)) "CR 701.54e's control clause refuses it to alice"
