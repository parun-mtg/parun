{-# LANGUAGE Safe #-}

module Parun.Codec.StackPlacement where

import qualified Parun.Codec.Label as Label
import qualified Parun.Codec.Placement as Placement
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.StackPlacement as StackPlacement

-- | A placement's keys beside its `owner`'s, in one object.
codec :: Codec.Codec StackPlacement.StackPlacement
codec =
  Fields.object $
    StackPlacement.MkStackPlacement
      <$> Fields.required "owner" Label.codec StackPlacement.owner
      <*> Fields.contramap StackPlacement.placement Placement.fields
