{-# LANGUAGE Safe #-}

module Parun.Codec.OrElseLoop where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.OrElseLoop as OrElseLoop

-- | Both keys are required: a loop over nothing named, or with no name for its
-- member, is an author's mistake.
codec :: Codec.Codec OrElseLoop.OrElseLoop
codec =
  Fields.object $
    OrElseLoop.MkOrElseLoop
      <$> Fields.required "members" SlotName.codec OrElseLoop.members
      <*> Fields.required "slot" SlotName.codec OrElseLoop.slot
