{-# LANGUAGE Safe #-}

module Parun.Codec.SetHalfLocked where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SetHalfLocked as SetHalfLocked

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's SetHalfLocked arm.
codec :: Codec.Codec SetHalfLocked.SetHalfLocked
codec =
  Fields.object $
    SetHalfLocked.MkSetHalfLocked
      <$> Fields.required "every" Common.boolean SetHalfLocked.every
      <*> Fields.required "locked" Common.boolean SetHalfLocked.locked
      <*> Fields.required "ref" ObjectRef.codec SetHalfLocked.ref
