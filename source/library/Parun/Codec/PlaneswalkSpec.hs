{-# LANGUAGE Safe #-}

module Parun.Codec.PlaneswalkSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Planeswalk as Planeswalk
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Planeswalk as Planeswalk
import qualified Parun.Types.PlaneswalkAway as PlaneswalkAway
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Planeswalk" $ do
  Spec.it s "the top card, away from every card" $
    CommonSpec.assertCodec s Planeswalk.codec (Planeswalk.MkPlaneswalk Nothing PlaneswalkAway.FromEveryCard) " {} "
  -- Norn's Seedcore's shape.
  Spec.it s "named cards, away from phenomena only" $
    CommonSpec.assertCodec
      s
      Planeswalk.codec
      (Planeswalk.MkPlaneswalk (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "revealed")))) PlaneswalkAway.FromPhenomenaOnly)
      " {\"to\":{\"type\":\"InSlot\",\"value\":\"revealed\"},\"away\":\"FromPhenomenaOnly\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Planeswalk.codec
