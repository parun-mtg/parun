{-# LANGUAGE Safe #-}

module Parun.Codec.XConfinement where

import qualified Parun.Codec.ManaSymbol as ManaSymbol
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.XConfinement as XConfinement

codec :: Codec.Codec XConfinement.XConfinement
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "EachAs" ManaSymbol.codec XConfinement.EachAs (\x -> case x of XConfinement.EachAs y -> Just y; _ -> Nothing),
      Arm.nullary "OneOfEachColor" XConfinement.OneOfEachColor
    ]

tagOf :: XConfinement.XConfinement -> String
tagOf x = case x of
  XConfinement.EachAs {} -> "EachAs"
  XConfinement.OneOfEachColor {} -> "OneOfEachColor"
