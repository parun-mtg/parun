{-# LANGUAGE Safe #-}

module Parun.Codec.AimedAtSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AimedAt as AimedAt
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AimedAt" $ do
  Spec.it s "MkAimedAt, both keys" $
    CommonSpec.assertCodec
      s
      AimedAt.codec
      ( AimedAt.MkAimedAt
          { AimedAt.defenders = AimedPlayers.Scoped (PlayerScope.Related PlayerRelation.You),
            AimedAt.kinds = Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker],
            AimedAt.permanents = Nothing
          }
      )
      " {\"defenders\":{\"type\":\"Scoped\",\"value\":{\"type\":\"You\"}},\"kinds\":[\"OfPlayer\",\"OfPlaneswalker\"]} "
  Spec.it s "MkAimedAt, with permanents" $
    CommonSpec.assertCodec
      s
      AimedAt.codec
      ( AimedAt.MkAimedAt
          { AimedAt.defenders = AimedPlayers.Scoped (PlayerScope.Related PlayerRelation.You),
            AimedAt.kinds = Set.singleton AttackTargetKind.OfPlaneswalker,
            AimedAt.permanents = Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Jace))
          }
      )
      " {\"defenders\":{\"type\":\"Scoped\",\"value\":{\"type\":\"You\"}},\"kinds\":[\"OfPlaneswalker\"],\"permanents\":{\"type\":\"HasSubtype\",\"value\":\"Jace\"}} "
