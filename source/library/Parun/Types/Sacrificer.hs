{-# LANGUAGE Safe #-}

module Parun.Types.Sacrificer where

-- | CR 701.21a: which player a sacrifice instruction is addressed to.
data Sacrificer
  = -- | CR 109.5: the resolving object's controller, whom rule 701.21a refuses what changed hands.
    EffectController
  | -- | Whoever controls the named permanent as the instruction runs, so never refused.
    PermanentController
  | -- | The named permanent's owner (CR 108.3), whom rule 701.21a refuses if not its controller.
    PermanentOwner
  deriving (Bounded, Enum, Eq, Ord, Show)
