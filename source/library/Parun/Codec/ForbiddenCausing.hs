{-# LANGUAGE Safe #-}

module Parun.Codec.ForbiddenCausing where

import qualified Parun.Codec.CausedAct as CausedAct
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.Codec.StackObjectKind as StackObjectKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.ForbiddenCausing as ForbiddenCausing

codec :: Codec.Codec ForbiddenCausing.ForbiddenCausing
codec =
  Fields.object $
    ForbiddenCausing.MkForbiddenCausing
      <$> Fields.required "act" CausedAct.codec ForbiddenCausing.act
      <*> Fields.required "cause" PlayerScope.codec ForbiddenCausing.cause
      <*> Fields.defaulted "sourceKind" Nothing (Common.maybe StackObjectKind.codec) ForbiddenCausing.sourceKind
      <*> Fields.defaulted "matching" (Filter.Type.And []) (Filter.codec Keyword.codec) ForbiddenCausing.matching
