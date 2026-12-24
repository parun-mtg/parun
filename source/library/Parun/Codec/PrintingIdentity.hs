{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingIdentity where

import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec PrintingIdentity.PrintingIdentity
codec =
  Fields.object $
    PrintingIdentity.MkPrintingIdentity
      <$> Fields.required "set" Common.text PrintingIdentity.set
      <*> Fields.required "number" Common.text PrintingIdentity.number
