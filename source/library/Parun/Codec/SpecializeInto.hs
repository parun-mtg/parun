{-# LANGUAGE Safe #-}

module Parun.Codec.SpecializeInto where

import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SpecializeInto as SpecializeInto

-- | @form@ is defaulted, so "it unspecializes" writes only @ref@.
codec :: Codec.Codec SpecializeInto.SpecializeInto
codec =
  Fields.object $
    SpecializeInto.MkSpecializeInto
      <$> Fields.required "ref" ObjectRef.codec SpecializeInto.ref
      <*> Fields.defaulted "form" Nothing (Common.maybe CardName.codec) SpecializeInto.form
