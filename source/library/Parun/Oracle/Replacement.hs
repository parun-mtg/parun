{-# LANGUAGE Safe #-}

-- Replacement effects (CR 614) of static abilities as Oracle text words them.
module Parun.Oracle.Replacement where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ControllerRelation as ControllerRelation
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
        Nothing -> [Target.self context <> Text.pack " enters tapped."]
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
      elem (Filter.Type.IsInZone Zone.Battlefield) conjuncts,
      elem (Filter.Type.HasCardType CardType.Creature) conjuncts -> do
        (one, _) <- Trigger.described context (Filter.Type.And (filter (/= Filter.Type.IsInZone Zone.Battlefield) conjuncts))
        [Text.pack ("If " <> one <> " would die, return it to its owner's hand instead.")]
  _ -> []
