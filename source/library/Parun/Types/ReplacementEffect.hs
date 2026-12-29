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
import qualified Parun.Types.GameLossR as GameLossR
import qualified Parun.Types.InstructionR as InstructionR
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

-- | CR 614.1a: a replacement effect, classified by the EVENT CLASS it
-- intercepts and the REWRITE SHAPE it applies: one arm per replaceable event
-- class, never one per card.
--
-- UntapR's and DestructionR's subjects are optional: absent, each rewrite names
-- its subject in its own rule's words (CR 700.7, 701.19a, 122.1c, 702.89a),
-- which Parun.Engine.Replacement.scopes reads off the board. Pyramids' "target
-- land" is a printed one.
--
-- EntryR's pattern is a bare Filter: "as [this permanent] enters" is
-- Filter.IsSource (CR 614.1c). ZoneChangePattern keeps a relation field
-- besides, being scoped by OWNER (CR 400.3). Parun.EntryReplacementSpec's "CR
-- 614.1c a creature entering after the ability resolved enters with the
-- additional counter" proves the floating row.
--
-- PhaseR's pattern does not say "next": CR 614.10a's once-and-gone skip is
-- Uses.Once on the ActiveReplacement holding it.
--
-- Parametric in the EFFECT so the arms that carry effects reach them without a
-- module cycle; the other arms ignore it, so a rider on one of those is a
-- lint's job. In the ABILITY for Parun.Types.EntryRewrite's AsCopy, whose CR
-- 707.9a exception may quote one, and in the CARD for the token TokenR appends
-- (Parun.Types.TokenR.plus).
--
-- The sole rules-casing site is Parun.Engine.Replacement (CR 616.1's loop).
data ReplacementEffect card ability effect
  = ZoneChangeR (ZoneChangeR.ZoneChangeR effect)
  | EntryR (EntryR.EntryR ability effect)
  | DamageR (DamageR.DamageR effect)
  | DestructionR (DestructionR.DestructionR effect)
  | CounterR CounterR.CounterR
  | TokenR (TokenR.TokenR card)
  | -- | CR 614.1e: "As [this permanent] is turned face up . . ." A separate arm
    -- from EntryR, since a permanent that turns face up does not enter (CR
    -- 702.37e). Applied while the permanent is being turned up (CR 708.11):
    -- Parun.Engine.Event.Core.performTurnFaceUp raises the event between the
    -- status write and the CR 708.7 record.
    TurnUpR (TurnUpR.TurnUpR ability effect)
  | -- | CR 701.3a: "As this Equipment becomes attached to a creature . . ."
    -- (Dinosaur Headdress). Its own arm because becoming attached is its own
    -- event class: a permanent that becomes attached neither enters nor turns
    -- face up. Raised by Parun.Engine.Event.Core.attach, after the move is written.
    AttachR (AttachR.AttachR ability effect)
  | -- | CR 701.27i: "As [this permanent] transforms . . ." (Sephiroth,
    -- One-Winged Angel). Its own arm because transforming is its own event
    -- class: CR 701.27b parts it from turning face up, and a permanent that
    -- transforms neither enters nor becomes attached. Raised by
    -- Parun.Engine.Event.Core.transformed, after the face is written.
    TransformR (TransformR.TransformR effect)
  | -- | CR 701.32b: "As you set this scheme in motion, choose an opponent"
    -- (Bow to My Command): the relation of the player the scheme's controller
    -- chooses, written to ObjectChoices.players. Its own arm because setting a
    -- scheme in motion is its own event class: the scheme neither enters nor
    -- transforms. No subject, an unpatterned UntapR's posture: "this scheme" is
    -- the row's own source. Raised by Parun.Engine.Archenemy.setOne.
    SetInMotionR PlayerRelation.PlayerRelation
  | -- | CR 614.1a / 122.1d: "If a permanent with a stun counter on it would
    -- become untapped, instead remove a stun counter from it." Becoming
    -- untapped is its own event class (CR 701.26b). The subject is optional, an
    -- unpatterned DestructionR's reason; Edge of Malacol's "a creature you
    -- control" is a printed one.
    UntapR (UntapR.UntapR effect)
  | -- | CR 614.1a / 120.4c: "damage that would reduce your life total to less
    -- than 1 reduces it to 1 instead" (Worship). A separate arm from DamageR
    -- because the damage is already dealt by the time CR 120.4c processes its
    -- results, so a lifelink source still gains every point (Worship's ruling).
    -- The pattern's cause field keeps the arm off CR 119.3's other roads.
    LifeLossR LifeLossR.LifeLossR
  | -- | CR 614.1a / 119.10: "if you would gain life, you gain twice that much
    -- life instead" (Boon Reflection). A separate arm from LifeLossR because CR
    -- 119.3's two directions are two event classes: rule 119.10 reads a gain
    -- clause as "if a source would cause you to gain life", and no life loss is
    -- a life gain however the amounts are signed.
    LifeGainR LifeGainR.LifeGainR
  | -- | CR 614.1a / 120.4c: damage that would remove a permanent's counters
    -- leaves some on it (Deification). Its own arm beside CounterR, whose event
    -- is a placement, and DamageR, which would change the damage dealt where
    -- Deification's ruling has all of it dealt.
    CounterLossR CounterLossR.CounterLossR
  | -- | CR 614.11 / 121.6: "the next time you would draw a card this turn, you
    -- gain 5 life instead" (Words of Worship). A separate arm from ZoneChangeR:
    -- a card moved from library to hand without the word "draw" is not drawn
    -- (CR 121.5). Carries no "next", CR 614.3's used-up count being Uses.Once
    -- on the carrier.
    DrawR (DrawR.DrawR effect)
  | -- | CR 121.2a / 614.1a: "if an opponent would draw two or more cards, instead
    -- you and that player each draw a card" (Alms Collector). A separate arm from
    -- DrawR because rule 121.2a parts the two event classes: this one watches the
    -- INSTRUCTION and the number it names, DrawR watches one of the individual
    -- draws CR 121.2 breaks that instruction into. CR 616.1g orders them -- the
    -- instruction is settled before any draw inside it -- so a board carrying
    -- both rows applies each once.
    DrawCountR DrawCountR.DrawCountR
  | -- | CR 614.1a: a player's instruction to do something some number of times,
    -- resized or replaced (Krark's Thumb, Tekuthal, Kenessos, Eligeth, The
    -- Valeyard, Bruvac the Grandiloquent) -- ProposedEvent's WouldPerform.
    InstructionR InstructionR.InstructionR
  | -- | CR 706.1 / 614.1a: "if you would roll one or more dice, instead roll that
    -- many dice plus one and ignore the lowest roll" (Pixie Guide), planar dice's too (Ichor Elixir). Its own arm
    -- beside InstructionR because rule 706's roll carries two counts, the dice
    -- and the ignored (CR 706.6), where a flip carries one.
    --
    -- Carries no pattern beyond CR 109.5's relation, InstructionR's reason --
    -- see Parun.Types.DieRollR.
    DieRollR DieRollR.DieRollR
  | -- | CR 614.1a: an instruction a permanent carries out for its player,
    -- judged by that permanent (Steamflogger Boss's "a Rigger you control would
    -- assemble", Leader, Super-Genius's "a creature you control would connive")
    -- -- ProposedEvent's WouldPerform with its ObjectId.
    PerformerR PerformerR.PerformerR
  | -- | CR 104.3 / 614.1a: "if you would lose the game, instead" (Lich's
    -- Mirror).
    GameLossR (GameLossR.GameLossR effect)
  | -- | CR 701.6a / 614.1a: "if a spell or ability you control would counter
    -- a spell, instead" (Guile).
    CounteringR (CounteringR.CounteringR effect)
  | -- | CR 701.31 / 614.1a: "if you would planeswalk, instead" (Susan Foreman).
    PlaneswalkR (PlaneswalkR.PlaneswalkR effect)
  | -- | CR 106.12b / 614.1a: "if tapped for mana, Plains produce {R} ...
    -- instead of any other type" (Naked Singularity). Producing mana is an
    -- event class no ProposedEvent carries: CR 605.3b resolves the ability
    -- inline, so the rows are read through
    -- Parun.Engine.Replacement.manaRewrites.
    ManaR ManaR.ManaR
  | PhaseR (PhaseR.PhaseR effect)
  deriving (Eq, Ord, Show)
