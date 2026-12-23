{-# LANGUAGE Safe #-}

module Parun.Codec.PileSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Pile as Pile
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Pile as Pile
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Pile" $ do
  -- CR 702.143e.
  Spec.it s "OfForetold" $
    CommonSpec.assertCodec
      s
      Pile.codec
      (Pile.OfForetold (Timestamp.MkTimestamp 7))
      " {\"type\":\"OfForetold\",\"value\":7} "
  -- CR 406.4.
  Spec.it s "OfFaceDown" $
    CommonSpec.assertCodec
      s
      Pile.codec
      (Pile.OfFaceDown (Timestamp.MkTimestamp 4))
      " {\"type\":\"OfFaceDown\",\"value\":4} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Pile.codec
