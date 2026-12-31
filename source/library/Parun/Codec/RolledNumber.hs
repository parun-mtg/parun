{-# LANGUAGE Safe #-}

module Parun.Codec.RolledNumber where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.RolledNumber as RolledNumber

codec :: Codec.Codec RolledNumber.RolledNumber
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Stated" Common.natural RolledNumber.Stated (\x -> case x of RolledNumber.Stated y -> Just y; _ -> Nothing),
      Arm.nullary "Highest" RolledNumber.Highest,
      Arm.nullary "Unread" RolledNumber.Unread
    ]

tagOf :: RolledNumber.RolledNumber -> String
tagOf x = case x of
  RolledNumber.Stated {} -> "Stated"
  RolledNumber.Highest -> "Highest"
  RolledNumber.Unread -> "Unread"
