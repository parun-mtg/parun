{-# LANGUAGE Safe #-}

module Parun.Codec.QualityChooser where

import qualified Parun.Codec.ChoiceDistinct as ChoiceDistinct.Codec
import qualified Parun.Codec.PlayerRef as PlayerRef.Codec
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.QualityChooser as QualityChooser

codec :: Codec.Codec QualityChooser.QualityChooser
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Player" PlayerRef.Codec.codec QualityChooser.Player (\x -> case x of QualityChooser.Player p -> Just p; _ -> Nothing),
      Arm.payload "EachPlayer" eachPlayer (uncurry QualityChooser.EachPlayer) (\x -> case x of QualityChooser.EachPlayer p d -> Just (p, d); _ -> Nothing)
    ]

-- | "players" defaults to every player and "distinct" to MayRepeat.
eachPlayer :: Codec.Codec (PlayerRef.PlayerRef, ChoiceDistinct.ChoiceDistinct)
eachPlayer =
  Fields.object $
    (,)
      <$> Fields.defaulted "players" (PlayerRef.Relative PlayerRelation.AnyPlayer) PlayerRef.Codec.codec fst
      <*> Fields.defaulted "distinct" ChoiceDistinct.MayRepeat ChoiceDistinct.Codec.codec snd

tagOf :: QualityChooser.QualityChooser -> String
tagOf x = case x of
  QualityChooser.Player _ -> "Player"
  QualityChooser.EachPlayer _ _ -> "EachPlayer"
