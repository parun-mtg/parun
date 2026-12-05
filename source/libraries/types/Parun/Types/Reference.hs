{-# LANGUAGE Safe #-}

module Parun.Types.Reference where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Existence as Existence
import qualified Parun.Types.Label as Label

-- | How a scenario names a seat or an object without an id, which a setup
-- change would renumber and another engine could not read.
data Reference
  = -- | The seat or object the board labelled so.
    Labelled Label.Label
  | -- | The object of this existence with this card name, 1-based in creation
    -- order across every zone among the objects of that existence (CR 400.7).
    Printed Existence.Existence CardName.CardName Natural.Natural
  | -- | CR 603.3: the topmost triggered ability on the stack from this source.
    TriggerOf Reference
  | -- | CR 602.2: the topmost activated ability on the stack from this source.
    AbilityOf Reference
  | -- | CR 601.2a: the spell this card became when it was last cast this turn,
    -- whether or not it is still on the stack.
    SpellOf Reference
  | -- | CR 405.2: the object this many places from the top of the stack,
    -- 1-based.
    OnStack Natural.Natural
  deriving (Eq, Ord, Show)
