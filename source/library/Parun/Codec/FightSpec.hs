{-# LANGUAGE Safe #-}

module Parun.Codec.FightSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Fight as Fight
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Fight" $ do
  -- Prey Upon's two slots, in the order the object keys sort rather than the
  -- order the card's sentence names them.
  Spec.it s "MkFight, both slots" $
    CommonSpec.assertCodec
      s
      Fight.codec
      (Fight.MkFight (SlotName.MkSlotName (Text.pack "mine")) (SlotName.MkSlotName (Text.pack "theirs")) Hop.Itself Nothing False)
      " {\"first\":\"mine\",\"second\":\"theirs\"} "
  -- Novel Nunchaku's "equipped creature fights".
  Spec.it s "MkFight, the first slot's host" $
    CommonSpec.assertCodec
      s
      Fight.codec
      (Fight.MkFight (SlotName.MkSlotName (Text.pack "self")) (SlotName.MkSlotName (Text.pack "victim")) Hop.Host Nothing False)
      " {\"first\":\"self\",\"hop\":\"Host\",\"second\":\"victim\"} "
  -- The Last Agni Kai's "is dealt excess damage this way".
  Spec.it s "MkFight, the second creature's excess" $
    CommonSpec.assertCodec
      s
      Fight.codec
      (Fight.MkFight (SlotName.MkSlotName (Text.pack "mine")) (SlotName.MkSlotName (Text.pack "theirs")) Hop.Itself (Just (SlotName.MkSlotName (Text.pack "over"))) False)
      " {\"excessTally\":\"over\",\"first\":\"mine\",\"second\":\"theirs\"} "
  -- Ezuri's Predation's "each of those tokens fights a different one of those
  -- creatures".
  Spec.it s "MkFight, two groups paired" $
    CommonSpec.assertCodec
      s
      Fight.codec
      (Fight.MkFight (SlotName.MkSlotName (Text.pack "beast")) (SlotName.MkSlotName (Text.pack "creature")) Hop.Itself Nothing True)
      " {\"first\":\"beast\",\"paired\":true,\"second\":\"creature\"} "
  -- Unprinted: a paired fight tallying excess, so refused.
  Spec.it s "rejects a paired tally" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode Fight.codec =<< Common.parse (Text.pack "{\"excessTally\":\"over\",\"first\":\"beast\",\"paired\":true,\"second\":\"creature\"}")))
      "expected a decode failure"
  -- Rivals' Duel's "those creatures fight each other" over its one slot.
  Spec.it s "MkFight, one slot's pair" $
    CommonSpec.assertCodec
      s
      Fight.codec
      (Fight.MkFight (SlotName.MkSlotName (Text.pack "creatures")) (SlotName.MkSlotName (Text.pack "creatures")) Hop.Itself Nothing False)
      " {\"first\":\"creatures\",\"second\":\"creatures\"} "
  -- Unprinted: one slot's pair beside a hop, so refused.
  Spec.it s "rejects one slot's pair beside a hop" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode Fight.codec =<< Common.parse (Text.pack "{\"first\":\"creatures\",\"hop\":\"Host\",\"second\":\"creatures\"}")))
      "expected a decode failure"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Fight.codec
