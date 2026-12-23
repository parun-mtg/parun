{-# LANGUAGE Safe #-}

module Parun.Codec.ChoicesSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Choices as Choices
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Choices as Choices.Type
import qualified Parun.Types.CostOffer as CostOffer.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.ManaCost as ManaCost.Type
import qualified Parun.Types.ModeIndex as ModeIndex.Type
import qualified Parun.Types.Reference as Reference.Type
import qualified Parun.Types.SlotName as SlotName.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Choices" $ do
  Spec.it s "no choices is an empty object" $
    CommonSpec.assertCodec s Choices.codec Choices.Type.none " {} "
  Spec.it s "targets, modes, X, a cost order and mana sources" $
    CommonSpec.assertCodec
      s
      Choices.codec
      Choices.Type.none
        { Choices.Type.targets = Just [Reference.Type.Labelled (Label.Type.MkLabel (Text.pack "bob"))],
          Choices.Type.modes = Just (Seq.singleton (ModeIndex.Type.MkModeIndex 1)),
          Choices.Type.x = Just 3,
          Choices.Type.costOrder = Just [1, 0],
          Choices.Type.manaSources = Seq.fromList [Just (Reference.Type.Labelled (Label.Type.MkLabel (Text.pack "mountain"))), Nothing]
        }
      " {\"targets\":[\"$bob\"],\"modes\":[1],\"x\":3,\"costOrder\":[1,0],\"mana\":[\"$mountain\",null]} "
  Spec.it s "a cost and what offered it" $
    CommonSpec.assertCodec
      s
      Choices.codec
      Choices.Type.none
        { Choices.Type.cost = Just (ManaCost.Type.MkManaCost []),
          Choices.Type.costOffer = Just CostOffer.Type.ByNoKeyword
        }
      " {\"cost\":[],\"costOffer\":{\"type\":\"ByNoKeyword\"}} "
  Spec.it s "targets by slot" $
    CommonSpec.assertCodec
      s
      Choices.codec
      Choices.Type.none {Choices.Type.targetsBySlot = Map.singleton (SlotName.Type.MkSlotName (Text.pack "victim")) (Seq.singleton (Reference.Type.Labelled (Label.Type.MkLabel (Text.pack "bear"))))}
      " {\"targetsBySlot\":{\"victim\":[\"$bear\"]}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Choices.codec
