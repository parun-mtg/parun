{-# LANGUAGE Safe #-}

module Parun.Types.CounterKind where

import qualified Parun.Types.CounterName as CounterName

-- | CR 122.1: a marker that modifies characteristics or interacts with a rule.
-- Its KIND is a closed-half classification: the rules core reads counts by
-- kind and never cases on a card. A PLAYER's counters (CR 122.1f, 122.1i) are
-- Parun.Types.PlayerCounterKind's.
--
-- Ord is load-bearing: CounterKind is a Map key on Object.counters.
--
-- PARAMETRIC in the keyword to break a module cycle: Parun.Types.Keyword names
-- Filter, which names this type. Every module but Filter writes the single
-- application `CounterKind Keyword`.
data CounterKind keyword
  = PlusOnePlusOne -- CR 122.1a: +1/+1
  | MinusOneMinusOne -- CR 122.1a: -1/-1
  | -- | CR 122.1b: a keyword counter causes the object to gain that keyword, at
    -- layer 6 (CR 613.1f) and NOT at layer 7c. The rule's list of eligible
    -- keywords is NOT enforced here: `Keyword Defender` is representable.
    Keyword keyword
  | -- | CR 122.1e / 306.5c: a planeswalker's loyalty on the battlefield is this
    -- count, never a Parun.Types.Loyalty, which carries only CR 306.5a's
    -- PRINTED number.
    Loyalty
  | -- | CR 715.3: the counters a Saga tracks its progress with, which CR 122.1
    -- gives no lettered clause.
    Lore
  | -- | CR 122.1g / 310.4c: a battle's defense on the battlefield is this
    -- count, never a Parun.Types.Defense, which carries only CR 310.4a's
    -- PRINTED number.
    Defense
  | -- | CR 702.62a / 702.63a: the counters suspend and vanishing count down.
    Time
  | -- | CR 702.32a: the counters fading counts down. A KIND OF ITS OWN rather
    -- than reusing Time: the rules name them apart, and a permanent with both
    -- keywords would count one pile twice.
    Fade
  | -- | CR 702.24a: the counters cumulative upkeep counts UP, every instance
    -- counting ONE pile (CR 702.24b).
    Age
  | -- | CR 122.1c: shield counters on a permanent create one replacement effect
    -- and one prevention effect that protect it, MINTED from the presence of
    -- any such counter (Parun.Engine.Projection.shieldOf); applying either
    -- takes one off. Not CR 122.1b's indestructible counter: it grants no
    -- keyword.
    Shield
  | -- | CR 122.1h: finality counters on a permanent create a single replacement
    -- effect that exiles it instead of its going to the graveyard, minted
    -- from the PRESENCE of any such counter
    -- (Parun.Engine.Projection.finalityOf). Unlike Shield, applying it
    -- removes no counter.
    Finality
  | -- | CR 122.1d: stun, one replacement effect that removes a counter instead
    -- of the permanent becoming untapped. Shield's posture: the removal is in
    -- the effect itself, so Parun.Engine.Projection.stunOf mints one row from
    -- the PRESENCE of any such counter, however many there are.
    --
    -- NOT Parun.Types.Effect's DoesNotUntapNext, which suppresses CR 502.3's
    -- turn-based action alone, where this replaces the untap EVENT wherever it
    -- comes from (CR 701.26b) and spends a counter each time.
    Stun
  | -- | CR 711.2: the counters a leveler creature tracks its level with, read
    -- through a level ability's "as long as" CONDITION in card data, so the
    -- modifications come from the card and never from the counter. A Class's
    -- level is not a counter (CR 717.4) but Object.classLevel.
    Level
  | -- | CR 122.1j: a hone counter on an Equipment gives +1/+0 to any creature
    -- it is attached to. The one kind read off one object and applied to
    -- ANOTHER: Parun.Engine.Projection.counterGathered emits it at
    -- Layer.ModifyPT (CR 613.4c) over Parun.Engine.Projection.honeAffected,
    -- read live.
    Hone
  | -- | CR 122.1a: a +X/+Y counter other than +1/+1 and -1/-1 -- Frankenstein's
    -- Monster's +2/+0 and +0/+2. Those two keep their own constructors because
    -- CR 704.5q annihilates them against each other; 'powerToughness' and
    -- Parun.Codec.CounterKind send them there, so each counter has one spelling.
    UnsafePowerToughness Integer Integer
  | -- | CR 122.1: a kind no rule in the CR reads, identified by the NAME the
    -- card prints -- Gemstone Caverns' luck counter. ONE arm for the whole open
    -- set: no module under @source/library/Parun/Engine@ looks inside the
    -- payload, and only the card's own text reads its count.
    --
    -- Counters with the same name are interchangeable, so
    -- Parun.Codec.CounterName.make rejects a spelling that collides with a
    -- constructor above. That module's familyOf cases over this type without a
    -- wildcard, so a constructor added above owes a
    -- Parun.Types.CounterKindFamily constructor and a spelling there.
    Named CounterName.CounterName
  deriving (Eq, Ord, Show)

-- | CR 122.1a's +X/+Y counter, the one door into 'UnsafePowerToughness'.
powerToughness :: Integer -> Integer -> CounterKind keyword
powerToughness power toughness = case (power, toughness) of
  (1, 1) -> PlusOnePlusOne
  (-1, -1) -> MinusOneMinusOne
  _ -> UnsafePowerToughness power toughness
