{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: what a game and its match (CR 100.6a) tell each other.
-- Parun.Engine.Bank and Deck.banked, MatchScope.losses, decides and wonBy, and
-- their way through a restart (CR 728) and a subgame (CR 730.5) in
-- Parun.Engine.Setup. Parun.Play.SeriesSpec and Parun.Play.BankedSpec have the
-- match's own side.
module Parun.MatchScopeSpec where

import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Engine.Stack
import qualified Parun.Play.Banked as Banked
import qualified Parun.Play.Removed as Removed
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Result as Result
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.MatchScope" $ do
  let cards = (,) <$> S.printingOf s registry "Island" <*> S.printingOf s registry "Memory Bank"
  Spec.describe s "Memory Bank" $ do
    -- Islands enough to cast it twice, so nothing but the bank stops her.
    Spec.it s "is exiled for the match as it resolves, and isn't cast from there in the same game" $ do
      (island, bank) <- cards
      let (oid, gs) = S.addHandCard bank S.alice (ready island (Setup.emptyGame S.bothPlayers))
          after = ready island (S.runPure S.identityAnswer gs (S.cast S.alice oid >> Engine.Stack.resolveTop))
      Spec.assertEqWith s "castable from her hand" (S.castable S.alice oid gs) True
      case banksIn S.alice after of
        [(exiled, zone)] -> do
          Spec.assertEqWith s "in exile" zone Zone.Exile
          Spec.assertEqWith s "not castable" (S.castable S.alice exiled after) False
        found -> Spec.assertFailure s ("one Memory Bank, not " <> show found)
      Spec.assertEqWith s "banked for the next game" (bankedBy after) (Map.singleton S.alice 1)

    Spec.it s "begins the next game in exile, its owner's alone to cast, and is not banked again from there" $ do
      (island, bank) <- cards
      let gs = ready island (nextGame island bank)
      case banksIn S.alice gs of
        [(oid, zone)] -> do
          Spec.assertEqWith s "in exile" zone Zone.Exile
          Spec.assertEqWith s "alice casts it, for its cost" (S.castable S.alice oid gs, S.castable S.alice oid (nextGame island bank)) (True, False)
          Spec.assertEqWith s "bob does not" (S.castable S.bob oid (S.landsFor island S.bob 2 gs)) False
          let after = S.runPure S.identityAnswer gs (S.cast S.alice oid >> Engine.Stack.resolveTop)
          Spec.assertEqWith s "then it is in her graveyard, as any other sorcery" (fmap snd (banksIn S.alice after)) [Zone.Graveyard]
          Spec.assertEqWith s "nothing newly banked" (bankedBy after) Map.empty
        found -> Spec.assertFailure s ("one Memory Bank, not " <> show found)

    Spec.it s "CR 728.1 begins a restarted game in exile, castable, whether banked in the game before or cast from exile in it" $ do
      (island, bank) <- cards
      let deck = Deck.fromCards (Map.singleton island 20)
          (oid, gs) = S.addHandCard bank S.alice (ready island (started ((S.alice, deck) :| [(S.bob, deck)])))
          banked = S.runPure S.identityAnswer gs (S.cast S.alice oid >> Engine.Stack.resolveTop)
          later = ready island (nextGame island bank)
          spent = Foldable.foldr (\(o, _) g -> S.runPure S.identityAnswer g (S.cast S.alice o >> Engine.Stack.resolveTop)) later (banksIn S.alice later)
          restarted from = ready island (S.runPure S.identityAnswer from (Setup.restartGame S.performer Set.empty S.alice))
          standing from = fmap (\(o, zone) -> (zone, S.castable S.alice o from)) (banksIn S.alice from)
      Spec.assertEqWith s "banked in it" (standing (restarted banked)) [(Zone.Exile, True)]
      Spec.assertEqWith s "the cast one was in her graveyard" (fmap snd (banksIn S.alice spent)) [Zone.Graveyard]
      Spec.assertEqWith s "cast in it" (standing (restarted spent)) [(Zone.Exile, True)]
      -- As one manifested in that game would be.
      let onBattlefield = Foldable.foldr (\(o, _) g -> g {GameState.objects = Map.adjust (\x -> x {Object.zone = Zone.Battlefield}) o (GameState.objects g), GameState.exile = Set.delete o (GameState.exile g), GameState.battlefield = Set.insert o (GameState.battlefield g)}) later (banksIn S.alice later)
          begun = S.runPure S.identityAnswer onBattlefield (Setup.restartGame S.performer Set.empty S.alice)
      Spec.assertEqWith s "the third was on the battlefield" (fmap snd (banksIn S.alice onBattlefield)) [Zone.Battlefield]
      Spec.assertEqWith s "on the battlefield in it" (standing (ready island begun)) [(Zone.Exile, True)]
      Spec.assertEqWith s "and no longer there" (GameState.battlefield begun) Set.empty

    Spec.it s "CR 730.2 stays in the main game's exile through a subgame" $ do
      (island, bank) <- cards
      let main = nextGame island bank
          sub = S.runPure S.identityAnswer (Setup.subgameStateFrom S.alice main) (Setup.startGameFromCards S.performer Set.empty Nothing)
          home = Setup.funnelBack sub main
      Spec.assertEqWith s "not in the subgame" (banksIn S.alice sub) []
      Spec.assertEqWith s "in exile still" (fmap snd (banksIn S.alice home), fmap (\(o, _) -> S.castable S.alice o (ready island home)) (banksIn S.alice home)) ([Zone.Exile], [True])

  Spec.describe s "Snap Judgment" $ do
    Spec.it s "has this game decide the match, and not one that restarts it" $ do
      (island, _) <- cards
      snap <- S.printingOf s registry "Snap Judgment"
      mountain <- S.printingOf s registry "Mountain"
      let deck = Deck.fromCards (Map.singleton island 20)
          begun = started ((S.alice, deck) :| [(S.bob, deck)])
          (oid, gs) = S.addHandCard snap S.alice (S.landsFor mountain S.alice 5 (mainPhase begun))
          resolved = S.runPure S.identityAnswer gs (S.cast S.alice oid >> Engine.Stack.resolveTop)
          restarted = S.runPure S.identityAnswer resolved (Setup.restartGame S.performer Set.empty S.alice)
      Spec.assertEqWith s "before, after and restarted" (fmap (MatchScope.decides . GameState.match) [gs, resolved, restarted]) [False, True, False]

    Spec.it s "has the winner of the subgame it resolved in win the match, the main game deciding nothing" $ do
      (island, bank) <- cards
      let main = nextGame island bank
          sub = Setup.subgameStateFrom S.alice main
          ended result =
            let match = GameState.match (Setup.funnelBack sub {GameState.result = Just result, GameState.match = (GameState.match sub) {MatchScope.decides = True}} main)
             in (MatchScope.wonBy match, MatchScope.decides match, MatchScope.losses match)
      Spec.assertEqWith s "bob's" (ended (Result.Won (S.bob :| []))) (Just S.bob, False, Map.singleton S.alice 1)
      Spec.assertEqWith s "drawn" (ended Result.Drawn) (Nothing, False, Map.empty)

-- | The players' second game: alice banked a Memory Bank in the first.
nextGame :: Printing.Printing -> Printing.Printing -> GameState.GameState
nextGame island bank =
  let deck = Deck.fromCards (Map.singleton island 20)
   in mainPhase (started ((S.alice, deck {Deck.banked = Map.singleton bank 1}) :| [(S.bob, deck)]))

started :: NonEmpty (PlayerId.PlayerId, Deck.Deck) -> GameState.GameState
started matchup = snd (Engine.runGamePure S.identityAnswer (Setup.emptyGame (fmap fst matchup)) (Setup.newGame S.performer matchup))

-- | Alice's main phase, with two Islands more.
ready :: Printing.Printing -> GameState.GameState -> GameState.GameState
ready island gs = S.landsFor island S.alice 2 (mainPhase gs)

mainPhase :: GameState.GameState -> GameState.GameState
mainPhase gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.activePlayer = S.alice, TurnRegisters.phase = Phase.PrecombatMain, TurnRegisters.priority = Just S.alice}}

-- | Every Memory Bank this player owns, and where.
banksIn :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, Zone.Zone)]
banksIn pid gs = do
  (oid, obj) <- Map.toList (GameState.objects gs)
  True <- [Object.owner obj == pid && fmap S.nameOf (Game.cardOf oid gs) == Just (CardName.MkCardName (Text.pack "Memory Bank"))]
  pure (oid, Object.zone obj)

-- | How many cards of each player's a game tells its match it banked.
bankedBy :: GameState.GameState -> Map.Map PlayerId.PlayerId Integer
bankedBy = fmap (Foldable.sum . fmap (toInteger . Removed.copies)) . Banked.fromGame
