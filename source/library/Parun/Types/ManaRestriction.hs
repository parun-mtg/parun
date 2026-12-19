{-# LANGUAGE Safe #-}

module Parun.Types.ManaRestriction where

import qualified Data.Set as Set
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

-- | CR 106.6's first shape: "some spells or abilities that produce mana restrict
-- how that mana can be spent".
--
-- A FIELD PER PAYMENT KIND and not one filter, because the restriction names a
-- payment KIND before it names a predicate. Rule 106.6 itself enumerates no
-- kinds -- it says only that the spending is restricted -- so the taxonomy comes
-- from the printed cards: Mishra's Workshop's "only to cast artifact spells" is
-- CR 601.2h's payment, Omen Hawker's "only to activate abilities" is CR 602.2b's,
-- Overgrown Zealot's "only to turn permanents face up" is CR 116.2b's special
-- action, and Creeping Peeper's "only to cast an enchantment spell, unlock a
-- door, or turn a permanent face up" names three kinds in one clause -- which is
-- also what says unlocking and turning face up are two kinds and not one. One
-- filter cannot say which kind a mana is for, and the difference is not one a
-- predicate could carry: the payments are about different objects, a spell being
-- cast, an ability's source, and the permanent a special action is taken on.
--
-- SIX payment fields and not one per payment the engine can make: CR 116.2
-- alone lists twelve special actions, and what earns a field is a PRINTED rider
-- naming that payment. Karfell Harbinger's "only to foretell a card from your
-- hand" earned CR 116.2h's. Plotting (CR 116.2k), CR 508.1j \/ 509.1f's combat
-- toll and CR 118.12's resolution-time payment share
-- Parun.Types.PaymentSubject's ForNeither arm with nothing here but
-- keywordAbilities, which names the keyword ability making a resolution-time
-- payment (Adarkar Unicorn's cumulative upkeep). Cultivator Drone's "pay a cost that contains {C}" and
-- Rosheen Meanderer's "costs that contain {X}" name no payment kind but the
-- cost's symbols, so they reach every kind (paysCostsContaining).
--
-- Unless prohibits is set (below), Nothing on a field REFUSES that kind of
-- payment outright; @Just f@ permits it when the object being paid for matches
-- @f@. @Just (Filter.And [])@ is the unconditional permission -- Omen Hawker
-- says nothing about WHICH abilities -- and Parun.Types.Filter's own haddock
-- names that spelling as the trivial predicate. Every field Nothing would be mana no payment may spend, which no
-- printing means; Parun.CardSpec lints it out of the pool.
--
-- Read as above, the fields name the ONLY payments the mana may pay for. With
-- prohibits set they name the payments it may NOT pay for and leave every other
-- payment open, Parun.Types.PaymentSubject's ForNeither arm included: Hydraulic
-- Helper's "can't be spent to cast a nonartifact spell" still pays for an
-- artifact spell, an activation and CR 118.12's resolution-time payment.
--
-- The whole record sits under a Maybe on both carriers
-- (Parun.Types.ManaAddition, Parun.Types.ManaUnit), where Nothing is "no CR 106.6
-- clause at all" -- almost every mana ever made.
--
-- Parun.Engine.Mana.admitsUnder is the one reader, and it picks the field by
-- the payment's Parun.Types.PaymentSubject rather than by anything about the
-- mana.
data ManaRestriction = MkManaRestriction
  { -- | CR 601.2h: the payment made while a spell is being cast. The filter is
    -- evaluated against that SPELL.
    casts :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 602.2b: the payment made while an ability is being activated. The
    -- filter is evaluated against the ability's SOURCE, which is the object
    -- "activate abilities of artifacts" is about.
    activations :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 602.2b \/ 118.12, asked of the ABILITY rather than its source: an
    -- activation of an ability that keyword indicates, or a payment as one it
    -- minted resolves, whatever its source -- CR 717.2c's "to gain a Class
    -- level" (Sorcerer Class), CR 702.24a's "to pay cumulative upkeep costs"
    -- (Adarkar Unicorn).
    keywordAbilities :: Maybe (KeywordDesignator.KeywordDesignator Keyword.Keyword),
    -- | CR 116.2m \/ 709.5e: the unlock cost of a locked half, paid as a special
    -- action. The filter is evaluated against the PERMANENT being unlocked.
    unlocks :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 116.2b: the cost of turning a permanent face up, paid as a special
    -- action. The filter is evaluated against the PERMANENT being turned face
    -- up, which is the object Tin Street Gossip's "turn creatures face up" is
    -- about.
    turnsFaceUp :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 116.2b again, asked of the PROCEDURE rather than the permanent: a
    -- turn-face-up taken by one of these (Qarsi Deceiver's "pay a mana cost to
    -- turn a manifested creature face up, or pay a morph cost").
    turnUpProcedures :: Set.Set TurnUpProcedure.TurnUpProcedure,
    -- | CR 116.2h \/ 702.143a: the {2} paid to foretell a card, as a special
    -- action. The filter is evaluated against the CARD being foretold.
    foretells :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 106.6: the fields name the payments this mana can't be spent on,
    -- rather than the only ones it can (Hydraulic Helper).
    prohibits :: Bool,
    -- | CR 106.6 / 107.4b: the mana may pay a cost's generic mana. False for
    -- Jegantha, the Wellspring's "can't be spent to pay generic mana costs",
    -- written with prohibits set and no payment named, so every payment admits
    -- it and only its generic symbols refuse it.
    paysGeneric :: Bool,
    -- | CR 106.6: the mana may also pay any cost containing a symbol of one of
    -- these kinds, whatever the payment: {C} for Cultivator Drone, {X} for
    -- Rosheen Meanderer.
    paysCostsContaining :: Set.Set ManaSymbolKind.ManaSymbolKind
  }
  deriving (Eq, Ord, Show)

-- | Every field Nothing: the record no printing means on its own. THE one
-- exhaustive construction site outside the codec, so a field added later is
-- named here by -Werror rather than silently defaulted at each caller.
none :: ManaRestriction
none =
  MkManaRestriction
    { casts = Nothing,
      activations = Nothing,
      keywordAbilities = Nothing,
      unlocks = Nothing,
      turnsFaceUp = Nothing,
      turnUpProcedures = Set.empty,
      foretells = Nothing,
      prohibits = False,
      paysGeneric = True,
      paysCostsContaining = Set.empty
    }

-- | The CR 106.6 clause permitting only casts that match this filter, which is
-- the shape Geosurge and Mishra's Workshop print. Not every restricted printing
-- has it: Omen Hawker fills the activation field instead and Overgrown Zealot
-- the turn-face-up one.
onlyCasts :: Filter.Filter Keyword.Keyword -> ManaRestriction
onlyCasts f = none {casts = Just f}
