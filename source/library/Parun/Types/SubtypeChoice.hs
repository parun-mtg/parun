{-# LANGUAGE Safe #-}

module Parun.Types.SubtypeChoice where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily

-- | The payload of Parun.Types.ChosenQuality's Subtype arm: which subtypes the
-- chooser picks one of (CR 205.3), and which choice it is.
data SubtypeChoice = MkSubtypeChoice
  { -- | Where in ObjectChoices.subtype the choice is written, replacing it and every later one.
    ordinal :: ChoiceOrdinal.ChoiceOrdinal,
    -- | Whether it must differ from the earlier choices (Illusionary Terrain).
    distinct :: ChoiceDistinct.ChoiceDistinct,
    -- | The family chosen from (Convincing Mirage's basic land types).
    family :: SubtypeFamily.SubtypeFamily,
    -- | The subtypes that can't be chosen (Imagecrafter's Wall).
    except :: [Subtype.Subtype],
    -- | The only subtypes offered, where the card lists them (Eclipsed Realms).
    among :: Maybe (NonEmpty.NonEmpty Subtype.Subtype),
    -- | Whether the chooser picks or randomness does (Camato Scout).
    selection :: CardSelection.CardSelection
  }
  deriving (Eq, Ord, Show)

-- | A first choice of any subtype of the family.
plain :: SubtypeFamily.SubtypeFamily -> SubtypeChoice
plain chosenFrom =
  MkSubtypeChoice
    { ordinal = ChoiceOrdinal.First,
      distinct = ChoiceDistinct.MayRepeat,
      family = chosenFrom,
      except = [],
      among = Nothing,
      selection = CardSelection.ByChoice
    }
