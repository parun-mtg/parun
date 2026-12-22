{-# LANGUAGE Safe #-}

module Parun.Codec.KeepOneOfTop where

import qualified Data.Typeable as Typeable
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.KeepOneOfTop as KeepOneOfTop

codec :: (Eq quantity, Typeable.Typeable quantity) => Codec.Codec quantity -> Codec.Codec (KeepOneOfTop.KeepOneOfTop quantity)
codec quantityCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "BottomOthers" quantityCodec KeepOneOfTop.BottomOthers (\x -> case x of KeepOneOfTop.BottomOthers y -> Just y; _ -> Nothing),
      Arm.nullary "GraveyardOther" KeepOneOfTop.GraveyardOther
    ]

tagOf :: KeepOneOfTop.KeepOneOfTop quantity -> String
tagOf x = case x of
  KeepOneOfTop.BottomOthers {} -> "BottomOthers"
  KeepOneOfTop.GraveyardOther {} -> "GraveyardOther"
