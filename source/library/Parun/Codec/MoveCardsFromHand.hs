{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.MoveCardsFromHand where

import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.Codec.CostDestination as CostDestination
import qualified Parun.Codec.Filter as Filter
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostAmount as CostAmount.Type
import qualified Parun.Types.CostDestination as CostDestination.Type
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand

-- | A bare object keyed by the record's field names. @destination@ defaults to
-- exile, which every card but Leashling, Hidden Retreat and Penance prints. The
-- keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (MoveCardsFromHand.MoveCardsFromHand keyword)
codec keywordCodec = Fields.objectWith printed $ do
  count <- Fields.required "count" CostAmount.codec MoveCardsFromHand.count
  whichCards <- Fields.required "whichCards" (Filter.codec keywordCodec) MoveCardsFromHand.whichCards
  destination <- Fields.defaulted "destination" CostDestination.Type.Exile CostDestination.codec MoveCardsFromHand.destination
  pure MoveCardsFromHand.MkMoveCardsFromHand {MoveCardsFromHand.count = count, MoveCardsFromHand.whichCards = whichCards, MoveCardsFromHand.destination = destination}

-- Unprinted: a cost putting cards from a hand on the bottom of a library, or
-- more than one on top (MTGJSON AtomicCards, 2026-12-10, a cost "Put ... from
-- your hand on (top|the bottom) of your library": Hidden Retreat, Leashling
-- and Penance, one card on top each). Parun.Engine.Cost.payComponent moves the
-- one card alone, with no CR 401.4 order to ask; a printing refuting this
-- needs that order.
--
-- Refused: a hand to a hand, which moves nothing: a card in a hand is in its
-- owner's (CR 400.3), the very hand this destination names.
printed :: MoveCardsFromHand.MoveCardsFromHand keyword -> Either Text.Text (MoveCardsFromHand.MoveCardsFromHand keyword)
printed move = case (MoveCardsFromHand.destination move, MoveCardsFromHand.count move) of
  (CostDestination.Type.Hand, _) -> Left (Text.pack "MoveCardsFromHand: Hand is not supported")
  (CostDestination.Type.LibraryBottom, _) -> Left (Text.pack "MoveCardsFromHand: LibraryBottom is unprinted and not supported")
  (CostDestination.Type.LibraryTop, amount) | amount /= CostAmount.Type.Fixed 1 -> Left (Text.pack "MoveCardsFromHand: more than one card on top is unprinted and not supported")
  _ -> Right move
