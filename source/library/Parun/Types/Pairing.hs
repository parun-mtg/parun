{-# LANGUAGE Safe #-}

module Parun.Types.Pairing where

import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 702.95b: one permanent's half of a soulbond or battlebond pairing -- which
-- permanent it is paired with, under whose control the pairing was made, and
-- what ends it (CR 702.95e).

-- Stored on both permanents. Parun.Engine.Soulbond, the only writer, keeps the
-- two rows in step.
--
-- `under` is no derived "both have the same controller": another player taking
-- both at once leaves the controllers equal, and CR 702.95e still ends the
-- pairing.
data Pairing = MkPairing
  { partner :: ObjectId.ObjectId,
    under :: PlayerId.PlayerId,
    -- | The card type this one must keep: a battle for a battlebond's partner, else a creature.
    cardType :: CardType.CardType
  }
  deriving (Eq, Ord, Show)
