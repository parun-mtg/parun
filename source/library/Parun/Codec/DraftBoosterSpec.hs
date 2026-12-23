{-# LANGUAGE Safe #-}

module Parun.Codec.DraftBoosterSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DraftBooster as DraftBooster
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DraftBooster as DraftBooster

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DraftBooster" $ do
  Spec.it s "CommanderLegends" $
    CommonSpec.assertCodec s DraftBooster.codec DraftBooster.CommanderLegends " \"CommanderLegends\" "
  Spec.it s "CommanderMasters" $
    CommonSpec.assertCodec s DraftBooster.codec DraftBooster.CommanderMasters " \"CommanderMasters\" "
  Spec.it s "BattleForBaldursGate" $
    CommonSpec.assertCodec s DraftBooster.codec DraftBooster.BattleForBaldursGate " \"BattleForBaldursGate\" "
