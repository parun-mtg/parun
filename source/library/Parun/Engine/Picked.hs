{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | What an answer by index chose, kept once its question is gone.
module Parun.Engine.Picked where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve as Resolve
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GraveyardArrangement as GraveyardArrangement
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ShortcutPick as ShortcutPick

-- | What an answer picked, asked in this game; Nothing where the answer says it
-- by itself. Forced, or it would hold the game.
picked :: GameState.GameState -> Prompt.Prompt r -> r -> Maybe ShortcutPick.ShortcutPick
picked gs prompt answer =
  let at :: [a] -> Natural.Natural -> Maybe a
      at offered n = Maybe.listToMaybe (List.genericDrop n offered)
      each :: ([a] -> ShortcutPick.ShortcutPick) -> [a] -> [Natural.Natural] -> Maybe ShortcutPick.ShortcutPick
      each kind offered = fmap (forced kind) . traverse (at offered)
      forced :: ([a] -> ShortcutPick.ShortcutPick) -> [a] -> ShortcutPick.ShortcutPick
      forced kind xs = Foldable.foldr seq (kind xs) xs
      one :: (a -> ShortcutPick.ShortcutPick) -> [a] -> Natural.Natural -> Maybe ShortcutPick.ShortcutPick
      one kind offered n = fmap (\x -> seq x (kind x)) (at offered n)
      namesOf source = ProjectedCharacteristics.names (Projection.project source gs)
   in case prompt of
        Prompt.OrderTriggers _ _ entries -> each ShortcutPick.Triggers entries answer
        Prompt.ChooseReplacement _ _ entries -> one ShortcutPick.Replacement entries answer
        Prompt.ChooseModes _ _ source _ _ -> do
          modes <- traverse (\idx -> Resolve.offeredMode source idx gs) (Foldable.toList answer)
          let names = namesOf source
          pure (seq names (forced (ShortcutPick.Modes names) modes))
        Prompt.ChooseClause _ _ source idx _ _ _ _ -> do
          clause <- answer
          mode <- Resolve.resolvingMode source idx gs
          let names = namesOf source
          pure (seq names (seq mode (ShortcutPick.Branch names mode clause)))
        Prompt.OrderForEach _ _ _ recipients -> each ShortcutPick.Recipients recipients answer
        Prompt.OrderTimestamps _ _ permanents -> each ShortcutPick.Objects permanents answer
        Prompt.OrderActivations _ _ permanents -> each ShortcutPick.Objects permanents answer
        Prompt.OrderEntries _ _ permanents -> each ShortcutPick.Objects permanents answer
        Prompt.ArrangeLibraryCards _ _ cards -> each ShortcutPick.Objects cards answer
        Prompt.ArrangeHandCards _ _ cards -> each ShortcutPick.Objects cards answer
        Prompt.ArrangeLibraryArrivals _ _ _ cards -> each ShortcutPick.Objects cards answer
        Prompt.ArrangeGraveyardCards _ _ cards -> case answer of
          GraveyardArrangement.AnyOrder -> Nothing
          GraveyardArrangement.InOrder order -> each ShortcutPick.Objects cards order
        Prompt.OrderCostComponents _ _ parts -> each ShortcutPick.CostParts (fmap snd parts) answer
        Prompt.ChooseEntryOption _ _ _ options -> one ShortcutPick.Shape options answer
        Prompt.ChooseTokenKind _ _ _ kinds -> one ShortcutPick.TokenKind (fmap (Face.name . NonEmpty.head . Card.faces) (NonEmpty.toList kinds)) answer
        Prompt.OrderComponentCards _ _ _ printings -> each ShortcutPick.Printings printings answer
        Prompt.ChooseStickerKeeper _ _ printings -> each ShortcutPick.Printings (NonEmpty.toList printings) [answer]
        _ -> Nothing
