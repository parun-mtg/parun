{-# LANGUAGE Safe #-}

module Parun.Codec.ChoosePlayer where

import qualified Data.Text as Text
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | A bare object keyed by the record's field names. The scope is REQUIRED
-- rather than defaulted: "choose an opponent" and "choose a player" are
-- different printed sentences, and picking one as the default would let the
-- other be written by omission. Refuses a secret choice that isn't linked
-- (ChoosePlayer.secret).
codec :: Codec.Codec ChoosePlayer.ChoosePlayer
codec =
  Fields.objectWith (\choice -> if ChoosePlayer.secret choice && not (ChoosePlayer.linked choice) then Left (Text.pack "ChoosePlayer: a secret choice is linked") else Right choice) $
    ChoosePlayer.MkChoosePlayer
      <$> Fields.required "scope" PlayerScope.codec ChoosePlayer.scope
      <*> Fields.defaulted "who" Nothing (Common.maybe (Filter.codec Keyword.codec)) ChoosePlayer.who
      <*> Fields.required "slot" SlotName.codec ChoosePlayer.slot
      <*> Fields.defaulted "excluding" Nothing (Common.maybe SlotName.codec) ChoosePlayer.excluding
      <*> Fields.defaulted "attaching" Nothing (Common.maybe SlotName.codec) ChoosePlayer.attaching
      <*> Fields.defaulted "linked" False Common.boolean ChoosePlayer.linked
      <*> Fields.defaulted "secret" False Common.boolean ChoosePlayer.secret
      <*> Fields.defaulted "chooser" (PlayerRef.Type.Relative PlayerRelation.You) PlayerRef.codec ChoosePlayer.chooser
      <*> Fields.defaulted "perspective" (PlayerRef.Type.Relative PlayerRelation.You) PlayerRef.codec ChoosePlayer.perspective
