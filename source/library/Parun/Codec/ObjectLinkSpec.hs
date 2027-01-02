{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectLinkSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectLink as ObjectLink
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectLink as ObjectLink
import qualified Parun.Types.SeatSide as SeatSide

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ObjectLink" $ do
  -- CR 607.2a: the permanent the card is exiled with.
  Spec.it s "exiled with" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.ExiledWith (ObjectId.MkObjectId 3))
      " {\"type\":\"ExiledWith\",\"value\":3} "
  -- CR 610.3: the permanent whose leaving returns the card.
  Spec.it s "returns when it leaves" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.ReturnsWhenLeaves (ObjectId.MkObjectId 3))
      " {\"type\":\"ReturnsWhenLeaves\",\"value\":3} "
  -- CR 702.55b: the creature the card haunts.
  Spec.it s "haunts" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.Haunts (ObjectId.MkObjectId 3))
      " {\"type\":\"Haunts\",\"value\":3} "
  -- CR 702.99b: the creature the card is encoded on.
  Spec.it s "encoded on" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.EncodedOn (ObjectId.MkObjectId 3))
      " {\"type\":\"EncodedOn\",\"value\":3} "
  -- The Realm the creature is hosted at.
  Spec.it s "hosted at" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.HostedAt (ObjectId.MkObjectId 3))
      " {\"type\":\"HostedAt\",\"value\":3} "
  -- CR 702.26: the permanent whose ability phased it out.
  Spec.it s "phased out with" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.PhasedOutWith (ObjectId.MkObjectId 3))
      " {\"type\":\"PhasedOutWith\",\"value\":3} "
  -- CR 702.95b: the creature the creature is paired with.
  Spec.it s "paired with" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.PairedWith (ObjectId.MkObjectId 3))
      " {\"type\":\"PairedWith\",\"value\":3} "
  Spec.it s "left of" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.SideOf SeatSide.Leftward (ObjectId.MkObjectId 3))
      " {\"type\":\"LeftOf\",\"value\":3} "
  Spec.it s "right of" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.SideOf SeatSide.Rightward (ObjectId.MkObjectId 3))
      " {\"type\":\"RightOf\",\"value\":3} "
  -- CR 723.3c: the permanent the prepared copy is of.
  Spec.it s "prepared copy of" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.PreparedCopyOf (ObjectId.MkObjectId 3))
      " {\"type\":\"PreparedCopyOf\",\"value\":3} "
  -- CR 607.1d / 201.5a: the object that created the emblem or token.
  Spec.it s "created by" $
    CommonSpec.assertCodec
      s
      ObjectLink.codec
      (ObjectLink.CreatedBy (ObjectId.MkObjectId 3))
      " {\"type\":\"CreatedBy\",\"value\":3} "
