{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardCards where

import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.ObjectCount as ObjectCount
import qualified Parun.Codec.Trait as Trait
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.ObjectCount as ObjectCount.Type

-- | A bare object keyed by the record's field names, Parun.Codec.MoveCardsFromGraveyard's
-- shape. The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
--
-- Unprinted: @sharing@ on a discard of every card or at random. It is refused,
-- and Parun.Codec.DiscardCardsSpec's "rejects sharing" proves the refusal.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (DiscardCards.DiscardCards keyword)
codec keywordCodec = Fields.objectWith sharingIsPrinted $ do
  count <- Fields.required "count" ObjectCount.codec DiscardCards.count
  whichCards <- Fields.required "whichCards" (Filter.codec keywordCodec) DiscardCards.whichCards
  selection <- Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec DiscardCards.selection
  sharing <- Fields.optional "sharing" Trait.codec DiscardCards.sharing
  pure DiscardCards.MkDiscardCards {DiscardCards.count = count, DiscardCards.whichCards = whichCards, DiscardCards.selection = selection, DiscardCards.sharing = sharing}

sharingIsPrinted :: DiscardCards.DiscardCards keyword -> Either Text.Text (DiscardCards.DiscardCards keyword)
sharingIsPrinted discard = case (DiscardCards.sharing discard, DiscardCards.count discard, DiscardCards.selection discard) of
  (Nothing, _, _) -> Right discard
  (Just _, ObjectCount.Type.Exactly _, CardSelection.Type.ByChoice) -> Right discard
  _ -> Left (Text.pack "DiscardCards: sharing on a discard of every card or at random is unprinted and not supported")
