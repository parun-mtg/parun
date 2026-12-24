{-# LANGUAGE Safe #-}

module Parun.Codec.Exert where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Filter as Filter
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Exert as Exert

-- | A bare object keyed by the record's field names, each defaulted. The keyword
-- codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (Exert.Exert keyword)
codec keywordCodec =
  Fields.object $
    Exert.MkExert
      <$> Fields.defaulted "gate" Nothing (Common.maybe (Filter.codec keywordCodec)) Exert.gate
      <*> Fields.defaulted "linked" Nothing (Common.maybe AbilityName.codec) Exert.linked
