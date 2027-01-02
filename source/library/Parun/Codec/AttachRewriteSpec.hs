{-# LANGUAGE Safe #-}

module Parun.Codec.AttachRewriteSpec where

import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttachRewrite as AttachRewrite
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachRewrite as AttachRewrite
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttachRewrite" $ do
  Spec.it s "AsCopy (Dinosaur Headdress)" $
    CommonSpec.assertCodec
      s
      (AttachRewrite.codec Common.text Common.text)
      (AttachRewrite.AsCopy (AsCopy.MkAsCopy (Filter.HasCardType CardType.Creature) (Quantity.Literal 1) Nothing [] False Seq.empty (CopyDomain.InPile ExiledPile.CraftMaterials) Nothing CopyRecipient.ItsHost False))
      " {\"type\":\"AsCopy\",\"value\":{\"eligible\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"among\":{\"type\":\"InPile\",\"value\":{\"type\":\"CraftMaterials\"}},\"recipient\":\"ItsHost\",\"optional\":false}} "
  Spec.it s "ChooseQuality (Sanctuary Blade)" $
    CommonSpec.assertCodec s (AttachRewrite.codec Common.text Common.text) (AttachRewrite.ChooseQuality (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice)) " {\"type\":\"ChooseQuality\",\"value\":{\"type\":\"Colors\",\"value\":{\"least\":1,\"most\":1}}} "
