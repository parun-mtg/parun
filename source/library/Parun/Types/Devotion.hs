{-# LANGUAGE Safe #-}

module Parun.Types.Devotion where

import qualified Parun.Types.DevotionColors as DevotionColors
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Quantity's Devotion arm (CR 700.5): whose
-- devotion, and to which colour or colours.
--
-- DevotionColors.Listed holds a SET because devotion to two colours counts a
-- hybrid symbol that is both of them ONCE, where summing two single-colour
-- readings would double it. An empty set reads 0.
data Devotion = MkDevotion
  { player :: PlayerRef.PlayerRef,
    colors :: DevotionColors.DevotionColors
  }
  deriving (Eq, Ord, Show)
