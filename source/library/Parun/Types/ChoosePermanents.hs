{-# LANGUAGE Safe #-}

module Parun.Types.ChoosePermanents where

import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2d's choice in a shared zone, bound for a later instruction to act on.
data ChoosePermanents = MkChoosePermanents
  { permanents :: ChosenPermanents.ChosenPermanents,
    -- | Where the chosen permanents are bound, as a group; unbound when none was chosen.
    slot :: SlotName.SlotName,
    -- | CR 700.3: who then picks one of two piles, which is bound; Nothing binds the pick itself.
    pileChooser :: Maybe PlayerRef.PlayerRef,
    -- | CR 700.3: where the matching permanents left out of `slot` are bound, the other pile.
    rest :: Maybe SlotName.SlotName,
    -- | CR 607.2d: whether the pick is also recorded on the source (ObjectChoices.objects).
    linked :: Bool,
    -- | CR 608.2d: what is later done with the pick; a permanent barred from that isn't offered.
    act :: Maybe PickedAct.PickedAct,
    -- | Shown to its chooser alone despite CR 101.4b (CR 101.1), until an enclosing ForEach ends.
    secret :: Bool
  }
  deriving (Eq, Ord, Show)
