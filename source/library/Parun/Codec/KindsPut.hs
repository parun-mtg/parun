{-# LANGUAGE Safe #-}

module Parun.Codec.KindsPut where

import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.KindsPut as KindsPut

codec :: Codec.Codec KindsPut.KindsPut
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Every" KindsPut.Every,
      Arm.payload "MayEach" (Common.list (CounterKind.codec Keyword.codec)) KindsPut.MayEach (\x -> case x of KindsPut.MayEach y -> Just y; _ -> Nothing),
      Arm.nullary "OneChosen" KindsPut.OneChosen
    ]

tagOf :: KindsPut.KindsPut -> String
tagOf x = case x of
  KindsPut.Every -> "Every"
  KindsPut.MayEach {} -> "MayEach"
  KindsPut.OneChosen -> "OneChosen"
