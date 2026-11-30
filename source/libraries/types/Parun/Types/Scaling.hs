{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Scaling where

import qualified Data.Data as Data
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
    -- SATURATING at zero, because a counter count is a Natural and rule 122.1
    -- knows no negative number of them; Parun.Engine.Event's Compleated arm
    -- saturates for the same reason.
    --
    -- Zero is reachable and means the placement is removed rather than resized --
    -- Vizier on a single -1\/-1 counter is exactly that -- so it shares Halve's
    -- caveat below, and the same guards answer both. Proved at gameplay level by
    -- data/scenarios/leaves-trigger's "Vizier of Remedies takes persist's
    -- counter to zero", where the returned permanent carries no counter and so persists
    -- again.
    Subtract Natural.Natural
  | -- | CR 107.1a: Vorinclex, Monstrous Raider's "half that many . . . rounded
    -- down". Payload-free where its siblings carry a number, because a divisor
    -- field admits `Divide 0` -- a calculation no rule describes -- and no
    -- printing divides a count by anything but two. Rounding is DOWN because
    -- rule 107.1a has the card say which way and this card says down; a "rounded
    -- up" sibling waits for a printing that asks for one.
    --
    -- Answers ZERO where the count is one, as Subtract above does -- a
    -- replacement removing the event rather than resizing it. Its callers already
    -- guard on that: see Parun.Engine.Event.putCounters and putPlayerCounters.
    Halve
  | -- | CR 614.1a's "instead" with a number, whatever the count was: Melira,
    -- the Living Cure's "instead you get one poison counter", Galvanic Blast's
    -- "4 damage instead", Ojer Axonil's power. Read as AddMore's quantity is,
    -- floored at zero.
    Exactly Quantity.Quantity
  deriving (Data.Data, Eq, Ord, Show)
