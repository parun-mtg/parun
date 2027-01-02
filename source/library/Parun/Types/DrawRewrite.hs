{-# LANGUAGE Safe #-}

module Parun.Types.DrawRewrite where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.KeepOneOfTop as KeepOneOfTop
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Zone as Zone

-- | CR 614.1a / 614.11: how a replacement rewrites a would-draw-a-card event.
-- The replaced draw does not happen (CR 614.6), so CR 121.4's draw from an
-- empty library is never attempted. OthersMayPayLife leaves it standing when
-- nobody pays, and UnlessPays when the drawer does.
data DrawRewrite effect
  = -- | CR 614.1a: the player who would have drawn, never the row's controller, gains this life.
    GainLife Natural.Natural
  | -- | CR 400.11c: the player who would have drawn takes a card from outside the game to hand.
    FromOutsideTheGame (FromOutsideTheGame.FromOutsideTheGame Keyword.Keyword)
  | -- | CR 702.52a: dredge N; the would-be drawer mills N and returns the row's own source.
    Dredge Natural.Natural
  | -- | CR 614.6 / 614.10: the row's controller draws in the skipped draw's place.
    YouDraw
  | -- | CR 101.4: reveal it; others may pay N life to put it in the graveyard, else it is drawn.
    OthersMayPayLife Natural.Natural
  | -- | CR 614.10: the would-be drawer may pay this mana, or skips the draw.
    UnlessPays ManaCost.ManaCost
  | -- | CR 614.6 / 104.3e: move a card the Filter admits from the drawer's graveyard, or lose.
    FromGraveyardOrLose (Filter.Filter Keyword.Keyword) Zone.Zone
  | -- | CR 701.20a: may reveal to a land or nonland, the rest to the bottom as given (CR 401.4).
    RevealUntilChosenKind CardSelection.CardSelection
  | -- | CR 614.1a / 614.5: draw this many instead, each a new draw this row does not apply to.
    DrawInstead Natural.Natural
  | -- | CR 614.1a / 701.9a / 701.17a: discard a card instead, then draw if one was, else mill one.
    DiscardThenDrawOrMill
  | -- | CR 701.20e: look at the top N instead, keep one there, put the rest elsewhere, then draw.
    KeepOneOfTopThenDraw (KeepOneOfTop.KeepOneOfTop Quantity.Quantity)
  | -- | CR 614.1a / 614.10: run these effects instead, the Bool the drawer's printed "may".
    RunEffects Bool (Seq.Seq effect)
  deriving (Eq, Ord, Show)
