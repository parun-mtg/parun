{-# LANGUAGE Safe #-}

module Parun.Types.CounterKind where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Parun.Types.CounterName as CounterName

-- | CR 122.1: a marker that modifies characteristics or interacts with a rule.
-- The rules core reads counts by kind and never cases on a card. A PLAYER's
-- counters are Parun.Types.PlayerCounterKind's.
--
-- Ord is load-bearing: CounterKind is a Map key on Object.counters.
data CounterKind keyword
  = PlusOnePlusOne -- CR 122.1a: +1/+1
  | MinusOneMinusOne -- CR 122.1a: -1/-1
  | -- | CR 122.1b: the object gains this keyword, at layer 6 (CR 613.1f) and NOT at layer 7c.
    --
    -- The rule's list of eligible keywords is NOT enforced here: `Keyword
    -- Defender` is representable.
    Keyword keyword
  | -- | CR 122.1e / 306.5c: a planeswalker's loyalty in play, never a Parun.Types.Loyalty.
    Loyalty
  | -- | CR 715.3: the counters a Saga tracks its progress with.
    Lore
  | -- | CR 122.1g / 310.4c: a battle's defense in play, never a Parun.Types.Defense.
    Defense
  | -- | CR 702.62a / 702.63a: the counters suspend and vanishing count down.
    Time
  | -- | CR 702.32a: the counters fading counts down. The rules name them apart from Time.
    Fade
  | -- | CR 702.24a: the counters cumulative upkeep counts UP, one pile for all (CR 702.24b).
    Age
  | -- | CR 122.1c: any number make one replacement and one prevention effect, each taking one off.
    Shield
  | -- | CR 122.1h: any number make one replacement effect; applying it removes no counter.
    Finality
  | -- | CR 122.1d: any number make one replacement effect, removing one instead of untapping.
    --
    -- It replaces the untap EVENT wherever that comes from (CR 701.26b), where
    -- Parun.Types.Effect's DoesNotUntapNext suppresses CR 502.3's turn-based
    -- action alone.
    Stun
  | -- | CR 711.2: a leveler's counters, read by card data; a Class's level is none (CR 717.4).
    Level
  | -- | CR 122.1j: +1/+0 for any creature the Equipment holding it is attached to (CR 613.4c).
    Hone
  | -- | CR 613.4b: a "base power 4" or "base toughness 4" counter, setting that in layer 7b.
    BasePowerToughness (Maybe Integer) (Maybe Integer)
  | -- | CR 122.1a: any other +X/+Y counter, made only by 'powerToughness'.
    --
    -- +1/+1 and -1/-1 keep their own constructors because CR 704.5q annihilates
    -- them against each other.
    UnsafePowerToughness Integer Integer
  | -- | CR 122.1: a kind no rule in the CR reads, identified by the NAME the card prints.
    --
    -- Parun.Codec.CounterName.make rejects a spelling that collides with a
    -- constructor above, so one added there owes a
    -- Parun.Types.CounterKindFamily constructor and a spelling.
    Named CounterName.CounterName
  deriving (Eq, Ord, Show)

-- | CR 122.1a's +X/+Y counter, the one door into 'UnsafePowerToughness'.
powerToughness :: Integer -> Integer -> CounterKind keyword
powerToughness power toughness = case (power, toughness) of
  (1, 1) -> PlusOnePlusOne
  (-1, -1) -> MinusOneMinusOne
  _ -> UnsafePowerToughness power toughness

-- | CR 122.1: every kind of counter the CR or a printed card names, given the
-- keywords a counter can be of (CR 122.1b).
printed :: [keyword] -> [CounterKind keyword]
printed keywords =
  [ PlusOnePlusOne,
    MinusOneMinusOne,
    Time,
    Fade,
    Stun,
    Shield,
    Lore,
    Loyalty,
    Finality,
    Age,
    Level,
    Hone,
    Defense,
    BasePowerToughness (Just 4) Nothing,
    BasePowerToughness Nothing (Just 4)
  ]
    <> fmap Named CounterName.printed
    <> fmap Keyword keywords
    <> resizing

-- | The +X/+Y counters (CR 122.1a) but the two with names of their own.
resizing :: [CounterKind keyword]
resizing = do
  sign <- [1, -1]
  p <- [0 .. 2]
  t <- [0 .. 2]
  Monad.guard (Foldable.notElem (p, t) [(0, 0), (1, 1)])
  pure (powerToughness (sign * p) (sign * t))
