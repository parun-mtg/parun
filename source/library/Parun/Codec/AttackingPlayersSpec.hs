{-# LANGUAGE Safe #-}

module Parun.Codec.AttackingPlayersSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackingPlayers as AttackingPlayers
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackingPlayers" $ do
  Spec.it s "MkAttackingPlayers, every key" $
    CommonSpec.assertCodec
      s
      AttackingPlayers.codec
      ( AttackingPlayers.MkAttackingPlayers
          { AttackingPlayers.relation = PlayerRelation.Opponent,
            AttackingPlayers.attacked = SlotName.MkSlotName (Text.pack "attackedPlayer")
          }
      )
      " {\"relation\":\"Opponent\",\"attacked\":\"attackedPlayer\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackingPlayers.codec
