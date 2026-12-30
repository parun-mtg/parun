{-# LANGUAGE Safe #-}

module Parun.Types.ShownComponent where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.MergeComponent as MergeComponent

-- | CR 731.2i: one component of a merged permanent and the face it shows, which
-- each double-faced component keeps for itself.
data ShownComponent = MkShownComponent
  { component :: MergeComponent.MergeComponent,
    -- | CR 712.6c / 712.6d: the face this component shows; Nothing is its front.
    face :: Maybe CardName.CardName,
    -- | CR 731.2e: this component's own status; the permanent's is the topmost component's.
    facing :: Facing.Facing
  }
  deriving (Eq, Ord, Show)
