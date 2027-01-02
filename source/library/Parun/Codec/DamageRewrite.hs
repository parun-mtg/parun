{-# LANGUAGE Safe #-}

module Parun.Codec.DamageRewrite where

import qualified Data.Sequence as Seq
import qualified Data.Typeable as Typeable
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.CeilingSpan as CeilingSpan
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.RedirectDestination as RedirectDestination
import qualified Parun.Codec.Rounding as Rounding
import qualified Parun.Codec.Scaling as Scaling
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CeilingSpan as CeilingSpan.Type
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient.Type
import qualified Parun.Types.RedirectDestination as RedirectDestination.Type

-- | The effect codec is a PARAMETER, since @RunEffects@ carries a card's
-- effects and neither module may name the other.
codec ::
  (Typeable.Typeable effect, Eq effect) =>
  Codec.Codec effect ->
  Codec.Codec (DamageRewrite.DamageRewrite effect)
codec effectCodec =
  Arm.tagged
    tagOf
    [ Arm.nullary "PreventAll" DamageRewrite.PreventAll,
      Arm.nullary "PreventRemovingShieldCounter" DamageRewrite.PreventRemovingShieldCounter,
      Arm.payload "PreventRemovingCounters" (CounterKind.codec Keyword.codec) DamageRewrite.PreventRemovingCounters (\x -> case x of DamageRewrite.PreventRemovingCounters y -> Just y; _ -> Nothing),
      Arm.payload "PreventNext" Common.natural DamageRewrite.PreventNext (\x -> case x of DamageRewrite.PreventNext y -> Just y; _ -> Nothing),
      Arm.payload "PreventAllBut" Common.natural DamageRewrite.PreventAllBut (\x -> case x of DamageRewrite.PreventAllBut y -> Just y; _ -> Nothing),
      Arm.payload "PreventUpTo" preventUpTo (\(span_, least, y) -> DamageRewrite.PreventUpTo span_ least y) (\x -> case x of DamageRewrite.PreventUpTo span_ least y -> Just (span_, least, y); _ -> Nothing),
      Arm.payload "PreventHalf" Rounding.codec DamageRewrite.PreventHalf (\x -> case x of DamageRewrite.PreventHalf y -> Just y; _ -> Nothing),
      Arm.payload "Scale" Scaling.codec DamageRewrite.Scale (\x -> case x of DamageRewrite.Scale y -> Just y; _ -> Nothing),
      Arm.payload "AddDieRoll" Common.natural DamageRewrite.AddDieRoll (\x -> case x of DamageRewrite.AddDieRoll y -> Just y; _ -> Nothing),
      Arm.payload "Redirect" (RedirectDestination.codec Recipient.codec) DamageRewrite.Redirect (\x -> case x of DamageRewrite.Redirect y -> Just y; _ -> Nothing),
      Arm.payload "RedirectNext" redirectNext (uncurry DamageRewrite.RedirectNext) (\x -> case x of DamageRewrite.RedirectNext n y -> Just (n, y); _ -> Nothing),
      Arm.payload "RedirectMatching" (Filter.codec Keyword.codec) DamageRewrite.RedirectMatching (\x -> case x of DamageRewrite.RedirectMatching y -> Just y; _ -> Nothing),
      Arm.payload "RunEffects" (runEffects effectCodec) (uncurry DamageRewrite.RunEffects) (\x -> case x of DamageRewrite.RunEffects y z -> Just (y, z); _ -> Nothing),
      Arm.nullary "TurnFaceUp" DamageRewrite.TurnFaceUp,
      Arm.nullary "AlsoToSourceController" DamageRewrite.AlsoToSourceController,
      Arm.nullary "HealSourceFirst" DamageRewrite.HealSourceFirst
    ]

-- | The remaining amount and the destination it moves damage to.
redirectNext :: Codec.Codec (Natural.Natural, RedirectDestination.Type.RedirectDestination Recipient.Type.Recipient)
redirectNext =
  Fields.object $
    (,)
      <$> Fields.required "remaining" Common.natural fst
      <*> Fields.required "to" (RedirectDestination.codec Recipient.codec) snd

-- | The effects run instead and the "If you can't" run in their place, the
-- latter absent for a rewrite printing none.
runEffects :: (Typeable.Typeable effect, Eq effect) => Codec.Codec effect -> Codec.Codec (Seq.Seq effect, Seq.Seq effect)
runEffects effectCodec =
  Fields.object $
    (,)
      <$> Fields.required "effects" (Common.seq effectCodec) fst
      <*> Fields.defaulted "ifCant" Seq.empty (Common.seq effectCodec) snd

-- | The ceiling and what it spans, the span absent for the usual one recipient
-- and the least absent for a ceiling not drawn at random.
preventUpTo :: Codec.Codec (CeilingSpan.Type.CeilingSpan, Maybe Natural.Natural, Quantity.Type.Quantity)
preventUpTo =
  Fields.object $
    (,,)
      <$> Fields.defaulted "span" CeilingSpan.Type.EachRecipient CeilingSpan.codec (\(span_, _, _) -> span_)
      <*> Fields.defaulted "drawnFrom" Nothing (Common.maybe Common.natural) (\(_, least, _) -> least)
      <*> Fields.required "amount" Quantity.codec (\(_, _, amount) -> amount)

tagOf :: DamageRewrite.DamageRewrite effect -> String
tagOf x = case x of
  DamageRewrite.PreventAll {} -> "PreventAll"
  DamageRewrite.PreventRemovingShieldCounter {} -> "PreventRemovingShieldCounter"
  DamageRewrite.PreventRemovingCounters {} -> "PreventRemovingCounters"
  DamageRewrite.PreventNext {} -> "PreventNext"
  DamageRewrite.PreventAllBut {} -> "PreventAllBut"
  DamageRewrite.PreventUpTo {} -> "PreventUpTo"
  DamageRewrite.PreventHalf {} -> "PreventHalf"
  DamageRewrite.Scale {} -> "Scale"
  DamageRewrite.AddDieRoll {} -> "AddDieRoll"
  DamageRewrite.Redirect {} -> "Redirect"
  DamageRewrite.RedirectNext {} -> "RedirectNext"
  DamageRewrite.RedirectMatching {} -> "RedirectMatching"
  DamageRewrite.RunEffects {} -> "RunEffects"
  DamageRewrite.TurnFaceUp {} -> "TurnFaceUp"
  DamageRewrite.AlsoToSourceController {} -> "AlsoToSourceController"
  DamageRewrite.HealSourceFirst {} -> "HealSourceFirst"
