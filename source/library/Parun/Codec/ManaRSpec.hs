{-# LANGUAGE Safe #-}

module Parun.Codec.ManaRSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaR as ManaR
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaInstead as ManaInstead
import qualified Parun.Types.ManaProducer as ManaProducer
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.ManaScale as ManaScale
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaR" $ do
  -- CR 106.12b: Ritual of Subdual.
  Spec.it s "MkManaR" $
    CommonSpec.assertCodec
      s
      ManaR.codec
      (ManaR.MkManaR (Filter.HasCardType CardType.Land) (Just (ManaInstead.OfType ManaType.Colorless ColorWording.Unwritten)) ManaScale.Keeps Nothing ManaProducer.TappedForMana PlayerRelation.AnyPlayer ManaFilter.Any)
      " {\"matching\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"produces\":{\"type\":\"OfType\",\"value\":{\"manaType\":{\"type\":\"Colorless\"}}}} "
  -- CR 106.12b's "and/or amount": Contamination.
  Spec.it s "MkManaR with an amount" $
    CommonSpec.assertCodec
      s
      ManaR.codec
      (ManaR.MkManaR (Filter.HasCardType CardType.Land) (Just (ManaInstead.OfType (ManaType.Colored Color.Black) ColorWording.Unwritten)) (ManaScale.Exactly 1) Nothing ManaProducer.TappedForMana PlayerRelation.AnyPlayer ManaFilter.Any)
      " {\"amount\":{\"type\":\"Exactly\",\"value\":1},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"produces\":{\"type\":\"OfType\",\"value\":{\"manaType\":{\"type\":\"Colored\",\"value\":\"Black\"}}}} "
  -- CR 106.12b's "tapped for mana of a specific ... amount": Damping Sphere.
  Spec.it s "MkManaR with a least amount" $
    CommonSpec.assertCodec
      s
      ManaR.codec
      (ManaR.MkManaR (Filter.HasCardType CardType.Land) (Just (ManaInstead.OfType ManaType.Colorless ColorWording.Unwritten)) (ManaScale.Exactly 1) (Just 2) ManaProducer.TappedForMana PlayerRelation.AnyPlayer ManaFilter.Any)
      " {\"amount\":{\"type\":\"Exactly\",\"value\":1},\"atLeast\":2,\"matching\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"produces\":{\"type\":\"OfType\",\"value\":{\"manaType\":{\"type\":\"Colorless\"}}}} "
  -- CR 106.12b: Mana Reflection.
  Spec.it s "MkManaR keeping the type" $
    CommonSpec.assertCodec
      s
      ManaR.codec
      (ManaR.MkManaR (Filter.And []) Nothing (ManaScale.Times 2) Nothing ManaProducer.TappedForMana PlayerRelation.You ManaFilter.Any)
      " {\"amount\":{\"type\":\"Times\",\"value\":2},\"matching\":{\"type\":\"And\",\"value\":[]},\"player\":\"You\"} "
  -- CR 614.1a: False Dawn.
  Spec.it s "MkManaR over spells and abilities, retyping colored mana" $
    CommonSpec.assertCodec
      s
      ManaR.codec
      (ManaR.MkManaR (Filter.And []) (Just (ManaInstead.OfType (ManaType.Colored Color.White) ColorWording.Written)) ManaScale.Keeps Nothing ManaProducer.SpellOrAbility PlayerRelation.You (ManaFilter.NotOfType ManaType.Colorless))
      " {\"matching\":{\"type\":\"And\",\"value\":[]},\"produces\":{\"type\":\"OfType\",\"value\":{\"manaType\":{\"type\":\"Colored\",\"value\":\"White\"},\"wording\":\"Written\"}},\"player\":\"You\",\"producer\":\"SpellOrAbility\",\"which\":{\"type\":\"NotOfType\",\"value\":{\"type\":\"Colorless\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ManaR.codec
