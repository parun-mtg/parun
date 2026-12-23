{-# LANGUAGE Safe #-}

module Parun.Codec.ForbidAttackSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ForbidAttack as ForbidAttack
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbidAttack as ForbidAttack
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ForbidAttack" $ do
  -- CR 508.1c. Netter en-Dal's own payload, aimedAt elided.
  Spec.it s "MkForbidAttack, aimedAt elided" $
    CommonSpec.assertCodec
      s
      ForbidAttack.codec
      ( ForbidAttack.MkForbidAttack
          { ForbidAttack.duration = Duration.UntilEndOfTurn,
            ForbidAttack.affected = RestrictedCreatures.Named (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            ForbidAttack.aimedAt = Nothing
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"affected\":{\"type\":\"Named\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- CR 611.2c / 802.3a. Chronomantic Escape's own payload.
  Spec.it s "MkForbidAttack, a class aimed at a player" $
    CommonSpec.assertCodec
      s
      ForbidAttack.codec
      ( ForbidAttack.MkForbidAttack
          { ForbidAttack.duration = Duration.UntilNextTurnOf (PlayerRef.Relative PlayerRelation.You),
            ForbidAttack.affected = RestrictedCreatures.Matching (Filter.HasCardType CardType.Creature),
            ForbidAttack.aimedAt = Just (AimedAt.MkAimedAt (AimedPlayers.Scoped (PlayerScope.Related PlayerRelation.You)) (Set.singleton AttackTargetKind.OfPlayer) Nothing)
          }
      )
      " {\"duration\":{\"type\":\"UntilNextTurnOf\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"aimedAt\":{\"defenders\":{\"type\":\"Scoped\",\"value\":{\"type\":\"You\"}},\"kinds\":[\"OfPlayer\"]}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ForbidAttack.codec
