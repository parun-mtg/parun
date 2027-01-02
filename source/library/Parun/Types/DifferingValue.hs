{-# LANGUAGE Safe #-}

module Parun.Types.DifferingValue where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Subtype as Subtype

-- | One value a card holds on a Parun.Types.DifferentIn axis, which a group
-- kept apart may hold at most once, or of a Parun.Types.Trait, which a group
-- sharing it holds in common.
data DifferingValue
  = -- | A name (CR 201.2b).
    MkName CardName.CardName
  | -- | A word of a name, the letter it begins with (CR 201.1), or an artist.
    MkWord Text.Text
  | -- | A power, toughness or mana value (CR 208.1, 202.3), or which illustration.
    MkNumber Integer
  | -- | A card type (CR 205.2a).
    MkCardType CardType.CardType
  | -- | An object's whole set of card types (CR 205.2a).
    MkCardTypeSet (Set.Set CardType.CardType)
  | -- | A controller or owner (CR 110.2, 108.3).
    MkPlayer PlayerId.PlayerId
  | -- | A colour (CR 105.2).
    MkColor Color.Color
  | -- | A creature or land type (CR 205.3m, 205.3i).
    MkSubtype Subtype.Subtype
  | -- | A sector designation (CR 702.158e).
    MkDesignation Designation.Designation
  | -- | What an attacking creature is attacking (CR 508.1b).
    MkAttackTarget AttackTarget.AttackTarget
  deriving (Eq, Ord, Show)
