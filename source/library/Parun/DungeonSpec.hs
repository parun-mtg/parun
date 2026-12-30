{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Dungeon (CR 309 and CR 701.49) where a scenario cannot
-- reach it: the deck's road into Player.dungeons, which a scenario's `dungeons`
-- writes directly. The rest of venturing is in data/scenarios/dungeon.
module Parun.DungeonSpec where

import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Player as Player

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Dungeon" $ do
  -- CR 309.2: the dungeons a player owns come from their DECK definition, the
  -- path a scenario's `dungeons` skips by writing Player.dungeons directly.
  Spec.it s "CR 309.2 a deck's dungeon cards are recorded on its player and minted into no zone" $ do
    lostMine <- S.printingOf s registry "Lost Mine of Phandelver"
    tomb <- S.printingOf s registry "Tomb of Annihilation"
    let deck = Deck.MkDeck {Deck.eventTeam = Nothing, Deck.cards = Map.empty, Deck.commander = Map.empty, Deck.vanguard = Nothing, Deck.dungeons = Set.fromList [lostMine, tomb], Deck.sideboard = Map.empty, Deck.conspiracies = Map.empty, Deck.sideDecks = Map.empty, Deck.stickerSheets = Seq.empty, Deck.draftNotes = Map.empty, Deck.exiledBeforeGame = Map.empty}
        after = S.runPure S.identityAnswer (Setup.emptyGame S.bothPlayers) (Setup.createDeck S.alice deck)
        ownedBy pid = fmap List.sort (traverse (\i -> Game.printingOf i after) (Set.toList (maybe Set.empty Player.dungeons (Map.lookup pid (GameState.players after)))))
    Spec.assertEqWith s "alice owns both" (ownedBy S.alice) (Just (List.sort [lostMine, tomb]))
    Spec.assertEqWith s "bob owns none" (fmap Player.dungeons (Map.lookup S.bob (GameState.players after))) (Just Set.empty)
    -- CR 309.2 / 400.11: it begins OUTSIDE the game, so setup mints no object for
    -- it at all.
    Spec.assertEqWith s "and no object was minted for it" (Map.size (GameState.objects after)) 0
