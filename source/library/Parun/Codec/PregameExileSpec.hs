{-# LANGUAGE Safe #-}

module Parun.Codec.PregameExileSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PregameExile as PregameExile
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PregameExile as PregameExile

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PregameExile" $ do
  Spec.it s "one card, the default" $
    CommonSpec.assertCodec s PregameExile.codec (PregameExile.MkPregameExile (Filter.HasCardType CardType.Creature) 1 (Just 1)) " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "three or more" $
    CommonSpec.assertCodec s PregameExile.codec (PregameExile.MkPregameExile (Filter.HasCardType CardType.Creature) 3 Nothing) " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"atLeast\":3,\"atMost\":null} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PregameExile.codec
