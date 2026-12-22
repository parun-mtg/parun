{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Saga, rule 715: the chapter ability CR 715.2b writes out,
-- the lore counter CR 715.3a makes a Saga enter with, the turn-based action CR
-- 505.4 / 703.4f / 715.3c runs as a precombat main phase begins, and the
-- state-based action CR 704.5s performs once the story is told.
--
-- Also the pieces rule 715 needed underneath it, exercised here because this is
-- where a card reaches them: CounterKind.Lore, GameEvent.CountersPut (the CR
-- 122.6 record) and TriggerCondition.CountersChange's threshold.
--
-- History of Benalia carries every group but the last: chapters I and II create a
-- 2/2 white Knight token with vigilance -- CR 715.2c's "I, II --" shorthand,
-- written as the two abilities that rule says it means -- and chapter III gives
-- Knights its controller controls +2/+1 until end of turn. Love Song of Night and
-- Day carries the Read ahead group, and rule 702.155 is the whole reason it is
-- here. Synthetic Saga Reliquary joins Benalia for rule 704.3's batch. It is
-- synthetic because the one printed Saga carrying a graveyard replacement is The
-- Great Work, whose replacement is aimed at SPELLS cast from a graveyard and whose
-- chapter III exiles the Saga itself, so CR 704.5s never names it (Scryfall
-- t:saga o:"would be put into a graveyard", 2026-09-14, that one hit).
--
-- Old Fat Spider Can't See Me's four chapters run under Parun.ExpirySpec's
-- OldFatSpiderCantSeeMe group: rule 715 is read here, and that group reads what
-- its chapters' CR 611.2b durations do.
module Parun.SagaSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Saga" $ do
  entrySpec s registry
  chapterSpec s registry
  sacrificeSpec s registry

-- One lore counter goes on as the Saga enters (CR 715.3a), which fires chapter I
-- (CR 715.2b). Both halves are visible from a cast, which is what makes this the
-- gameplay-level test rather than a projection one.
entrySpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
entrySpec s registry = Spec.describe s "Entry" $ do
  -- CR 715.3a's "each Saga" reaching a permanent that is one only because layer 4
  -- says so (CR 613.1d / 205.1b). Synthetic Chronicle Weaving grants the subtype
  -- to the other enchantments its controller has, and High Ground -- printed as a
  -- plain enchantment, with no replacement effect and no minting keyword on its
  -- face -- enters under it.
  --
  -- The board is deliberately bare otherwise: nothing else on it could carry a
  -- replacement effect, so Projection.replacementsAffecting's short-circuit is
  -- what decides, and reading the granted subtype off the printed face answers
  -- zero here.
  Spec.it s "CR 715.3a a permanent granted the Saga subtype enters with a lore counter too" $ do
    plains <- S.printingOf s registry "Plains"
    weaving <- S.printingOf s registry "Synthetic Chronicle Weaving"
    highGround <- S.printingOf s registry "High Ground"
    let (gs, spellId) = S.handOne highGround (S.landsInPlay plains 1)
        (_, granted) = S.addPermanent weaving S.alice gs
        enter board = S.runPure S.identityAnswer (S.runPure S.identityAnswer board (S.cast S.alice spellId)) Stack.resolveTop
        after = enter granted
    case sagaOf after of
      Nothing -> Spec.assertFailure s "High Ground did not become a Saga on the battlefield"
      Just oid -> Spec.assertEqWith s "one lore counter on the granted Saga" (S.counterOf CounterKind.Lore oid after) 1
    -- The same board without the granter, differing in that one permanent: High
    -- Ground is no Saga and CR 715.3a mints nothing for it.
    let alone = enter gs
    Spec.assertEqWith s "and no Saga at all without the granter" (Maybe.isJust (sagaOf alone)) False

-- CR 715.2b's threshold crossing, at the level Parun.Engine.Saga states it. These
-- are the arithmetic THE SBA AND THE TRIGGER MATCHER SHARE, so a drift between
-- them shows up here first.
chapterSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
chapterSpec s registry = Spec.describe s "Chapters" $ do
  Spec.it s "CR 715.2b a chapter is crossed going up through it and never again" $ do
    -- Chapter II: crossed by 1 -> 2 and by 0 -> 3, not by 2 -> 3 or 2 -> 2.
    Spec.assertBool s (Saga.crossed 1 2 2) "1 -> 2 crosses II"
    Spec.assertBool s (Saga.crossed 0 3 2) "0 -> 3 crosses II as well as I and III"
    Spec.assertBool s (not (Saga.crossed 2 3 2)) "2 -> 3 does NOT cross II again"
    Spec.assertBool s (not (Saga.crossed 2 2 2)) "and a placement of nothing crosses nothing"
    -- THE FALSIFIER for writing the condition as "the count is now at least N",
    -- which would re-fire every chapter on every later counter.
    Spec.assertBool s (not (Saga.crossed 3 4 1)) "chapter I is not re-crossed at four counters"
  Spec.it s "CR 715.2d the final chapter number is the greatest chapter, and 0 with none" $ do
    benalia <- S.printingOf s registry "History of Benalia"
    plains <- S.printingOf s registry "Plains"
    let (oid, gs) = S.addPermanent benalia S.alice (Setup.emptyGame S.bothPlayers)
        (landId, withLand) = S.addPermanent plains S.bob gs
        pcs = Projection.projectAll withLand
    case Map.lookup oid pcs of
      Nothing -> Spec.assertFailure s "the Saga has no projection"
      Just pc -> do
        Spec.assertEqWith s "chapters I, II and III" (Saga.chaptersOf pc) [1, 2, 3]
        Spec.assertEqWith s "final chapter III" (Saga.finalChapterOf pc) 3
        Spec.assertBool s (Saga.isSaga pc) "and it is a Saga"
        Spec.assertBool s (Saga.tracksLore pc) "with chapter abilities, so it advances"
    -- CR 715.2d's second sentence, on a permanent that is no Saga at all: the
    -- fold answers 0 rather than being undefined over an empty set, which is the
    -- rule legislating the empty maximum card-shape by card-shape.
    case Map.lookup landId pcs of
      Nothing -> Spec.assertFailure s "the Plains has no projection"
      Just pc -> do
        Spec.assertEqWith s "a Plains has no chapters" (Saga.finalChapterOf pc) 0
        Spec.assertBool s (not (Saga.isSaga pc)) "and is not a Saga"
        Spec.assertBool s (not (Saga.tracksLore pc)) "so nothing advances it"

-- CR 704.5s / 715.4: the state-based action.
sacrificeSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
sacrificeSpec s registry = Spec.describe s "The final chapter" $ do
  -- CR 704.3 / 715.4: two Sagas finishing on the same check are sacrificed as ONE
  -- event, so each member's CR 616.1 loop reads the board the pass began on. The
  -- Reliquary is the only producer of a Saga-borne graveyard replacement -- no
  -- printing carries one, which is why it is synthetic -- and it goes FIRST, so
  -- under a per-Saga fold it has already left by the time History of Benalia's
  -- move is replaced and Benalia reaches a graveyard the rule says is closed.
  --
  -- "Another permanent", so the Reliquary's own move is NOT replaced: alice's
  -- graveyard then holds exactly it, which is what parts the two readings.
  Spec.it s "CR 704.3 / 715.4 two Sagas finishing together are sacrificed as one event" $ do
    reliquary <- S.printingOf s registry "Synthetic Saga Reliquary"
    benalia <- S.printingOf s registry "History of Benalia"
    let (reliquaryId, g0) = S.addPermanent reliquary S.alice (Setup.emptyGame S.bothPlayers)
        (benaliaId, g1) = S.addPermanent benalia S.alice g0
        -- Counters placed directly, so no CR 715.2b chapter ability has triggered
        -- and rule 704.5s's third conjunct is satisfied for both.
        gs = S.addCounter CounterKind.Lore 3 benaliaId (S.addCounter CounterKind.Lore 3 reliquaryId g1)
        after = S.settleSba gs
    Spec.assertEqWith s "alice's graveyard holds the Reliquary alone, Benalia having been exiled" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice after)) 1
    Spec.assertEqWith s "and one card is in exile" (Set.size (GameState.exile after)) 1
    Spec.assertBool s (not (S.onBattlefield reliquaryId after)) "the Reliquary was sacrificed"
    Spec.assertBool s (not (S.onBattlefield benaliaId after)) "and so was History of Benalia"
  Spec.it s "CR 704.5s and without the prohibition that same Saga is sacrificed" $ do
    (chocoId, benaliaId, after) <- prohibitedSagaBoard s registry False
    Spec.assertBool s (not (S.onBattlefield chocoId after)) "CR 704.5s takes the finished Saga"
    Spec.assertBool s (not (S.onBattlefield benaliaId after)) "and the other one too"

