{-# LANGUAGE Safe #-}

module Parun.Types.ManaAddition where

import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaRider as ManaRider
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.WhenSpent as WhenSpent

-- | CR 106.3 / 106.4: this player adds this much mana, decided this way. The
-- retention, restriction and rider are copied onto every unit added
-- (CR 106.6a).
--
-- `count` and not that many AddMana effects: "two mana of any one color" is one
-- CR 105.4 choice.
data ManaAddition = MkManaAddition
  { player :: PlayerRef.PlayerRef,
    production :: ManaProduction.ManaProduction,
    -- | CR 106.3: how many mana, all of the type `production` decides, read as it is carried out.
    count :: Quantity.Quantity,
    retention :: ManaRetention.ManaRetention,
    -- | CR 106.6: what the mana may be spent on, Nothing for anything.
    restriction :: Maybe ManaRestriction.ManaRestriction,
    -- | CR 106.6: what the mana does to the spell or ability it is spent on.
    rider :: Maybe ManaRider.ManaRider,
    -- | CR 106.6: a delayed trigger on this mana being spent, one per mana produced (CR 106.6a).
    whenSpent :: Maybe WhenSpent.WhenSpent,
    -- | CR 608.2c / 105.4: its colours become the source's chosen ones, for a later "that color".
    choosesColor :: Bool
  }
  deriving (Eq, Ord, Show)
