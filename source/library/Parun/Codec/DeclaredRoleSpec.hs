{-# LANGUAGE Safe #-}

module Parun.Codec.DeclaredRoleSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DeclaredRole as DeclaredRole
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.BlockRoads as BlockRoads
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DeclaredRole" $ do
  Spec.it s "Attacked anything" $
    Common.assertCodec
      s
      codec
      (DeclaredRole.Attacked Nothing Nothing)
      " {\"type\":\"Attacked\"} "
  Spec.it s "Attacked a battle" $
    Common.assertCodec
      s
      codec
      (DeclaredRole.Attacked (Just AttackTargetKind.OfBattle) Nothing)
      " {\"type\":\"Attacked\",\"value\":{\"kind\":\"OfBattle\"}} "
  Spec.it s "Attacked you" $
    Common.assertCodec
      s
      codec
      (DeclaredRole.Attacked (Just AttackTargetKind.OfPlayer) (Just PlayerRelation.You))
      " {\"type\":\"Attacked\",\"value\":{\"defender\":\"You\",\"kind\":\"OfPlayer\"}} "
  Spec.it s "Blocked" $
    Common.assertCodec
      s
      codec
      (DeclaredRole.Blocked Nothing)
      " {\"type\":\"Blocked\"} "
  Spec.it s "Blocked a token" $
    Common.assertCodec
      s
      codec
      (DeclaredRole.Blocked (Just Filter.IsToken))
      " {\"type\":\"Blocked\",\"value\":{\"type\":\"IsToken\"}} "
  Spec.it s "BlockedBy anything or nothing" $
    Common.assertCodec
      s
      codec
      (DeclaredRole.BlockedBy Nothing)
      " {\"type\":\"BlockedBy\"} "
  Spec.it s "BlockedBy a token" $
    Common.assertCodec
      s
      codec
      (DeclaredRole.BlockedBy (Just (BlockRoads.AnyRoad, Filter.IsToken)))
      " {\"type\":\"BlockedBy\",\"value\":{\"type\":\"IsToken\"}} "
  Spec.it s "BlockedBy a token that didn't enter blocking" $
    Common.assertCodec
      s
      codec
      (DeclaredRole.BlockedBy (Just (BlockRoads.ExceptEntering, Filter.IsToken)))
      " {\"type\":\"BlockedByExceptEntering\",\"value\":{\"type\":\"IsToken\"}} "
  Spec.it s "Enlisted" $
    Common.assertCodec
      s
      codec
      DeclaredRole.Enlisted
      " {\"type\":\"Enlisted\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s codec

codec :: Codec.Codec (DeclaredRole.DeclaredRole PlayerRelation.PlayerRelation (Filter.Filter Keyword.Keyword))
codec = DeclaredRole.codec (Filter.codec Keyword.codec)
