{-# LANGUAGE Safe #-}

module Parun.Types.FlashPermission where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.PermissionCost as PermissionCost

-- | The payload of Parun.Types.CastingPermission's CastAsThoughItHadFlash arm:
-- when a card may be cast as though it had flash (CR 601.3c / 601.3d), and what
-- a cast using the permission owes. A cast not using it owes none of that.
data FlashPermission = MkFlashPermission
  { -- | What it holds under, judged on the declared costs (CR 702.194b) and targets (CR 601.2c).
    condition :: Maybe Condition.Condition,
    -- | The additional cost's mana (CR 601.2f).
    additionalMana :: Maybe ManaCost.ManaCost,
    -- | The additional cost's other components (CR 601.2f).
    additionalCosts :: [CostComponent.CostComponent Keyword.Keyword],
    -- | The delayed ability (CR 603.7g) a cast when no sorcery could be cast (CR 307.5a) creates.
    outsideSorceryTiming :: Maybe AbilityName.AbilityName,
    -- | What a cast using the permission pays rather than the mana cost (CR 118.9).
    alternativeCost :: Maybe PermissionCost.PermissionCost
  }
  deriving (Eq, Ord, Show)

-- | The permission stating nothing: unconditioned and free.
plain :: FlashPermission
plain =
  MkFlashPermission
    { condition = Nothing,
      additionalMana = Nothing,
      additionalCosts = [],
      outsideSorceryTiming = Nothing,
      alternativeCost = Nothing
    }
