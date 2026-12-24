{-# LANGUAGE Safe #-}

module Parun.Types.TappedToPay where

import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot

-- | CR 601.2h / 602.2b / 701.26a: one permanent became tapped to pay the cost
-- of a spell or an activated ability of the source, and with Just, the cost a
-- keyword ability states.
data TappedToPay = MkTappedToPay
  { permanent :: ObjectId.ObjectId,
    -- | The spell, or the permanent whose ability it is (CR 113.7).
    source :: ObjectId.ObjectId,
    keyword :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 608.2i: the permanent as it was tapped; Nothing where the rest of the
    -- payment moved it, whose last known information (CR 608.2h) answers.
    snapshot :: Maybe ObjectSnapshot.ObjectSnapshot
  }
  deriving (Eq, Ord, Show)
