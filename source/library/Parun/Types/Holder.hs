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
  | -- | CR 305.1 / 601.2a: who played it, as a land or by casting it.
    PlayedBy
  | -- | CR 310.9e: the player who protects it, a battle.
    Protector
  | -- | CR 406.3 / 607.2a: the player whom the instruction that exiled it told to exile it.
    Exiler
  | -- | CR 103.2a: whose starting deck its card is from; no one for a copy or a card made later.
    StartingDeck
  | -- | CR 110.2a / 116.2a / 608.3a: who is putting it onto the battlefield, or did in a look-back.
    --
    -- Unprinted: this holder anywhere but an entry rewrite's filter or an
    -- arrival look-back's; Parun.EffectLintSpec's "no card reads a putter
    -- outside an entry rewrite or an arrival look-back" keeps it out of card
    -- data.
    Putter
  deriving (Bounded, Enum, Eq, Ord, Show)
