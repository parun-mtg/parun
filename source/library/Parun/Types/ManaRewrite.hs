{-# LANGUAGE Safe #-}

module Parun.Types.ManaRewrite where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 106.12b / 616.1: one outcome the ManaR rows applying to a production can
-- reach (Parun.Engine.Replacement.manaRewrites).
data ManaRewrite = MkManaRewrite
  { -- | In the order applied, each rewriting the units its filter admits; empty
    -- keeps every type.
    retypes :: [(ManaFilter.ManaFilter, ManaType.ManaType)],
    -- | Fixed by the last row that fixes one; Nothing keeps it.
    amount :: Maybe Natural.Natural,
    -- | What the rows applied since multiply the amount by.
    factor :: Natural.Natural,
    -- | CR 109.5: who chose the type, where it is not the player producing the
    -- mana (Pulse of Llanowar's "a color of your choice").
    chooser :: Maybe PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
