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
    [ Arm.payload "ExiledWith" ObjectId.codec ObjectLink.ExiledWith (\x -> case x of ObjectLink.ExiledWith y -> Just y)
    ]

tagOf :: ObjectLink.ObjectLink -> String
tagOf x = case x of
  ObjectLink.ExiledWith {} -> "ExiledWith"