-- The battlefield's one History of Benalia, by the subtype rule 715 keys on.
sagaOf :: GameState.GameState -> Maybe ObjectId.ObjectId
sagaOf gs =
  let pcs = Projection.projectAll gs
      sagas = filter (\oid -> maybe False Saga.isSaga (Map.lookup oid pcs)) (Set.toAscList (GameState.battlefield gs))
   in case sagas of
        [oid] -> Just oid
        _ -> Nothing

-- Two finished Sagas on one settle pass: bob's Summon: Choco/Mog under alice's
-- control, and alice's own History of Benalia as the control. `prohibited` adds
-- Garland, Royal Kidnapper, whose "creatures you control but don't own get +2/+2
-- and can't be sacrificed" is the pool's one sacrifice prohibition -- the ONE
-- thing the pair of boards differs in. The lore counters are placed directly, so
-- no chapter ability has triggered and CR 704.5s's third conjunct is satisfied
-- for both.
prohibitedSagaBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Bool -> m (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
prohibitedSagaBoard s registry prohibited = do
  garland <- S.printingOf s registry "Garland, Royal Kidnapper"
  choco <- S.printingOf s registry "Summon: Choco/Mog"
  benalia <- S.printingOf s registry "History of Benalia"
  let (chocoId, g0) = S.addPermanent choco S.bob (Setup.emptyGame S.bothPlayers)
      stolen = S.giveControl chocoId S.alice g0
      g1 = if prohibited then snd (S.addPermanent garland S.alice stolen) else stolen
      (benaliaId, g2) = S.addPermanent benalia S.alice g1
      gs = S.addCounter CounterKind.Lore 3 benaliaId (S.addCounter CounterKind.Lore 4 chocoId g2)
  pure (chocoId, benaliaId, S.settleSba gs)
