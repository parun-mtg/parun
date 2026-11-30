{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ChosenCardFromAmong where

import qualified Data.Data as Data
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

-- A SLOT rather than a zone, which is the whole difference from
-- Parun.Types.ChosenCardInGraveyard and Parun.Types.ChosenCardInHand: the
-- candidates are the cards an EARLIER effect of this same resolution named --
-- Commune with the Gods' revealed five (CR 701.20a), Carth the Lion's looked-at
-- seven (CR 701.20e) -- and where those cards are is whatever the effect that
-- bound them left them. A library batch is the case no zone-keyed arm can reach:
-- Parun.Types.ObjectRef.EachCardInYourLibrary's filtered sweep names every match
-- in the whole zone rather than the handful an earlier clause bound, and
-- Parun.Types.ObjectRef.TopOfLibraryUntil's walk stops at the match that completes
-- its count rather than collecting every one of them.
--
-- The COUNT is Parun.Types.ChosenPermanents' HowMany: Ancestral Memories' exact
-- two, Uncovered Clues' "up to two". CR 609.3 covers the shortfall -- a group
-- holding fewer matches than the count gives what it has, and one holding none
-- yields nothing, that share of the instruction being ignored (CR 101.3).
--
-- The CHOOSER is a PlayerRef naming ONE seat, and CR 608.2c's default is the
-- resolving controller, which is what Relative You spells. Animal Magnetism's "an
-- opponent chooses a creature card from among them" is Relative Opponent, the
-- seat the controller names (CR 801.5c's hand-off included,
-- Parun.Engine.Resolve.Common.askedChooser), and Intuition's "target opponent
-- chooses" a target slot. A PlayerRef rather than Parun.Types.Chooser: that type's arms fold
-- over a PlayerScope of GRAVEYARDS, one per chooser, where a group is one pile
-- however many seats are in play.
--
-- Nothing here says the chooser has SEEN the group. A reveal is public (CR
-- 701.20a) and a look is not (CR 701.20e): a GameEvent.Looked names its
-- audience, so an opponent-chooser over a looked-at group chooses among cards
-- its log never showed it, as a pile chooser does over a face-down pile. The
-- prompt names them by id alone, and the chooser's view shows none of them
-- (Parun.Engine.Driver.seated). Not implemented: a fresh id for a card a shuffle
-- moves, so a chooser shown one of them before can tell it apart (#5223).
--
-- The fields are named rather than positional for ChosenCardInHand's reason.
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
  deriving (Data.Data, Eq, Ord, Show)
