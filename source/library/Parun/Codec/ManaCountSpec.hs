{-# LANGUAGE Safe #-}

module Parun.Codec.ManaCountSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaCount as ManaCount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaCount" $ do
  -- Omnath, Locus of Mana's "each unspent green mana you have".
  Spec.it s "MkManaCount, your own green" $
    CommonSpec.assertCodec
      s
      ManaCount.codec
      (ManaCount.MkManaCount (PlayerRef.Relative PlayerRelation.You) (ManaFilter.OfType (ManaType.Colored Color.Green)))
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"filter\":{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Green\"}}} "
  -- The other end of both fields, so a codec that dropped either payload would
  -- round-trip one of these and not both.
  Spec.it s "MkManaCount, every player's whole pool" $
    CommonSpec.assertCodec
      s
      ManaCount.codec
      (ManaCount.MkManaCount (PlayerRef.Relative PlayerRelation.AnyPlayer) ManaFilter.Any)
      " {\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"filter\":{\"type\":\"Any\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ManaCount.codec
