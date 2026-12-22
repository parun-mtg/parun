{-# LANGUAGE Safe #-}

module Parun.Codec.DrawRewrite where

import qualified Data.Sequence as Seq
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Codec.KeepOneOfTop as KeepOneOfTop
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DrawRewrite as DrawRewrite

codec :: (Eq effect, Typeable.Typeable effect) => Codec.Codec effect -> Codec.Codec (DrawRewrite.DrawRewrite effect)
codec effectCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "GainLife" Common.natural DrawRewrite.GainLife (\x -> case x of DrawRewrite.GainLife y -> Just y; _ -> Nothing),
      Arm.payload "FromOutsideTheGame" FromOutsideTheGame.codec DrawRewrite.FromOutsideTheGame (\x -> case x of DrawRewrite.FromOutsideTheGame y -> Just y; _ -> Nothing),
      Arm.payload "Dredge" Common.natural DrawRewrite.Dredge (\x -> case x of DrawRewrite.Dredge y -> Just y; _ -> Nothing),
      Arm.nullary "YouDraw" DrawRewrite.YouDraw,
      Arm.payload "OthersMayPayLife" Common.natural DrawRewrite.OthersMayPayLife (\x -> case x of DrawRewrite.OthersMayPayLife y -> Just y; _ -> Nothing),
      Arm.nullary "FromGraveyardOrLose" DrawRewrite.FromGraveyardOrLose,
      Arm.payload "RevealUntilChosenKind" CardSelection.codec DrawRewrite.RevealUntilChosenKind (\x -> case x of DrawRewrite.RevealUntilChosenKind y -> Just y; _ -> Nothing),
      Arm.payload "DrawInstead" Common.natural DrawRewrite.DrawInstead (\x -> case x of DrawRewrite.DrawInstead y -> Just y; _ -> Nothing),
      Arm.nullary "DiscardThenDrawOrMill" DrawRewrite.DiscardThenDrawOrMill,
      Arm.payload "KeepOneOfTopThenDraw" (KeepOneOfTop.codec Quantity.codec) DrawRewrite.KeepOneOfTopThenDraw (\x -> case x of DrawRewrite.KeepOneOfTopThenDraw y -> Just y; _ -> Nothing),
      Arm.payload "RunEffects" (runEffects effectCodec) (uncurry DrawRewrite.RunEffects) (\x -> case x of DrawRewrite.RunEffects optional effects -> Just (optional, effects); _ -> Nothing)
    ]

-- | The effects and the printed "may", keyed by name (#1464).
runEffects :: (Typeable.Typeable effect) => Codec.Codec effect -> Codec.Codec (Bool, Seq.Seq effect)
runEffects effectCodec =
  Fields.object $
    (,)
      <$> Fields.required "optional" Common.boolean fst
      <*> Fields.required "effects" (Common.seq effectCodec) snd

tagOf :: DrawRewrite.DrawRewrite effect -> String
tagOf x = case x of
  DrawRewrite.GainLife {} -> "GainLife"
  DrawRewrite.FromOutsideTheGame {} -> "FromOutsideTheGame"
  DrawRewrite.Dredge {} -> "Dredge"
  DrawRewrite.YouDraw {} -> "YouDraw"
  DrawRewrite.OthersMayPayLife {} -> "OthersMayPayLife"
  DrawRewrite.FromGraveyardOrLose {} -> "FromGraveyardOrLose"
  DrawRewrite.RevealUntilChosenKind {} -> "RevealUntilChosenKind"
  DrawRewrite.DrawInstead {} -> "DrawInstead"
  DrawRewrite.DiscardThenDrawOrMill {} -> "DiscardThenDrawOrMill"
  DrawRewrite.KeepOneOfTopThenDraw {} -> "KeepOneOfTopThenDraw"
  DrawRewrite.RunEffects {} -> "RunEffects"
