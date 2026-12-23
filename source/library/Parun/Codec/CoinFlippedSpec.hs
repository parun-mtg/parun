{-# LANGUAGE Safe #-}

module Parun.Codec.CoinFlippedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CoinFlipped as CoinFlipped
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CoinFlipped" $ do
  -- CR 705.2's outcomes, all three spelled: a codec that dropped the key would
  -- round-trip one of them by accident, and one that made it required would turn
  -- the winnerless flip below into a lost one.
  Spec.it s "MkCoinFlipped, a won flip" $
    CommonSpec.assertCodec
      s
      CoinFlipped.codec
      ( CoinFlipped.MkCoinFlipped
          { CoinFlipped.flipper = PlayerId.MkPlayerId 4,
            CoinFlipped.won = Just True
          }
      )
      " {\"flipper\":4,\"won\":true} "
  Spec.it s "MkCoinFlipped, a lost flip" $
    CommonSpec.assertCodec
      s
      CoinFlipped.codec
      ( CoinFlipped.MkCoinFlipped
          { CoinFlipped.flipper = PlayerId.MkPlayerId 5,
            CoinFlipped.won = Just False
          }
      )
      " {\"flipper\":5,\"won\":false} "
  -- CR 705.2's first sentence: a flip nobody won or lost, which is neither of
  -- the two above and must not round-trip as either.
  Spec.it s "MkCoinFlipped, a flip with no winner" $
    CommonSpec.assertCodec
      s
      CoinFlipped.codec
      ( CoinFlipped.MkCoinFlipped
          { CoinFlipped.flipper = PlayerId.MkPlayerId 6,
            CoinFlipped.won = Nothing
          }
      )
      " {\"flipper\":6} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CoinFlipped.codec
