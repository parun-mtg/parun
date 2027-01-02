{-# LANGUAGE Safe #-}

module Parun.Types.PlayerAction where

-- | An act a player performs that a "whenever [a player] <acts>" trigger
-- (CR 603.2) watches, with no payload the trigger reads beyond a count. Each
-- constructor cites the rule that places the moment of the act.
data PlayerAction
  = -- | CR 701.22d; CR 701.22b's scry 0 is none. A GameEvent.CountedAct of the cards looked at.
    Scry
  | -- | CR 701.25d; CR 701.25c's surveil 0 is none.
    Surveil
  | -- | CR 701.34a, once per proliferate, whether or not anything was chosen.
    Proliferate
  | -- | CR 706.1 / 901.9d: once per instruction, however many dice it rolls, planar die included.
    --
    -- A reroll (CR 706.2b) is a roll of its own, under the player who throws it
    -- (data/scenarios/dice/cr-706-2b-a-reroll-is-a-roll-by-the-player-who-throws-it.json).
    -- An ignored die (CR 706.6) still leaves its instruction a roll of one or
    -- more dice.
    RollDice
  | -- | CR 701.51c.
    OpenAttraction
  | -- | CR 702.159b.
    ClaimPrize
  | -- | CR 701.54d: the Ring tempted this player.
    TemptedByRing
  | -- | CR 701.68d, whatever counters landed; never on rule 701.68b's board.
    Blight
  | -- | CR 701.61a, only once the forage was carried out.
    Forage
  | -- | CR 702.143c: the special action, not CR 702.143d's effect.
    Foretell
  | -- | CR 701.59a, a GameEvent.CountedAct of the cards exiled.
    CollectEvidence
  | -- | CR 702.174c.
    GiveGift
  | -- | CR 701.66b: as CR 701.66a's delayed triggered ability is created, not as it triggers.
    --
    -- (data/scenarios/event-trigger's "Aang triggers as rule 701.66a's delayed
    -- ability")
    Earthbend
  | -- | CR 701.67c: on paying a waterbend cost, however it was paid.
    --
    -- (data/scenarios/event-trigger's "the same cost paid entirely in mana")
    Waterbend
  | -- | CR 701.65b: only when the airbend exiled one or more objects.
    Airbend
  | -- | CR 702.189b: as a firebending ability the player controls resolves.
    Firebend
  | -- | CR 309.7: as the dungeon card is removed from the game.
    CompleteDungeon
  | -- | CR 701.24a: a library was shuffled, under its owner; CR 701.24e's of zero or one cards too.
    Shuffle
  | -- | CR 701.57b, even where impossible in part or whole. A GameEvent.CountedAct, carrying the N.
    Discover
  | -- | CR 701.22a: scried cards put on the bottom, a GameEvent.CountedAct carrying how many.
    ScryToBottom
  | -- | CR 701.16a, once per Clue a Create.investigate asks for.
    Investigate
  | -- | CR 701.23a: the player searched their OWN library, whatever the search found.
    SearchLibrary
  | -- | CR 701.30b: as the clash ends, a GameEvent.CountedAct of 1 for a win (CR 701.30d), else 0.
    Clash
  | -- | CR 701.30d: the player won a clash, recorded beside its Clash.
    WinClash
  | -- | CR 901.11: the player planeswalked, once however many cards they turned face up at once.
    Planeswalk
  | -- | CR 705.1: once for the coins flipped at once, beside each coin's GameEvent.CoinFlipped.
    FlipCoin
  | -- | CR 701.9b: once per instruction or cost discarding at random, beside GameEvent.Discarded.
    DiscardAtRandom
  | -- | CR 601.2c, 603.3d, 115.7: once per announcement or change drawing targets at random.
    SelectTargetAtRandom
  | -- | CR 700.2a, 700.2b: one or more modes drawn at random, once per instruction.
    ChooseModeAtRandom
  | -- | Arena's, in no CR rule: a GameEvent.CountedAct once for the cards one instruction conjured.
    Conjure
  | -- | Digital-only: a GameEvent.CountedAct once for the library cards one instruction sought.
    Seek
  | -- | CR 106.4 / 106.13 / 500.5: the player lost one or more unspent mana, once however many.
    LoseUnspentMana
  | -- | In no CR rule: a spell left its controller up on cards (Parun.Engine.CardAdvantage), once as it resolved.
    GainCardAdvantage
  | -- | In no CR rule: the player's spell or ability gave another player a permanent of theirs.
    --
    -- docs/decisions/what-donating-a-permanent-is.md.
    Donate
  deriving (Bounded, Enum, Eq, Ord, Show)
