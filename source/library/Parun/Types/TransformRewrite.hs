{-# LANGUAGE Safe #-}

module Parun.Types.TransformRewrite where

import qualified Data.Sequence as Seq
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 701.27i: what an "as this creature transforms" ability does.
data TransformRewrite effect
  = -- | CR 701.27i: perform these effects.
    RunEffects (Seq.Seq effect)
  | -- | CR 701.27i: choose a player so related to the controller, into ObjectChoices.players.
    ChoosePlayer PlayerRelation.PlayerRelation
  deriving (Eq, Ord, Show)
