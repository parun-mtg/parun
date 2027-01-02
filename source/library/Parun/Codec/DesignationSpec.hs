{-# LANGUAGE Safe #-}

module Parun.Codec.DesignationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Designation as Designation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Designation as Designation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Designation" $ do
  Spec.it s "Renowned" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Renowned
      " \"Renowned\" "
  Spec.it s "Monstrous" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Monstrous
      " \"Monstrous\" "
  Spec.it s "Suspected" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Suspected
      " \"Suspected\" "
  Spec.it s "Soospected" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Soospected
      " \"Soospected\" "
  Spec.it s "Solved" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Solved
      " \"Solved\" "
  Spec.it s "Saddled" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Saddled
      " \"Saddled\" "
  Spec.it s "Prepared" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Prepared
      " \"Prepared\" "
  Spec.it s "Harnessed" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Harnessed
      " \"Harnessed\" "
  Spec.it s "Embalmed" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Embalmed
      " \"Embalmed\" "
  Spec.it s "Sprocket1" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Sprocket1
      " \"Sprocket1\" "
  Spec.it s "SharedFeelings" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.SharedFeelings
      " \"SharedFeelings\" "
  Spec.it s "Stage" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.Stage
      " \"Stage\" "
  Spec.it s "AlphaSector" $
    CommonSpec.assertCodec
      s
      Designation.codec
      Designation.AlphaSector
      " \"AlphaSector\" "
