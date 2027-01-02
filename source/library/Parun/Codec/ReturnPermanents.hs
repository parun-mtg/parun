{-# LANGUAGE Safe #-}

module Parun.Codec.ReturnPermanents where

import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.Zone as Zone.Type

-- | A bare object keyed by the record's field names, Parun.Codec.TapPermanents'
-- shape. The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
--
-- Unprinted: an @into@ other than Hand or Library. It is refused, and
-- Parun.Codec.ReturnPermanentsSpec's "rejects a zone" proves the refusal.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ReturnPermanents.ReturnPermanents keyword)
codec keywordCodec =
  Fields.objectWith zoneIsPrinted $
    ReturnPermanents.MkReturnPermanents
      <$> Fields.required "count" CostAmount.codec ReturnPermanents.count
      <*> Fields.required "whichPermanents" (Filter.codec keywordCodec) ReturnPermanents.whichPermanents
      <*> Fields.defaulted "into" Zone.Type.Hand Zone.codec ReturnPermanents.into

zoneIsPrinted :: ReturnPermanents.ReturnPermanents keyword -> Either Text.Text (ReturnPermanents.ReturnPermanents keyword)
zoneIsPrinted returned
  | Foldable.elem (ReturnPermanents.into returned) [Zone.Type.Hand, Zone.Type.Library] = Right returned
  | otherwise = Left (Text.pack "ReturnPermanents: a zone other than Hand or Library is unprinted and not supported")
