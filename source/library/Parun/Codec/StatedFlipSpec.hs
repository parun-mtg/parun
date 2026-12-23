{-# LANGUAGE Safe #-}

module Parun.Codec.StatedFlipSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.StatedFlip as StatedFlip
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.StatedFlip as StatedFlip

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StatedFlip" $ do
  -- A statement of neither half, which is what every field defaulting away
  -- encodes to.
  Spec.it s "MkStatedFlip" $
    CommonSpec.assertCodec
      s
      StatedFlip.codec
      StatedFlip.MkStatedFlip
        { StatedFlip.face = Nothing,
          StatedFlip.wins = False,
          StatedFlip.firstEachTurn = False
        }
      " {} "
  -- CR 705.3 as Edgar, King of Figaro prints it: both halves, narrowed to the
  -- first flip of the turn.
  Spec.it s "MkStatedFlip stating both halves" $
    CommonSpec.assertCodec
      s
      StatedFlip.codec
      StatedFlip.MkStatedFlip
        { StatedFlip.face = Just CoinFace.Heads,
          StatedFlip.wins = True,
          StatedFlip.firstEachTurn = True
        }
      " {\"face\":\"Heads\",\"wins\":true,\"firstEachTurn\":true} "
  -- A win stated alone, so wins and firstEachTurn cannot trade places.
  Spec.it s "MkStatedFlip stating a win alone" $
    CommonSpec.assertCodec
      s
      StatedFlip.codec
      StatedFlip.MkStatedFlip
        { StatedFlip.face = Nothing,
          StatedFlip.wins = True,
          StatedFlip.firstEachTurn = False
        }
      " {\"wins\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s StatedFlip.codec
