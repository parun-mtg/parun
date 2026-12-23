{-# LANGUAGE Safe #-}

module Parun.Codec.CompletedDungeonSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CompletedDungeon as CompletedDungeon
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CompletedDungeon as CompletedDungeon
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CompletedDungeon" $ do
  -- CR 309.7 asked of one dungeon by name -- a LEAF, so nothing here is a
  -- Quantity.
  Spec.it s "MkCompletedDungeon" $
    CommonSpec.assertCodec
      s
      CompletedDungeon.codec
      ( CompletedDungeon.MkCompletedDungeon
          { CompletedDungeon.player = PlayerRef.Relative PlayerRelation.AnyPlayer,
            CompletedDungeon.dungeon = CardName.MkCardName (Text.pack "Tomb of Annihilation")
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"dungeon\":\"Tomb of Annihilation\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CompletedDungeon.codec
