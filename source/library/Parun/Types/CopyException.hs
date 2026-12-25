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

-- | CR 707.9: one exception to the copying process, the "except ..." clause of a
-- copy effect. Quicksilver Gargantuan's "except it's 7/7" is CR 707.9d's own
-- worked example; Dack's Duplicate's "except it has haste and dethrone" is CR
-- 707.9a's; Phyrexian Metamorph's "except it's an artifact in addition to its
-- other types" is the carve-out CR 707.9d's last two sentences make.
--
-- A LIST of these rides EntryRewrite.AsCopy (one per Parun.Types.CopyClause),
-- Parun.Types.BecomeCopy and Parun.Types.CreateCopy rather than one: the printed
-- clauses are joined by "and" (Moritte of the Frost states three), and CR 707.9f
-- reads "any other exceptions that effect includes" -- plural, of one effect.
--
-- ALL THREE CARRIERS take the same list, since CR 707.9 is a rider on the copying
-- process rather than on the door the copy arrives by: Copycrook's "except it
-- has [ability]" and Unstable Shapeshifter's "except it has this ability" are the
-- same sentence over CR 707.5's entry replacement and CR 707.4's battlefield
-- change, and Multiversal Recruitment's "except it isn't legendary" is that
-- sentence over CR 707.1's token mint.
--
-- Every arm writes into the COPIABLE snapshot (CR 613.2a's layer 1a), never into
-- a later CR 613 layer, which
-- is what CR 707.9a and CR 707.9b both require: the excepted value or ability
-- "becomes part of the copiable values" of the copy. A token copy of the copy
-- therefore inherits the excepted value with no further machinery, where a
-- layer-7b write on the object would be left behind (CR 707.2's exclusion of
-- "other effects").
--
-- CR 707.9e's exception -- one that is an ADDITIONAL EFFECT rather than a
-- characteristic (Altered Ego's additional +1\/+1 counters) -- is not an arm here
-- and cannot be, for the reason above: it writes no characteristic. It rides the
-- carriers instead, as CopyClause's `counters` and CreateCopy's `riders`.
--
-- Parametric in the ABILITY for GainAbility's payload: a quoted ability is a
-- Parun.Types.GrantedAbility, which reaches Parun.Types.Effect and so this module,
-- the cycle Parun.Types.GrantedAbility's own variable exists to open.
-- Parametric in the NUMBER for Parun.Types.CopyPowerToughness's reason.
data CopyException count ability
  = -- | CR 707.9a / 707.9b: the copy's power and toughness are these numbers
    -- ("except it's 7/7"), or what this characteristic-defining ability sets
    -- (Colossal Clone Master's "it has 'This creature's power and toughness are
    -- each equal to ...'"), instead of the copied object's.
    --
    -- A computed number (Saw in Half's half, Benthic Anomaly's total) is
    -- measured once, as the effect applies (CR 608.2h), and copied from then on
    -- (CR 707.9b). One measured at every projection is a CR 604.3a(2) ability
    -- instead, in layer 7a.
    --
    -- Applying the numbers ALSO clears the copied characteristic-defining P/T,
    -- which is CR 707.9d: an effect that "provides a specific set of values for
    -- a certain characteristic" does not copy the CDA defining it. Without that
    -- half the CDA would win at layer 7a and a Gargantuan copying a Tarmogoyf
    -- would recompute rather than stay 7/7. The defined kind replaces it, for
    -- Parun.Types.CopyPowerToughness's reason.
    SetPowerToughness (CopyPowerToughness.CopyPowerToughness count)
  | -- | CR 707.9a: the copy gains these abilities as part of the copying process
    -- ("except it has haste and dethrone"), so they join the copiable values.
    --
    -- A Set, and one arm for the whole clause rather than one per keyword: the
    -- printed sentence names them joined by "and" (Dack's Duplicate states two).
    --
    -- CR 604.3a(2) makes an ability acquired this way CHARACTERISTIC-DEFINING,
    -- which falls out of writing it into the snapshot: the copy's keywords are
    -- in place before layer 4, so Parun.Engine.Projection.applySubtypeDefining
    -- picks up an excepted changeling at CR 613.3's start-of-layer moment rather
    -- than in timestamp order (Omni-Changeling).
    GainKeywords (Set.Set Keyword.Keyword)
  | -- | CR 707.9b: the copy loses these keywords ("loses soulbond", Mirage
    -- Phalanx), every instance of each (Parun.Engine.Keyword.leftAfterLosing).
    LoseKeywords (Set.Set Keyword.Keyword)
  | -- | CR 707.9a again, one ability kind over: the copy gains the ability this
    -- copy effect is written inside ("except it has this ability", Unstable
    -- Shapeshifter), so that ability joins the copiable values.
    --
    -- NULLARY, and self-referential by construction. The printed words are a
    -- reference and not a quotation, so there is nothing to carry: the ability is
    -- read off the resolving object at CR 608.2's execution
    -- (Parun.Engine.Resolve.Arms.Objects's BecomeCopy arm), and what is written into the
    -- snapshot is that whole ability -- this exception included. So the copy's
    -- own instance is what "this ability" names the next time it resolves, which
    -- is what lets a Shapeshifter copy a second creature and a third. A payload
    -- would have to be the ability that contains it, which no finite value is.
    --
    -- EITHER KIND of ability, since CR 707.9a names none: the words are read off
    -- the resolving object's Parun.Types.Source, so a triggered carrier joins the
    -- copy's triggeredAbilities and an activated one its activatedAbilities
    -- (Dimir Doppelganger's "{1}{U}{B}: ... except it has this ability"). Inside
    -- a delayed ability it is the ability that created that one (CR 113.2c,
    -- Aurora Shifter; Parun.Engine.Resolve.Common.settlingThisAbility).
    GainThisAbility
  | -- | CR 707.9b / 205.1a / 205.1b: the copy is these card types instead of its
    -- own, or in addition to them, as the mode says (Dino DNA's "it's a ...
    -- creature"; Phyrexian Metamorph's "except it's an artifact"). The Replace
    -- mode alone keeps instant and sorcery and drops uncorrelated subtypes (CR
    -- 205.1a).
    --
    -- A Set for GainKeywords' reason: one printed clause names as many as it
    -- likes at once (Dollhouse of Horrors' "a 0/0 Construct artifact creature").
    --
    -- NOTHING ELSE MOVES, and that is CR 707.9d's last two sentences rather than
    -- an omission: its strip of the copied object's characteristic-defining
    -- ability "does not apply to copy effects with exceptions that state the
    -- object is a certain card type, supertype, and/or subtype 'in addition to
    -- its other types'". So this arm must NOT clear characteristicPT the way
    -- SetPowerToughness above does, and it must not touch the keywords a CDA is
    -- written as -- a Metamorph copying a Tarmogoyf keeps the Goyf's CDA.
    CardTypes ChangeMode.ChangeMode (Set.Set CardType.CardType)
  | -- | CR 707.9b over CR 205.3's part of the type line: the copy is these
    -- subtypes "in addition to its other types" (Wall of Stolen Identity's "a
    -- Wall"), so they JOIN the copied subtypes.
    --
    -- A separate arm from CardTypes and not one Set over the whole type line,
    -- because CR 205.1 makes card types, supertypes and subtypes three different
    -- parts of it and Parun.Types.ProjectedCharacteristics keeps three fields; one
    -- printed clause naming two of them at once (Synth Infiltrator's "a Synth
    -- artifact creature") is two exceptions in the same list, which is what the
    -- list is for.
    --
    -- NOTHING ELSE MOVES, for CardTypes' reason: CR 707.9d's last two
    -- sentences name subtype alongside card type in the carve-out, and its
    -- Glasspool Mimic example is explicit that a copied changeling survives the
    -- exception. So this arm must not clear characteristicPT and must not touch
    -- the keywords a characteristic-defining ability is written as.
    AddSubtypes (Set.Set Subtype.Subtype)
  | -- | CR 707.9b / 205.1b over CR 205.4a's part of the type line: the copy is
    -- these supertypes "in addition to its other types" (Sakashima the
    -- Impostor's "legendary"), so they JOIN the copied supertypes.
    --
    -- A UNION for CR 205.4b's reason, which is RemoveSupertypes' reason one
    -- direction over: an object that gains a supertype "retains any other
    -- supertypes it had", so a Sakashima copying a snow permanent is snow AND
    -- legendary.
    --
    -- A Set, and its own arm rather than a share of AddSubtypes, for AddSubtypes'
    -- reason: CR 205.1 makes the three parts of the type line three fields on
    -- Parun.Types.ProjectedCharacteristics, and Moritte of the Frost's "legendary
    -- and snow in addition to its other types" names two supertypes in one
    -- clause.
    --
    -- NOTHING ELSE MOVES, for CardTypes' reason: CR 707.9d's last two
    -- sentences name supertype in the carve-out, so the copied
    -- characteristic-defining ability stays -- and there would be nothing to
    -- strip in any case, RemoveSupertypes' reason below.
    AddSupertypes (Set.Set Supertype.Supertype)
  | -- | CR 707.9b / 205.1a: these subtypes replace the copy's others of the
    -- same family (Dino DNA's "a ... Dinosaur creature", Shelob, Child of
    -- Ungoliant's "a Food artifact").
    SetSubtypes (Set.Set Subtype.Subtype)
  | -- | CR 707.9b: the copy is NOT these supertypes, whatever the copied object's
    -- were ("except it isn't legendary", Multiversal Recruitment).
    --
    -- A DIFFERENCE and not a replacement of the whole supertype set, which is CR
    -- 205.4b: an object that loses a supertype "retains any other supertypes it
    -- had", so a copy of a snow legendary permanent is still snow. The arm is the
    -- subtractive counterpart of AddSupertypes rather than a SetSupertypes.
    --
    -- A Set for CardTypes' reason, though every printing names Legendary
    -- alone; CR 205.4a lists five supertypes and none of the sentence's shape
    -- says only one may appear.
    --
    -- CR 707.9d's strip has nothing to take here and that is not an omission: it
    -- drops the characteristic-defining ability that DEFINES the excepted
    -- characteristic, and no parun characteristic-defining ability defines a
    -- supertype -- Parun.Types.ProjectedCharacteristics carries characteristicPT
    -- and reaches subtypes through CR 702.73a's changeling, and nothing else.
    RemoveSupertypes (Set.Set Supertype.Supertype)
  | -- | CR 707.9b over CR 201.1's characteristic: the copy's name is this one
    -- rather than the copied object's ("except its name is Sakashima the
    -- Impostor").
    --
    -- ONE CardName where Parun.Types.ProjectedCharacteristics keeps a SET, so the
    -- arm replaces the whole set with it. CR 709.4a's two names are a split
    -- card's, and no printed exception states more than one, so a copy that took
    -- this exception has exactly the name the clause says -- which is what CR
    -- 704.5j then reads.
    --
    -- CR 707.9d's strip has nothing to take, RemoveSupertypes' reason: it drops
    -- the characteristic-defining ability that DEFINES the excepted
    -- characteristic, and no parun characteristic-defining ability defines a name.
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
  | -- | CR 707.9c: the copy does not copy the original's value of this
    -- characteristic and retains its own instead (Vesuvan Doppelganger's
    -- "except it doesn't copy that creature's color"; Bombardment's supertypes,
    -- by its ruling).
    --
    -- RETAINS rather than clears, which is what separates it from SetColors and
    -- RemoveSupertypes: the exception states no value, so the copy keeps the
    -- value it had before the copy effect applied -- its printed one on the CR
    -- 707.5 entry road, and on CR 707.4's road the one its previous copiable
    -- values carried.
    --
    -- CR 707.9d's strip applies to colour: the arm clears devoid (CR 702.114a)
    -- out of the copied snapshot, exactly as SetColors does. No
    -- characteristic-defining ability defines a supertype or a name, so it has
    -- nothing to take there.
    DontCopy RetainedCharacteristic.RetainedCharacteristic
  deriving (Eq, Ord, Show)
