{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.MoveCardsFromGraveyard where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CostDestination as CostDestination
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.ObjectCount as ObjectCount
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.Codec.Trait as Trait
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostDestination as CostDestination.Type
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.ObjectCount as ObjectCount.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope.Type

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be (#1464). @destination@ defaults to exile,
-- which every card but Gurzigost, Anurid Scavenger, Jötun Grunt and Harvest
-- Wurm prints, and @players@ to "your graveyard". The keyword codec is a
-- PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (MoveCardsFromGraveyard.MoveCardsFromGraveyard keyword)
codec keywordCodec = Fields.objectWith printed $ do
  count <- Fields.required "count" ObjectCount.codec MoveCardsFromGraveyard.count
  whichCards <- Fields.required "whichCards" (Filter.codec keywordCodec) MoveCardsFromGraveyard.whichCards
  destination <- Fields.defaulted "destination" CostDestination.Type.Exile CostDestination.codec MoveCardsFromGraveyard.destination
  players <- Fields.defaulted "players" (PlayerScope.Type.Related PlayerRelation.You) PlayerScope.codec MoveCardsFromGraveyard.players
  sharing <- Fields.optional "sharing" Trait.codec MoveCardsFromGraveyard.sharing
  pure MoveCardsFromGraveyard.MkMoveCardsFromGraveyard {MoveCardsFromGraveyard.count = count, MoveCardsFromGraveyard.whichCards = whichCards, MoveCardsFromGraveyard.destination = destination, MoveCardsFromGraveyard.players = players, MoveCardsFromGraveyard.sharing = sharing}

-- Unprinted: a cost putting graveyard cards on top of a library (MTGJSON
-- AtomicCards, 2026-12-10, a cost "Put ... on top of (its owner's|your)
-- library": Hidden Retreat, Leashling and Penance, each a card from a hand).
printed :: MoveCardsFromGraveyard.MoveCardsFromGraveyard keyword -> Either Text.Text (MoveCardsFromGraveyard.MoveCardsFromGraveyard keyword)
--
-- Unprinted: every card of a graveyard sharing a trait (Jötun Grunt's "a single
-- graveyard"), which Parun.Engine.Cost's canPayComponentGiven would offer and
-- its payment refuse.
printed move
  | MoveCardsFromGraveyard.destination move == CostDestination.Type.LibraryTop = Left (Text.pack "MoveCardsFromGraveyard: LibraryTop is unprinted and not supported")
  | MoveCardsFromGraveyard.count move == ObjectCount.Type.Every && Maybe.isJust (MoveCardsFromGraveyard.sharing move) = Left (Text.pack "MoveCardsFromGraveyard: Every with sharing is unprinted and not supported")
  | otherwise = Right move
