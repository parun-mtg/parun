{-# LANGUAGE Safe #-}

module Parun.Codec.HexproofExemption where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Untargetable as Untargetable
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.HexproofExemption as HexproofExemption
import qualified Parun.Types.Untargetable as Untargetable.Type

codec :: Codec.Codec HexproofExemption.HexproofExemption
codec =
  Fields.object $
    HexproofExemption.MkHexproofExemption
      <$> Fields.required "permanents" (Filter.codec Keyword.codec) HexproofExemption.permanents
      <*> Fields.defaulted "players" False Common.boolean HexproofExemption.players
      <*> Fields.defaulted "waives" Untargetable.Type.Hexproof Untargetable.codec HexproofExemption.waives
