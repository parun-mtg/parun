{-# LANGUAGE Safe #-}

-- | Opening a booster: the cards of one layout, drawn from its sheets.
module Parun.Play.Booster where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Generator as Generator
import qualified Parun.Types.Booster as Booster
import qualified Parun.Types.BoosterLayout as BoosterLayout
import qualified Parun.Types.BoosterSheet as BoosterSheet
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Generator as Generator.Type
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | A booster of this set, `coloured` each printing's colours: a layout drawn
-- by its weight, then its sheets' cards ('drawn'), sheet by sheet. Two sheets
-- may give the same printing.
open :: (Monad m) => (PrintingIdentity.PrintingIdentity -> Set.Set Color.Color) -> Booster.Booster -> State.StateT Generator.Type.Generator m [PrintingIdentity.PrintingIdentity]
open coloured booster = do
  layout <- Generator.weighted (fmap (\l -> (toRational (BoosterLayout.weight l), l)) (Booster.layouts booster))
  let holding = Map.intersectionWith (,) (BoosterLayout.contents layout) (Booster.sheets booster)
  Foldable.concat <$> traverse (uncurry (drawn coloured)) (Map.elems holding)

-- | This many cards of a sheet, drawn again until they are balanced where the
-- sheet is to be: only a draw of a card per colour or more, from a sheet
-- with a card of each colour alone to draw, so a balanced draw always comes.
drawn :: (Monad m) => (PrintingIdentity.PrintingIdentity -> Set.Set Color.Color) -> Natural.Type.Natural -> BoosterSheet.BoosterSheet -> State.StateT Generator.Type.Generator m [PrintingIdentity.PrintingIdentity]
drawn coloured n sheet =
  let printings = printingsOf sheet
      asked = BoosterSheet.balanced sheet && n >= Natural.length colors && balance coloured (Map.keys printings)
      again cards = asked && not (balance coloured cards)
   in distinct n printings >>= \cards -> if again cards then drawn coloured n sheet else pure cards

-- | Every colour, each of which a balanced draw has.
colors :: [Color.Color]
colors = [minBound .. maxBound]

-- | Whether these hold a card of each colour alone.
balance :: (PrintingIdentity.PrintingIdentity -> Set.Set Color.Color) -> [PrintingIdentity.PrintingIdentity] -> Bool
balance coloured cards = Set.isSubsetOf (Set.fromList (fmap Set.singleton colors)) (Set.fromList (fmap coloured cards))

-- | A sheet's printings that can be drawn, by their weights.
printingsOf :: BoosterSheet.BoosterSheet -> Map.Map PrintingIdentity.PrintingIdentity Natural.Type.Natural
printingsOf sheet =
  let ofSet (set, byNumber) = Map.mapKeysMonotonic (PrintingIdentity.MkPrintingIdentity set) byNumber
   in Map.filter (> 0) (Foldable.foldMap ofSet (Map.toList (BoosterSheet.cards sheet)))

-- | This many different options, each drawn by its weight from those left; all
-- of them where there are fewer.
distinct :: (Monad m, Ord a) => Natural.Type.Natural -> Map.Map a Natural.Type.Natural -> State.StateT Generator.Type.Generator m [a]
distinct n options = case NonEmpty.nonEmpty (Map.toList options) of
  Just some | n > 0 -> do
    one <- Generator.weighted (fmap (\(a, weight) -> (toRational weight, a)) some)
    (one :) <$> distinct (n - 1) (Map.delete one options)
  _ -> pure []
