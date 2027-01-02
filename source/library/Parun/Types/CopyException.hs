{-# LANGUAGE Safe #-}

module Parun.Types.CopyException where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.RetainedCharacteristic as RetainedCharacteristic
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

-- | CR 707.9: one exception to the copying process, the "except ..." clause of
-- a copy effect, which carries a list of these (CR 707.9f).
--
-- Every arm writes into the copiable snapshot (CR 613.2a's layer 1a), never
-- into a later CR 613 layer (CR 707.9a, 707.9b), so a token copy of the copy
-- inherits the excepted value.
--
-- CR 707.9e's additional effect writes no characteristic, so it rides
-- CopyClause's `counters` and CreateCopy's `riders` instead.
data CopyException count ability
  = -- | CR 707.9a / 707.9b: the copy's power and toughness, as numbers or a defining ability.
    --
    -- A computed number is measured once, as the effect applies (CR 608.2h).
    -- Applying either also clears the copied characteristic-defining P/T
    -- (CR 707.9d), or a Gargantuan copying a Tarmogoyf would recompute rather
    -- than stay 7/7.
    SetPowerToughness (CopyPowerToughness.CopyPowerToughness count)
  | -- | CR 707.9a: the copy gains these abilities, which join the copiable values.
    --
    -- An excepted changeling is characteristic-defining (CR 604.3a(2)), so
    -- Parun.Engine.Projection.applySubtypeDefining picks it up at CR 613.3's
    -- start-of-layer moment.
    GainKeywords (Set.Set Keyword.Keyword)
  | -- | CR 707.9b: the copy loses every instance of each of these keywords.
    LoseKeywords (Set.Set Keyword.Keyword)
  | -- | CR 707.9a / 202.1a: the copy gains this keyword, its cost the copy's own mana cost.
    GainKeywordAtManaCost CostKeyword.CostKeyword
  | -- | CR 707.9a: the copy gains the triggered or activated ability this effect is written inside.
    --
    -- Read off the resolving object and written whole, this exception included,
    -- so the copy can copy again. Inside a delayed ability it is the ability
    -- that created that one (CR 113.2c;
    -- Parun.Engine.Resolve.Common.settlingThisAbility).
    GainThisAbility
  | -- | CR 707.9b: the copy hasn't the ability this effect is written inside, or whose reflexive ability it is in.
    LoseThisAbility
  | -- | CR 707.9b / 205.1a / 205.1b: the copy is these card types, instead or in addition.
    --
    -- This arm must NOT clear characteristicPT the way SetPowerToughness above
    -- does, nor touch the keywords a CDA is written as (CR 707.9d): a Metamorph
    -- copying a Tarmogoyf keeps the Goyf's CDA.
    CardTypes ChangeMode.ChangeMode (Set.Set CardType.CardType)
  | -- | CR 707.9b / 205.3: the copy is these subtypes in addition to its other types.
    --
    -- As for CardTypes, this arm must not clear characteristicPT nor touch a
    -- CDA's keywords (CR 707.9d).
    AddSubtypes (Set.Set Subtype.Subtype)
  | -- | CR 707.9b / 205.4b: the copy is these supertypes in addition to its other types.
    AddSupertypes (Set.Set Supertype.Supertype)
  | -- | CR 707.9b / 205.1a: these subtypes replace the copy's others of the same family.
    SetSubtypes (Set.Set Subtype.Subtype)
  | -- | CR 707.9b: the copy is NOT these supertypes, and keeps its others (CR 205.4b).
    RemoveSupertypes (Set.Set Supertype.Supertype)
  | -- | CR 707.9b / 201.1: this name replaces every name the copied object has.
    SetName CardName.CardName
  | -- | CR 707.9b / 201.1: the first letter of each name the copied object has is this one.
    SetInitial Text.Text
  | -- | CR 707.9b / 306.5a: the copy's printed loyalty is this one.
    SetLoyalty Loyalty.Loyalty
  | -- | CR 707.9b / 105.3: the copy is these colours, instead of its own or in addition to them.
    SetColors ChangeMode.ChangeMode (Set.Set Color.Color)
  | -- | CR 707.9b / 105.3: SetColors with any number of colours its controller chooses as it enters.
    --
    -- Parun.Engine.Event.Copy.becomeCopyAs asks and settles it into SetColors.
    ChooseColors ChangeMode.ChangeMode
  | -- | CR 707.9b over CR 202.1: the copy has no mana cost (CR 202.3a's value 0).
    NoManaCost
  | -- | CR 707.9a: the copy gains this quoted ability.
    GainAbility ability
  | -- | CR 707.9c: the copy retains its own value of this characteristic, from before the copy.
    --
    -- That is its printed value on the CR 707.5 entry road, and its previous
    -- copiable one on CR 707.4's. For colour the arm clears devoid
    -- (CR 702.114a) out of the copied snapshot, as SetColors does (CR 707.9d).
    DontCopy RetainedCharacteristic.RetainedCharacteristic
  deriving (Eq, Ord, Show)
