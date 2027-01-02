{-# LANGUAGE Safe #-}

module Parun.Types.Transform where

import qualified Parun.Types.ObjectRef as ObjectRef

-- | The payload of Parun.Types.Effect's Transform arm (CR 701.27a).
data Transform card = MkTransform
  { ref :: ObjectRef.ObjectRef,
    -- | The third side a transformed token turns to; Nothing for its other face.
    --
    -- (docs/decisions/what-a-tokens-third-side-is.md)
    --
    -- Unprinted: a third side for a card, or for a token showing its front
    -- face, neither of which Parun.Engine.Game.withThirdSide gives one.
    into :: Maybe card
  }
  deriving (Eq, Ord, Show)

-- | Turn what the ObjectRef names to its other face.
plain :: ObjectRef.ObjectRef -> Transform card
plain r = MkTransform {ref = r, into = Nothing}
