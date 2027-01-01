{-# LANGUAGE Safe #-}

module Parun.Codec.SubtypesAre where

import qualified Parun.Codec.Reference as Reference
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SubtypesAre as SubtypesAre

-- | Subtypes as bare names, as Parun.Codec.TypesAre spells card types.
codec :: Codec.Codec SubtypesAre.SubtypesAre
codec =
  Fields.object $
    SubtypesAre.MkSubtypesAre
      <$> Fields.required "object" Reference.codec SubtypesAre.object
      <*> Fields.required "subtypes" (Common.set Subtype.codec) SubtypesAre.subtypes
