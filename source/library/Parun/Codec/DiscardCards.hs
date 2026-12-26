{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardCards where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.DifferentIn as DifferentIn
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.ObjectCount as ObjectCount
import qualified Parun.Codec.Trait as Trait
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.ObjectCount as ObjectCount.Type

-- | A bare object keyed by the record's field names, Parun.Codec.MoveCardsFromGraveyard's
-- shape. The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
--
-- Unprinted: @sharing@ or @differentIn@ on a discard of every card or at random,
-- and the two together. Each is refused, and Parun.Codec.DiscardCardsSpec's
-- "rejects sharing" and "rejects differentIn" prove the refusals.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (DiscardCards.DiscardCards keyword)
codec keywordCodec =
  Fields.objectWith groupIsPrinted $
    DiscardCards.MkDiscardCards
      <$> Fields.required "count" ObjectCount.codec DiscardCards.count
      <*> Fields.required "whichCards" (Filter.codec keywordCodec) DiscardCards.whichCards
      <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec DiscardCards.selection
      <*> Fields.optional "sharing" Trait.codec DiscardCards.sharing
      <*> Fields.defaulted "differentIn" Set.empty (Common.set DifferentIn.codec) DiscardCards.differentIn

groupIsPrinted :: DiscardCards.DiscardCards keyword -> Either Text.Text (DiscardCards.DiscardCards keyword)
groupIsPrinted discard = case (DiscardCards.sharing discard, Set.null (DiscardCards.differentIn discard), DiscardCards.count discard, DiscardCards.selection discard) of
  (Nothing, True, _, _) -> Right discard
  (Just _, False, _, _) -> Left (Text.pack "DiscardCards: sharing beside differentIn is unprinted and not supported")
  (_, _, ObjectCount.Type.Exactly _, CardSelection.Type.ByChoice) -> Right discard
  _ -> Left (Text.pack "DiscardCards: sharing or differentIn on a discard of every card or at random is unprinted and not supported")
