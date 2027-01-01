{-# LANGUAGE Safe #-}

module Parun.Codec.BotPlaySpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BotPlay as BotPlay
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BotPlay as BotPlay.Type
import qualified Parun.Types.Difficulty as Difficulty.Type
import qualified Parun.Types.Persona as Persona.Type
import qualified Parun.Types.Playout as Playout.Type
import qualified Parun.Types.SearchBudget as SearchBudget.Type
import qualified Parun.Types.SearchMethod as SearchMethod.Type
import qualified Parun.Types.Weights as Weights.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BotPlay" $ do
  Spec.it s "a named level and style" $
    CommonSpec.assertCodec
      s
      BotPlay.codec
      (BotPlay.Type.MkBotPlay (Right Difficulty.Type.MkEasy) (Right Persona.Type.MkControl))
      " {\"level\":\"easy\",\"style\":\"control\"} "
  Spec.it s "a budget and weights no name has" $
    CommonSpec.assertCodec
      s
      BotPlay.codec
      (BotPlay.Type.MkBotPlay (Left (SearchBudget.Type.MkSearchBudget 1 2 3 4 Playout.Type.Polar 5 6 7 SearchMethod.Type.Flat)) (Left Weights.Type.neutral))
      " {\"budget\":{\"samples\":1,\"turns\":2,\"prompts\":3,\"candidates\":4,\"playout\":\"Polar\",\"mistakes\":5,\"margin\":6,\"finals\":7,\"method\":\"Flat\"},\"weights\":{\"ours\":{\"life\":1,\"hand\":1,\"power\":1,\"toughness\":1,\"lands\":1,\"permanents\":1,\"manaSources\":1},\"theirs\":{\"life\":1,\"hand\":1,\"power\":1,\"toughness\":1,\"lands\":1,\"permanents\":1,\"manaSources\":1}}} "
  Spec.it s "a level both named and spelled out, or neither, does not decode" $ do
    let refused json = Either.isLeft (Common.parse (Text.pack json) >>= Codec.decode BotPlay.codec)
    Spec.assertBool s (refused "{\"level\":\"easy\",\"budget\":{\"samples\":1,\"turns\":2,\"prompts\":3,\"candidates\":4,\"playout\":\"Polar\",\"mistakes\":5,\"margin\":6,\"finals\":7,\"method\":\"Flat\"},\"style\":\"control\"}") "both"
    Spec.assertBool s (refused "{\"style\":\"control\"}") "neither"
