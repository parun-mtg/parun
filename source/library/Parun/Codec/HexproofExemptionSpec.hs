{-# LANGUAGE Safe #-}

module Parun.Codec.HexproofExemptionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.HexproofExemption as HexproofExemption
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HexproofExemption as HexproofExemption
import qualified Parun.Types.Untargetable as Untargetable

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.HexproofExemption" $ do
  -- Detection Tower's: creatures, and the players too.
  Spec.it s "an exemption reaching players" $
    Common.assertCodec
      s
      HexproofExemption.codec
      ( HexproofExemption.MkHexproofExemption
          { HexproofExemption.permanents = Filter.HasCardType CardType.Creature,
            HexproofExemption.players = True,
            HexproofExemption.waives = Untargetable.Hexproof
          }
      )
      " {\"permanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"players\":true} "
  -- Glaring Spotlight's: creatures only.
  Spec.it s "omits players when it reaches none" $
    Common.assertCodec
      s
      HexproofExemption.codec
      (HexproofExemption.MkHexproofExemption {HexproofExemption.permanents = Filter.HasCardType CardType.Creature, HexproofExemption.players = False, HexproofExemption.waives = Untargetable.Hexproof})
      " {\"permanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Autumn Willow's: itself, past shroud.
  Spec.it s "an exemption waiving shroud" $
    Common.assertCodec
      s
      HexproofExemption.codec
      (HexproofExemption.MkHexproofExemption {HexproofExemption.permanents = Filter.IsSource, HexproofExemption.players = False, HexproofExemption.waives = Untargetable.Shroud})
      " {\"permanents\":{\"type\":\"IsSource\"},\"waives\":\"Shroud\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s HexproofExemption.codec
