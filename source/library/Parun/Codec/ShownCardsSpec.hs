{-# LANGUAGE Safe #-}

module Parun.Codec.ShownCardsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ShownCards as ShownCards
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ShownCards as ShownCards

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ShownCards" $ do
  Spec.it s "Hand" $
    CommonSpec.assertCodec
      s
      ShownCards.codec
      ShownCards.Hand
      " \"Hand\" "
  Spec.it s "TopOfLibrary" $
    CommonSpec.assertCodec
      s
      ShownCards.codec
      ShownCards.TopOfLibrary
      " \"TopOfLibrary\" "
  Spec.it s "FaceDownCreatures" $
    CommonSpec.assertCodec
      s
      ShownCards.codec
      ShownCards.FaceDownCreatures
      " \"FaceDownCreatures\" "
  Spec.it s "ExiledWithSource" $
    CommonSpec.assertCodec
      s
      ShownCards.codec
      ShownCards.ExiledWithSource
      " \"ExiledWithSource\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ShownCards.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ShownCards.codec
