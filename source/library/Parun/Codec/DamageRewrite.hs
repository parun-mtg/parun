{-# LANGUAGE ApplicativeDo #-}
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

-- | The wire format is unchanged by the conversion to a bundle.
--
-- The effect codec is a PARAMETER rather than an import, for the reason
-- Parun.Codec.DamageR gives: @RunEffects@ carries a card's effects and neither
-- module may name the other.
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
      Arm.payload "PreventUpTo" preventUpTo (uncurry DamageRewrite.PreventUpTo) (\x -> case x of DamageRewrite.PreventUpTo span_ y -> Just (span_, y); _ -> Nothing),
      Arm.payload "PreventHalf" Rounding.codec DamageRewrite.PreventHalf (\x -> case x of DamageRewrite.PreventHalf y -> Just y; _ -> Nothing),
      Arm.payload "Scale" Scaling.codec DamageRewrite.Scale (\x -> case x of DamageRewrite.Scale y -> Just y; _ -> Nothing),
      Arm.payload "Redirect" (RedirectDestination.codec Recipient.codec) DamageRewrite.Redirect (\x -> case x of DamageRewrite.Redirect y -> Just y; _ -> Nothing),
      Arm.payload "RedirectNext" redirectNext (uncurry DamageRewrite.RedirectNext) (\x -> case x of DamageRewrite.RedirectNext n y -> Just (n, y); _ -> Nothing),
      Arm.payload "RedirectMatching" (Filter.codec Keyword.codec) DamageRewrite.RedirectMatching (\x -> case x of DamageRewrite.RedirectMatching y -> Just y; _ -> Nothing),
      Arm.payload "RunEffects" (runEffects effectCodec) (uncurry DamageRewrite.RunEffects) (\x -> case x of DamageRewrite.RunEffects y z -> Just (y, z); _ -> Nothing),
      Arm.nullary "TurnFaceUp" DamageRewrite.TurnFaceUp,
      Arm.nullary "AlsoToSourceController" DamageRewrite.AlsoToSourceController,
      Arm.nullary "HealSourceFirst" DamageRewrite.HealSourceFirst
    ]

-- | The counted redirection's two halves keyed by name rather than positional,
-- the convention every payload follows (#1464): the remaining amount and the
-- destination it moves damage to.
redirectNext :: Codec.Codec (Natural.Natural, RedirectDestination.Type.RedirectDestination Recipient.Type.Recipient)
redirectNext = Fields.object $ do
  remaining <- Fields.required "remaining" Common.natural fst
  to <- Fields.required "to" (RedirectDestination.codec Recipient.codec) snd
  pure (remaining, to)

-- | The effects run instead and the "If you can't" run in their place, the
-- latter absent for a rewrite printing none.
runEffects :: (Typeable.Typeable effect, Eq effect) => Codec.Codec effect -> Codec.Codec (Seq.Seq effect, Seq.Seq effect)
runEffects effectCodec = Fields.object $ do
  effects <- Fields.required "effects" (Common.seq effectCodec) fst
  ifCant <- Fields.defaulted "ifCant" Seq.empty (Common.seq effectCodec) snd
  pure (effects, ifCant)

-- | The ceiling and what it spans, the span absent for the usual one recipient.
preventUpTo :: Codec.Codec (CeilingSpan.Type.CeilingSpan, Quantity.Type.Quantity)
preventUpTo = Fields.object $ do
  span_ <- Fields.defaulted "span" CeilingSpan.Type.EachRecipient CeilingSpan.codec fst
  amount <- Fields.required "amount" Quantity.codec snd
  pure (span_, amount)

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
  DamageRewrite.Redirect {} -> "Redirect"
  DamageRewrite.RedirectNext {} -> "RedirectNext"
  DamageRewrite.RedirectMatching {} -> "RedirectMatching"
  DamageRewrite.RunEffects {} -> "RunEffects"
  DamageRewrite.TurnFaceUp {} -> "TurnFaceUp"
  DamageRewrite.AlsoToSourceController {} -> "AlsoToSourceController"
  DamageRewrite.HealSourceFirst {} -> "HealSourceFirst"
