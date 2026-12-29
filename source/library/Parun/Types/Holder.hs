{-# LANGUAGE Safe #-}

module Parun.Types.Holder where

-- | Which of a candidate's players a Parun.Types.Filter holder atom reads.
data Holder
  = -- | CR 108.4 / 110.2: its controller.
    Controller
  | -- | CR 108.3: its owner.
    Owner
  | -- | CR 400.7d / 601.2a: who cast the spell this permanent was.
    Caster
  | -- | CR 400.1 / 601.2a: whose hand, library or graveyard it was cast from.
    CastFromPile
  | -- | CR 305.1 / 601.2a: who played it, as a land or by casting it (the
    -- glossary's "Play", 2).
    PlayedBy
  | -- | CR 310.9e: the player who protects it, a battle.
    Protector
  | -- | CR 406.3 / 607.2a: the player the instruction that exiled it instructed
    -- to exile it (Shared Fate's "cards they exiled").
    Exiler
  | -- | CR 110.2a / 116.2a / 608.3a: the player putting it onto the
    -- battlefield, during its entry loop (Scratch.enteringPutters), or who
    -- put it there, read off its arrival in a look-back (Moved.putBy);
    -- Nothing otherwise.
    --
    -- Unprinted: this holder anywhere but an entry rewrite's filter or an
    -- arrival look-back's; Parun.EffectLintSpec's "no card reads a putter
    -- outside an entry rewrite or an arrival look-back" keeps it out of card
    -- data.
    Putter
  deriving (Bounded, Enum, Eq, Ord, Show)
