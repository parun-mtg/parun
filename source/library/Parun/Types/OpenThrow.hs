{-# LANGUAGE Safe #-}

module Parun.Types.OpenThrow where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ThrownBeside as ThrownBeside

-- | CR 706.2b / 705.1: dice or coins thrown at once while an ability activated over one may throw any again.
data OpenThrow = MkOpenThrow
  { -- | The Die creature whose reroll this is; Nothing for any other throw.
    die :: Maybe ObjectId.ObjectId,
    -- | The place among `showing` of the one the ability was activated over.
    place :: Natural.Natural,
    -- | Who threw them, and what each shows.
    showing :: ThrownBeside.ThrownBeside,
    -- | Which places are to be thrown again and by whom, in the order their abilities asked.
    askedBy :: [(Natural.Natural, PlayerId.PlayerId)]
  }
  deriving (Eq, Ord, Show)
