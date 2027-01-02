{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseCounterKindSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChooseCounterKind as ChooseCounterKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChooseCounterKind as ChooseCounterKind
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChooseCounterKind" $ do
  Spec.it s "yours" $
    CommonSpec.assertCodec
      s
      ChooseCounterKind.codec
      (ChooseCounterKind.MkChooseCounterKind (SlotName.MkSlotName (Text.pack "kind")) (Just (CounterKind.PlusOnePlusOne :| [CounterKind.Shield])) (PlayerRef.Relative PlayerRelation.You))
      " {\"slot\":\"kind\",\"among\":[{\"type\":\"PlusOnePlusOne\"},{\"type\":\"Shield\"}]} "
  Spec.it s "a slot's player's" $
    CommonSpec.assertCodec
      s
      ChooseCounterKind.codec
      (ChooseCounterKind.MkChooseCounterKind (SlotName.MkSlotName (Text.pack "kind")) (Just (CounterKind.Keyword Keyword.Flying :| [])) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "third"))))
      " {\"slot\":\"kind\",\"among\":[{\"type\":\"Keyword\",\"value\":{\"type\":\"Flying\"}}],\"chooser\":{\"type\":\"InSlot\",\"value\":\"third\"}} "
  Spec.it s "any kind a printed card refers to" $
    CommonSpec.assertCodec
      s
      ChooseCounterKind.codec
      (ChooseCounterKind.MkChooseCounterKind (SlotName.MkSlotName (Text.pack "kind")) Nothing (PlayerRef.Relative PlayerRelation.You))
      " {\"slot\":\"kind\"} "
