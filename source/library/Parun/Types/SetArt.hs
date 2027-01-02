{-# LANGUAGE Safe #-}

module Parun.Types.SetArt where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural

-- | Who drew one set's printings, by collector number. Each list is a printing's
-- faces' in printed order, one where all its faces have the same.
data SetArt = MkSetArt
  { -- | The places in PrintingArt.credits of the credits on them.
    artists :: Map.Map Text.Text [Natural.Natural],
    -- | Their illustrations, two alike having one number, for what shares one with a land.
    illustrations :: Map.Map Text.Text [Natural.Natural]
  }
  deriving (Eq, Show)

empty :: SetArt
empty = MkSetArt {artists = Map.empty, illustrations = Map.empty}
