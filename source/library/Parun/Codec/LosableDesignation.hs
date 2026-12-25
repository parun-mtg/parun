{-# LANGUAGE Safe #-}

module Parun.Codec.LosableDesignation where

import qualified Parun.Codec.Designation as Designation
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.LosableDesignation as LosableDesignation

codec :: Codec.Codec LosableDesignation.LosableDesignation
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Mark" Designation.codec LosableDesignation.Mark (\x -> case x of LosableDesignation.Mark y -> Just y; _ -> Nothing),
      Arm.nullary "Goaded" LosableDesignation.Goaded
    ]

tagOf :: LosableDesignation.LosableDesignation -> String
tagOf x = case x of
  LosableDesignation.Mark {} -> "Mark"
  LosableDesignation.Goaded {} -> "Goaded"
