{-# LANGUAGE Safe #-}

module Parun.Codec.CounterRestrictionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterRestriction as CounterRestriction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterRestriction" $ do
  -- Solemnity's second sentence (CR 101.2 / CR 122.6), which names no kind, so
  -- the key is absent -- the wire form data/cards/solemnity.json writes.
  Spec.it s "MkCounterRestriction, no kind named" $
    CommonSpec.assertCodec
      s
      CounterRestriction.codec
      ( CounterRestriction.MkCounterRestriction
          CounterAct.Put
          (Affected.Matching (Filter.HasCardType CardType.Creature))
          Nothing
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Melira, Sylvok Outcast's second sentence, which names one.
  Spec.it s "MkCounterRestriction, a named kind" $
    CommonSpec.assertCodec
      s
      CounterRestriction.codec
      ( CounterRestriction.MkCounterRestriction
          CounterAct.Put
          (Affected.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))
          (Just CounterKind.MinusOneMinusOne)
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},\"kind\":{\"type\":\"MinusOneMinusOne\"}} "
  -- Fear of Sleep Paralysis's third paragraph, the one that forbids a removal.
  Spec.it s "MkCounterRestriction, a removal" $
    CommonSpec.assertCodec
      s
      CounterRestriction.codec
      ( CounterRestriction.MkCounterRestriction
          CounterAct.Remove
          (Affected.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)))
          (Just CounterKind.Stun)
      )
      " {\"act\":\"Remove\",\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"Opponent\"}}},\"kind\":{\"type\":\"Stun\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounterRestriction.codec
