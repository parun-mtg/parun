{-# LANGUAGE Safe #-}

module Parun.Codec.KeptNoteSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.KeptNote as KeptNote
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.KeptNote as KeptNote
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SecretNames as SecretNames
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.KeptNote" $ do
  Spec.it s "Number" $
    CommonSpec.assertCodec
      s
      KeptNote.codec
      (KeptNote.Number (Quantity.Literal 19))
      " {\"type\":\"Number\",\"value\":{\"type\":\"Literal\",\"value\":19}} "
  Spec.it s "ChosenName" $
    CommonSpec.assertCodec
      s
      KeptNote.codec
      KeptNote.ChosenName
      " {\"type\":\"ChosenName\"} "
  Spec.it s "CreatureTypeOf" $
    CommonSpec.assertCodec
      s
      KeptNote.codec
      (KeptNote.CreatureTypeOf (SlotName.MkSlotName (Text.pack "became")))
      " {\"type\":\"CreatureTypeOf\",\"value\":\"became\"} "
  Spec.it s "TwoColors, chosen" $
    CommonSpec.assertCodec
      s
      KeptNote.codec
      (KeptNote.TwoColors Nothing)
      " {\"type\":\"TwoColors\"} "
  Spec.it s "TwoColors, an object's" $
    CommonSpec.assertCodec
      s
      KeptNote.codec
      (KeptNote.TwoColors (Just (SlotName.MkSlotName (Text.pack "thatSpell"))))
      " {\"type\":\"TwoColors\",\"value\":\"thatSpell\"} "
  Spec.it s "SecretNames" $
    CommonSpec.assertCodec
      s
      KeptNote.codec
      (KeptNote.SecretNames (SecretNames.MkSecretNames 5 (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"SecretNames\",\"value\":{\"count\":5,\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "RevealedNameOf" $
    CommonSpec.assertCodec
      s
      KeptNote.codec
      (KeptNote.RevealedNameOf (SlotName.MkSlotName (Text.pack "invader")))
      " {\"type\":\"RevealedNameOf\",\"value\":\"invader\"} "
