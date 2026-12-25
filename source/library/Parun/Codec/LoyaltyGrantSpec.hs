{-# LANGUAGE Safe #-}

module Parun.Codec.LoyaltyGrantSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoyaltyGrant as LoyaltyGrant
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.LoyaltyClause as LoyaltyClause
import qualified Parun.Types.LoyaltyGrant as LoyaltyGrant

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoyaltyGrant" $ do
  -- The Wandering Emperor's own.
  Spec.it s "a Window grant" $
    CommonSpec.assertCodec
      s
      LoyaltyGrant.codec
      (LoyaltyGrant.MkLoyaltyGrant {LoyaltyGrant.relaxes = LoyaltyClause.Window, LoyaltyGrant.permanents = Filter.IsSource, LoyaltyGrant.ability = Nothing})
      " {\"relaxes\":{\"type\":\"Window\"},\"permanents\":{\"type\":\"IsSource\"}} "
  -- Comet, Stellar Pup's own.
  Spec.it s "a grant of one ability" $
    CommonSpec.assertCodec
      s
      LoyaltyGrant.codec
      (LoyaltyGrant.MkLoyaltyGrant {LoyaltyGrant.relaxes = LoyaltyClause.OncePerTurn, LoyaltyGrant.permanents = Filter.IsSource, LoyaltyGrant.ability = Just (AbilityName.MkAbilityName (Text.pack "roll"))})
      " {\"relaxes\":{\"type\":\"OncePerTurn\"},\"permanents\":{\"type\":\"IsSource\"},\"ability\":\"roll\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LoyaltyGrant.codec
