{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.Repeat where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Again as Again
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.PayGate as PayGate
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Repeat as Repeat

-- | A bare object keyed by the record's field names, as Parun.Codec.RepeatIf's
-- are; the gate, the other chooser, ifAgain and the pay gate are ELIDED when absent, and `across` defaults to none. The effect codec is a parameter for
-- Parun.Codec.ForEach's reason.
codec ::
  (Typeable.Typeable effect, Eq effect) =>
  Codec.Codec effect ->
  Codec.Codec (Repeat.Repeat effect)
codec effectCodec = Fields.object $ do
  again <- Fields.required "again" Again.codec Repeat.again
  body <- Fields.required "body" (Common.seq effectCodec) Repeat.body
  gate <- Fields.defaulted "gate" Nothing (Common.maybe Condition.codec) Repeat.gate
  otherChooser <- Fields.defaulted "otherChooser" Nothing (Common.maybe PlayerRef.codec) Repeat.otherChooser
  ifAgain <- Fields.defaulted "ifAgain" Seq.empty (Common.seq effectCodec) Repeat.ifAgain
  payGate <- Fields.defaulted "payGate" Nothing (Common.maybe PayGate.codec) Repeat.payGate
  across <- Fields.defaulted "across" Set.empty (Common.set SlotName.codec) Repeat.across
  pure
    Repeat.MkRepeat
      { Repeat.again = again,
        Repeat.body = body,
        Repeat.gate = gate,
        Repeat.otherChooser = otherChooser,
        Repeat.ifAgain = ifAgain,
        Repeat.payGate = payGate,
        Repeat.across = across
      }
