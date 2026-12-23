{-# LANGUAGE Safe #-}

module Parun.Codec.TokenPatternSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TokenPattern as TokenPattern
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TokenPattern as TokenPattern

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TokenPattern" $ do
  Spec.it s "MkTokenPattern" $
    CommonSpec.assertCodec
      s
      TokenPattern.codec
      TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False}
      " {\"whose\":{\"type\":\"You\"}} "
  -- CR 111.1: Queen Allenal of Ruadach's "creature tokens".
  Spec.it s "a pattern naming what the token is" $
    CommonSpec.assertCodec
      s
      TokenPattern.codec
      TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.HasCardType CardType.Creature, TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False}
      " {\"whose\":{\"type\":\"You\"},\"whatToken\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 111.2: Xorn's "if you would create".
  Spec.it s "a pattern naming the creator" $
    CommonSpec.assertCodec
      s
      TokenPattern.codec
      TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.You, TokenPattern.whose = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False}
      " {\"creator\":{\"type\":\"You\"}} "
  -- CR 109.5: Related AnyPlayer is what a pattern that says nothing about the
  -- controller means, so each key is omitted.
  Spec.it s "an all-default value omits every optional key" $
    CommonSpec.assertCodec
      s
      TokenPattern.codec
      TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False}
      " {} "
  -- CR 614.16: Doubling Season's "if an effect would create".
  Spec.it s "a pattern reaching effects only" $
    CommonSpec.assertCodec
      s
      TokenPattern.codec
      TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = True, TokenPattern.firstEachTurn = False}
      " {\"whose\":{\"type\":\"You\"},\"effectsOnly\":true} "
  Spec.it s "a pattern reaching the first creation each turn" $
    CommonSpec.assertCodec
      s
      TokenPattern.codec
      TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = True}
      " {\"whose\":{\"type\":\"You\"},\"firstEachTurn\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TokenPattern.codec
