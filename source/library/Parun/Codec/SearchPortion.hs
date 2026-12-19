{-# LANGUAGE Safe #-}

module Parun.Codec.SearchPortion where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.SearchPortion as SearchPortion

codec :: Codec.Codec SearchPortion.SearchPortion
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Top" Quantity.codec SearchPortion.Top (\x -> case x of SearchPortion.Top y -> Just y; _ -> Nothing),
      Arm.payload "Among" SlotName.codec SearchPortion.Among (\x -> case x of SearchPortion.Among y -> Just y; _ -> Nothing)
    ]

tagOf :: SearchPortion.SearchPortion -> String
tagOf x = case x of
  SearchPortion.Top {} -> "Top"
  SearchPortion.Among {} -> "Among"
