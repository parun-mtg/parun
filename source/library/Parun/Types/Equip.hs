{-# LANGUAGE Safe #-}

module Parun.Types.Equip where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.EquipTarget as EquipTarget
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Measure as Measure

-- | The payload of Parun.Types.Keyword's Equip arm: CR 702.6a's "Equip [cost]",
-- plus CR 702.6c's "Equip [quality] creature" and CR 702.6e's "Equip
-- planeswalker" as fields on it.
--
-- PARAMETRIC in the keyword, for Parun.Types.Cycling's reason: the fields name a
-- Cost and a Filter, both of which can name a Keyword, and Keyword names THIS.
-- Only @Equip Keyword.Keyword@ is ever written.
--
-- quality is Nothing for plain equip and Just for CR 702.6c. Fields rather than
-- more Keyword constructors because rules 702.6c and 702.6e change the minted
-- ability's TARGET and nothing else about it (CR 702.6e's "as though that
-- planeswalker were a creature" is the attach it licenses), and rule 702.6e
-- calls the planeswalker form "a variant of the equip ability".
--
-- timesEachTurn is CR 602.5b's rider printed after the keyword, Shredder's
-- Armor's "Activate only once each turn"; Nothing prints none. A count rather
-- than a list of Parun.Types.ActivationRestriction, which imports Keyword
-- (through Parun.Types.Quantity) and so cannot be named here.
--
-- costChoices is a choice printed inside the [cost], Bloodthorn Flail's
-- "Equip--Pay {3} or discard a card", each list one
-- Parun.Types.CostChoice the minted ability's
-- Parun.Types.ActivatedAbility.costChoices carries (CR 702.6a, 602.2b). Bare
-- options rather than CostChoice, which imports Keyword.
--
-- definedX is CR 107.3c's X the text defines as that characteristic of the
-- Equipment itself, Bludgeon Brawl's "equip {X} ... where X is that artifact's
-- mana value": the minted ability's Parun.Types.ActivatedAbility.definedX.
-- A Measure rather than Parun.Types.DefinedX, whose Quantity imports Keyword.
data Equip keyword = MkEquip
  { cost :: Cost.Cost keyword,
    costChoices :: [NonEmpty.NonEmpty (Cost.Cost keyword)],
    definedX :: Maybe Measure.Measure,
    quality :: Maybe (Filter.Filter keyword),
    target :: EquipTarget.EquipTarget,
    timesEachTurn :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
