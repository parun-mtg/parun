{-# LANGUAGE Safe #-}

module Parun.Codec.NameSource where

import qualified Parun.Codec.CardName as CardName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.NameSource as NameSource

codec :: Codec.Codec NameSource.NameSource
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Printed" CardName.codec NameSource.Printed (\x -> case x of NameSource.Printed y -> Just y; _ -> Nothing),
      Arm.nullary "Chosen" NameSource.Chosen,
      Arm.nullary "Nameless" NameSource.Nameless
    ]

tagOf :: NameSource.NameSource -> String
tagOf x = case x of
  NameSource.Printed {} -> "Printed"
  NameSource.Chosen -> "Chosen"
  NameSource.Nameless -> "Nameless"
