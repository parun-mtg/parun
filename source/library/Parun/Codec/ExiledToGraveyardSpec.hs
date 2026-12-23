{-# LANGUAGE Safe #-}

module Parun.Codec.ExiledToGraveyardSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExiledToGraveyard as ExiledToGraveyard
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ExiledToGraveyard as ExiledToGraveyard
import qualified Parun.Types.Filter as Filter

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExiledToGraveyard" $ do
  Spec.it s "MkExiledToGraveyard" $
    CommonSpec.assertCodec
      s
      ExiledToGraveyard.codec
      ( ExiledToGraveyard.MkExiledToGraveyard
          { ExiledToGraveyard.count = 2,
            ExiledToGraveyard.filter = Filter.HasCardType CardType.Creature
          }
      )
      " {\"count\":2,\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ExiledToGraveyard.codec
