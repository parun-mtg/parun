module Parun.Types.AlternativeActivationCost where

import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.TurnScope as TurnScope

-- | The payload of Parun.Types.PlayerEffect's AlternativeActivationCost arm:
-- Kíli the Resourceful's "you may pay {0} rather than pay the equip cost of the
-- first equip ability you activate each turn", New Perspectives' "pay {0} rather
-- than pay cycling costs". CR 118.9 through CR 602.2b: the player may announce
-- this cost at CR 601.2b in place of the [cost] the keyword states, keeping the
-- components its rule adds (CR 702.29a's discard), and CR 118.9d then applies
-- increases and reductions to it.
data AlternativeActivationCost = MkAlternativeActivationCost
  { -- | The rule 702 keyword whose ability it replaces the cost of -- "the
    -- EQUIP cost", compared through Parun.Types.ActivatedAbility.keyword.
    grantedBy :: KeywordDesignator.KeywordDesignator Keyword.Keyword,
    -- | "Of the FIRST equip ability you activate each turn", read exactly as
    -- Parun.Types.CostModifier.onlyNth's first is. Nothing is every matching
    -- activation.
    onlyFirst :: Maybe TurnScope.TurnScope,
    -- | What is paid instead of the keyword's stated cost: the {0}.
    cost :: ManaCost.ManaCost
  }
  deriving (Eq, Ord, Show)
