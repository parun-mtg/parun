{-# LANGUAGE Safe #-}

module Parun.Codec.TogetherSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Together as Together
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Together as Together

-- | A case PER CONSTRUCTOR: 'Parun.JsonCodec.Arm.tagged' derives the tag from a
-- total function but not the arm, and a tag with no arm encodes as @{}@.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Together" $ do
  Spec.it s "InOneZone" $
    CommonSpec.assertCodec
      s
      Together.codec
      Together.InOneZone
      " {\"type\":\"InOneZone\"} "
  Spec.it s "Differing" $
    CommonSpec.assertCodec
      s
      Together.codec
      (Together.Differing DifferentIn.Names)
      " {\"type\":\"Differing\",\"value\":\"Names\"} "
  Spec.it s "Sharing" $
    CommonSpec.assertCodec
      s
      Together.codec
      (Together.Sharing DifferentIn.Toughnesses)
      " {\"type\":\"Sharing\",\"value\":\"Toughnesses\"} "
  Spec.it s "OfChosenSubtype" $
    CommonSpec.assertCodec
      s
      Together.codec
      (Together.OfChosenSubtype SubtypeFamily.CreatureType)
      " {\"type\":\"OfChosenSubtype\",\"value\":\"CreatureType\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Together.codec
