{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Engine's match driver at whole-game scale: only what
-- needs a WHOLE game, because the claim is about the turn loop, the SBA sweep
-- and the departure gate agreeing from setup through the game's end. Anything a
-- hand-built board can pin belongs in its subsystem's spec.
--
-- The fixtures are deliberately short, so these cases do not depend on CI
-- speed. Full-length workloads belong in Parun.Benchmark.
module Parun.EngineSpec where

import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.Player as Player
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Source as Source

-- How many card-backed objects the game state holds. CR 400.7 mints a fresh id
-- per zone change but never a new card, so this is conserved across a game
-- except where CR 800.4a removes a departed player's objects. Tokens and the
-- other non-card sources legitimately come and go, so a surviving one must not
-- read as a conservation break.
cardBackedCount :: GameState.GameState -> Int
cardBackedCount gs =
  let fromCard obj = case Object.source obj of
        Source.OfCard _ -> True
        -- CR 108.2: a melded permanent is backed by cards -- two of them, where
        -- this counts OBJECTS, so CR 713.8's split is what changes the tally.
        Source.OfMeld _ -> True
        -- CR 731.2: a merged permanent is backed by the cards its components
        -- are, CR 731.3's split being what changes the tally.
        Source.OfMerge _ -> True
        Source.OfToken _ -> False
        Source.OfAbility _ -> False
        Source.OfTrigger _ -> False
        Source.OfEmblem _ -> False
        -- CR 112.1a: no card is associated with a copy of a spell, so it is not
        -- one of the cards this counts.
        Source.OfSpellCopy _ -> False
        -- CR 707.10a's copy of a card is not a card either, so it comes and goes
        -- without breaking the conservation this counts.
        Source.OfCardCopy _ -> False
        Source.OfInherentTrigger _ -> False
   in Map.size (Map.filter fromCard (GameState.objects gs))

-- Every player's life, and every player's starting life, summed.
life, startingLife :: GameState.GameState -> Integer
life = Foldable.sum . fmap Player.life . Map.elems . GameState.players
startingLife = Foldable.sum . fmap Player.startingLife . Map.elems . GameState.players

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Engine" $ do
  -- An eight-basic-land mirror can lose only by CR 704.5b and end only by CR
  -- 104.2a, so a three-seat game must CONTINUE after the first deck-out and
  -- find a winner only at the second.
  --
  -- The count is what discriminates, not an isJust: a driver where any
  -- departure decides the game stops at the FIRST deck-out and still passes "a
  -- result exists and someone decked out".
  Spec.it s "CR 704.5b/104.2a a three-seat lands-only game needs TWO deck-outs to find a winner" $ do
    matchup <- S.threePlayerLandsOnly (S.printingOf s registry)
    let final = snd (Engine.runMatchPure S.castAnswer GameSettings.plain matchup)
        decked = GameState.drewFromEmpty final
    Spec.assertEqWith s "CR 704.5b exactly two players drew from an empty library" (Set.size decked) 2
    case GameState.result final of
      Just (Result.Won (w :| [])) ->
        Spec.assertBool s (not (Set.member w decked)) "CR 104.2a the winner is the one player who did not deck out"
      other -> Spec.assertFailure s ("CR 104.2a expected a won game, got " <> show other)
    -- CR 800.4a: "When a player leaves the game, all objects (see rule 109)
    -- owned by that player leave the game." Leaving is not a zone change, so
    -- those objects are not moved anywhere -- they are deleted -- and the
    -- conserved quantity is one deck per player STILL IN THE GAME. Two
    -- departures at three seats therefore end at 8, not 24.
    Spec.assertEqWith s "CR 800.4a only the survivor's deck outlives the game" (cardBackedCount final) 8
  -- The paired control for CR 800.4a's count, and the reason 8 above is a
  -- claim rather than an accident. CR 800.1: "A multiplayer game is a game that
  -- begins with more than two players." Only such a game continues after a
  -- departure, so at two seats CR 800.4a's removal never runs and BOTH decks
  -- outlive the game's end -- 16, not 8. A gate that fired at two seats would
  -- delete the loser's eight cards and this is what would catch it.
  Spec.it s "CR 800.1 a two-seat lands-only game ends on the FIRST deck-out, and keeps both decks" $ do
    matchup <- S.landsOnly (S.printingOf s registry)
    let final = snd (Engine.runMatchPure S.castAnswer GameSettings.plain matchup)
        decked = GameState.drewFromEmpty final
    Spec.assertEqWith s "CR 704.5b exactly one player drew from an empty library" (Set.size decked) 1
    case GameState.result final of
      Just (Result.Won (w :| [])) ->
        Spec.assertBool s (not (Set.member w decked)) "CR 104.2a the other player wins"
      other -> Spec.assertFailure s ("CR 104.2a expected a won game, got " <> show other)
    Spec.assertEqWith s "CR 800.1 no removal at two seats, so both decks survive" (cardBackedCount final) 16
  -- S.fightAnswer differs from S.castAnswer in exactly the two combat
  -- declarations (CR 508.1a, CR 509.1a), so life the control never lost is
  -- combat damage (CR 510.2). Two cases, so the two games run in parallel.
  --
  -- Twelve turns: creatures out on both sides, and the first attack through.
  Spec.it s "a game driven through combat conserves its cards, and combat actually happened" $ do
    matchup <- S.shortGreenBlack (S.printingOf s registry)
    let fought = S.opening 12 1 S.fightAnswer matchup
    Spec.assertLtWith s "CR 510.2 combat dealt damage" (life fought) (startingLife fought)
    -- CR 400.7 again, on the branch the lands-only cases cannot reach: dying,
    -- being cast and resolving are all zone changes, and none of them may mint
    -- or lose a card.
    Spec.assertEqWith s "CR 400.7 the fought game still conserves its cards" (cardBackedCount fought) 60
  Spec.it s "the same game with combat switched off conserves its cards, and no life is lost" $ do
    matchup <- S.shortGreenBlack (S.printingOf s registry)
    let control = S.opening 12 1 S.castAnswer matchup
    Spec.assertEqWith s "no damage without combat" (life control) (startingLife control)
    Spec.assertEqWith s "CR 400.7 the control conserves its cards" (cardBackedCount control) 60
