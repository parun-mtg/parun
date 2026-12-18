{-# LANGUAGE Safe #-}

module Parun.Types.TopOfGraveyard where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | The cards on top of a graveyard, named by whose graveyard and how many: CR
-- 404.1's ordered pile, read from its top. Parun.Types.TopOfLibrary's depth over
-- the other ordered per-player zone (Phyrexian Grimoire's "the top two cards of
-- your graveyard").
data TopOfGraveyard = MkTopOfGraveyard
  { player :: PlayerRef.PlayerRef,
    count :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
