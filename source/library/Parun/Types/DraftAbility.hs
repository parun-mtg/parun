{-# LANGUAGE Safe #-}

module Parun.Types.DraftAbility where

import qualified Numeric.Natural as Natural

-- | CR 905.2: an ability a card has as it is drafted, which functions only
-- during the draft. One on a card that prints "Reveal this card as you draft
-- it" is taken then; every other functions while the card is drafted face up
-- (CR 905.2c).
data DraftAbility
  = -- | "Draft this card face up." CR 905.2c.
    FaceUp
  | -- | "Note how many cards you've drafted this draft round, including this card" (Lurking Automaton). CR 905.2b.
    NoteCount
  | -- | "Note the player who passed it to you" (Cogwork Tracker). CR 905.2b.
    NotePasser
  | -- | The neighbours and the drafter choose three colours between them (Regicide). CR 905.2b.
    NoteColors
  | -- | "Reveal the next card you draft and note its name" (Aether Searcher). CR 905.2b.
    NoteNextCard
  | -- | "You may look at the next card drafted from this booster pack" (Cogwork Spy).
    LookAtNextCard
  | -- | The next card drafted from this pack is guessed, then revealed (Spire Phantasm). CR 905.2b.
    GuessNextCard
  | -- | "You may add a booster pack to the draft" (Lore Seeker).
    AddPack
  | -- | A card drafted may be revealed and its name noted, this card turned face down (Smuggler Captain). CR 905.2b.
    NoteName
  | -- | A creature card drafted may be revealed and its name noted, this card turned face down (Noble Banneret). CR 905.2b.
    NoteCreatureName
  | -- | A creature card drafted may be revealed and its creature types noted, this card turned face down (Paliano Vanguard). CR 905.2b.
    NoteCreatureTypes
  | -- | A card drafted may be removed from the draft face down (Cogwork Grinder).
    RemoveFaceDown
  | -- | A card drafted may be removed from the draft face up (Animus of Predation).
    RemoveFaceUp
  | -- | An additional card may be drafted, this card put into the pack (Cogwork Librarian).
    DraftAnotherForThis
  | -- | An additional card may be drafted, this card turned face down and the next pack passed (Leovold's Operative).
    DraftAnotherForNextPack
  | -- | A whole pack may be drafted, and nothing else that round (Agent of Acquisitions).
    DraftWholePack
  | -- | Packs are drafted from unseen, at random, for this many cards (Archdemon of Paliano).
    DraftAtRandom Natural.Natural
  | -- | The last card of each pack is passed to a drafter of a card of this name (Canal Dredger).
    TakeLastCards
  | -- | This card may be turned face down to look at a pack (Whispergear Sneak).
    LookAtPack
  | -- | This card may be turned face down to look at the next card a player drafts (Illusionary Informant).
    LookAtPlayersNextCard
  | -- | A card may be exchanged as the draft ends (Deal Broker).
    Exchange
  deriving (Eq, Ord, Show)
