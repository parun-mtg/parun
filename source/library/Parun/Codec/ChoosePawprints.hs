{-# LANGUAGE Safe #-}

module Parun.Codec.ChoosePawprints where

import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChoosePawprints as ChoosePawprints

-- | Rejects a mode worth no pawprints (CR 700.2i), Parun.Types.ChoosePawprints'
-- invariant.
codec :: Codec.Codec ChoosePawprints.ChoosePawprints
codec =
  let check cp =
        if Foldable.elem 0 (ChoosePawprints.pawprints cp)
          then Left (Text.pack "ChoosePawprints: a mode must be worth at least one pawprint")
          else Right cp
   in Fields.objectWith check $
        ChoosePawprints.MkChoosePawprints
          <$> Fields.required "most" Quantity.codec ChoosePawprints.most
          <*> Fields.required "pawprints" (Common.seq Common.natural) ChoosePawprints.pawprints
          <*> Fields.defaulted "repeats" False Common.boolean ChoosePawprints.repeats
          <*> Fields.defaulted "exact" False Common.boolean ChoosePawprints.exact
          <*> Fields.defaulted "uncounted" 0 Common.natural ChoosePawprints.uncounted
