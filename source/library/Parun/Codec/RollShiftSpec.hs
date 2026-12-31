{-# LANGUAGE Safe #-}

module Parun.Codec.RollShiftSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RollShift as RollShift
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RollAdjustment as RollAdjustment
import qualified Parun.Types.RollShift as RollShift

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollShift" $ do
  -- CR 706.2b: Night Shift of the Living Dead.
  Spec.it s "either way: the key is omitted" $
    CommonSpec.assertCodec
      s
      RollShift.codec
      RollShift.MkRollShift {RollShift.amount = 1, RollShift.ways = RollShift.eitherWay, RollShift.mandatory = False}
      " {\"amount\":1} "
  -- Snickering Squirrel.
  Spec.it s "increase alone" $
    CommonSpec.assertCodec
      s
      RollShift.codec
      RollShift.MkRollShift {RollShift.amount = 2, RollShift.ways = RollAdjustment.Increase :| [], RollShift.mandatory = False}
      " {\"amount\":2,\"ways\":[\"Increase\"]} "
  -- Squirrel-Powered Scheme.
  Spec.it s "mandatory" $
    CommonSpec.assertCodec
      s
      RollShift.codec
      RollShift.MkRollShift {RollShift.amount = 2, RollShift.ways = RollAdjustment.Increase :| [], RollShift.mandatory = True}
      " {\"amount\":2,\"mandatory\":true,\"ways\":[\"Increase\"]} "
