{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectLink where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ObjectLink as ObjectLink

-- | Tagged, the relation's name with the other end's object as its value.
codec :: Codec.Codec ObjectLink.ObjectLink
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "ExiledWith" ObjectId.codec ObjectLink.ExiledWith (\x -> case x of ObjectLink.ExiledWith y -> Just y; _ -> Nothing),
      Arm.payload "ReturnsWhenLeaves" ObjectId.codec ObjectLink.ReturnsWhenLeaves (\x -> case x of ObjectLink.ReturnsWhenLeaves y -> Just y; _ -> Nothing),
      Arm.payload "Haunts" ObjectId.codec ObjectLink.Haunts (\x -> case x of ObjectLink.Haunts y -> Just y; _ -> Nothing),
      Arm.payload "HostedAt" ObjectId.codec ObjectLink.HostedAt (\x -> case x of ObjectLink.HostedAt y -> Just y; _ -> Nothing),
      Arm.payload "PhasedOutWith" ObjectId.codec ObjectLink.PhasedOutWith (\x -> case x of ObjectLink.PhasedOutWith y -> Just y; _ -> Nothing),
      Arm.payload "EncodedOn" ObjectId.codec ObjectLink.EncodedOn (\x -> case x of ObjectLink.EncodedOn y -> Just y; _ -> Nothing),
      Arm.payload "PairedWith" ObjectId.codec ObjectLink.PairedWith (\x -> case x of ObjectLink.PairedWith y -> Just y; _ -> Nothing),
      Arm.payload "PreparedCopyOf" ObjectId.codec ObjectLink.PreparedCopyOf (\x -> case x of ObjectLink.PreparedCopyOf y -> Just y; _ -> Nothing),
      Arm.payload "CreatedBy" ObjectId.codec ObjectLink.CreatedBy (\x -> case x of ObjectLink.CreatedBy y -> Just y; _ -> Nothing)
    ]

tagOf :: ObjectLink.ObjectLink -> String
tagOf x = case x of
  ObjectLink.ExiledWith {} -> "ExiledWith"
  ObjectLink.ReturnsWhenLeaves {} -> "ReturnsWhenLeaves"
  ObjectLink.Haunts {} -> "Haunts"
  ObjectLink.EncodedOn {} -> "EncodedOn"
  ObjectLink.HostedAt {} -> "HostedAt"
  ObjectLink.PhasedOutWith {} -> "PhasedOutWith"
  ObjectLink.PairedWith {} -> "PairedWith"
  ObjectLink.PreparedCopyOf {} -> "PreparedCopyOf"
  ObjectLink.CreatedBy {} -> "CreatedBy"
