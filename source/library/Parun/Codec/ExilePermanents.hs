{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ExilePermanents where

import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.Zone as Zone.Type

-- | A bare object keyed by the record's field names, Parun.Codec.TapPermanents'
-- shape. The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
-- @zone@ defaults to Food Chain's Battlefield.
--
-- Unprinted: a @zone@ other than Battlefield or Stack. It is refused, and
-- Parun.Codec.ExilePermanentsSpec's "rejects a zone" proves the refusal.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ExilePermanents.ExilePermanents keyword)
codec keywordCodec = Fields.objectWith zoneIsPrinted $ do
  count <- Fields.required "count" Common.natural ExilePermanents.count
  whichPermanents <- Fields.required "whichPermanents" (Filter.codec keywordCodec) ExilePermanents.whichPermanents
  zone <- Fields.defaulted "zone" Zone.Type.Battlefield Zone.codec ExilePermanents.zone
  pure ExilePermanents.MkExilePermanents {ExilePermanents.count = count, ExilePermanents.whichPermanents = whichPermanents, ExilePermanents.zone = zone}

zoneIsPrinted :: ExilePermanents.ExilePermanents keyword -> Either Text.Text (ExilePermanents.ExilePermanents keyword)
zoneIsPrinted exile
  | elem (ExilePermanents.zone exile) [Zone.Type.Battlefield, Zone.Type.Stack] = Right exile
  | otherwise = Left (Text.pack "ExilePermanents: a zone other than Battlefield or Stack is unprinted and not supported")
