{-# LANGUAGE Safe #-}

module Parun.Types.DiscardMatch where

import qualified Parun.Types.DiscardCause as DiscardCause

-- | CR 701.9a: which moves a zone-change pattern admits, judged by the
-- discard cause the move carries (Parun.Types.ZoneChangePattern's
-- `whenDiscarded`).
data DiscardMatch
  = -- | Admit only a discard of this cause (CR 701.9a).
    Only DiscardCause.DiscardCause
  | -- | Admit every move but a discard of this cause (CR 702.29c).
    Except DiscardCause.DiscardCause
  deriving (Eq, Ord, Show)
