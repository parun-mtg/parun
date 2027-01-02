{-# LANGUAGE Safe #-}

module Parun.Types.ReplacementEffect where

import qualified Parun.Types.AttachR as AttachR
import qualified Parun.Types.CounterLossR as CounterLossR
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.CounteringR as CounteringR
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.DrawCountR as DrawCountR
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameLossR as GameLossR
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeGainR as LifeGainR
import qualified Parun.Types.LifeLossR as LifeLossR
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.PerformerR as PerformerR
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PlaneswalkR as PlaneswalkR
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TransformR as TransformR
import qualified Parun.Types.TurnUpR as TurnUpR
import qualified Parun.Types.UntapR as UntapR
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- | CR 614.1a: a replacement effect: one arm per replaceable event class, never one per card.
--
-- UntapR's and DestructionR's subjects are optional: absent, each rewrite names
-- its subject in its own rule's words. EntryR's pattern is a bare Filter, "as
-- [this permanent] enters" being Filter.IsSource (CR 614.1c;
-- Parun.EntryReplacementSpec's "a creature entering after the ability
-- resolved"), while ZoneChangePattern keeps a relation field besides, being
-- scoped by OWNER (CR 400.3).
--
-- PhaseR's pattern does not say "next": CR 614.10a's once-and-gone skip is
-- Uses.Once on the ActiveReplacement holding it.
--
-- The sole rules-casing site is Parun.Engine.Replacement (CR 616.1's loop).
data ReplacementEffect card ability effect
  = ZoneChangeR (ZoneChangeR.ZoneChangeR effect)
  | EntryR (EntryR.EntryR ability effect)
  | DamageR (DamageR.DamageR effect)
  | DestructionR (DestructionR.DestructionR effect)
  | CounterR CounterR.CounterR
  | TokenR (TokenR.TokenR card effect)
  | -- | CR 614.1e: "As [this permanent] is turned face up", applied as it turns (CR 708.11).
    TurnUpR (TurnUpR.TurnUpR ability effect)
  | -- | CR 701.3a: "As this Equipment becomes attached to a creature", once the move is written.
    AttachR (AttachR.AttachR ability effect)
  | -- | CR 701.27i: "As [this permanent] transforms", raised once the face is written.
    TransformR (TransformR.TransformR effect)
  | -- | CR 701.32b: "As you set this scheme in motion", choosing a player in this relation.
    SetInMotionR PlayerRelation.PlayerRelation
  | -- | CR 122.1d / 701.26b: a permanent would become untapped.
    UntapR (UntapR.UntapR effect)
  | -- | CR 614.1a / 120.4c: a player would lose life, any damage behind it already dealt in full.
    LifeLossR (LifeLossR.LifeLossR effect)
  | -- | CR 614.1a / 119.10: a player would gain life.
    LifeGainR LifeGainR.LifeGainR
  | -- | CR 614.1a / 120.4c: damage already dealt would remove a permanent's counters.
    CounterLossR CounterLossR.CounterLossR
  | -- | CR 614.11 / 121.6: a player would DRAW a card, which not every move to hand is (CR 121.5).
    DrawR (DrawR.DrawR effect)
  | -- | CR 121.2a: a player would be told to draw several, settled before each draw (CR 616.1g).
    DrawCountR DrawCountR.DrawCountR
  | -- | CR 614.1a: a player would be instructed to do something some number of times.
    InstructionR InstructionR.InstructionR
  | -- | CR 706.1 / 706.6: a player would roll dice, a count thrown and a count ignored.
    DieRollR DieRollR.DieRollR
  | -- | CR 614.1a: an instruction a permanent would carry out for its player, judged by it.
    PerformerR PerformerR.PerformerR
  | -- | CR 104.3 / 614.1a: "if you would lose the game, instead".
    GameLossR (GameLossR.GameLossR effect)
  | -- | CR 701.6a / 614.1a: "if a spell or ability you control would counter a spell, instead".
    CounteringR (CounteringR.CounteringR effect)
  | -- | CR 701.31 / 614.1a: "if you would planeswalk, instead" (Susan Foreman).
    PlaneswalkR (PlaneswalkR.PlaneswalkR effect)
  | -- | CR 106.12b / 605.3b: mana would be produced, inline, so no ProposedEvent carries it.
    ManaR ManaR.ManaR
  | -- | CR 614.1a: a matching permanent would get +N power or toughness until end of turn; -N instead.
    BonusR (Filter.Filter Keyword.Keyword)
  | PhaseR (PhaseR.PhaseR effect)
  deriving (Eq, Ord, Show)
