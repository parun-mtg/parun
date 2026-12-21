{-# LANGUAGE Safe #-}

module Parun.Codec.CounteringR where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ControllerRelation as ControllerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CounteringR as CounteringR

-- | The effect codec is a PARAMETER, Parun.Codec.DamageR's reason.
codec ::
  (Typeable.Typeable effect) =>
  Codec.Codec effect ->
  Codec.Codec (CounteringR.CounteringR effect)
codec effectCodec =
  Fields.object $
    CounteringR.MkCounteringR
      <$> Fields.required "whose" ControllerRelation.codec CounteringR.whose
      <*> Fields.required "instead" (Common.seq effectCodec) CounteringR.instead
