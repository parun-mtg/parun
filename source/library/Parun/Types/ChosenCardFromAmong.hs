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
-- this same resolution named (Commune with the Gods' revealed five, CR
-- 701.20a), wherever that effect left them.
--
-- The count is Parun.Types.ChosenPermanents' HowMany. CR 609.3 covers the
-- shortfall, and a group holding no match yields nothing (CR 101.3).
--
-- The chooser is a PlayerRef naming one seat, CR 608.2c's default being
-- Relative You. Relative Opponent is the seat the controller names (CR 801.5c's
-- hand-off included, Parun.Engine.Resolve.Common.askedChooser).
--
-- Nothing here says the chooser has seen the group: a look is not public (CR
-- 701.20e), so an opponent-chooser over a looked-at group chooses among cards
-- its log never showed it. The prompt names them by id alone, and the chooser's
-- view shows none of them (Parun.Engine.Driver.seated). A shown card a shuffle
-- moves has a fresh id (Event.shuffleLibrary), so a chooser can't tell it
-- apart.
data ChosenCardFromAmong = MkChosenCardFromAmong
  { slot :: SlotName.SlotName,
    filter :: Filter.Filter Keyword.Keyword,
    count :: HowMany.HowMany,
    -- | CR 608.2d: a bound on what the picks sum to, beside the count; Nothing
    -- is none. Read by an UpTo count picked ByChoice with no pileChooser, the
    -- only shape Parun.EffectLintSpec admits it on. Proved by the Michelangelo's
    -- Technique scenarios.
    total :: Maybe TotalCap.TotalCap,
    -- | CR 608.2d: at most one pick for each value of that quality, each pick
    -- answering for a value of its own; Nothing is no such bound. Read where
    -- the total is. Proved by the Sanar, Innovative First-Year and Portent of
    -- Calamity scenarios.
    onePer :: Maybe OnePer.OnePer,
    -- | CR 608.2d: characteristics no two picks share, Rip, Spawn Hunter's
    -- "with different powers"; empty is no such bound. Read where the total
    -- is. Proved by the Rip, Spawn Hunter scenarios.
    differentIn :: Set.Set DifferentIn.DifferentIn,
    chooser :: PlayerRef.PlayerRef,
    -- | CR 700.3: Nothing names the pick itself. Just names the player who then
    -- takes one of two piles -- the chooser's pick and the rest of the matching
    -- cards -- and that pile is what the ref names: Fact or Fiction's "an
    -- opponent separates those cards into two piles. Put one pile into your
    -- hand". Parun.Types.ChoosePermanents' pileChooser over a bound group.
    pileChooser :: Maybe PlayerRef.PlayerRef,
    -- | CR 700.3: under a pileChooser, the pick is a face-up pile shown to every
    -- player and the rest a face-down one, so the split is asked even of one
    -- card. Curator of Destinies; proved by its CR 700.3 scenarios.
    faceUpPile :: Bool,
    -- | Whether the chooser picks or randomness does, AtRandom leaving the
    -- chooser and any pile chooser unasked. Proved by the Getaway Barrel
    -- scenarios.
    selection :: CardSelection.CardSelection,
    -- | CR 608.2d: True names the matching members the pick leaves out, the
    -- pick staying where it is: Deliver Unto Evil's "Leave the chosen cards in
    -- your graveyard and put the rest into your hand". Proved by its scenarios.
    rest :: Bool
  }
  deriving (Eq, Ord, Show)
