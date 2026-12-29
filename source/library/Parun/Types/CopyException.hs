{-# LANGUAGE Safe #-}

module Parun.Types.CopyException where

import qualified Data.Set as Set
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.RetainedCharacteristic as RetainedCharacteristic
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

-- | CR 707.9: one exception to the copying process, the "except ..." clause of
-- a copy effect. A copy effect carries a LIST of these (CR 707.9f).
--
-- Every arm writes into the COPIABLE snapshot (CR 613.2a's layer 1a), never
-- into a later CR 613 layer (CR 707.9a, 707.9b), so a token copy of the copy
-- inherits the excepted value.
--
-- CR 707.9e's ADDITIONAL EFFECT (Altered Ego's additional +1\/+1 counters) is
-- not an arm here, since it writes no characteristic: it rides CopyClause's
-- `counters` and CreateCopy's `riders`.
--
-- Parametric in the ABILITY to open the import cycle
-- Parun.Types.GrantedAbility's own variable opens, and in the NUMBER for
-- Parun.Types.CopyPowerToughness's reason.
data CopyException count ability
  = -- | CR 707.9a / 707.9b: the copy's power and toughness are these numbers
    -- ("except it's 7/7"), or what this characteristic-defining ability sets
    -- (Colossal Clone Master's "it has 'This creature's power and toughness are
    -- each equal to ...'"), instead of the copied object's.
    --
    -- A computed number is measured once, as the effect applies (CR 608.2h),
    -- and copied from then on (CR 707.9b).
    --
    -- Applying the numbers ALSO clears the copied characteristic-defining P/T
    -- (CR 707.9d), or a Gargantuan copying a Tarmogoyf would recompute rather
    -- than stay 7/7.
    SetPowerToughness (CopyPowerToughness.CopyPowerToughness count)
  | -- | CR 707.9a: the copy gains these abilities as part of the copying
    -- process ("except it has haste and dethrone"), so they join the copiable
    -- values.
    --
    -- CR 604.3a(2) makes an ability acquired this way CHARACTERISTIC-DEFINING,
    -- so Parun.Engine.Projection.applySubtypeDefining picks up an excepted
    -- changeling at CR 613.3's start-of-layer moment (Omni-Changeling).
    GainKeywords (Set.Set Keyword.Keyword)
  | -- | CR 707.9b: the copy loses these keywords ("loses soulbond", Mirage
    -- Phalanx), every instance of each (Parun.Engine.Keyword.leftAfterLosing).
    LoseKeywords (Set.Set Keyword.Keyword)
  | -- | CR 707.9a: the copy gains the ability this copy effect is written
    -- inside ("except it has this ability", Unstable Shapeshifter), so that
    -- ability joins the copiable values.
    --
    -- NULLARY, since a payload would have to be the ability that contains it:
    -- the ability is read off the resolving object
    -- (Parun.Engine.Resolve.Arms.Objects's BecomeCopy arm) and written whole,
    -- this exception included, so the copy can copy again.
    --
    -- EITHER KIND of ability, joining the copy's triggeredAbilities or
    -- activatedAbilities (Dimir Doppelganger). Inside a delayed ability it is
    -- the ability that created that one (CR 113.2c, Aurora Shifter;
    -- Parun.Engine.Resolve.Common.settlingThisAbility).
    GainThisAbility
  | -- | CR 707.9b / 205.1a / 205.1b: the copy is these card types instead of
    -- its own, or in addition to them, as the mode says. The Replace mode alone
    -- keeps instant and sorcery and drops uncorrelated subtypes (CR 205.1a).
    --
    -- NOTHING ELSE MOVES (CR 707.9d's last two sentences): this arm must NOT
    -- clear characteristicPT the way SetPowerToughness above does, nor touch
    -- the keywords a CDA is written as. A Metamorph copying a Tarmogoyf keeps
    -- the Goyf's CDA.
    CardTypes ChangeMode.ChangeMode (Set.Set CardType.CardType)
  | -- | CR 707.9b over CR 205.3's part of the type line: the copy is these
    -- subtypes "in addition to its other types" (Wall of Stolen Identity's "a
    -- Wall"), so they JOIN the copied subtypes.
    --
    -- NOTHING ELSE MOVES, as for CardTypes: this arm must not clear
    -- characteristicPT nor touch the keywords a CDA is written as (CR 707.9d's
    -- Glasspool Mimic example).
    AddSubtypes (Set.Set Subtype.Subtype)
  | -- | CR 707.9b / 205.4b: the copy is these supertypes "in addition to its
    -- other types" (Sakashima the Impostor's "legendary"), so they JOIN the
    -- copied ones. The copied characteristic-defining ability stays (CR
    -- 707.9d).
    AddSupertypes (Set.Set Supertype.Supertype)
  | -- | CR 707.9b / 205.1a: these subtypes replace the copy's others of the
    -- same family (Dino DNA's "a ... Dinosaur creature", Shelob, Child of
    -- Ungoliant's "a Food artifact").
    SetSubtypes (Set.Set Subtype.Subtype)
  | -- | CR 707.9b: the copy is NOT these supertypes, whatever the copied
    -- object's were ("except it isn't legendary", Multiversal Recruitment), and
    -- keeps its others (CR 205.4b).
    --
    -- CR 707.9d's strip has nothing to take here: no parun
    -- characteristic-defining ability defines a supertype.
    RemoveSupertypes (Set.Set Supertype.Supertype)
  | -- | CR 707.9b over CR 201.1's characteristic: the copy's name is this one
    -- rather than the copied object's ("except its name is Sakashima the
    -- Impostor"), replacing the whole set Parun.Types.ProjectedCharacteristics
    -- keeps.
    SetName CardName.CardName
  | -- | CR 707.9b / 306.5a: the copy's printed loyalty is this one rather than
    -- the copied object's ("has starting loyalty X", Ob Nixilis, the Adversary).
    SetLoyalty Loyalty.Loyalty
  | -- | CR 707.9b / 105.3: the copy is these colours instead of its own, or in
    -- addition to them, as the mode says ("it's white"; The Jolly Balloon Man's
    -- "red ... in addition to its other colors").
    SetColors ChangeMode.ChangeMode (Set.Set Color.Color)
  | -- | CR 707.9b over CR 202.1: the copy has no mana cost (CR 202.3a's value 0).
    NoManaCost
  | -- | CR 707.9a: the copy gains this quoted ability ("except it has '{2}{U}{U}:
    -- Return this creature to its owner's hand'", Mercurial Pretender).
    GainAbility ability
  | -- | CR 707.9c: the copy retains its own value of this characteristic
    -- (Vesuvan Doppelganger's "except it doesn't copy that creature's color").
    --
    -- RETAINS rather than clears: the copy keeps the value it had before the
    -- copy effect applied, its printed one on the CR 707.5 entry road, and on
    -- CR 707.4's road the one its previous copiable values carried.
    --
    -- CR 707.9d's strip applies to colour: the arm clears devoid (CR 702.114a)
    -- out of the copied snapshot, as SetColors does.
    DontCopy RetainedCharacteristic.RetainedCharacteristic
  deriving (Eq, Ord, Show)
