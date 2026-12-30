{-# LANGUAGE Safe #-}

module Parun.Types.TriggeredAbility where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.Zone as Zone

-- | CR 603.1 / 700.2b / 603.3c: "[condition], [effect]", modal-capable.
data TriggeredAbility card ability = MkTriggeredAbility
  { condition :: TriggerCondition.TriggerCondition,
    modal :: Modal.Modal card ability,
    -- | CR 603.4: the intervening "if", checked as it triggers and, by `checked`, on resolution.
    intervening :: Maybe Condition.Condition,
    -- | CR 603.4: whether `intervening` is checked again on resolution (Quakebringer's isn't).
    checked :: InterveningCheck.InterveningCheck,
    -- | The name another clause of the same card uses to refer to it, if any (CR 613.1f).
    name :: Maybe AbilityName.AbilityName,
    -- | A once-only rider (CR 603.2h): the condition still matches, and the ability declines.
    limit :: TriggerLimit.TriggerLimit,
    -- | CR 113.6b: the zones it states it functions in; empty leaves CR 113.6's default.
    functionsFrom :: Set.Set Zone.Zone,
    -- | CR 702: the keyword whose rules minted this ability; Nothing for one a card prints.
    keyword :: Maybe Keyword.Keyword,
    -- | CR 603.2: amounts the trigger event fixes, read as it triggers and bound for the effect.
    fixed :: [BindAmount.BindAmount]
  }
  deriving (Eq, Ord, Show)
