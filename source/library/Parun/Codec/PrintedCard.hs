{-# LANGUAGE Safe #-}

module Parun.Codec.PrintedCard where

import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.PrintingIdentity as PrintingIdentity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PrintedCard as PrintedCard

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec PrintedCard.PrintedCard
codec =
  Fields.object $
    PrintedCard.MkPrintedCard
      <$> Fields.required "name" CardName.codec PrintedCard.name
      <*> Fields.required "identity" PrintingIdentity.codec PrintedCard.identity
