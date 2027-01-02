{-# LANGUAGE Safe #-}

module Parun.Codec.EntryFlip where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.EntryOption as EntryOption
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntryFlip as EntryFlip

-- | Both keys are REQUIRED: CR 705.1's coin comes up one way or the other, so a
-- card that named only one face would leave the engine nothing to apply on the
-- other.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (EntryFlip.EntryFlip ability)
codec abilityCodec =
  Fields.object $
    EntryFlip.MkEntryFlip
      <$> Fields.required "heads" (EntryOption.codec abilityCodec) EntryFlip.heads
      <*> Fields.required "tails" (EntryOption.codec abilityCodec) EntryFlip.tails
