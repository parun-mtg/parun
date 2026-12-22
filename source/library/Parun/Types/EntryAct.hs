{-# LANGUAGE Safe #-}

module Parun.Types.EntryAct where

import qualified Parun.Types.SacrificeCause as SacrificeCause

-- | What an as-enters effect does to the permanents it takes
-- (Parun.Types.ActOnPermanents).
data EntryAct
  = -- | CR 614.1c / 701.21a / Shimatsu the Bloodcloaked: its controller sacrifices them.
    --
    -- Unprinted: Devour written by a card, a devouring sacrifice without the
    -- keyword. Parun.EffectLintSpec's "no card writes a devour sacrifice" keeps
    -- it out of card data.
    Sacrifice SacrificeCause.SacrificeCause
  | -- | CR 614.1c / 122.1 / Sin, Unending Cataclysm: remove every counter from them.
    RemoveCounters
  deriving (Eq, Ord, Show)
