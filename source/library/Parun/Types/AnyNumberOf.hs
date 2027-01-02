{-# LANGUAGE Safe #-}

module Parun.Types.AnyNumberOf where

-- | What a Parun.Types.Prompt.ChooseAnyNumber answer is for: which objects were
-- offered and what is done to the ones named.
data AnyNumberOf
  = -- | CR 608.2d / 614.1c: permanents or exiled cards an effect acts on or takes counters from.
    Permanents
  | -- | CR 608.2d: the cards of a bound group an "up to" ChosenCardFromAmong takes.
    CardsFromAmong
  | -- | CR 608.2d: the cards in the asked seat's own hand an "up to" ChosenCardInHand takes.
    CardsInHand
  | -- | CR 608.2d: the graveyard cards an "up to" ChosenCardInGraveyard takes.
    CardsInGraveyards
  | -- | CR 614.1c / 614.13a: the permanents sacrificed as a permanent enters.
    ToSacrifice
  | -- | CR 702.38a / 701.20a: the cards in hand revealed as a permanent enters.
    ToReveal
  | -- | CR 614.1c / 614.13a: the graveyard cards exiled as a permanent enters.
    ToExile
  | -- | CR 701.9b / 107.1c: the cards in the asked seat's own hand it discards.
    ToDiscard
  | -- | The Unstable FAQ: the Contraptions on the sprocket reached that their controller cranks.
    ToCrank
  | -- | CR 700.3: what a player puts into one of two piles, the rest forming the other.
    IntoPile
  | -- | CR 502.3: which optional or capped permanents the active player untaps; others stay tapped.
    ToUntap
  | -- | CR 603.2d: the permanents tapped as an ability triggers, for an additional time each.
    ToTap
  deriving (Bounded, Enum, Eq, Ord, Show)
