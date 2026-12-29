{-# LANGUAGE Safe #-}

module Parun.Types.SearchDestination where

import qualified Numeric.Natural as Natural

-- | CR 701.23: where a search puts what it finds. The searching rule says only
-- how to find a card; every card that searches then says what happens to it.
--
-- Not a Parun.Types.Zone, which is wrong twice over: a zone cannot say "tapped",
-- which Evolving Wilds needs, and most zones a Zone can name have no searching
-- card behind them. This type names the WHOLE instruction, one arm per sentence.
data SearchDestination
  = -- | Nature's Lore's "put that card onto the battlefield", untapped,
    -- unflipped, face up and phased in by CR 110.5b, with no rider beyond the
    -- counters Parun.Types.Search.counters names.
    Battlefield
  | -- | Evolving Wilds' "put it onto the battlefield tapped".
    BattlefieldTapped
  | -- | Braidwood Sextant's "reveal that card, put it into your hand", which
    -- CR 702.29e's typecycling also says.
    --
    -- The reveal is named in the constructor because CR 701.23e makes it part of
    -- the card's own instruction. A search-to-hand that stays private is a
    -- DIFFERENT sentence and gets its own arm, Hand, not this one with a flag.
    RevealThenHand
  | -- | Hoarding Dragon's "exile it". No reveal: CR 701.23e leaves a found card
    -- unrevealed unless the card says otherwise, and this sentence does not --
    -- what makes the card public afterwards is CR 400.2's exile zone, not a
    -- reveal, so the two are not the same act and this arm is not RevealThenHand
    -- pointed at another zone.
    Exile
  | -- | Auratouched Mage's "If this creature is still on the battlefield, put
    -- that Aura card onto the battlefield attached to it. Otherwise, reveal the
    -- Aura card and put it into your hand." One arm for both sentences: which
    -- branch runs is a fact about the board at resolution (CR 608.2h). WHICH
    -- object "it" is comes from Parun.Types.Search.subject.
    --
    -- The card enters ALREADY attached, and CR 303.4f never asks its controller
    -- to choose a host. A found card the host can't legally hold stays in the
    -- library (CR 303.4i, Parun.Engine.Resolve.Common.putFound).
    -- Parun.AuraSpec's pair of Auratouched Mage cases proves both branches.
    BattlefieldAttachedOrHand
  | -- | Sovereigns of Lost Alara's "put it onto the battlefield attached to
    -- that creature", the arm above with no "otherwise" printed; Curse of
    -- Misfortunes' "attached to that player" too. When the host has gone an
    -- Aura stays in the library (CR 609.3, 303.4i), while an Equipment
    -- (Danitha, Benalia's Hope) enters unattached (CR 301.5e).
    BattlefieldAttached
  | -- | Grim Reminder's "reveal it", the card staying where it was found (CR 701.20b).
    Reveal
  | -- | Doomsday's "search ... for five cards", the cards staying where they
    -- were found, unrevealed (CR 701.23e): Reveal's find with no reveal, as Hand
    -- is RevealThenHand's.
    Stay
  | -- | Mystical Tutor's "reveal it, then shuffle and put that card on top": left
    -- out of the shuffle (CR 701.24b), then put on top.
    RevealThenTop
  | -- | Cruel Tutor's "then shuffle and put that card on top", unrevealed (CR
    -- 701.23e): RevealThenTop's move with no reveal, as Hand is
    -- RevealThenHand's. Just beneath this many cards, or on the bottom of a
    -- library holding fewer (CR 401.7): Cruel Tutor's is 0, Long-Term Plans'
    -- "third from the top" 2, as Parun.Types.LibraryPlacement.Beneath counts.
    Top Natural.Natural
  | -- | Rhystic Tutor's "put that card into your hand", unrevealed (CR 701.23e).
    Hand
  deriving (Eq, Ord, Show)
