{-# LANGUAGE Safe #-}

module Parun.Codec.CopyOriginalSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopyOriginal as CopyOriginal
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyPart as CopyPart
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopyOriginal" $ do
  Spec.it s "OfObject" $
    CommonSpec.assertCodec
      s
      (CopyOriginal.codec Common.text)
      (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "became"))))
      " {\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"became\"}} "
  Spec.it s "Named" $
    CommonSpec.assertCodec
      s
      (CopyOriginal.codec Common.text)
      (CopyOriginal.Named (CardName.MkCardName (Text.pack "Lightning Bolt")))
      " {\"type\":\"Named\",\"value\":\"Lightning Bolt\"} "
  Spec.it s "ChosenName" $
    CommonSpec.assertCodec
      s
      (CopyOriginal.codec Common.text)
      CopyOriginal.ChosenName
      " {\"type\":\"ChosenName\"} "
  Spec.it s "Defined" $
    CommonSpec.assertCodec
      s
      (CopyOriginal.codec Common.text)
      (CopyOriginal.Defined (Text.pack "Missile"))
      " {\"type\":\"Defined\",\"value\":\"Missile\"} "
  Spec.it s "AtRandom" $
    CommonSpec.assertCodec
      s
      (CopyOriginal.codec Common.text)
      (CopyOriginal.AtRandom CopyPart.Whole (FromReference.MkFromReference (Filter.HasCardType CardType.Creature) Nothing Nothing Nothing))
      " {\"type\":\"AtRandom\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "HalfAtRandom" $
    CommonSpec.assertCodec
      s
      (CopyOriginal.codec Common.text)
      (CopyOriginal.AtRandom CopyPart.OneHalf (FromReference.MkFromReference (Filter.HasCardType CardType.Creature) Nothing Nothing Nothing))
      " {\"type\":\"HalfAtRandom\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "CreatedTokenAtRandom" $
    CommonSpec.assertCodec
      s
      (CopyOriginal.codec Common.text)
      (CopyOriginal.AtRandom CopyPart.CreatedToken (FromReference.MkFromReference (Filter.HasCardType CardType.Creature) Nothing Nothing Nothing))
      " {\"type\":\"CreatedTokenAtRandom\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "Choosing" $
    CommonSpec.assertCodec
      s
      (CopyOriginal.codec Common.text)
      (CopyOriginal.Choosing (FromReference.MkFromReference (Filter.HasCardType CardType.Creature) Nothing Nothing Nothing))
      " {\"type\":\"Choosing\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
