{-# LANGUAGE Safe #-}

-- What an ability's words have named so far, which later words may refer back
-- to (CR 608.2c) and which its target slots are read off (CR 601.2c).
module Parun.Oracle.Syntax.Scope where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot

data Scope = MkScope
  { -- | Parsing, the target slots announced so far. Rendering, those not yet
    -- announced.
    slots :: Map.Map SlotName.SlotName TargetSlot.TargetSlot,
    -- | Parsing, the names the next target slots take, in the order the text
    -- announces them. Slot names are card data's own, never printed.
    supply :: [SlotName.SlotName],
    -- | What "it" may name: the object named last, which a trigger's own source
    -- is under two names.
    antecedent :: [SlotName.SlotName],
    -- | What "that" may call the antecedent besides a creature, by how it was
    -- described: "that Hero".
    called :: [Text.Text],
    -- | The permanents a description last took in, which are "them" until
    -- another object is named.
    gathered :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Whether the antecedent is several objects, which are "them".
    plural :: Bool,
    -- | Whom "that player" names: the player named last.
    person :: Maybe SlotName.SlotName,
    -- | Whether a permanent's own ability is speaking, whose "other" is any but
    -- it. A spell has no other.
    permanent :: Bool,
    -- | Rendering, what the words call the permanent the source is attached to:
    -- "enchanted creature". None for a source that attaches to nothing.
    host :: [Text.Text],
    -- | What the source is, by its type line: a creature "dies" (CR 700.4), and
    -- "~ or another Ally", said of an Ally, is any of them.
    kinds :: Set.Set (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Show)

-- | The scope of a source nothing is known of, before it says anything.
empty :: Scope
empty = MkScope {slots = Map.empty, supply = [], antecedent = [], called = [], gathered = Nothing, plural = False, person = Nothing, permanent = False, host = [], kinds = Set.empty}
