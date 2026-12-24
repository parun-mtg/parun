{-# LANGUAGE Safe #-}

module Parun.Codec.KeywordHolders where

import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.KeywordHolders as KeywordHolders

codec :: Codec.Codec KeywordHolders.KeywordHolders
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "InZone" Zone.codec KeywordHolders.InZone (\x -> case x of KeywordHolders.InZone y -> Just y; _ -> Nothing),
      Arm.nullary "EverExiledWithSource" KeywordHolders.EverExiledWithSource
    ]

tagOf :: KeywordHolders.KeywordHolders -> String
tagOf x = case x of
  KeywordHolders.InZone {} -> "InZone"
  KeywordHolders.EverExiledWithSource -> "EverExiledWithSource"
