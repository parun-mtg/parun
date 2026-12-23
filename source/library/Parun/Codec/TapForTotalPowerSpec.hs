{-# LANGUAGE Safe #-}

module Parun.Codec.TapForTotalPowerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.TapForTotalPower as TapForTotalPower
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TotalPowerAct as TotalPowerAct

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (TapForTotalPower.TapForTotalPower Keyword.Keyword)
codec = TapForTotalPower.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TapForTotalPower" $ do
  -- CR 702.122a: crew 6. The 6 is a THRESHOLD on an aggregate, not a count -- the key name is where that differs from Sacrifice.
  Spec.it s "MkTapForTotalPower" $
    CommonSpec.assertCodec
      s
      codec
      ( TapForTotalPower.MkTapForTotalPower
          { TapForTotalPower.totalPower = 6,
            TapForTotalPower.whichPermanents = Filter.HasCardType CardType.Creature,
            TapForTotalPower.keywordCost = Nothing,
            TapForTotalPower.act = TotalPowerAct.Tap
          }
      )
      " {\"totalPower\":6,\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 702.171a: saddle 2's own cost, naming its keyword.
  Spec.it s "keywordCost" $
    CommonSpec.assertCodec
      s
      codec
      ( TapForTotalPower.MkTapForTotalPower
          { TapForTotalPower.totalPower = 2,
            TapForTotalPower.whichPermanents = Filter.HasCardType CardType.Creature,
            TapForTotalPower.keywordCost = Just TapKeyword.Saddle,
            TapForTotalPower.act = TotalPowerAct.Tap
          }
      )
      " {\"totalPower\":2,\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"keywordCost\":\"Saddle\"} "
  -- Phyrexian Dreadnought: the same threshold spent by sacrificing (CR 701.21a).
  Spec.it s "act" $
    CommonSpec.assertCodec
      s
      codec
      ( TapForTotalPower.MkTapForTotalPower
          { TapForTotalPower.totalPower = 12,
            TapForTotalPower.whichPermanents = Filter.HasCardType CardType.Creature,
            TapForTotalPower.keywordCost = Nothing,
            TapForTotalPower.act = TotalPowerAct.Sacrifice
          }
      )
      " {\"totalPower\":12,\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"act\":\"Sacrifice\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
