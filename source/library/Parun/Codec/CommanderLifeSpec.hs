{-# LANGUAGE Safe #-}

module Parun.Codec.CommanderLifeSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CommanderLife as CommanderLife
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CommanderLife as CommanderLife
import qualified Parun.Types.StartingLifeChange as StartingLifeChange

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CommanderLife" $ do
  Spec.it s "MkCommanderLife" $
    CommonSpec.assertCodec
      s
      CommanderLife.codec
      ( CommanderLife.MkCommanderLife
          { CommanderLife.identity = Just (Set.singleton Color.White),
            CommanderLife.change = StartingLifeChange.IncreasedBy 10
          }
      )
      " {\"identity\":[\"White\"],\"change\":{\"type\":\"IncreasedBy\",\"value\":10}} "

  Spec.it s "MkCommanderLife whatever the deck's color identity" $
    CommonSpec.assertCodec
      s
      CommanderLife.codec
      ( CommanderLife.MkCommanderLife
          { CommanderLife.identity = Nothing,
            CommanderLife.change = StartingLifeChange.SetTo 30
          }
      )
      " {\"change\":{\"type\":\"SetTo\",\"value\":30}} "
