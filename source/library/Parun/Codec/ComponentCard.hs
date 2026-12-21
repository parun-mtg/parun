{-# LANGUAGE Safe #-}

module Parun.Codec.ComponentCard where

import qualified Parun.Codec.CardIdentity as CardIdentity
import qualified Parun.Codec.PrintingId as PrintingId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ComponentCard as ComponentCard

codec :: Codec.Codec ComponentCard.ComponentCard
codec =
  Fields.object $
    ComponentCard.MkComponentCard
      <$> Fields.required "printing" PrintingId.codec ComponentCard.printing
      <*> Fields.defaulted "identity" Nothing (Common.maybe CardIdentity.codec) ComponentCard.identity
      <*> Fields.defaulted "duplicate" Nothing (Common.maybe ProjectedCharacteristics.codec) ComponentCard.duplicate
