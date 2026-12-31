{-# LANGUAGE Safe #-}

-- Replacement effects (CR 614) of static abilities as Oracle text words them.
module Parun.Oracle.Replacement where

import qualified Data.Foldable as Foldable
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CeilingSpan as CeilingSpan
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- | A static ability's replacement effect (CR 614.1): "This land enters
-- tapped." (CR 614.1d), or "... unless [condition]." when it applies only
-- while a condition fails ('Trigger.unless'); "This creature enters
-- prepared." (CR 723.3a); "If a creature you control that's enchanted would
-- die, return it to its owner's hand instead." (CR 614.1a, 700.4). Any other
-- replacement effect, or one with a zone it functions from or a name, is not
-- spelled out here.
replacement :: Target.Context -> PrintedReplacement.PrintedReplacement card ability effect -> [Text.Text]
replacement context r = case r of
  PrintedReplacement.MkPrintedReplacement condition (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource (EntryRewrite.EntersTapState TapState.Tapped))) zones Nothing
    | Set.null zones -> case condition of
        -- The older wording is what a playtest card prints (Lazotep Archway).
        Nothing -> fmap (Target.self context <>) [Text.pack " enters tapped.", Text.pack " enters the battlefield tapped."]
        Just c -> do
          holding <- foldMap pure (Trigger.unless c)
          words' <- Trigger.condition context holding
          [Target.self context <> Text.pack " enters tapped unless " <> words' <> Text.pack "."]
  PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.Type.IsSource EntryRewrite.Prepared)) zones Nothing
    | Set.null zones -> [Target.self context <> Text.pack " enters prepared."]
  PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR (ZoneChangePattern.MkZoneChangePattern (Just Zone.Graveyard) (ControllerRelation.Related PlayerRelation.AnyPlayer) f Nothing Nothing False) Zone.Hand False False position False Nothing riders)) zones Nothing
    | Set.null zones,
      position == LibraryPosition.defaultValue,
      Seq.null riders,
      conjuncts <- Trigger.topConjuncts f,
      Foldable.elem (Filter.Type.IsInZone Zone.Battlefield) conjuncts,
      Foldable.elem (Filter.Type.HasCardType CardType.Creature) conjuncts -> do
        (one, _) <- Trigger.described context (Filter.Type.And (filter (/= Filter.Type.IsInZone Zone.Battlefield) conjuncts))
        [Text.pack ("If " <> one <> " would die, return it to its owner's hand instead.")]
  -- CR 615.10: "As long as this artifact is untapped, if a creature would
  -- deal combat damage to you, prevent 1 of that damage." (Thunderstaff)
  PrintedReplacement.MkPrintedReplacement (Just c) (ReplacementEffect.DamageR (DamageR.MkDamageR (DamagePattern.MkDamagePattern (Just DamageKind.Combat) f Nothing (Just (ControllerRelation.Related PlayerRelation.You)) Nothing Nothing Nothing Nothing) (DamageRewrite.PreventUpTo CeilingSpan.EachRecipient Nothing amount) riders False False)) zones Nothing
    | Set.null zones,
      Seq.null riders -> do
        gate <- Trigger.condition context c
        (one, _) <- Trigger.described context f
        n <- Target.amount amount
        [Text.pack ("As long as " <> Text.unpack gate <> ", if " <> one <> " would deal combat damage to you, prevent ") <> n <> Text.pack " of that damage."]
  _ -> []
