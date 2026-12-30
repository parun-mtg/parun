{-# LANGUAGE Safe #-}

module Parun.Types.TappedForManaTrigger where

import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TappedPermanent as TappedPermanent

-- | CR 106.12a: which permanent being tapped for mana fires the ability, by
-- whose tap, and for which mana.
data TappedForManaTrigger = MkTappedForManaTrigger
  { permanent :: TappedPermanent.TappedPermanent,
    -- | CR 113.8: the tapping player, read against CR 109.5's "you".
    player :: PlayerRelation.PlayerRelation,
    -- | CR 106.12a: the mana specified; ManaSpecification.AnyMana where the card names none.
    mana :: ManaSpecification.ManaSpecification
  }
  deriving (Eq, Ord, Show)
