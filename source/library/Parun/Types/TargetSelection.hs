{-# LANGUAGE Safe #-}

module Parun.Types.TargetSelection where

-- | CR 601.2c: who or what settles a target slot's targets: the chooser, or
-- randomness among the legal ones.
data TargetSelection
  = -- | CR 601.2c: the chooser names them.
    ByChoice
  | -- | CR 601.2c: each legal target is equally likely ("target chosen at random").
    AtRandom
  | -- | CR 601.2c: a random player who controls a legal one, then a random one of theirs.
    OfRandomController
  | -- | CR 601.2c / 601.2d: the number of targets, the targets and the division are all random.
    --
    -- At least one target wherever one can be named.
    WithNumberAtRandom
  deriving (Bounded, Enum, Eq, Ord, Show)

-- Whether randomness, not the chooser, names the targets.
drawn :: TargetSelection -> Bool
drawn selection = case selection of
  ByChoice -> False
  AtRandom -> True
  OfRandomController -> True
  WithNumberAtRandom -> True

-- The same slot's selection once an effect has its targets chosen randomly: a
-- slot the card already draws keeps its own draw.
randomized :: TargetSelection -> TargetSelection
randomized selection = if drawn selection then selection else AtRandom
