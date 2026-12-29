{-# LANGUAGE Safe #-}

module Parun.Types.ManaAddition where

import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaRider as ManaRider
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.WhenSpent as WhenSpent

-- | CR 106.3 / 106.4: "this player adds this much mana, decided this way".
--
-- The player is a PlayerRef and not a PlayerScope, since only a PlayerRef can
-- name a binding slot (Shizuko, Caller of Autumn). The codec DEFAULTS it to
-- @Relative You@.
--
-- The COUNT is a field rather than that many AddMana effects because "two mana
-- of any one color they choose" (Stadium Vendors) is one CR 105.4 choice, where
-- two effects would ask twice.
--
-- The RESTRICTION and the RIDER (Parun.Types.ManaRider) belong to the
-- instruction and are copied onto every unit it adds (CR 106.6a). So does the
-- RETENTION: Shizuko's "they don't lose THIS mana" names these units, where
-- Parun.Types.PlayerEffect.DontLoseUnspentMana covers a player's whole pool.
data ManaAddition = MkManaAddition
  { player :: PlayerRef.PlayerRef,
    production :: ManaProduction.ManaProduction,
    -- | CR 106.3: how many mana this ONE instruction adds, all of the type its
    -- production decides, read off the board as it is carried out (Cabal
    -- Coffers). The codec defaults it to @Literal 1@.
    count :: Quantity.Quantity,
    retention :: ManaRetention.ManaRetention,
    -- | CR 106.6: what the mana this instruction adds may be spent on, stamped
    -- onto every unit it produces (Parun.Types.ManaUnit.restrictions). Nothing is
    -- the unrestricted default every printing but a CR 106.6 one means.
    restriction :: Maybe ManaRestriction.ManaRestriction,
    -- | CR 106.6's other shape, riding this instruction for the same reason and
    -- stamped onto every unit alongside the restriction
    -- (Parun.Types.ManaUnit.rider): what the mana DOES to the spell it is spent
    -- on, as opposed to what it may be spent on at all. Boseiju, Who Shelters
    -- All prints this and no restriction, Mishra's Workshop a restriction and no
    -- rider, and Delighted Halfling both.
    rider :: Maybe ManaRider.ManaRider,
    -- | CR 106.6's third shape: a delayed triggered ability that triggers when
    -- this mana is spent to cast a spell (Pyromancer's Goggles) or to activate
    -- an ability (Sunken Palace), created once
    -- for each mana produced (CR 106.6a) as Parun.Types.ManaUnit.spendTrigger.
    whenSpent :: Maybe WhenSpent.WhenSpent,
    -- | CR 608.2c / 105.4: the colours of the mana this instruction adds
    -- become its source's chosen colours, for the "that color" a later
    -- instruction reads (Foraging Wickermaw).
    choosesColor :: Bool
  }
  deriving (Eq, Ord, Show)
