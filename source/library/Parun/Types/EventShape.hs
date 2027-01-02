{-# LANGUAGE Safe #-}

module Parun.Types.EventShape where

import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CounteringTrigger as CounteringTrigger
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Types.Zone as Zone

-- | Which recorded events a history count folds over. TurnRegisters.events is
-- cleared at the turn change, so the window is "this turn" for every shape but
-- SpellCast, AttackerDeclared and CardArrivedIn, which name their own.
--
-- Every GameEvent constructor with no arm here is recorded in the log, but a
-- count cannot fold over it. A question about a player or about one named
-- object is a Parun.Types.Quantity arm instead.
data EventShape keyword
  = -- | CR 700.4: "dies" is MovedBetween Battlefield Graveyard.
    MovedBetween MovedBetween.MovedBetween
  | -- | CR 603.6c: an object left this zone, for anywhere or out of the game.
    MovedFrom Zone.Zone
  | -- | CR 713.8e: how many cards were put into this zone; a melded permanent's death is two.
    --
    -- It names one destination and the origins that do not count
    -- (data/scenarios/planeswalker/cr-603-4-a-card-put-into-exile-from-a-hand-satisfies-the-token-s-intervening-if.json).
    -- Into the battlefield it counts every permanent that entered, tokens
    -- included (CR 111.2), under the controller it entered under (CR 608.2i).
    CardArrivedIn CardArrivedIn.CardArrivedIn
  | -- | CR 601.2i: a spell became cast; all else a cast count narrows by is a Filter atom.
    SpellCast CastWindow.CastWindow
  | -- | CR 701.18b / 601.2i: a spell cast or land played this turn, but the one that is the asker.
    Played
  | -- | CR 508.1a / 608.2i: a creature was declared as an attacker, each member as it was declared.
    AttackerDeclared AttackWindow.AttackWindow
  | -- | CR 122.6 / 608.2i: counters of one kind moved on an object, each member as they moved.
    CountersMoved
  | -- | CR 701.21a / 608.2i: a permanent was sacrificed, each member as it last existed.
    Sacrificed
  | -- | CR 601.2h / 608.2i: a permanent was tapped to pay a cost, each member as it was tapped.
    TappedToPay
  | -- | CR 603.2 / 608.2i: a permanent performed this action; its controller is who had it do so.
    PermanentActed PermanentAction.PermanentAction
  | -- | CR 120.1 / 608.2i: a source dealt such damage, a member once however often it did.
    SourceDealtDamage (SourceDealtDamage.SourceDealtDamage keyword)
  | -- | CR 120.3 / 608.2i: a permanent was dealt damage, a member once, as it was dealt it.
    PermanentDealtDamage
  | -- | CR 701.6a / 608.2i: a spell was countered, each member the spell as it last existed.
    Countered CounteringTrigger.CounteringTrigger
  | -- | CR 701.8a / 609.1: a spell or ability of a player admitted destroyed a permanent.
    Destroyed PlayerRelation.PlayerRelation
  deriving (Eq, Ord, Show)
