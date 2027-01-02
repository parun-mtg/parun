{-# LANGUAGE Safe #-}

module Parun.Types.SeatView where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Status as Status
import qualified Parun.Types.TeamId as TeamId

-- | CR 400.2: one player's zones and totals as one viewpoint sees them, a
-- hidden zone by its size and only the members it may see.
data SeatView = MkSeatView
  { player :: PlayerId.PlayerId,
    -- | CR 800.4a: whether the player is still in the game or has left it.
    status :: Status.Status,
    -- | CR 808.1: the player's team; Nothing in a game not played between teams (CR 102.4).
    team :: Maybe TeamId.TeamId,
    -- | CR 904.2a / 904.12b: whether the player is an archenemy.
    archenemy :: Bool,
    -- | CR 810.4: the player's life total, the team's where its life is shared.
    life :: Integer,
    counters :: Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural,
    handSize :: Natural.Natural,
    hand :: [ObjectView.ObjectView],
    -- | CR 400.2: unseen hand cards the viewer saw earlier and knows are there; none for no seat.
    knownHand :: [ObjectView.ObjectView],
    librarySize :: Natural.Natural,
    library :: [ObjectView.ObjectView],
    -- | The whole library's card names, top first, for Viewpoint.Everything alone.
    libraryNames :: [CardName.CardName],
    -- | CR 718.2 / 901.3 / 904.3: the player's supplementary decks likewise.
    sideDeckNames :: Map.Map SideDeck.SideDeck [CardName.CardName],
    graveyard :: [ObjectView.ObjectView],
    exile :: [ObjectView.ObjectView],
    -- | CR 407.2: the player's cards in the ante, which any player may examine.
    ante :: [ObjectView.ObjectView],
    manaPool :: Mana.Mana,
    -- | CR 500.5: the mana the pool would lose were the current step or phase to end now.
    emptying :: Mana.Mana,
    -- | CR 701.54c: how many times the Ring has tempted the player.
    ringTemptations :: Natural.Natural,
    -- | CR 702.179b: the player's speed, Nothing while they have none.
    speed :: Maybe Natural.Natural,
    -- | Player.coolness, as a percentage.
    coolness :: Natural.Natural,
    -- | CR 702.131c / 702.195b: the city's blessing and the enduring story.
    designations :: Set.Set PlayerDesignation.PlayerDesignation,
    -- | CR 309.7: how many dungeons the player has completed.
    completedDungeons :: Natural.Natural,
    -- | CR 905.2b: Player.draftNotes, which every seat may look at.
    draftNotes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote),
    -- | Player.gameNotes, likewise public, with Player.secretNotes for who may see those.
    gameNotes :: Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote),
    -- | CR 903.10a: combat damage from each commander, by whose it is (CR 903.3) and its name.
    commanderDamage :: Map.Map PlayerId.PlayerId (Map.Map CardName.CardName Natural.Natural),
    -- | Player.psychicDamage, likewise public.
    psychicDamage :: Natural.Natural
  }
  deriving (Eq, Show)
