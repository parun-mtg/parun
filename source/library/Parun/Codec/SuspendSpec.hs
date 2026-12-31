{-# LANGUAGE Safe #-}

module Parun.Codec.SuspendSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Suspend as Suspend
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Suspend as Suspend
import qualified Parun.Types.SuspendCounters as SuspendCounters

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (Suspend.Suspend Keyword.Keyword)
codec = Suspend.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Suspend" $ do
  -- CR 702.62a: Rift Bolt's "Suspend 1--{R}".
  Spec.it s "MkSuspend" $
    CommonSpec.assertCodec
      s
      codec
      ( Suspend.MkSuspend
          { Suspend.counters = SuspendCounters.Literal 1,
            Suspend.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Red)]), Cost.components = []},
            Suspend.fromCommandZone = False
          }
      )
      " {\"counters\":{\"type\":\"Literal\",\"value\":1},\"cost\":{\"mana\":[{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Red\"}}]}} "
  Spec.it s "MkSuspend, from the command zone" $
    CommonSpec.assertCodec
      s
      codec
      (Suspend.MkSuspend {Suspend.counters = SuspendCounters.Literal 4, Suspend.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = []}, Suspend.fromCommandZone = True})
      " {\"counters\":{\"type\":\"Literal\",\"value\":4},\"cost\":{\"mana\":[]},\"fromCommandZone\":true} "
