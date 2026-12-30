{-# LANGUAGE Safe #-}

module Parun.Types.RevealCause where

import qualified Parun.Types.DrawnUnder as DrawnUnder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost

-- | CR 701.20a: why a reveal happened. A linked trigger (CR 702.94a, CR 603.11,
-- CR 607.2h) may not fire when some other effect shows the same card.
data RevealCause
  = -- | CR 701.20a: a plain reveal, whatever asked for it.
    Ordinary
  | -- | CR 702.94a: revealed AS IT WAS DRAWN, under the miracle ability with this cost.
    ForMiracle (KeywordCost.KeywordCost Keyword.Keyword)
  | -- | CR 603.11 / 121.8: revealed as drawn, or once CR 121.8's cast was done, under this object.
    AsDrawnUnder DrawnUnder.DrawnUnder
  | -- | CR 708.9: a face-down permanent, revealed as it leaves the battlefield.
    LeavingFaceDown
  | -- | CR 708.9: a face-down component of a FACE-UP merged permanent, revealed by its owner.
    LeavingFaceDownComponent
  | -- | CR 708.9: a face-down spell, revealed by its owner.
    FaceDownSpell
  deriving (Eq, Ord, Show)
