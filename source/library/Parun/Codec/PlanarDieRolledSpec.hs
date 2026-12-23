{-# LANGUAGE Safe #-}

module Parun.Codec.PlanarDieRolledSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlanarDieRolled as PlanarDieRolled
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlanarRollCause as PlanarRollCause
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlanarDieRolled" $ do
  Spec.it s "keys the roller and the face" $
    CommonSpec.assertCodec
      s
      PlanarDieRolled.codec
      (PlanarDieRolled.MkPlanarDieRolled (PlayerId.MkPlayerId 1) (Just PlanarDieFace.Planeswalker) PlanarRollCause.SpecialAction)
      " {\"roller\":1,\"face\":\"Planeswalker\"} "
  Spec.it s "omits the face of a reroll" $
    CommonSpec.assertCodec
      s
      PlanarDieRolled.codec
      (PlanarDieRolled.MkPlanarDieRolled (PlayerId.MkPlayerId 1) Nothing PlanarRollCause.Instruction)
      " {\"roller\":1,\"cause\":\"Instruction\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlanarDieRolled.codec
