{-# LANGUAGE Safe #-}

module Parun.Types.ActivationProhibition where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Keyword as Keyword

-- | CR 602.5 / CR 101.2: one printed prohibition on activating an object's
-- activated abilities, all of them or some.
--
-- NOT a Parun.Types.Modification: CR 613.11 puts it outside the layer system,
-- and losing the ability is observably different from being unable to activate
-- it.
--
-- Gathered LIVE at every activation window and never captured, by
-- Parun.Engine.ActivationProhibition, the only rules module that may interpret
-- this type.
data ActivationProhibition = MkActivationProhibition
  { -- | Whose activated abilities can't be activated, re-derived at every window.
    affected :: Affected.Affected,
    -- | Which of the object's activated abilities it reaches (CR 605.1a's kind, CR 107.5's {T}).
    criteria :: ActivationCriteria.ActivationCriteria Keyword.Keyword,
    -- | CR 116.2d: the stating ability's name, by which it is ignored or removed (CR 613.1f).
    name :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)
