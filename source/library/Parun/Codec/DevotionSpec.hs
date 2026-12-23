{-# LANGUAGE Safe #-}

module Parun.Codec.DevotionSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Devotion as Devotion
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Devotion as Devotion
import qualified Parun.Types.DevotionColors as DevotionColors
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Devotion" $ do
  -- CR 700.5: whose devotion and to which colours -- a LEAF, so nothing here is
  -- a Quantity.
  Spec.it s "MkDevotion" $
    CommonSpec.assertCodec
      s
      Devotion.codec
      ( Devotion.MkDevotion
          { Devotion.player = PlayerRef.Relative PlayerRelation.You,
            Devotion.colors = DevotionColors.Listed (Set.fromList [Color.White, Color.Black])
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"colors\":{\"type\":\"Listed\",\"value\":[\"White\",\"Black\"]}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Devotion.codec
