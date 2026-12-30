{-# LANGUAGE Safe #-}

module Parun.Types.ChosenCardFromAmong where

import qualified Data.Set as Set
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TotalCap as TotalCap

-- | The printed words "from among them", with a choice: which GROUP the
-- candidates are drawn from, what among it may be picked, HOW MANY, and WHO
-- picks.

-- A slot rather than a zone: the candidates are the cards an earlier effect of
-- this same resolution named (CR 701.20a), wherever that effect left them.
-- CR 609.3 covers a shortfall, and a group holding no match yields nothing
-- (CR 101.3).
--
-- The chooser is one seat, Relative You by default (CR 608.2c). Relative
-- Opponent is the seat the controller names (CR 801.5c's hand-off included).
--
-- A chooser over a group another player looked at (CR 701.20e) never saw it:
-- the prompt names ids alone, and the chooser's view must show none
-- (Parun.Engine.Driver.seated).
data ChosenCardFromAmong = MkChosenCardFromAmong
  { slot :: SlotName.SlotName,
    filter :: Filter.Filter Keyword.Keyword,
    count :: HowMany.HowMany,
    -- | CR 608.2d: the most the picks may sum to, beside the count; Nothing is no bound.
    --
    -- Read only by an UpTo count picked ByChoice with no pileChooser
    -- (Parun.EffectLintSpec).
    --
    -- (data/scenarios/michelangelos-technique-*.json)
    total :: Maybe TotalCap.TotalCap,
    -- | CR 608.2d: at most one pick per value of that quality, each answering for its own value.
    --
    -- Read where `total` is (data/scenarios/sanar-innovative-first-year-*.json,
    -- data/scenarios/portent-of-calamity-*.json).
    onePer :: Maybe OnePer.OnePer,
    -- | CR 608.2d: characteristics no two picks share; empty is no such bound.
    --
    -- Read where `total` is (data/scenarios/rip-spawn-hunter-*.json).
    differentIn :: Set.Set DifferentIn.DifferentIn,
    chooser :: PlayerRef.PlayerRef,
    -- | CR 700.3: who then takes one of two piles, which the ref names; Nothing names the pick.
    pileChooser :: Maybe PlayerRef.PlayerRef,
    -- | CR 700.3: with a pileChooser, the pick is face up and the rest face down, even of one card.
    --
    -- (data/scenarios/cr-700-3*-curator-of-destinies-*.json)
    faceUpPile :: Bool,
    -- | Whether the chooser or randomness picks, AtRandom asking neither chooser nor pile chooser.
    --
    -- (data/scenarios/getaway-barrel-*.json)
    selection :: CardSelection.CardSelection,
    -- | CR 608.2d: True names the matching members the pick leaves out, the pick staying in place.
    --
    -- (data/scenarios/deliver-unto-evil-*.json)
    rest :: Bool
  }
  deriving (Eq, Ord, Show)
