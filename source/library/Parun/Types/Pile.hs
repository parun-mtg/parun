{-# LANGUAGE Safe #-}

module Parun.Types.Pile where

import qualified Parun.Types.Timestamp as Timestamp

-- | CR 406.4: one pile of face-down exiled cards, kept apart by when and how
-- they were exiled. Named rather than enumerated, because a chooser picks the
-- pile without picking a card in it.
data Pile
  = -- | CR 702.143e: a foretold card, a pile of its own, by its exile's timestamp (CR 613.7d).
    OfForetold Timestamp.Timestamp
  | -- | Every other face-down exiled card, by the stamp given to the instruction that exiled it.
    OfFaceDown Timestamp.Timestamp
  deriving (Eq, Ord, Show)
