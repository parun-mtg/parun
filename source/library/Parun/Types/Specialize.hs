{-# LANGUAGE Safe #-}

module Parun.Types.Specialize where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost

-- | Alchemy's "Specialize [cost]", digital-only and in no CR rule; the rest of
-- the ability is in Parun.Engine.Keyword.specialize.
data Specialize keyword = MkSpecialize
  { cost :: Cost.Cost keyword,
    -- | The card it becomes for each color, which its text does not say.
    forms :: Map.Map Color.Color CardName.CardName
  }
  deriving (Eq, Ord, Show)
