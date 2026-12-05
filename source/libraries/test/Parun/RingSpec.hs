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

import qualified Control.Monad as Monad
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Ring as Ring
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

-- How many times the Ring has tempted this player (CR 701.54c).
temptationsOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Natural
temptationsOf pid gs = fmap Player.ringTemptations (Map.lookup pid (GameState.players gs))

-- Every command-zone object of this player's that is an emblem named The Ring (CR
-- 701.54c). A LIST rather than a Bool, because "did a second temptation mint a
-- second emblem?" is a question one case below asks and a Bool cannot answer.
theRingsOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
theRingsOf pid gs =
  let named oid = fmap Face.name (Game.faceOf oid gs) == Just Ring.theRingName
   in filter named (Game.zoneMembers Zone.Command pid gs)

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

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Ring" $ do
  -- CR 701.54d's whole point: "the Ring tempts a player whenever they complete the
  -- actions in 701.54a, even if some or all of those actions were impossible."
  --
  -- The case that breaks an implementation treating an unaskable choice as a failed
  -- temptation. Note what it still asserts: the emblem arrives (CR 701.54c is not
  -- conditional on the choice) and the count moves.
  Spec.it s "CR 701.54d a player with no creatures is still tempted" $ do
    island <- S.printingOf s registry "Island"
    escape <- S.printingOf s registry "Birthday Escape"
    let (_, g1) = S.addLibraryCard escape S.alice (S.landsInPlay island 1)
        (gs, spellId) = S.handOne escape g1
        after = castAndResolve S.identityAnswer S.alice spellId gs
    Spec.assertEqWith s "nobody is a Ring-bearer" (markedFor S.alice after) []
    Spec.assertEqWith s "the emblem arrived anyway" (length (theRingsOf S.alice after)) 1
    Spec.assertEqWith s "and the temptation counted" (temptationsOf S.alice after) (Just 1)
    -- The ABILITY-facing half of the same sentence, and the only reading of it a
    -- creatureless board can carry: the event a "whenever the Ring tempts you"
    -- trigger matches is recorded here too. It cannot be driven to a trigger on
    -- this board, the pool's one observer (Nazgul) being a creature its own
    -- controller would then have to choose.
    Spec.assertBool s (elem (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.TemptedByRing S.alice)) (S.eventsOf after)) "and it recorded the temptation all the same"

  -- CR 701.54c's "if a player doesn't have an emblem named The Ring". The count
  -- climbs while the emblem does not multiply, which is what makes the two separate
  -- pieces of state rather than one.
  Spec.it s "CR 701.54c a second temptation counts again but mints no second emblem" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    escape <- S.printingOf s registry "Birthday Escape"
    let withLibrary = List.foldl' (\g _ -> snd (S.addLibraryCard piker S.alice g)) (S.landsInPlay island 2) [1 .. (2 :: Int)]
        (_, g1) = S.addPermanent piker S.alice withLibrary
        (g2, firstSpell) = S.handOne escape g1
        (secondSpell, g3) = S.addHandCard escape S.alice g2
        once = castAndResolve S.identityAnswer S.alice firstSpell g3
        twice = castAndResolve S.identityAnswer S.alice secondSpell once
    Spec.assertEqWith s "one emblem after the first temptation" (length (theRingsOf S.alice once)) 1
    Spec.assertEqWith s "still one emblem after the second" (length (theRingsOf S.alice twice)) 1
    Spec.assertEqWith s "but two temptations" (temptationsOf S.alice twice) (Just 2)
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
        withBobsLands = List.foldl' (\g _ -> snd (S.addPermanent mountain S.bob g)) g1 [1 .. (3 :: Int)]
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

  -- CR 701.54d's ability-facing half: "some abilities trigger 'Whenever the Ring
  -- tempts you'". Nazgul is its own tempt source and its own observer, so one
  -- printing drives the whole path -- the CR 603.6a entry trigger, the temptation
  -- it performs, the GameEvent.PlayerActed that records it, and the trigger that
  -- reads it back.
  --
  -- TWO Nazgul and one Goblin Piker, which is what makes the counters
  -- discriminating rather than merely present. Both Nazgul are on the battlefield
  -- when the temptation happens, so CR 603.2 gives TWO triggers, and each puts one
  -- counter on EACH Wraith: a 1/2 that ends 3/4 is a Wraith both triggers reached,
  -- where a self-scoped effect would leave 2/3 and a single firing 2/3 as well.
  -- The Piker is the Filter's negative -- a creature alice controls that is not a
  -- Wraith -- and it also makes CR 701.54a's choice a real prompt.
  Spec.it s "CR 701.54d a temptation fires every 'whenever the Ring tempts you' watching it" $ do
    island <- S.printingOf s registry "Island"
    piker <- S.printingOf s registry "Goblin Piker"
    nazgul <- S.printingOf s registry "Nazgûl"
    let (base, _) = S.handOne piker (S.landsInPlay island 0)
        (bystander, g1) = S.addPermanent piker S.alice base
        (standing, g2) = S.addPermanent nazgul S.alice g1
        (entrant, g3) = S.entersWithTrigger nazgul S.alice g2
        after = S.runPure S.identityAnswer g3 (Monad.replicateM_ (4 :: Int) (Engine.settleForPriority >> Stack.resolveTop) >> Engine.settleForPriority)
    Spec.assertEqWith s "CR 701.54d the entering Nazgul took a counter from each trigger" (S.powerToughnessOf entrant after) (Just (3, 4))
    Spec.assertEqWith s "and so did the Nazgul that was already there" (S.powerToughnessOf standing after) (Just (3, 4))
    Spec.assertEqWith s "while the Goblin Piker, no Wraith, took none" (S.powerToughnessOf bystander after) (Just (2, 1))
    -- Anti-vacuity: the temptation really happened, so "the counters arrived" is
    -- not "the entry trigger did something else".
    Spec.assertEqWith s "alice was tempted once" (temptationsOf S.alice after) (Just 1)
    Spec.assertEqWith s "and bob, who watched, was not tempted at all" (temptationsOf S.bob after) (Just 0)
