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

-- | CR 614.1a: a replacement effect, classified by the EVENT CLASS it intercepts
-- and the REWRITE SHAPE it applies. One arm per replaceable event class -- the
-- arm count tracks the classes the comprehensive rules define, never the card
-- pool. Rest in Peace is DATA, not a constructor; so is Fog, so is regeneration,
-- so is Hardened Scales, and so is rule 702.34a's flashback exile. The scenario
-- the first invariant forbids -- casing on a replacement's identity -- is not
-- expressible.
--
-- An (effect, event) pair whose arms disagree simply does not apply, so the type
-- rules out "redirect a damage event" without a validity pass.
--
-- UntapR's and DestructionR's subjects are optional: absent, each rewrite
-- names its subject in its own rule's words, which
-- Parun.Engine.Replacement.scopes reads off the board. CR 700.7 makes a card's
-- "this [something]" mean just that object, so "regenerate this
-- creature" (CR 701.19a) names no other; CR 122.1c's replacement is minted onto
-- the permanent whose counters create it, so "this permanent" is the object it
-- was minted for; and CR 702.89a's "enchanted permanent" is an attachment away
-- from the Aura the row is minted onto. Pyramids' "target land" is the printed
-- subject a DestructionR pattern carries.
--
-- EntryR's pattern is a bare Filter rather than a pattern RECORD, which is CR
-- 614.1c and CR 614.1d collapsing into one field: 614.1c's "as [this permanent]
-- enters" is `Filter.IsSource`, an identity test the generic matcher already
-- answers off its Context, and 614.1d's is an ordinary characteristic filter. CR
-- 109.5's relation rides that Filter too (Filter.HeldBy Holder.Controller), so EntryR needs no
-- ControllerRelation field beside it.
--
-- One EntryR arm serves the printed row and the floating one alike, whatever the
-- rewrite: Gather Specimens installs UnderControlOf You over an opponent's
-- entries, Zameck Guildmage WithCounters over its controller's, and
-- Parun.EntryReplacementSpec's "CR 614.1c a creature entering after the ability
-- resolved enters with the additional counter" is what proves the counter-placing
-- one.
--
-- ZoneChangePattern spells its subject the same way (see that module) and yet
-- KEEPS its relation field, which is not an inconsistency: a zone change is
-- scoped by the moving object's OWNER (CR 400.3), and Filter.HeldBy Holder.Controller asks
-- who controls it -- a different player for anything stolen.
--
-- PhaseR's rewrite is a skip (CR 614.1b), mandatory or, with CR 614.10b's action
-- after it, optional (Parun.Types.PhaseRewrite).
--
-- Nor does the pattern say "next": CR 614.10a's once-and-gone skip (Fatigue) is
-- Uses.Once on the ActiveReplacement holding it, which is what lets a permanent's
-- unbounded skip (Eon Hub) and a resolution's single-occurrence one share one
-- constructor.
--
-- Parametric in the EFFECT, which is how the arms that carry effects reach them
-- without a module cycle: CR 615.5's additional effect on DamageR's riders, CR
-- 614.1a's "instead [do something]" on Parun.Types.DamageRewrite's RunEffects
-- Parun.Types.DrawRewrite's RunEffects and Parun.Types.DestructionRewrite's
-- RunEffects, its "instead exile it and [do
-- something]" on Parun.Types.ZoneChangeR's riders,
-- CR 614.1c's "as [this permanent] enters, [do something]" on
-- Parun.Types.EntryRewrite's RunEffects, and CR 701.27i's "as [this permanent]
-- transforms" on Parun.Types.TransformRewrite's RunEffects. Parun.Types.Effect holds
-- this type and this type holds effects. See Parun.Types.DamageR. Every other arm ignores the
-- parameter, so a card writing a rider onto anything but a prevention is a lint's
-- job rather than the type's.
--
-- Parametric in the ABILITY for Parun.Types.EntryRewrite's AsCopy, whose CR
-- 707.9a exception may quote one.
--
-- Parametric in the CARD for Parun.Types.Create's reason: the token TokenR
-- appends (Parun.Types.TokenR.plus) is card data nested inside card data.
--
-- The sole rules-casing site is Parun.Engine.Replacement (CR 616.1's loop).
-- Parun.Codec also cases on every constructor, but only as the JSON data boundary.
data ReplacementEffect card ability effect
  = ZoneChangeR (ZoneChangeR.ZoneChangeR effect)
  | EntryR (EntryR.EntryR ability effect)
  | DamageR (DamageR.DamageR effect)
  | DestructionR (DestructionR.DestructionR effect)
  | CounterR CounterR.CounterR
  | TokenR (TokenR.TokenR card)
  | -- | CR 614.1e: "As [this permanent] is turned face up . . ." A separate arm
    -- from EntryR and not a widening of it, because CR 614.1c's event class and
    -- this one are different events -- a permanent that turns face up does not
    -- enter, and CR 702.37e says so ("any abilities relating to the permanent
    -- entering the battlefield don't trigger when it's turned face up").
    --
    -- The Filter is EntryR's, read the same way: CR 614.1e's printed wording is
    -- always "as THIS permanent is turned face up", so every producer today is
    -- `Filter.IsSource`. The field is a Filter rather than nothing because CR
    -- 614.1a puts no restriction on what a replacement may look at, and
    -- narrowing it here would be this engine's restriction rather than a rule's.
    --
    -- CR 708.11 is what makes the arm reachable at all: the ability belongs to a
    -- permanent that has no abilities while it is face down, so it "is applied
    -- while that permanent is being turned face up, not afterward" --
    -- Parun.Engine.Event.Core.performTurnFaceUp raises the event between the status write
    -- and the CR 708.7 record.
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
    -- become untapped, instead remove a stun counter from it." A separate arm
    -- from every other because becoming untapped is its own event class: CR
    -- 701.26b's action, which CR 502.3's turn-based action, an Effect.Untap and
    -- CR 107.6's untap symbol in a cost all perform.
    --
    -- Its subject is optional, an unpatterned DestructionR's reason: rule
    -- 122.1d's effect is minted onto the permanent whose counters create it, and
    -- Bewitching Leechcraft's "this creature" is the permanent granted the
    -- ability, so each is its own row's source; Edge of Malacol's "a creature
    -- you control" is a printed one.
    UntapR (UntapR.UntapR effect)
  | -- | CR 614.1a / 120.4c: "damage that would reduce your life total to less
    -- than 1 reduces it to 1 instead" (Worship). A separate arm from DamageR
    -- because the two intercept different event classes: CR 120.4b's damage is
    -- already settled and dealt by the time CR 120.4c processes it "into its
    -- results, as modified by replacement effects that interact with those
    -- results (such as life loss or counters)". Worship's own ruling is the
    -- observable difference -- "Worship does not prevent damage. It causes some
    -- damage to be unable to lower your life total. So any damage rendered
    -- useless by Worship was still dealt" -- so a lifelink source still gains
    -- its controller every point it dealt.
    --
    -- The COUNTER half of that same rule already runs through CR 122.6's funnel
    -- (Parun.Engine.Damage.applyDamage's counterResults); this is the life-loss
    -- half of it, and the pattern's cause field is what keeps the arm off CR
    -- 119.3's other roads.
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
    -- gain 5 life instead" (Words of Worship). A separate arm from ZoneChangeR
    -- because CR 121.5 parts the two: a card an effect moves from a library to a
    -- hand without the word "draw" has not been drawn, so a row watching that
    -- move is a different claim from one watching the draw.
    --
    -- Carries no "next", for PhaseR's reason: CR 614.3's used-up count is
    -- Uses.Once on the carrier, which is what lets a one-shot shield and an
    -- unbounded one share this constructor.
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
    -- instead of any other type" (Naked Singularity), and False Dawn's
    -- "spells and abilities you control that would add colored mana". Its own
    -- arm because producing mana is its own event class, and one no
    -- ProposedEvent carries: CR 605.3b resolves the ability inline, so
    -- Parun.Engine.Mana reads the rows into the mana a route offers, and
    -- Parun.Engine.Resolve.Arms.Damage.addMana into what a resolution adds
    -- (Parun.Engine.Replacement.manaRewrites).
    ManaR ManaR.ManaR
  | PhaseR (PhaseR.PhaseR effect)
  deriving (Eq, Ord, Show)
