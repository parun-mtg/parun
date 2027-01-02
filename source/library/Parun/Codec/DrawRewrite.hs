{-# LANGUAGE Safe #-}

module Parun.Codec.DrawRewrite where

import qualified Data.Sequence as Seq
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Codec.KeepOneOfTop as KeepOneOfTop
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.Zone as Zone.Type

codec :: (Eq effect, Typeable.Typeable effect) => Codec.Codec effect -> Codec.Codec (DrawRewrite.DrawRewrite effect)
codec effectCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "GainLife" Common.natural DrawRewrite.GainLife (\x -> case x of DrawRewrite.GainLife y -> Just y; _ -> Nothing),
      Arm.payload "FromOutsideTheGame" (FromOutsideTheGame.slotless Keyword.codec) DrawRewrite.FromOutsideTheGame (\x -> case x of DrawRewrite.FromOutsideTheGame y -> Just y; _ -> Nothing),
      Arm.payload "Dredge" Common.natural DrawRewrite.Dredge (\x -> case x of DrawRewrite.Dredge y -> Just y; _ -> Nothing),
      Arm.nullary "YouDraw" DrawRewrite.YouDraw,
      Arm.payload "OthersMayPayLife" Common.natural DrawRewrite.OthersMayPayLife (\x -> case x of DrawRewrite.OthersMayPayLife y -> Just y; _ -> Nothing),
      Arm.payload "UnlessPays" ManaCost.codec DrawRewrite.UnlessPays (\x -> case x of DrawRewrite.UnlessPays y -> Just y; _ -> Nothing),
      Arm.payload "FromGraveyardOrLose" fromGraveyardOrLose (uncurry DrawRewrite.FromGraveyardOrLose) (\x -> case x of DrawRewrite.FromGraveyardOrLose filter_ destination -> Just (filter_, destination); _ -> Nothing),
      Arm.payload "RevealUntilChosenKind" CardSelection.codec DrawRewrite.RevealUntilChosenKind (\x -> case x of DrawRewrite.RevealUntilChosenKind y -> Just y; _ -> Nothing),
      Arm.payload "DrawInstead" Common.natural DrawRewrite.DrawInstead (\x -> case x of DrawRewrite.DrawInstead y -> Just y; _ -> Nothing),
      Arm.nullary "DiscardThenDrawOrMill" DrawRewrite.DiscardThenDrawOrMill,
      Arm.payload "KeepOneOfTopThenDraw" (KeepOneOfTop.codec Quantity.codec) DrawRewrite.KeepOneOfTopThenDraw (\x -> case x of DrawRewrite.KeepOneOfTopThenDraw y -> Just y; _ -> Nothing),
      Arm.payload "RunEffects" (runEffects effectCodec) (uncurry DrawRewrite.RunEffects) (\x -> case x of DrawRewrite.RunEffects optional effects -> Just (optional, effects); _ -> Nothing)
    ]

-- | Which cards the return may pick, and where it puts the one picked.
fromGraveyardOrLose :: Codec.Codec (Filter.Type.Filter Keyword.Type.Keyword, Zone.Type.Zone)
fromGraveyardOrLose =
  Fields.object $
    (,)
      <$> Fields.required "filter" (Filter.codec Keyword.codec) fst
      <*> Fields.required "destination" Zone.codec snd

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
  DrawRewrite.UnlessPays {} -> "UnlessPays"
  DrawRewrite.FromGraveyardOrLose {} -> "FromGraveyardOrLose"
  DrawRewrite.RevealUntilChosenKind {} -> "RevealUntilChosenKind"
  DrawRewrite.DrawInstead {} -> "DrawInstead"
  DrawRewrite.DiscardThenDrawOrMill {} -> "DiscardThenDrawOrMill"
  DrawRewrite.KeepOneOfTopThenDraw {} -> "KeepOneOfTopThenDraw"
  DrawRewrite.RunEffects {} -> "RunEffects"
