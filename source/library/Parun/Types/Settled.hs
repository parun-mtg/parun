{-# LANGUAGE Safe #-}

module Parun.Types.Settled where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2c: what one instruction settles that a later mana addition of the
-- same ability can read (Parun.Engine.ManaAbility.settles).
data Settled
  = -- | A slot, to exactly the objects the reference names, and whether it reveals them (CR 701.20a).
    Objects SlotName.SlotName ObjectRef.ObjectRef Bool
  | -- | The source's chosen colors, this many, of the list's where there is one (CR 105.4, 607.2d).
    Colors ChooseBetween.ChooseBetween (Maybe (NonEmpty.NonEmpty Color.Color))
  | -- | The counters put on permanents (CR 122.6).
    CountersPut PutCounters.PutCounters
  | -- | The counters taken off permanents, and their number where a slot tallies it (CR 122.1).
    CountersRemoved RemoveCounters.RemoveCounters
  | -- | The sticker put on an object (CR 123.3).
    StickerPut PutSticker.PutSticker
  deriving (Eq, Ord, Show)
