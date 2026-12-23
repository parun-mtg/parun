{-# LANGUAGE Safe #-}

module Parun.Codec.PlotFromZoneSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlotFromZone as PlotFromZone
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlotFromZone as PlotFromZone
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlotFromZone" $ do
  -- Fblthp, Lost on the Range's shape: nonland cards from the top of your library.
  Spec.it s "MkPlotFromZone" $
    CommonSpec.assertCodec
      s
      PlotFromZone.codec
      ( PlotFromZone.MkPlotFromZone
          { PlotFromZone.from = InZone.MkInZone {InZone.zone = Zone.Library, InZone.player = PlayerRef.Relative PlayerRelation.You},
            PlotFromZone.matching = Filter.Not (Filter.HasCardType CardType.Land)
          }
      )
      " {\"from\":{\"zone\":\"Library\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlotFromZone.codec
