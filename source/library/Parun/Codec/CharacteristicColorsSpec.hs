{-# LANGUAGE Safe #-}

module Parun.Codec.CharacteristicColorsSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CharacteristicColors as CharacteristicColors
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.Color as Color

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CharacteristicColors" $ do
  Spec.it s "named colours" $
    CommonSpec.assertCodec
      s
      CharacteristicColors.codec
      (CharacteristicColors.MkCharacteristicColors {CharacteristicColors.colors = Set.fromList [Color.White, Color.Green], CharacteristicColors.chosen = False, CharacteristicColors.outsideIdentity = False})
      " {\"colors\":[\"White\",\"Green\"]} "
  Spec.it s "the chosen colour" $
    CommonSpec.assertCodec
      s
      CharacteristicColors.codec
      (CharacteristicColors.MkCharacteristicColors {CharacteristicColors.colors = Set.empty, CharacteristicColors.chosen = True, CharacteristicColors.outsideIdentity = False})
      " {\"chosen\":true} "
  Spec.it s "colours outside the colour identity" $
    CommonSpec.assertCodec
      s
      CharacteristicColors.codec
      (CharacteristicColors.MkCharacteristicColors {CharacteristicColors.colors = Set.singleton Color.White, CharacteristicColors.chosen = False, CharacteristicColors.outsideIdentity = True})
      " {\"colors\":[\"White\"],\"outsideIdentity\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CharacteristicColors.codec
