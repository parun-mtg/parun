{-# LANGUAGE Safe #-}

module Parun.Codec.MeldSource where

import qualified Parun.Codec.ComponentCard as ComponentCard
import qualified Parun.Codec.PrintingId as PrintingId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.MeldSource as MeldSource

-- | Common.nonEmpty rejects an empty array, so the wire cannot describe a
-- melded permanent that no card represents.
codec :: Codec.Codec MeldSource.MeldSource
codec =
  Fields.object $
    MeldSource.MkMeldSource
      <$> Fields.required "result" PrintingId.codec MeldSource.result
      <*> Fields.required "components" (Common.nonEmpty ComponentCard.codec) MeldSource.components
