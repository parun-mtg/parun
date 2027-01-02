{-# LANGUAGE Safe #-}

module Parun.Codec.Transform where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Transform as Transform

-- | A transform whose third side is given. One with none is refused here:
-- Parun.Codec.Effect writes it as its bare ObjectRef.
codec :: (Typeable.Typeable card, Eq card) => Codec.Codec card -> Codec.Codec (Transform.Transform card)
codec cardCodec =
  Fields.objectWith (\x -> if Maybe.isNothing (Transform.into x) then Left (Text.pack "TransformInto: no third side; write a Transform") else Right x) $
    Transform.MkTransform
      <$> Fields.required "ref" ObjectRef.codec Transform.ref
      <*> Fields.defaulted "into" Nothing (Common.maybe cardCodec) Transform.into
