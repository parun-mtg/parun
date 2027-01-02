{-# LANGUAGE Safe #-}

module Parun.Codec.BecomeCopy where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CopyException as CopyException
import qualified Parun.Codec.CopyOriginal as CopyOriginal
import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BecomeCopy as BecomeCopy

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's BecomeCopy arm. @exceptions@ is defaulted for
-- Parun.Codec.AsCopy's reason: CR 707.9's "except ..." clause is absent from most
-- printings, @newTargets@ and @exchange@ for the same reason, and @duration@ is optional for the same reason -- most copy effects
-- state none.
codec :: (Eq card, Typeable.Typeable card, Typeable.Typeable ability, Eq ability) => Codec.Codec card -> Codec.Codec ability -> Codec.Codec (BecomeCopy.BecomeCopy card ability)
codec cardCodec abilityCodec =
  Fields.object $
    BecomeCopy.MkBecomeCopy
      <$> Fields.required "original" (CopyOriginal.codec cardCodec) BecomeCopy.original
      <*> Fields.required "subject" ObjectRef.codec BecomeCopy.subject
      <*> Fields.defaulted "duration" Nothing (Common.maybe Duration.codec) BecomeCopy.duration
      <*> Fields.defaulted "exceptions" [] (Common.list (CopyException.codec Quantity.codec abilityCodec)) BecomeCopy.exceptions
      <*> Fields.defaulted "newTargets" False Common.boolean BecomeCopy.newTargets
      <*> Fields.defaulted "exchange" False Common.boolean BecomeCopy.exchange
