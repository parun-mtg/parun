{-# LANGUAGE Safe #-}

module Parun.Codec.QualityChooser where

import qualified Parun.Codec.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.QualityChooser as QualityChooser

codec :: Codec.Codec QualityChooser.QualityChooser
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Player" PlayerRef.codec QualityChooser.Player (\x -> case x of QualityChooser.Player p -> Just p; _ -> Nothing),
      Arm.payload "EachPlayer" ChoiceDistinct.codec QualityChooser.EachPlayer (\x -> case x of QualityChooser.EachPlayer d -> Just d; _ -> Nothing)
    ]

tagOf :: QualityChooser.QualityChooser -> String
tagOf x = case x of
  QualityChooser.Player _ -> "Player"
  QualityChooser.EachPlayer _ -> "EachPlayer"
