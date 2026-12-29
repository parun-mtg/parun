{-# LANGUAGE Safe #-}

module Parun.Codec.Cycling where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.Filter as Filter
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Cycling as Cycling

-- | The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (Cycling.Cycling keyword)
codec keywordCodec =
  Fields.object $
    Cycling.MkCycling
      <$> Fields.required "cost" (Cost.codec keywordCodec) Cycling.cost
      <*> Fields.required "searchFor" (Common.maybe (Filter.codec keywordCodec)) Cycling.searchFor
