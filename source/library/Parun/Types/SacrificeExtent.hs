{-# LANGUAGE Safe #-}

module Parun.Types.SacrificeExtent where

-- | Which of the permanents an as-enters sacrifice's Filter matches are
-- sacrificed.
data SacrificeExtent
  = -- | CR 614.1c / Shimatsu the Bloodcloaked: any number of them, chosen by the entering permanent's controller.
    AnyNumber
  | -- | CR 614.1a / Sheltered Valley: every one of them, nothing chosen.
    EveryMatching
  deriving (Bounded, Enum, Eq, Ord, Show)
