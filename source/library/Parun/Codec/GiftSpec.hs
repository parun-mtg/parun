{-# LANGUAGE Safe #-}

module Parun.Codec.GiftSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Gift as Gift
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Gift" $ do
  Spec.it s "Card" $
    CommonSpec.assertCodec
      s
      Gift.codec
      Gift.Card
      " {\"type\":\"Card\"} "
  Spec.it s "Food" $
    CommonSpec.assertCodec
      s
      Gift.codec
      Gift.Food
      " {\"type\":\"Food\"} "
  -- A type other than the printed Fish, so a codec that dropped the payload for
  -- the CR 702.174f default cannot pass.
  Spec.it s "TappedFish carries its creature type" $
    CommonSpec.assertCodec
      s
      Gift.codec
      (Gift.TappedFish (Subtype.Listed ListedSubtype.Elf))
      " {\"type\":\"TappedFish\",\"value\":\"Elf\"} "
  Spec.it s "Octopus carries its creature type" $
    CommonSpec.assertCodec
      s
      Gift.codec
      (Gift.Octopus (Subtype.Listed ListedSubtype.Octopus))
      " {\"type\":\"Octopus\",\"value\":\"Octopus\"} "
  Spec.it s "Treasure" $
    CommonSpec.assertCodec
      s
      Gift.codec
      Gift.Treasure
      " {\"type\":\"Treasure\"} "
  Spec.it s "ExtraTurn" $
    CommonSpec.assertCodec
      s
      Gift.codec
      Gift.ExtraTurn
      " {\"type\":\"ExtraTurn\"} "
  Spec.it s "Conjured" $
    CommonSpec.assertCodec
      s
      Gift.codec
      (Gift.Conjured (CardName.MkCardName (Text.pack "Rhystic Study")))
      " {\"type\":\"Conjured\",\"value\":\"Rhystic Study\"} "
