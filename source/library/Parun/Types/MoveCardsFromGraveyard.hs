{-# LANGUAGE Safe #-}

module Parun.Types.MoveCardsFromGraveyard where

import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's MoveCardsFromGraveyard arm
-- (#1305): this many matching cards from the named players' graveyards, exiled
-- (CR 406.2), put on the bottom of their owner's library (Gurzigost) or
-- returned to their owner's hand (Harvest Wurm). Gorex,
-- the Tombshell's "any number" is the announced count (CR 601.2b), and Grip of
-- Amnesia's "all cards from their graveyard" ObjectCount.Every.
--
-- PARAMETRIC in the keyword for the Filter it carries, exactly as
-- Parun.Types.CostComponent is.
--
-- count is Parun.Types.Sacrifice's reading and not
-- Parun.Types.TapForTotalPower's: the cards are chosen and counted exactly,
-- unless it is ObjectCount.Every, which picks nothing. The
-- Filter is matched against the card's CR 613 projection, which is the
-- CostComponent arm's note rather than this record's.
data MoveCardsFromGraveyard keyword = MkMoveCardsFromGraveyard
  { count :: ObjectCount.ObjectCount,
    whichCards :: Filter.Filter keyword,
    destination :: CostDestination.CostDestination,
    -- | CR 400.3 / 109.5 against the payer: whose graveyards the cards come
    -- from -- Headless Skaab's "your graveyard", or any graveyard where the
    -- card is named instead (Lamplight Phoenix's "exile it", which a stolen
    -- Phoenix's controller reaches in its owner's graveyard).
    players :: PlayerScope.PlayerScope,
    -- | What the cards must hold in common, if anything -- Jötun Grunt's "from
    -- a single graveyard" is Trait.Owner (CR 400.3).
    -- Parun.Types.DiscardCards' field, for its reason.
    sharing :: Maybe Trait.Trait
  }
  deriving (Eq, Ord, Show)
