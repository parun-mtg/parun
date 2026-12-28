{-# LANGUAGE Safe #-}

module Parun.Types.PlayerAction where

-- | An act a player performs that a "whenever [a player] <acts>" trigger (CR
-- 603.2) watches, with no payload the trigger reads beyond a count. Recorded by
-- Parun.Types.GameEvent's PlayerActed and matched by
-- Parun.Types.TriggerCondition's PlayerActs. Each constructor's comment names
-- the rule that places the moment of the act.
data PlayerAction
  = -- | CR 701.22d; CR 701.22b's scry 0 is none. Recorded as
    -- Parun.Types.GameEvent's CountedAct, carrying the cards looked at.
    Scry
  | -- | CR 701.25d; CR 701.25c's surveil 0 is none.
    Surveil
  | -- | CR 701.34a, once per proliferate, whether or not anything was chosen.
    Proliferate
  | -- | CR 706.1, once per instruction however many dice it rolls; CR 901.9d's
    -- planar die too. A reroll (CR 706.2b) is a roll of its own, under the player
    -- who throws it; Parun.DiceSpec's Goblin Bookie group proves it. No result
    -- bar (CR 706.7's planar die fires it), and a CR 706.6 ignored die (Pixie
    -- Guide) still leaves its instruction a roll of one or more dice.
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
  | -- | CR 701.59a.
    CollectEvidence
  | -- | CR 702.174c.
    GiveGift
  | -- | CR 701.66b: as rule 701.66a's delayed triggered ability is created.
    -- data\/scenarios\/event-trigger's "CR 701.66b Avatar Aang triggers as rule 701.66a's
    -- delayed ability is created, not when it returns the land" proves it.
    Earthbend
  | -- | CR 701.67c: on paying a waterbend cost, however it was paid.
    -- data\/scenarios\/event-trigger's "CR 701.67c and the same cost paid entirely in
    -- mana triggers him just the same" proves the mana half.
    Waterbend
  | -- | CR 701.65b: only when the airbend exiled one or more objects.
    Airbend
  | -- | CR 702.189b: as a firebending ability the player controls resolves.
    Firebend
  | -- | CR 309.7: as the dungeon card is removed from the game.
    CompleteDungeon
  | -- | CR 701.24a: a library was shuffled, under its owner; CR 701.24e's
    -- library of zero or one cards too.
    Shuffle
  | -- | CR 701.57b, even where some or all of the process was impossible.
    -- Recorded as Parun.Types.GameEvent's CountedAct, which carries the N.
    Discover
  | -- | CR 701.22a: one or more scried cards put on the bottom, recorded as a
    -- Parun.Types.GameEvent CountedAct carrying how many.
    ScryToBottom
  | -- | CR 701.16a, once per Clue a Create.investigate asks for.
    Investigate
  | -- | CR 701.23a: the player searched their OWN library (Ob Nixilis,
    -- Unshackled's ruling), whatever the search found.
    SearchLibrary
  | -- | CR 701.30b: the player clashed, as the clash ends; recorded as a
    -- Parun.Types.GameEvent CountedAct carrying 1 where they won (CR 701.30d)
    -- and 0 where they did not.
    Clash
  | -- | CR 701.30d: the player won a clash, recorded beside its Clash.
    WinClash
  | -- | CR 901.11: the player planeswalked, once however many cards they
    -- turned face up at once.
    Planeswalk
  | -- | CR 705.1, once for the coins a player flips at once, however many;
    -- recorded beside each coin's Parun.Types.GameEvent CoinFlipped.
    FlipCoin
  | -- | CR 701.9b: one or more cards the player discarded at random, once per
    -- instruction or cost, recorded beside each card's
    -- Parun.Types.GameEvent Discarded.
    DiscardAtRandom
  | -- | CR 601.2c, 603.3d, 115.7: one or more targets drawn at random, once per
    -- announcement or change of targets, whichever targets came up.
    SelectTargetAtRandom
  | -- | CR 700.2b: one or more modes drawn at random, once per instruction.
    --
    -- Not implemented: a spell's modes, which can't be drawn as it is cast
    -- (#14011).
    ChooseModeAtRandom
  deriving (Bounded, Enum, Eq, Ord, Show)
