{-# LANGUAGE Safe #-}

module Parun.Codec.CantSearchLibraries where

import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CantSearchLibraries as CantSearchLibraries

-- | A bare object keyed by the record's field names. Neither scope defaults: an
-- unqualified prohibition writes AnyPlayer twice, so the card states which
-- libraries and which causes it reaches rather than inheriting them.
codec :: Codec.Codec CantSearchLibraries.CantSearchLibraries
codec =
  Fields.object $
    CantSearchLibraries.MkCantSearchLibraries
      <$> Fields.required "library" PlayerScope.codec CantSearchLibraries.library
      <*> Fields.required "cause" PlayerScope.codec CantSearchLibraries.cause
      <*> Fields.defaulted "price" Nothing (Common.maybe ManaCost.codec) CantSearchLibraries.price
