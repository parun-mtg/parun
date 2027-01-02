{-# LANGUAGE Safe #-}

module Parun.Codec.DrawRewriteSpec where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DrawRewrite as DrawRewrite
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.KeepOneOfTop as KeepOneOfTop
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DrawRewrite" $ do
  -- CR 614.1a: Words of Worship.
  Spec.it s "GainLife" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.GainLife 5)
      " {\"type\":\"GainLife\",\"value\":5} "
  -- CR 400.11c: Ring of Ma'rûf, whose sentence states no quality and prints no
  -- reveal.
  Spec.it s "FromOutsideTheGame" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      ( DrawRewrite.FromOutsideTheGame
          FromOutsideTheGame.MkFromOutsideTheGame
            { FromOutsideTheGame.count = 1,
              FromOutsideTheGame.upTo = False,
              FromOutsideTheGame.destination = OutsideDestination.Hand,
              FromOutsideTheGame.filter = Filter.And [],
              FromOutsideTheGame.reveal = False,
              FromOutsideTheGame.differentIn = Set.empty,
              FromOutsideTheGame.pick = Nothing,
              FromOutsideTheGame.sample = Nothing,
              FromOutsideTheGame.exiledFaceDown = False,
              FromOutsideTheGame.selection = CardSelection.ByChoice,
              FromOutsideTheGame.sharing = Nothing,
              FromOutsideTheGame.intoCommanderGames = False,
              FromOutsideTheGame.slot = Nothing
            }
      )
      " {\"type\":\"FromOutsideTheGame\",\"value\":{\"count\":1,\"destination\":\"Hand\",\"filter\":{\"type\":\"And\",\"value\":[]},\"reveal\":false,\"upTo\":false}} "
  -- CR 702.52a: Darkblast's dredge 3.
  Spec.it s "Dredge" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.Dredge 3)
      " {\"type\":\"Dredge\",\"value\":3} "
  -- CR 614.10: Plagiarize.
  Spec.it s "YouDraw" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      DrawRewrite.YouDraw
      " {\"type\":\"YouDraw\"} "
  -- CR 614.6: Zur's Weirding.
  Spec.it s "OthersMayPayLife" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.OthersMayPayLife 2)
      " {\"type\":\"OthersMayPayLife\",\"value\":2} "
  -- CR 614.10: The Pleasant Taxer.
  Spec.it s "UnlessPays" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.UnlessPays (ManaCost.MkManaCost [ManaSymbol.Generic 1]))
      " {\"type\":\"UnlessPays\",\"value\":[{\"type\":\"Generic\",\"value\":1}]} "
  -- CR 614.6 / 104.3e: Forbidden Crypt.
  Spec.it s "FromGraveyardOrLose" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.FromGraveyardOrLose (Filter.And []) Zone.Hand)
      " {\"type\":\"FromGraveyardOrLose\",\"value\":{\"filter\":{\"type\":\"And\",\"value\":[]},\"destination\":\"Hand\"}} "
  -- CR 614.1a / 701.20a: Abundance.
  Spec.it s "RevealUntilChosenKind" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.RevealUntilChosenKind CardSelection.ByChoice)
      " {\"type\":\"RevealUntilChosenKind\",\"value\":\"ByChoice\"} "
  -- CR 614.1a / 401.4: Pavel Chekov, First Posting.
  Spec.it s "RevealUntilChosenKind AtRandom" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.RevealUntilChosenKind CardSelection.AtRandom)
      " {\"type\":\"RevealUntilChosenKind\",\"value\":\"AtRandom\"} "
  -- CR 614.1a / 614.5: Alhammarret's Archive.
  Spec.it s "DrawInstead" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.DrawInstead 2)
      " {\"type\":\"DrawInstead\",\"value\":2} "
  -- CR 614.1a / 701.9a / 701.17a: Chains of Mephistopheles.
  Spec.it s "DiscardThenDrawOrMill" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      DrawRewrite.DiscardThenDrawOrMill
      " {\"type\":\"DiscardThenDrawOrMill\"} "
  -- CR 614.1a / 701.20e: Aladdin's Lamp.
  Spec.it s "KeepOneOfTopThenDraw" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.KeepOneOfTopThenDraw (KeepOneOfTop.BottomOthers (Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")))))
      " {\"type\":\"KeepOneOfTopThenDraw\",\"value\":{\"type\":\"BottomOthers\",\"value\":{\"type\":\"InSlot\",\"value\":\"X\"}}} "
  -- CR 614.10: Island Sanctuary.
  Spec.it s "RunEffects, optional" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.RunEffects True (Seq.fromList [7]))
      " {\"type\":\"RunEffects\",\"value\":{\"optional\":true,\"effects\":[7]}} "
  -- CR 614.1a: Words of Waste.
  Spec.it s "RunEffects, mandatory" $
    CommonSpec.assertCodec
      s
      (DrawRewrite.codec Common.natural)
      (DrawRewrite.RunEffects False (Seq.fromList [7]))
      " {\"type\":\"RunEffects\",\"value\":{\"optional\":false,\"effects\":[7]}} "
