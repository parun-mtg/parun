{-# LANGUAGE Safe #-}

module Parun.Codec.RequireAttackSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RequireAttack as RequireAttack
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RequireAttack as RequireAttack
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RequireAttack" $ do
  -- CR 508.1d, Alluring Siren's sentence.
  Spec.it s "MkRequireAttack, all three keys" $
    CommonSpec.assertCodec
      s
      RequireAttack.codec
      ( RequireAttack.MkRequireAttack
          { RequireAttack.duration = Duration.UntilEndOfTurn,
            RequireAttack.attacker = RestrictedCreatures.Named (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            RequireAttack.defender = Just (RecipientRef.Players (PlayerRef.Relative PlayerRelation.You))
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"attacker\":{\"type\":\"Named\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"defender\":{\"type\":\"Players\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- Courtly Provocateur's "attacks this turn if able": no defender, elided.
  Spec.it s "MkRequireAttack, no defender" $
    CommonSpec.assertCodec
      s
      RequireAttack.codec
      ( RequireAttack.MkRequireAttack
          { RequireAttack.duration = Duration.UntilEndOfTurn,
            RequireAttack.attacker = RestrictedCreatures.Named (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            RequireAttack.defender = Nothing
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"attacker\":{\"type\":\"Named\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s RequireAttack.codec
