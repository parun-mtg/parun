{-# LANGUAGE Safe #-}

module Parun.Codec.DestroyedPermanents where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents

codec :: Codec.Codec DestroyedPermanents.DestroyedPermanents
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Destroyed" SlotName.codec DestroyedPermanents.Destroyed (\x -> case x of DestroyedPermanents.Destroyed y -> Just y; _ -> Nothing),
      Arm.payload "Died" SlotName.codec DestroyedPermanents.Died (\x -> case x of DestroyedPermanents.Died y -> Just y; _ -> Nothing)
    ]

tagOf :: DestroyedPermanents.DestroyedPermanents -> String
tagOf x = case x of
  DestroyedPermanents.Destroyed {} -> "Destroyed"
  DestroyedPermanents.Died {} -> "Died"
