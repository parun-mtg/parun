{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseCounterKind where

import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChooseCounterKind as ChooseCounterKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The chooser is ELIDED when it is you, as Parun.Codec.ChooseNumber's is.
codec :: Codec.Codec ChooseCounterKind.ChooseCounterKind
codec =
  Fields.object $
    ChooseCounterKind.MkChooseCounterKind
      <$> Fields.required "slot" SlotName.codec ChooseCounterKind.slot
      <*> Fields.defaulted "among" Nothing (Common.maybe (Common.nonEmpty (CounterKind.codec Keyword.codec))) ChooseCounterKind.among
      <*> Fields.defaulted "chooser" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec ChooseCounterKind.chooser
