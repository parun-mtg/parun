{-# LANGUAGE Safe #-}

module Parun.Codec.PlaySubgameSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlaySubgame as PlaySubgame
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlaySubgame as PlaySubgame
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlaySubgame" $ do
  -- CR 730.1: Shahrazad.
  Spec.it s "MkPlaySubgame" $
    CommonSpec.assertCodec
      s
      PlaySubgame.codec
      PlaySubgame.MkPlaySubgame {PlaySubgame.winner = SlotName.MkSlotName (Text.pack "won"), PlaySubgame.startingLife = Nothing, PlaySubgame.onBattlefield = 0}
      " {\"winner\":\"won\"} "
  -- Enter the Dungeon.
  Spec.it s "with a stated life total" $
    CommonSpec.assertCodec
      s
      PlaySubgame.codec
      PlaySubgame.MkPlaySubgame {PlaySubgame.winner = SlotName.MkSlotName (Text.pack "won"), PlaySubgame.startingLife = Just 5, PlaySubgame.onBattlefield = 0}
      " {\"winner\":\"won\",\"startingLife\":5} "
  -- Tug of War.
  Spec.it s "with cards on the battlefield" $
    CommonSpec.assertCodec
      s
      PlaySubgame.codec
      PlaySubgame.MkPlaySubgame {PlaySubgame.winner = SlotName.MkSlotName (Text.pack "won"), PlaySubgame.startingLife = Just 5, PlaySubgame.onBattlefield = 3}
      " {\"winner\":\"won\",\"startingLife\":5,\"onBattlefield\":3} "
