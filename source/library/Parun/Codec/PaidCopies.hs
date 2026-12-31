{-# LANGUAGE Safe #-}

module Parun.Codec.PaidCopies where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Cost as Cost
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PaidCopies as PaidCopies

-- | A bare object keyed by the record's field names. The keyword codec is a
-- PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (PaidCopies.PaidCopies keyword)
codec keywordCodec =
  Fields.object $
    PaidCopies.MkPaidCopies
      <$> Fields.required "cost" (Cost.codec keywordCodec) PaidCopies.cost
      <*> Fields.defaulted "nonlegendary" False Common.boolean PaidCopies.nonlegendary
