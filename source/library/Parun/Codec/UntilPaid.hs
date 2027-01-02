{-# LANGUAGE Safe #-}

module Parun.Codec.UntilPaid where

import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.DurationEvent as DurationEvent
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.UntilPaid as UntilPaid

-- | The default payer is CR 109.5's "you", the Licid wording.
codec :: Codec.Codec UntilPaid.UntilPaid
codec =
  Fields.object $
    UntilPaid.MkUntilPaid
      <$> Fields.defaulted "payer" (PlayerRef.Type.Relative PlayerRelation.You) PlayerRef.codec UntilPaid.payer
      <*> Fields.defaulted "cost" Nothing (Common.maybe (Cost.codec Keyword.codec)) UntilPaid.cost
      <*> Fields.defaulted "orEvent" Nothing (Common.maybe DurationEvent.codec) UntilPaid.orEvent
