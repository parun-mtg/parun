{-# LANGUAGE Safe #-}

module Parun.Codec.ContinuousEffect where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Expiry as Expiry
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.Modification as Modification
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.TextBox as TextBox
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ContinuousEffect as ContinuousEffect

-- | The card codec is a PARAMETER, the shape Parun.Codec.Face and
-- Parun.Codec.Quotient take, because the type is parametric in the card for
-- Parun.Types.StaticAbility's reason. The modification is instantiated at a
-- GRANTED ability, the wider of the two widths, since StaticAbility.lingers hands
-- a static ability's own modification over here.
codec ::
  (Typeable.Typeable card, Eq card) =>
  Codec.Codec card ->
  Codec.Codec (ContinuousEffect.ContinuousEffect card)
codec cardCodec =
  Fields.object $
    ContinuousEffect.MkContinuousEffect
      <$> Fields.required "source" ObjectId.codec ContinuousEffect.source
      <*> Fields.required "timestamp" Timestamp.codec ContinuousEffect.timestamp
      <*> Fields.required "expiry" Expiry.codec ContinuousEffect.expiry
      <*> Fields.required "modification" (Modification.codec (GrantedAbility.codec cardCodec)) ContinuousEffect.modification
      <*> Fields.required "affected" Affected.codec ContinuousEffect.affected
      <*> Fields.defaulted "textBoxes" Nothing (Common.maybe (Common.naturalMap ObjectId.codec TextBox.codec)) ContinuousEffect.textBoxes
