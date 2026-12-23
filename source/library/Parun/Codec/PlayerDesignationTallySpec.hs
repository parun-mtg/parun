{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerDesignationTallySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerDesignationTally as PlayerDesignationTally
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerDesignationTally as PlayerDesignationTally
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerDesignationTally" $ do
  -- CR 702.131c / 702.195b: whether a player has one of the two rest-of-game
  -- marks -- a LEAF, so nothing here is a Quantity.
  Spec.it s "MkPlayerDesignationTally" $
    CommonSpec.assertCodec
      s
      PlayerDesignationTally.codec
      ( PlayerDesignationTally.MkPlayerDesignationTally
          { PlayerDesignationTally.player = PlayerRef.Relative PlayerRelation.You,
            PlayerDesignationTally.designation = PlayerDesignation.CitysBlessing
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"designation\":\"CitysBlessing\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerDesignationTally.codec
