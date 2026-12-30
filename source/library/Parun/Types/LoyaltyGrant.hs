{-# LANGUAGE Safe #-}

module Parun.Types.LoyaltyGrant where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LoyaltyClause as LoyaltyClause

-- | CR 606.3 relaxed by an effect: the player may activate the loyalty abilities
-- of a matching permanent past that clause of the rule.
data LoyaltyGrant = MkLoyaltyGrant
  { relaxes :: LoyaltyClause.LoyaltyClause,
    -- | Which permanents, asked from the effect's source.
    permanents :: Filter.Filter Keyword.Keyword,
    -- | CR 607.5: only the ability of this name, Nothing for all; read beside OncePerTurn alone.
    --
    -- (Comet, Stellar Pup's ruling, 2022-10-07)
    ability :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)
