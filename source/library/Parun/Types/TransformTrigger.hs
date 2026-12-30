{-# LANGUAGE Safe #-}

module Parun.Types.TransformTrigger where

import qualified Parun.Types.ActingPermanent as ActingPermanent

-- | CR 701.27f: which permanent turned over, and the face it turned into.
data TransformTrigger = MkTransformTrigger
  { -- | The bearer, or a permanent the Filter admits by the characteristics the event sampled.
    permanent :: ActingPermanent.ActingPermanent,
    -- | CR 701.27f / 201.5: into its own name, which is the name the bearer has now.
    --
    -- Unprinted: beside a Matching subject, which compares the watcher's name
    -- with the transformer's; Parun.FilterPositionLintSpec's "CR 701.27f no
    -- card writes intoItself beside a Matching subject" keeps it out.
    intoItself :: Bool
  }
  deriving (Eq, Ord, Show)

-- | "Whenever this permanent transforms": the bearer, into any face. The
-- codec's defaults.
defaultValue :: TransformTrigger
defaultValue =
  MkTransformTrigger
    { permanent = ActingPermanent.Self,
      intoItself = False
    }
