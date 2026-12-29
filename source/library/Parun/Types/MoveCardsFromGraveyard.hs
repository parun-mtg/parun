{-# LANGUAGE Safe #-}

module Parun.Types.MoveCardsFromGraveyard where

import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's MoveCardsFromGraveyard arm: this
-- many matching cards from the named players' graveyards, exiled (CR 406.2),
-- put on the bottom of their owner's library (Gurzigost) or returned to their
-- owner's hand (Harvest Wurm). "Any number" is the announced count (CR
-- 601.2b), and "all cards" ObjectCount.Every, which picks nothing; otherwise
-- the cards are chosen and counted exactly.
--
-- PARAMETRIC in the keyword for the Filter it carries, as
-- Parun.Types.CostComponent is.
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
