{-# LANGUAGE Safe #-}

module Parun.Types.Specialize where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.SpecializeCondition as SpecializeCondition

-- | Alchemy's "Specialize [cost]", digital-only and in no CR rule; the rest of
-- the ability is in Parun.Engine.Keyword.specialize.
data Specialize keyword = MkSpecialize
  { cost :: Cost.Cost keyword,
    -- | The card it becomes for each color, which its text does not say.
    forms :: Map.Map Color.Color CardName.CardName,
    -- | CR 602.5b: the "activate only if" printed after it.
    condition :: Maybe SpecializeCondition.SpecializeCondition,
    -- | CR 113.6b: whether it functions from a graveyard too, as its text then says.
    fromGraveyard :: Bool
  }
  deriving (Eq, Ord, Show)
