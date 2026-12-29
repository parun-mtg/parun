{-# LANGUAGE Safe #-}

module Parun.Types.Scaling where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Quantity as Quantity

-- | CR 614.1: how a counting replacement rewrites the count. Corpsejack Menace
-- and Doubling Season are Multiply 2 ("twice that many"); Hardened Scales is
-- AddMore 1 ("that many plus one"); Vizier of Remedies is Subtract 1 ("that many
-- ... minus one"). The difference between those cards is a NUMBER, which is the
-- whole point of this type existing instead of three effect constructors.
data Scaling
  = Multiply Natural.Natural
  | -- | CR 107.1b: "that much plus" the quantity, read as the replacement
    -- applies (Hawkeye, Young Avenger's power), or as installed where it reads
    -- a slot (Taii Wakeen, Perfect Shot's X), the total floored at zero.
    AddMore Quantity.Quantity
  | -- | CR 122.1: Vizier of Remedies' "that many -1\/-1 counters minus one".
    -- SATURATING at zero, which means the placement is removed rather than
    -- resized. data/scenarios/leaves-trigger's "Vizier of Remedies takes
    -- persist's counter to zero" proves it.
    Subtract Natural.Natural
  | -- | CR 107.1a: Vorinclex, Monstrous Raider's "half that many . . . rounded
    -- down". Payload-free because a divisor field admits `Divide 0`, and no
    -- printing divides a count by anything but two.
    --
    -- Answers ZERO where the count is one: a replacement removing the event
    -- rather than resizing it. See Parun.Engine.Event.Core.putCounters and
    -- putPlayerCounters.
    Halve
  | -- | CR 614.1a's "instead" with a number, whatever the count was: Melira,
    -- the Living Cure's "instead you get one poison counter", Galvanic Blast's
    -- "4 damage instead", Ojer Axonil's power. Read as AddMore's quantity is,
    -- floored at zero.
    Exactly Quantity.Quantity
  deriving (Eq, Ord, Show)
