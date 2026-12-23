{-# LANGUAGE Safe #-}

module Parun.Codec.IgnoredAbilitySpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.IgnoredAbility as IgnoredAbility
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.IgnoredAbility as IgnoredAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.IgnoredAbility" $ do
  -- CR 116.2d: who ignores, whose ability, by what name, and for how long. The
  -- seat, the permanent and the name are all different types, so only the expiry
  -- could be confused with anything -- and CR 514.2's AtCleanup is what every
  -- printed producer arms.
  Spec.it s "a player ignoring one of a permanent's abilities until end of turn" $
    CommonSpec.assertCodec
      s
      IgnoredAbility.codec
      IgnoredAbility.MkIgnoredAbility
        { IgnoredAbility.player = PlayerId.MkPlayerId 1,
          IgnoredAbility.source = ObjectId.MkObjectId 7,
          IgnoredAbility.ability = AbilityName.MkAbilityName (Text.pack "search ban"),
          IgnoredAbility.expiry = Expiry.AtCleanup
        }
      " {\"player\":1,\"source\":7,\"ability\":\"search ban\",\"expiry\":{\"type\":\"AtCleanup\"}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s IgnoredAbility.codec
