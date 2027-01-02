{-# LANGUAGE Safe #-}

module Parun.Codec.ManaR where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaFilter as ManaFilter
import qualified Parun.Codec.ManaInstead as ManaInstead
import qualified Parun.Codec.ManaProducer as ManaProducer
import qualified Parun.Codec.ManaScale as ManaScale
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ManaFilter as ManaFilter.Type
import qualified Parun.Types.ManaProducer as ManaProducer.Type
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.ManaScale as ManaScale.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type

codec :: Codec.Codec ManaR.ManaR
codec =
  Fields.object $
    ManaR.MkManaR
      <$> Fields.required "matching" (Filter.codec Keyword.codec) ManaR.matching
      <*> Fields.defaulted "produces" Nothing (Common.maybe ManaInstead.codec) ManaR.produces
      <*> Fields.defaulted "amount" ManaScale.Type.Keeps ManaScale.codec ManaR.amount
      <*> Fields.defaulted "atLeast" Nothing (Common.maybe Common.natural) ManaR.atLeast
      <*> Fields.defaulted "producer" ManaProducer.Type.TappedForMana ManaProducer.codec ManaR.producer
      <*> Fields.defaulted "player" PlayerRelation.Type.AnyPlayer PlayerRelation.codec ManaR.player
      <*> Fields.defaulted "which" ManaFilter.Type.Any ManaFilter.codec ManaR.which
      <*> Fields.defaulted "everyone" False Common.boolean ManaR.everyone
