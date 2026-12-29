{-# LANGUAGE Safe #-}

module Parun.Types.DrawRewrite where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.KeepOneOfTop as KeepOneOfTop
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Zone as Zone

-- | CR 614.1a / 614.11: how a replacement rewrites a would-draw-a-card event.
-- Once an arm replaces the draw it does not happen (CR 614.6), so CR 121.4's
-- draw-from-an-empty-library is never attempted. OthersMayPayLife leaves it
-- standing when nobody pays.
--
-- A shape per rewrite rather than one general list of effects, RunEffects'
-- aside, so that Parun.Engine.Replacement.readsApplier and
-- Parun.Engine.Resolve.Slots.replacementRowReads can classify a row without
-- running it.
data DrawRewrite effect
  = -- | CR 614.1a: Words of Worship's "you gain 5 life instead". The gainer is
    -- the player the EVENT names, who would have drawn, not the row's
    -- controller: that keeps Parun.Engine.Replacement.readsApplier answering
    -- False for this rewrite.
    GainLife Natural.Natural
  | -- | CR 400.11c: Ring of Ma'rûf's "instead put a card you own from outside the
    -- game into your hand".
    --
    -- The player is the one the EVENT names, GainLife's seat above and for its
    -- reason -- every producer's Parun.Types.DrawR writes `whose` as Related You, so
    -- the two are one seat on it.
    FromOutsideTheGame FromOutsideTheGame.FromOutsideTheGame
  | -- | CR 702.52a: dredge N -- "you may instead mill N cards and return this
    -- card from your graveyard to your hand". The card returned is the row's
    -- own SOURCE, and the miller the player the EVENT names, GainLife's seat
    -- above. A library of fewer than N cards is
    -- Parun.Engine.Replacement.applies' to refuse (CR 702.52b).
    Dredge Natural.Natural
  | -- | CR 614.10 / 614.6: Plagiarize's "that player skips that draw and you draw
    -- a card" -- the row's controller draws in the skipped draw's place.
    YouDraw
  | -- | CR 614.6 / 101.4: Zur's Weirding's "they reveal it instead. Then any
    -- other player may pay N life. If a player does, put that card into its
    -- owner's graveyard. Otherwise, that player draws a card."
    OthersMayPayLife Natural.Natural
  | -- | CR 614.6 / 104.3e: a card the Filter admits from the drawer's graveyard to the Zone, or the game lost.
    FromGraveyardOrLose (Filter.Filter Keyword.Keyword) Zone.Zone
  | -- | CR 614.1a / 701.20a: Abundance's "you may instead choose land or nonland
    -- and reveal cards from the top of your library until you reveal a card of
    -- the chosen kind", that card to hand and the rest to the bottom: ByChoice
    -- in any order (CR 401.4), AtRandom in a random order (Pavel Chekov, First
    -- Posting).
    RevealUntilChosenKind CardSelection.CardSelection
  | -- | CR 614.1a / 614.5: Alhammarret's Archive's "draw two cards instead",
    -- each a new draw this row does not apply to.
    DrawInstead Natural.Natural
  | -- | CR 614.1a / 701.9a / 701.17a: Chains of Mephistopheles' "discards a card
    -- instead. If the player discards a card this way, they draw a card. If the
    -- player doesn't discard a card this way, they mill a card."
    DiscardThenDrawOrMill
  | -- | CR 614.1a / 701.20e / 614.5: "instead look at the top [N] cards of your
    -- library", keep one there, put the rest elsewhere, "then draw a card".
    KeepOneOfTopThenDraw (KeepOneOfTop.KeepOneOfTop Quantity.Quantity)
  | -- | CR 614.1a / 614.10: "[these effects] instead", the Bool the drawer's
    -- printed "may" (Island Sanctuary's, where Words of Waste has none).
    RunEffects Bool (Seq.Seq effect)
  deriving (Eq, Ord, Show)
