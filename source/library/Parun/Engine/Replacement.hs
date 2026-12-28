{-# LANGUAGE Safe #-}

-- CR 616.1's SELECTION half: which replacement effects exist, which of them
-- apply to a proposed event, how they bucket and order, who chooses among them,
-- and how a chosen row is spent. Everything here answers a question ABOUT an
-- event; nothing here performs one.
--
-- The other half -- CR 616.1's loop itself and `apply`, which carries out the
-- chosen rewrite -- lives in Parun.Engine.Event.Core, next to the CR 400.7 zone-change
-- funnel. That is not a preference: the two are mutually recursive by the rules.
-- A zone change raises its event through the loop, because CR 614.1's replacement
-- effects "watch for a particular event that would happen" and a zone change is
-- one of those, and a chosen rewrite can itself change zones -- CR 614.1c's "as this permanent enters,
-- sacrifice any number of permanents" is a replacement whose application is a CR
-- 701.21a sacrifice. One module has to hold both ends of that cycle, and it is
-- the performing one.
--
-- So this module must NOT import Parun.Engine.Event.Core, and the classification it
-- exports is what Event calls down into. That is also why the entry copy-target
-- legal set lives here rather than in Parun.Engine.Target -- Target imports
-- Parun.Engine.Sba, which imports Parun.Engine.Event.Core.
--
-- Casing on ProposedEvent and ReplacementEffect is shared with Parun.Engine.Event.Core
-- and nowhere else, beside Parun.Engine.Resolve (Effect) and
-- Parun.Engine.Projection (Modification). Parun.Codec also cases on
-- ReplacementEffect, but only as the JSON data boundary, never to decide game
-- behaviour.
module Parun.Engine.Replacement where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Deploy as Deploy
import qualified Parun.Engine.Expiry as Expiry.Engine
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Interchangeable.OwnSource as OwnSource
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.LinkReaders as LinkReaders
import qualified Parun.Engine.ManaFilter as ManaFilter
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Prepare as Prepare
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachR as AttachR
import qualified Parun.Types.AttachRewrite as AttachRewrite
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CeilingSpan as CeilingSpan
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.CoEntering as CoEntering
import qualified Parun.Types.ComparedTo as ComparedTo
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLossR as CounterLossR
import qualified Parun.Types.CounterPattern as CounterPattern
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.CounterSubject as CounterSubject
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CounteringR as CounteringR
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.DieRollRewrite as DieRollRewrite
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DiscardMatch as DiscardMatch
import qualified Parun.Types.DrawCountR as DrawCountR
import qualified Parun.Types.DrawCountRewrite as DrawCountRewrite
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.EntersWith as EntersWith
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.EntryExtent as EntryExtent
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryPrice as EntryPrice
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExileFromGraveyard as ExileFromGraveyard
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FloatingCandidate as FloatingCandidate
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameLossR as GameLossR
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IgnoredRoll as IgnoredRoll
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InstanceOrdinal as InstanceOrdinal
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.KeepOneOfTop as KeepOneOfTop
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeGainCause as LifeGainCause
import qualified Parun.Types.LifeGainR as LifeGainR
import qualified Parun.Types.LifeGainRewrite as LifeGainRewrite
import qualified Parun.Types.LifeLossPattern as LifeLossPattern
import qualified Parun.Types.LifeLossR as LifeLossR
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaInstead as ManaInstead
import qualified Parun.Types.ManaProducer as ManaProducer
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.ManaRewrite as ManaRewrite
import qualified Parun.Types.ManaScale as ManaScale
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OrTapped as OrTapped
import qualified Parun.Types.PayToEnter as PayToEnter
import qualified Parun.Types.PayToEnterBy as PayToEnterBy
import qualified Parun.Types.PendingOrigin as PendingOrigin
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PerformerR as PerformerR
import qualified Parun.Types.PermanentCandidate as PermanentCandidate
import qualified Parun.Types.PhasePattern as PhasePattern
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PlaneswalkR as PlaneswalkR
import qualified Parun.Types.PlaneswalkRewrite as PlaneswalkRewrite
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Prevention as Prevention
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.ReplacementBucket as ReplacementBucket
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementEntry as ReplacementEntry
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.ReplacementProvenance as ReplacementProvenance
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpellExile as SpellExile
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.Throw as Throw
import qualified Parun.Types.ThrowKind as ThrowKind
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.TokenLot as TokenLot
import qualified Parun.Types.TokenPattern as TokenPattern
import qualified Parun.Types.TokenPlus as TokenPlus
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TransformR as TransformR
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnUpR as TurnUpR
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite
import qualified Parun.Types.UntapR as UntapR
import qualified Parun.Types.UntapRewrite as UntapRewrite
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

asZoneChange :: ProposedEvent.ProposedEvent -> Maybe ZoneChange.ZoneChange
asZoneChange event = case event of
  ProposedEvent.WouldChangeZone zc _ _ _ -> Just zc
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

-- Every replacement effect instance in the game, in the engine's canonical
-- order, which is what the ChooseReplacement prompt indexes into:
--
--   1. STATIC abilities (Projection.replacementsAffecting): battlefield
--      permanents ascending by id, then the command zone's emblems and vanguard
--      cards, whose abilities CR 113.6p leaves functioning there, then the rows a card STATES
--      it functions from elsewhere with (CR 113.6b) -- the stack, then the
--      graveyards, then the hands, then the libraries -- and last the rows a
--      RULE mints for a card in a hand (CR 702.35a's madness); each object's own
--      effects in printed order. Read from `sources`, which for a CR 608.2f
--      batch is the board the batch began in rather than the live one (see
--      Event.applyReplacementsIn).
--   2. The FLOATING store (StoredEffects.replacements): newest first, since every
--      installer prepends as it creates the row. Always the LIVE store, never a
--      frozen one: CR 614.3 spends a one-shot as it is applied, and `consume`
--      writes that back here.
--   3. The CR 613.10 PLAYER axis (PlayerEffect.protectionCarriers), by seat: rule
--      702.16e's "or player", which no permanent's ability list holds because a
--      player has no keywords and no characteristics. Re-derived from the board
--      like segment 1 and spent like it -- nothing to consume.
--
-- Segments 1 and 2 drop a row whose printed clause is false right now, which is
-- CR 614.1's "they aren't locked in ahead of time": the permanent segment's
-- clause (CR 611.3a) in Projection.replacementsOf, the floating one's in
-- `lives` below. Segment 3's twin of that is PlayerEffect.applying, whose own
-- CR 604.2 gate drops a carrier that has stopped applying.
--
-- The first two segments take separate arguments -- rather than one GameState
-- apiece, which would be two interchangeable parameters of the same type -- so
-- the split cannot be got backwards. The third reads `sources` for segment 1's
-- reason: it is derived from the board, so it must be derived from the board a CR
-- 608.2f batch began in.
--
-- `affecting` is Projection.replacementsAffecting of `sources`, taken by the
-- caller so that collections against one board share its walk; see #11568.
collect :: [Projection.AffectingRow] -> (ReplacementCandidate.ReplacementCandidate -> Bool) -> GameState.GameState -> [ActiveReplacement.ActiveReplacement] -> [ReplacementCandidate.ReplacementCandidate]
collect affecting keeps sources floating =
  let fromPermanent (instance_, (src, provenance, re)) =
        ReplacementCandidate.MkReplacementCandidate
          { -- CR 614.5 / 702.136b: one identity per INSTANCE, so a permanent
            -- carrying one ability twice gets the rule's two opportunities.
            ReplacementCandidate.identity =
              CandidateId.OfPermanent
                PermanentCandidate.MkPermanentCandidate
                  { PermanentCandidate.source = src,
                    -- CR 615.13's "this way", carried from where the row was
                    -- built rather than inferred from its value here. See
                    -- Parun.Types.ReplacementProvenance and `printedBy`.
                    PermanentCandidate.provenance = provenance,
                    PermanentCandidate.effect = re,
                    PermanentCandidate.ordinal = instance_,
                    PermanentCandidate.textBox = exchangedFrom src re
                  },
            ReplacementCandidate.effect = re,
            ReplacementCandidate.source = src,
            -- CR 109.5: "you" is the SOURCE's controller, read live off the
            -- board this segment was gathered from -- a stolen Furnace of Rath
            -- belongs to whoever holds it now.
            ReplacementCandidate.controller = Projection.controllerOf src sources,
            -- CR 614.3's lifetime, which a static ability does not have: this
            -- segment is re-derived from the board on every iteration, and
            -- `consume` is a no-op for it. So there is no duration to expire and no
            -- use to spend, which is what Nothing says -- not an unknown one.
            ReplacementCandidate.lifetime = Nothing,
            -- CR 614.15: a printed replacement ability is a STATIC ability,
            -- which puts it outside the self-replacement class -- so this
            -- segment is never CR 616.1a's, whatever it replaces.
            ReplacementCandidate.origin = ReplacementOrigin.Other,
            ReplacementCandidate.spellExile = Nothing,
            -- CR 615.5, built rather than copied: the additional effect is
            -- printed on the ability (DamageR.riders) and the environment it
            -- runs in is read off the live board (see `printedRider`).
            ReplacementCandidate.rider = printedRider src (Projection.controllerOf src sources) re,
            -- No resolution installed this segment, so the only slots it knows
            -- are CR 400.7d's: the cost record of the spell its source was
            -- (Binding.paidCostRecord), Scarlet Spider, Ben Reilly's "the
            -- returned creature" and Dralnu's Pet's "the discarded card".
            ReplacementCandidate.slots = maybe Map.empty (fmap (Set.map Recipient.ToObject) . costRecordObjects . Object.bindings) (Game.lookupObject src sources),
            -- A static ability's row reads its source's choices live (CR
            -- 611.3a).
            ReplacementCandidate.choices = Nothing
          }
      -- CR 612.5 / 614.5: the text another object lent the source is a new
      -- effect, even one equal to a row of its own that has applied (a Deadpool,
      -- Trading Card exchanged with another).
      exchangedFrom src re = do
        (_, box) <- Game.textBoxOn src sources
        Monad.guard (TextBox.holder box /= src && Foldable.any ((== re) . PrintedReplacement.effect) (PC.replacementEffects (TextBox.text box)))
        pure (TextBox.holder box)
      costRecordObjects bindings =
        let record = Binding.paidCostRecord bindings
         in Binding.objectsBySlot (Binding.targetsOf record) record
      fromFloating active =
        ReplacementCandidate.MkReplacementCandidate
          { ReplacementCandidate.identity =
              CandidateId.OfFloating
                FloatingCandidate.MkFloatingCandidate
                  { FloatingCandidate.source = ActiveReplacement.source active,
                    FloatingCandidate.timestamp = ActiveReplacement.timestamp active
                  },
            ReplacementCandidate.effect = ActiveReplacement.effect active,
            ReplacementCandidate.source = ActiveReplacement.source active,
            -- CR 109.5, BAKED at installation rather than derived: this row's
            -- source is a spell CR 608.2n has already put in its owner's
            -- graveyard as a new object with a new id, so `source` names nothing
            -- the board can answer about. See Parun.Types.ActiveReplacement.
            ReplacementCandidate.controller = Just (ActiveReplacement.controller active),
            -- CR 614.3, read straight off the row: this is the segment that has a
            -- lifetime, and `consume` spends only the row that applied. Two rows
            -- alike in `effect` and unlike here are therefore NOT interchangeable
            -- to `choose` below.
            ReplacementCandidate.lifetime = Just (ActiveReplacement.expiry active, ActiveReplacement.uses active),
            -- CR 614.15: a floating row IS an effect of a resolving spell or
            -- ability, so this is the one segment that can carry a
            -- self-replacement, and the row itself says whether it does.
            ReplacementCandidate.origin = ActiveReplacement.origin active,
            ReplacementCandidate.spellExile = ActiveReplacement.spellExile active,
            -- CR 615.5, copied off the row rather than looked up later: the row
            -- may be dropped by the very application that fires the rider
            -- (`setShield` drops a shield reduced to 0).
            ReplacementCandidate.rider = ActiveReplacement.rider active,
            -- The installing resolution's bindings, carried through so a row's
            -- own pattern can name one object (see Parun.Types.ActiveReplacement).
            ReplacementCandidate.slots = ActiveReplacement.slots active,
            -- CR 608.2h: the choices the row baked as it was installed.
            ReplacementCandidate.choices = Just (ActiveReplacement.choices active)
          }
      -- CR 702.16e's PLAYER half: "any damage that would be dealt by sources that
      -- have the stated quality to a permanent or player with protection is
      -- prevented." The permanent half is a row rule 702.16 mints onto the
      -- permanent (Parun.Engine.Keyword.mintedReplacementsOf); a player has no
      -- keywords, so its half rides the CR 613.10 axis and is minted here, where
      -- the rows PlayerEffect.protectionCarriers gathers can be read.
      --
      -- CandidateId.OfPermanent with a MINTED provenance rather than a third arm
      -- of that type, and the fit is exact rather than a reuse: CR 614.5's
      -- identity for this row is (carrier, effect value, ordinal), the carrier is
      -- the object whose static ability grants the protection, and CR 615.13's
      -- "prevented this way" must not see it -- which is precisely what Minted
      -- says (see Parun.Types.ReplacementProvenance). The effect value names the
      -- protected player, so one carrier protecting two seats is two instances,
      -- and the ordinal is 0 because equal rows here are interchangeable: two of
      -- one carrier's stored rows share it while baking different names (CR
      -- 608.2h), and whichever applies prevents all of that damage (CR
      -- 702.16e), leaving the other nothing to prevent. A per-row ordinal leaves
      -- the Synthetic Name Ward scenario green, so it was not added.
      --
      -- No collision with segment 1's rows off the same carrier: `whichRecipient`
      -- is engine-baked and no card may write it (Parun.CardSpec's
      -- engineOnlyOffends), and rule 702.16's keyword row writes `whatRecipient`
      -- instead.
      --
      -- CR 109.5's "you" is the CARRIER's controller, not the protected player --
      -- the two differ the moment a scope wider than PlayerScope.Related You appears --
      -- and Absolute Virtue's Filter.OfRelatedPlayer reads it, as
      -- PlayerEffect.protectedFromGiven's targeting and Aura bars do. Runed
      -- Halo's Filter.HasChosenName and The Stasis Coffin's empty conjunction
      -- read none, and the recipient side is a baked id.
      --
      -- That atom is also why Runed Halo's effect value no longer varies with
      -- WHICH names the carrier holds, where the literal disjunction it replaced
      -- did. The identity above is unharmed: the carrier's id is its own
      -- component, so two carriers protecting one seat stay two instances, and
      -- this segment is re-derived from the board every iteration (see below), so
      -- a row can never outlive what it was built from.
      --
      -- Nothing to consume and no rider: this segment is re-derived from the board
      -- every iteration, exactly as segment 1 is, and CR 615.10 leaves a static
      -- shield unreduced.
      fromProtectedPlayer (pid, src, baked, quality) =
        ReplacementCandidate.MkReplacementCandidate
          { ReplacementCandidate.identity =
              CandidateId.OfPermanent
                PermanentCandidate.MkPermanentCandidate
                  { PermanentCandidate.source = src,
                    PermanentCandidate.provenance = ReplacementProvenance.Minted,
                    PermanentCandidate.effect = protectionShield pid quality,
                    PermanentCandidate.ordinal = InstanceOrdinal.MkInstanceOrdinal 0,
                    PermanentCandidate.textBox = Nothing
                  },
            ReplacementCandidate.effect = protectionShield pid quality,
            ReplacementCandidate.source = src,
            ReplacementCandidate.controller = Projection.controllerOf src sources,
            ReplacementCandidate.lifetime = Nothing,
            ReplacementCandidate.origin = ReplacementOrigin.Other,
            ReplacementCandidate.spellExile = Nothing,
            ReplacementCandidate.rider = Nothing,
            ReplacementCandidate.slots = Map.empty,
            ReplacementCandidate.choices = baked
          }
      -- Rule 702.16e's row for one (protected player, carrier) pair.
      --
      -- The quality is the row's own, handed over by protectionCarriers -- the
      -- SAME Filter PlayerEffect.protectedFromGiven matches for the targeting and
      -- Aura bars, so the three consequences of rule 702.16 cannot disagree about
      -- which sources carry it. Runed Halo's is CR 201.4's chosen names spelled as
      -- Filter.HasChosenName, so a carrier that has chosen nothing matches no
      -- source rather than shielding against everything; The Stasis Coffin's is
      -- rule 702.16j's empty conjunction, which matches every source.
      --
      -- That atom answers here because candidateContext fills
      -- Filter.sourceChosenNames off the carrier; it is what makes the read LIVE
      -- at the damage event (CR 702.16e) rather than frozen when this row was
      -- gathered.
      --
      -- `whichRecipient` and not `whoRecipient`, though both name a player: the
      -- protected seat is an id this segment knows, where a PlayerRelation would
      -- have to be read against a perspective, and CR 109.5's "you" on this row is
      -- the carrier's controller rather than the protected player.
      --
      -- No kind, rule 702.16e saying "any damage", and no printed recipient half
      -- at all -- `whatRecipient` is the permanent half's spelling and this row is
      -- the other one.
      protectionShield pid quality =
        ReplacementEffect.DamageR
          DamageR.MkDamageR
            { DamageR.matching =
                DamagePattern.MkDamagePattern
                  { DamagePattern.whichKind = Nothing,
                    DamagePattern.whatSource = quality,
                    DamagePattern.whatRecipient = Nothing,
                    DamagePattern.whoRecipient = Nothing,
                    DamagePattern.whichRecipient = Just (Recipient.ToPlayer pid),
                    DamagePattern.whichSource = Nothing,
                    DamagePattern.boundRecipient = Nothing,
                    DamagePattern.whatAmount = Nothing
                  },
              DamageR.rewrite = DamageRewrite.PreventAll,
              DamageR.riders = Seq.empty,
              DamageR.optional = False,
              DamageR.eachSource = False
            }
      -- CR 614.1: a replacement effect is not locked in ahead of time, so the
      -- printed "if" the installing clause carried is asked HERE rather than at
      -- installation -- the row stays in StoredEffects.replacements and is asked
      -- again next time. The permanent segment's twin is
      -- Projection.replacementsOf, which drops its own clause the same way --
      -- CR 611.3a's there, since a permanent's is a static ability's, and CR
      -- 614.3's here, since a resolution installed this row.
      --
      -- The BOARD is Projection.boardAsEntering's, as replacementsOf's is, and
      -- for a reason neither of those two rules states: CR 614.12a puts the
      -- choice an entry replacement requires "before the permanent enters the
      -- battlefield", so a permanent the CR 616.1 loop is mid-way through has
      -- not entered and is on nobody's battlefield for ANY count made in that
      -- window. That is a claim about zone membership rather than about which
      -- segment asks, which is why the two segments cannot differ on it -- the
      -- same reason Event.apply's EntryRewrite.WithCounters arm reads that board
      -- for a floating row and a printed one alike. The VIEW is
      -- Projection.viewAsEntering's, as printedRowLives' is, so no entering
      -- permanent's static ability reaches a permanent the clause reads.
      --
      -- Proven by Parun.ReplacementSpec's Synthetic Magnetic Lockdown pair, the
      -- floating twin of its Frontier Mastodon pairs.
      --
      -- Only the CLAUSE narrows, and `applies` below keeps the live board
      -- deliberately: a row's PATTERN is answered against ONE object's view
      -- (matchesFiltered), against controllerOf, and against zone ownership, none
      -- of which folds the battlefield index boardAsEntering subtracts from, and
      -- the object each of them asks about is the entering permanent itself.
      -- `admitsEntry`'s Bloodthirst arm is the one measurement on that path, and
      -- it reads the event log rather than the board. So the two boards cannot
      -- differ there, and passing the narrowed one would say the same thing more
      -- obscurely.
      --
      -- CR 109.5's "you" is the row's BAKED controller, and the reading object is
      -- its source: the clause outlives the resolution that installed it, so
      -- there is nothing live to derive either from. The row's captured slots
      -- and its baked choices (CR 608.2h) ride along, so a clause and its
      -- pattern read one context (candidateContext's).
      --
      -- CR 611.2a: a row under a window waits for that window first -- False
      -- Peace's "all combat phases of their next turn" (Expiry.begun).
      lives active =
        Expiry.Engine.begun sources (ActiveReplacement.expiry active) && case ActiveReplacement.condition active of
          Nothing -> True
          Just condition ->
            Condition.holds
              (Projection.viewAsEntering Projection.fullView sources)
              (Projection.framedBySlots sources (ActiveReplacement.slots active) (Projection.framedWith (ActiveReplacement.choices active) (ActiveReplacement.source active) sources (Projection.sourceContext sources (Just (ActiveReplacement.controller active)) (ActiveReplacement.source active))))
              (Projection.boardJudging (ActiveReplacement.effect active) sources)
              (ActiveReplacement.source active)
              condition
      -- `keeps` before a permanent's row's CR 611.3a clause, which is the
      -- costly half, which Projection.replacementsOfGiven leaves a thunk; see
      -- #11528.
      permanentRow (live, row) = let candidate = fromPermanent row in if keeps candidate && live then Just candidate else Nothing
   in Maybe.mapMaybe permanentRow (numberInstances affecting)
        <> filter keeps (fmap fromFloating (filter lives floating))
        <> filter keeps (fmap fromProtectedPlayer (PlayerEffect.protectionCarriers sources))

-- CR 615.5: the additional effect a PERMANENT's static prevention ability
-- prints, packaged with the environment it will run in.
--
-- Nothing wherever the ability prints none, which is every arm but DamageR and
-- every DamageR whose `riders` is empty -- so the wildcard is over effects that
-- have nowhere to write one, not over effects this function declines to read.
--
-- The environment is BUILT here rather than snapshotted at installation, which
-- is the whole difference between this rider and a floating row's (see
-- Parun.Types.ActiveReplacement): this ability's source is still an object the
-- board can answer about, so CR 109.5's "you" is whoever controls it now, and a
-- static ability targets nothing (CR 115.10a), so there are no chosen targets to carry -- the slot map
-- is empty. A source the board can no longer answer for has no "you", and gets
-- no rider rather than one performed by nobody.
--
-- `src` is CR 113.7's source, which for a static ability is the object that
-- prints it (Stormwild Capridor shields itself). The shielded recipient, which
-- need not be it (Vigor), is bound per run by
-- Parun.Engine.Resolve.Effect.runPreventionRider.
--
-- CR 115.1 / 113.7: the RESERVED self slot is bound to that source, which is not
-- a target and so does not contradict the paragraph above -- Parun.Engine.Resolve
-- .performHandAction binds the same slot the same way for the same reason. It is
-- what lets a rider naming its own permanent by slot say "it": Protean Hydra's
-- "prevent that damage and remove that many +1/+1 counters from it", whose
-- ObjectRef names that slot where Stormwild Capridor's names its source by
-- Filter and needs no binding.
printedRider :: ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Maybe PreventionRider.PreventionRider
printedRider src you re = case re of
  ReplacementEffect.DamageR damageR
    | not (Seq.null (DamageR.riders damageR)),
      Just controller <- you ->
        Just
          PreventionRider.MkPreventionRider
            { PreventionRider.effects = DamageR.riders damageR,
              PreventionRider.targets = Map.singleton Binding.triggerSource (Set.singleton (Recipient.ToObject src)),
              PreventionRider.controller = controller,
              PreventionRider.source = src,
              PreventionRider.kind = Nothing,
              PreventionRider.obligation = RiderObligation.Mandatory,
              PreventionRider.eachSource = DamageR.eachSource damageR
            }
  _ -> Nothing

-- CR 614.5 / 702.136b: number each gathered row by how many rows EQUAL to it
-- came before, so a permanent holding one ability twice offers two instances
-- rather than one -- "if a permanent has multiple instances of riot, each works
-- separately".
--
-- An ordinal among EQUALS rather than a position in the list, because the list
-- is re-derived every CR 616.1f iteration and CR 616.2 lets an application
-- change what is in it -- an entry replacement gained or lost anywhere earlier
-- would renumber a surviving row, handing it an identity CR 614.5 has already
-- spent. Counting equals cannot do that: a row is only ever renumbered by
-- another row it is already equal to.
--
-- Swapping this for a plain `zip [0 ..]` leaves the suite green, so that is a
-- fence rather than a proven line: no board in the pool moves a duplicated
-- replacement's position mid-loop. What the ordinal DOES prove is the duplicate
-- itself -- dropping it to a constant reddens Parun.ReplacementSpec's two
-- "CR 702.136b riot twice" cases.
--
-- Only LIVE rows count (CR 611.3a), and lazily: a row's ordinal forces the
-- clauses of the rows equal to it before it, and nothing else, so `collect`
-- can ask whether a row matches before asking whether it lives.
numberInstances :: [(Bool, (ObjectId.ObjectId, ReplacementProvenance.ReplacementProvenance, ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))))] -> [(Bool, (InstanceOrdinal.InstanceOrdinal, (ObjectId.ObjectId, ReplacementProvenance.ReplacementProvenance, ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)))))]
numberInstances =
  let step seen (live, row) =
        let before = Map.findWithDefault [] row seen
         in (Map.insert row (live : before) seen, (live, (InstanceOrdinal.MkInstanceOrdinal (List.genericLength (filter id before)), row)))
   in snd . Traversable.mapAccumL step Map.empty

-- The candidates that apply to this event. `asOf` is Nothing for a lone event
-- and Just the pre-batch board for a CR 608.2f batch (see Event.applyReplacementsIn);
-- `gs` is always the live state.
--
-- NOT the last word on which candidates the CR 616.1 loop offers: Event.loop
-- drops every candidate a permanent entering BESIDE this event's subject sources
-- (CR 614.12). That filter needs the batch, which is the loop's parameter rather
-- than this one's.
--
-- `applies` reads the pre-batch board too, not just `collect`: `collect` derives
-- a permanent row's CR 109.5 "you" off it, and a source the batch has already
-- removed has no controller, so the two have to agree on which board that is.
--
-- `breaches` alone reads the LIVE board as well (`changesLoss`).
--
-- `affecting` is Projection.replacementsAffecting of that pre-batch board
-- (`asOf`, else `gs`), as `collect` takes it.
applicable :: [Projection.AffectingRow] -> Maybe GameState.GameState -> GameState.GameState -> ProposedEvent.ProposedEvent -> [ReplacementCandidate.ReplacementCandidate]
applicable affecting asOf gs event =
  let sources = Maybe.fromMaybe gs asOf
      -- One gather and one grant walk, shared by every candidate asked.
      viewOf = Projection.viewsOf sources
      grants = Projection.controlGrants sources
      matching candidate = applies viewOf grants sources event candidate && changesLoss sources gs event candidate
   in collect affecting matching sources (StoredEffects.replacements (GameState.stored gs))

-- CR 120.4c / 120.4d: would a LifeLossR row change this loss, judged on the
-- live board even where `asOf` freezes the candidates. A damage batch's
-- results land one at a time on the running total (Parun.Engine.Damage's note
-- on `lost`), and the Worship example's floor is judged on what the WHOLE
-- event leaves, so it reads that running total; the row's condition, gathered
-- by `collect`, reads the pre-batch board: CR 120.4d has not occurred, so "as long
-- as you have" reads the total before it (Elderscale Wurm's ruling of 2012-07-01:
-- "If you have less than 7 life, damage dealt to you reduces your life total as
-- normal"). So does whether the total was already below the floor, from `before`,
-- that same board. What the floor does beside a loss in the same event is
-- docs/decisions/how-a-life-floor-treats-a-loss-in-the-same-damage-event.md.
changesLoss :: GameState.GameState -> GameState.GameState -> ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Bool
changesLoss before gs event candidate = case (ReplacementCandidate.effect candidate, event) of
  (ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ rewrite), ProposedEvent.WouldLoseLife _ pid n) ->
    breaches before gs candidate rewrite pid n
  _ -> True

-- CR 106.12b / 614.1a: what `oid`'s production of `units` -- by an ability
-- `activator` controls (Nothing: `oid`'s controller), tapping it for mana where
-- `tapped` -- produces under the ManaR rows applying to it, one entry per
-- outcome CR 616.1's ordering can reach (Parun.Types.ManaRewrite). Empty when
-- no row applies. A row replacing every unit's type drops the retypes before it, one
-- outcome per type it offers. CR 616.1f drops a row whose `atLeast` the amount
-- so far no longer reaches: Damping Sphere after Contamination, or after Mana
-- Reflection. CR 616.1 offers a row only once its ManaFilter admits a unit as
-- the rows so far left it, so False Dawn's colored mana waits for
-- Contamination to turn a Wastes' {C} into {B}, and is not spent first on
-- nothing (the scenario
-- false-dawn-whitens-wastes-mana-only-after-contamination-colors-it). By
-- CR 106.12b a production of no mana is no event, so no row applies to it.
-- Parun.Engine.Mana offers these as a choice, the player tapping it choosing
-- per Naked Singularity's ruling of 2013-04-15, but for a color a row gives its
-- controller to choose (ManaRewrite.chooser).
--
-- A floating row is never spent here: Pale Moon's lasts the turn, and no
-- printing spends one per use.
--
-- An object its own cost has moved is matched on its last known information (CR
-- 608.2h): a sacrificed Crystal Vein is a land to Infernal Darkness (the scenario
-- cr-608-2h-crystal-vein-sacrificed-for-mana-is-still-a-land-to-infernal-darkness).
--
-- The rows are gathered before the rest is taken, so a caller asking of every
-- source binds `manaRewrites gs` once and gathers once.
manaRewrites :: GameState.GameState -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Bool -> [ManaUnit.ManaUnit] -> [ManaRewrite.ManaRewrite]
manaRewrites gs =
  let viewOf = Projection.viewWithLastKnownAnywhere gs
      isManaR candidate = case ReplacementCandidate.effect candidate of
        ReplacementEffect.ManaR {} -> True
        _ -> False
      rows = do
        candidate <- collect (Projection.replacementsAffecting gs) isManaR gs (StoredEffects.replacements (GameState.stored gs))
        ReplacementEffect.ManaR row <- [ReplacementCandidate.effect candidate]
        pure (candidate, row)
      -- CR 106.12b's event is the tapping; False Dawn's is any production by a
      -- spell or ability (CR 614.1a). Either way `producing` controls it.
      watches producing tapped candidate row =
        PlayerRelation.holdsFor (Game.teams gs) (ManaR.player row) (ReplacementCandidate.controller candidate) producing
          && case ManaR.producer row of
            ManaProducer.TappedForMana -> tapped
            ManaProducer.SpellOrAbility -> True
      -- Each state is the rows applied so far and what they come to.
      outcomes producing applying units =
        let indexed = zip [0 :: Int ..] applying
            current outcome = Maybe.fromMaybe (Natural.length units) (ManaRewrite.amount outcome) * ManaRewrite.factor outcome
            watching retypes row = Foldable.any (ManaFilter.matches (ManaR.which row) . ManaFilter.retype retypes) units
            -- Of rows alike in all `step` reads only the first, so N alike reach
            -- N + 1 states and not 2^N; the rest stay open after it.
            open (applied, outcome) = ListUtils.nubOrdOn (\(_, (candidate, row)) -> (row, offers candidate row, otherChooser candidate row)) $ filter (\(i, (_, row)) -> Set.notMember i applied && Foldable.all (<= current outcome) (ManaR.atLeast row) && watching (ManaRewrite.retypes outcome) row) indexed
            step state@(applied, outcome) =
              do
                (i, (candidate, row)) <- open state
                let scaledOutcome = scaled (ManaR.amount row) outcome
                outcome' <- case offers candidate row of
                  [] -> [scaledOutcome]
                  types -> fmap (retyped (otherChooser candidate row) scaledOutcome (ManaR.which row)) types
                pure (Set.insert i applied, outcome')
            -- A row replacing every unit's type leaves nothing of the choice
            -- an earlier one offered.
            retyped picker outcome which manaType = case which of
              ManaFilter.Any -> outcome {ManaRewrite.retypes = [(which, manaType)], ManaRewrite.chooser = picker}
              _ -> outcome {ManaRewrite.retypes = ManaRewrite.retypes outcome <> [(which, manaType)], ManaRewrite.chooser = picker Applicative.<|> ManaRewrite.chooser outcome}
            -- CR 109.5: "a color of your choice" is the row's controller's.
            otherChooser candidate row = case ManaR.produces row of
              Just ManaInstead.AnyColor -> Monad.mfilter ((/= producing) . Just) (ReplacementCandidate.controller candidate)
              _ -> Nothing
            offers candidate row = foldMap (instead (Filter.sourceChosenColors (candidateContext gs candidate))) (ManaR.produces row)
            -- CR 105.4: one outcome per color.
            -- CR 608.2h: the colors the row's source chose (candidateContext);
            -- none keeps the type.
            instead chosen produces = case produces of
              ManaInstead.OfType manaType _ -> [manaType]
              ManaInstead.AnyColor -> fmap ManaType.Colored [minBound .. maxBound]
              ManaInstead.ChosenColor -> fmap ManaType.Colored (Set.toList chosen)
            scaled by outcome = case by of
              ManaScale.Keeps -> outcome
              ManaScale.Exactly m -> outcome {ManaRewrite.amount = Just m, ManaRewrite.factor = 1}
              ManaScale.Times k -> outcome {ManaRewrite.factor = ManaRewrite.factor outcome * k}
            settle states =
              let (done, going) = List.partition (Foldable.null . open) states
               in done <> if Foldable.null going then [] else settle (ListUtils.nubOrd (Foldable.concatMap step going))
         in ListUtils.nubOrd
              (fmap snd (filter (not . Set.null . fst) (settle [(Set.empty, ManaRewrite.MkManaRewrite {ManaRewrite.retypes = [], ManaRewrite.amount = Nothing, ManaRewrite.factor = 1, ManaRewrite.chooser = Nothing})])))
   in \activator oid tapped units ->
        let producing = activator Applicative.<|> Projection.controllerWithLastKnown oid gs
            reached (candidate, row) = watches producing tapped candidate row && Foldable.any (\view -> Filter.matches (candidateContext gs candidate) view (ManaR.matching row)) (viewOf oid)
         in outcomes producing (filter reached rows) units

-- The permanents holding such a row.
manaReplacers :: GameState.GameState -> Set.Set ObjectId.ObjectId
manaReplacers =
  replacersWhere $ \effect -> case effect of
    ReplacementEffect.ManaR {} -> True
    _ -> False

-- The objects holding a replacement effect of this kind.
replacersWhere :: (ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool) -> GameState.GameState -> Set.Set ObjectId.ObjectId
replacersWhere wanted gs = Set.fromList $ do
  (_, (source, _, effect)) <- Projection.replacementsAffecting gs
  Monad.guard (wanted effect)
  pure source

-- CR 614.1a: a unit a spell or ability `controller` controls adds from `oid`
-- as it resolves, retyped by the first outcome of the ManaR rows applying:
-- Resolve.Arms.Damage.addMana's, a cost's and Parun.Engine.Mana's measure of
-- a triggered mana ability's. Only ManaProducer.SpellOrAbility rows reach
-- an untapped production, and Parun.CardSpec keeps them to a type and the
-- amount, so an outcome is its retypes alone.
--
-- Unprinted: two such rows retyping to different types, whose order CR 616.1
-- would ask; False Dawn's white is the one printed, so the first outcome
-- stands.
resolutionUnit :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaUnit.ManaUnit -> ManaUnit.ManaUnit
resolutionUnit gs controller oid unit = ManaFilter.retype (foldMap ManaRewrite.retypes (Maybe.listToMaybe (manaRewrites gs (Just controller) oid False [unit]))) unit

-- CR 614.1: does this instance apply to this proposed event? The arms must agree
-- on the EVENT CLASS -- which the type already rules out for the impossible
-- pairs -- and the pattern must admit the event's subject.
--
-- CR 701.19c / 122.1c: may this destruction rewrite be applied to this
-- destruction? Asked here, where a candidate is offered the event, so a shield
-- that is refused is also never CONSUMED. Each arm reads the field its own rule
-- names and ignores the other, which is why this reads the rewrite rather than
-- rejecting or admitting the whole DestructionR class:
--
--   * CR 701.19c bars a REGENERATION shield from a destruction that can't be
--     regenerated, and says nothing about what caused the destruction --
--     regeneration replaces CR 704.5g's lethal-damage destruction, which is the
--     shield's whole point.
--   * CR 122.1c's replacement watches only for a destruction "as the result of an
--     EFFECT", and says nothing about regenerability -- "removing a shield counter
--     in this way isn't the same as regenerating a creature", so Terror's clause
--     does not touch it. The rule's own reading of that restriction is the ruling
--     that a shielded creature "may still be destroyed by state-based actions if
--     it has damage marked on it equal to its toughness".
admits :: Regenerability.Regenerability -> DestructionCause.DestructionCause -> DestructionRewrite.DestructionRewrite effect -> Bool
admits regenerability cause rewrite = case rewrite of
  DestructionRewrite.Regenerate _ -> regenerability == Regenerability.Regenerable
  DestructionRewrite.RemoveShieldCounter -> cause == DestructionCause.ByEffect
  -- CR 702.89a states neither restriction: "if enchanted permanent would be
  -- destroyed" reaches CR 704.5g's lethal damage and a spell's destroy alike,
  -- and umbra armor is not a regeneration, so CR 701.19c's prohibition leaves it
  -- standing.
  DestructionRewrite.UmbraArmor -> True
  -- Pyramids' shield and Dr. McCoy's are not regenerations (CR 701.19c) and
  -- name no cause.
  DestructionRewrite.Heal _ -> True
  -- Crackling Emergence's "if enchanted land would be destroyed" names no
  -- cause, and its ruling has it reach lethal damage too; not a regeneration.
  DestructionRewrite.RunEffects _ -> True

-- CR 614.1: which permanent's destruction each rewrite watches for when its row
-- prints no subject of its own.
--
-- CR 700.7 / 701.19a: "regenerate THIS creature" names the ability's own
-- source, so a regeneration is self-only. CR 122.1c's "this permanent" is the
-- same self-scope reached from the other direction: the effect is minted onto the
-- permanent holding the counters. CR 702.89a is the one that is not self-scoped
-- -- the ability is the Aura's and the event is the enchanted permanent's -- which
-- is why this is a function of the board rather than an equality.
--
-- A function rather than a Filter written onto every such row because these
-- subjects are the RULES' words, not a card's: two of the three name the source
-- itself and the third names its attachment.
scopes :: GameState.GameState -> DestructionRewrite.DestructionRewrite effect -> ObjectId.ObjectId -> ObjectId.ObjectId -> Bool
scopes gs rewrite src oid = case rewrite of
  DestructionRewrite.Regenerate _ -> src == oid
  DestructionRewrite.RemoveShieldCounter -> src == oid
  -- CR 702.89a's "enchanted permanent": what the AURA is attached to, read off
  -- Object.attachedTo. A row whose source is attached to a player (CR 303.4b's
  -- other Aura shape) matches nothing, which is right -- rule 702.89a's subject
  -- is a permanent.
  DestructionRewrite.UmbraArmor ->
    (Recipient.objectOf =<< (Object.attachedTo =<< Game.lookupObject src gs)) == Just oid
  -- Read only for a row printing no subject, which no heal shield and no
  -- instead-effect does; the self-scope is regeneration's reading of an
  -- unnamed subject.
  DestructionRewrite.Heal _ -> src == oid
  DestructionRewrite.RunEffects _ -> src == oid

-- CR 615.7: a spent shield is not an applicable prevention effect at all, and is
-- refused HERE rather than applied for nothing -- as `admits` refuses a
-- regeneration shield CR 701.19c bars, and for the same reason: a candidate
-- refused by `applies` is never spent, and never counts among the applicable
-- sources whose ordering CR 615.7 asks about.
--
-- `setShield` drops a floating row the moment it reaches 0, so the only 0 that
-- can reach this test is one written into card data -- which
-- Parun.Types.DamageRewrite forbids. Total rather than partial.
-- The one instantiation of Parun.Types.DamageRewrite this module works at, its
-- effect parameter filled in as Parun.Types.Face declares it. Named for
-- Parun.Engine.Projection.Rewrite's `Modification`: the parameter is a
-- module-cycle device, so no caller here ever varies it.
type Rewrite = DamageRewrite.DamageRewrite (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))

unspent :: Rewrite -> Bool
unspent rewrite = case rewrite of
  DamageRewrite.PreventNext remaining -> remaining > 0
  DamageRewrite.PreventAll -> True
  -- CR 615.10's static shield is never used up -- it "will apply separately to
  -- damage from other applicable events" -- so there is nothing to spend and
  -- nothing to refuse.
  DamageRewrite.PreventAllBut _ -> True
  -- CR 702.64b says as much of absorb's ceiling -- it "will apply separately to
  -- damage from other sources, or to damage dealt by the same source at a
  -- different time" -- so the row is never spent. One source's share at one
  -- time is `ceilingLeft`'s, which Event.loop refuses at 0.
  DamageRewrite.PreventUpTo _ _ -> True
  DamageRewrite.PreventHalf _ -> True
  -- CR 122.1c's prevention is spent by the COUNTER going away, once the batch is
  -- settled (`shieldsApplied`), not by a number on the row: Projection.shieldOf mints it only while a counter is there, so a
  -- shield spent to nothing is gone from the gathered list rather than present and
  -- refused here.
  DamageRewrite.PreventRemovingShieldCounter -> True
  -- Spent by its counters too, and `ceilingLeft` refuses the row without one.
  DamageRewrite.PreventRemovingCounters _ -> True
  DamageRewrite.Scale _ -> True
  -- CR 614.9's uncounted redirection has nothing to spend: it moves the
  -- recipient and leaves the amount alone, so no application can exhaust it.
  -- Its printed twin is the same rewrite with the destination described rather
  -- than named.
  DamageRewrite.Redirect _ -> True
  DamageRewrite.RedirectMatching _ -> True
  -- The counted redirection is spent as PreventNext is, in damage.
  DamageRewrite.RedirectNext remaining _ -> remaining > 0
  -- CR 614.1a's "instead [do something]" stores no amount either: Kill-Suit
  -- Cultist's "the next time" is Uses.Once on the row that carries it, which the
  -- CR 614.3 use count spends rather than this.
  DamageRewrite.RunEffects _ _ -> True
  -- Illusionary Mask's row stores nothing either: turning the permanent face up
  -- ends the status it is minted from, which is what takes the row away.
  DamageRewrite.TurnFaceUp -> True
  DamageRewrite.AlsoToSourceController -> True
  DamageRewrite.HealSourceFirst -> True

-- CR 122.1c: does this damage rewrite admit the event's RECIPIENT? The shield's
-- prevention says "if damage would be dealt to THIS permanent", and that
-- self-scope is asked here rather than through DamagePattern.whichRecipient for
-- the reason Projection.shieldOf gives: that field is compared to the event's
-- Parun.Types.Recipient tag, which records how the damage reached its recipient
-- rather than only which permanent it reached.
--
-- Every other rewrite answers True, its scope being the pattern's business alone
-- (Fog shields no one in particular; CR 615.7's row names its recipient in the
-- pattern). Exhaustive, so a later rewrite with a scope of its own is asked here
-- rather than silently given every recipient.
admitsRecipient :: ObjectId.ObjectId -> Rewrite -> DamageEvent.DamageEvent -> Bool
admitsRecipient src rewrite de = case rewrite of
  DamageRewrite.PreventRemovingShieldCounter -> Recipient.objectOf (DamageEvent.target de) == Just src
  -- The counters come off the row's own permanent, so it shields only that.
  DamageRewrite.PreventRemovingCounters _ -> Recipient.objectOf (DamageEvent.target de) == Just src
  DamageRewrite.PreventAll -> True
  DamageRewrite.PreventNext _ -> True
  DamageRewrite.PreventAllBut _ -> True
  DamageRewrite.PreventUpTo _ _ -> True
  DamageRewrite.PreventHalf _ -> True
  DamageRewrite.Scale _ -> True
  DamageRewrite.Redirect _ -> True
  DamageRewrite.RedirectNext _ _ -> True
  DamageRewrite.RedirectMatching _ -> True
  DamageRewrite.RunEffects _ _ -> True
  -- Illusionary Mask's two rows scope themselves by pattern, one naming the
  -- source and one the recipient (Projection.turnUpOf).
  DamageRewrite.TurnFaceUp -> True
  DamageRewrite.AlsoToSourceController -> True
  DamageRewrite.HealSourceFirst -> True

-- CR 614.1: does this replacement apply to this event -- its printed pattern
-- matches (`matchesPrinted`), and CR 801.13a lets it reach (`reaches`)?
applies :: (ObjectId.ObjectId -> Filter.View) -> [Projection.ControlGrant] -> GameState.GameState -> ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Bool
applies viewOf grants gs event candidate = matchesPrinted viewOf gs event candidate && reaches grants gs event candidate

-- CR 801.13a: a replacement that would affect an object or player outside its
-- controller's range does nothing to it -- so a row whose event affects one is
-- not applied, the event being that one portion. Always under an unlimited
-- range, and for a row with no controller.
--
-- A prevention or a redirection answers for itself instead: CR 801.13b
-- (`preventsInRange`) and the destination (`redirectDestination`). Every other
-- damage rewrite -- Furnace of Rath's doubling, Kill-Suit Cultist's
-- "destroy it instead" -- affects the recipient, as `affected` names it.
--
-- An object is judged by CR 801.2c's seats as this turn began
-- (Projection.objectWasInRangeGiven), so CR 800.4a's and CR 800.4c's exile of a
-- permanent whose controller left this turn is still in range of the rows
-- that were in range of that seat. Parun.DepartureSpec's "CR 801.2c a survivor's
-- exile replacement still reaches a departing neighbour's permanent" proves it.
reaches :: [Projection.ControlGrant] -> GameState.GameState -> ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Bool
reaches grants gs event candidate = case (reachOf gs candidate, ReplacementCandidate.effect candidate) of
  (Nothing, _) -> True
  (Just _, ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite _ _ _))
    | prevents rewrite || redirects rewrite -> True
  (Just you, _) ->
    let (objects, players) = affected event
     in Foldable.all (\oid -> Projection.objectWasInRangeGiven grants you oid gs) objects
          && Foldable.all (\pid -> Game.inRangeOf you pid gs) players

-- CR 801.13a: the objects and players a replaced event would affect. A moving
-- or entering object is read under the controller it has as the event is
-- proposed, which for one entering is the one it enters under.
--
-- A TOTAL case, Parun.Engine.Event.Trigger.participants' reason: a new event
-- class must be read against the rule rather than silently counted in range.
affected :: ProposedEvent.ProposedEvent -> ([ObjectId.ObjectId], [PlayerId.PlayerId])
affected event = case event of
  ProposedEvent.WouldChangeZone zc _ _ _ -> ([ZoneChange.object zc], [])
  ProposedEvent.WouldEnter oid -> ([oid], [])
  ProposedEvent.WouldDealDamage de -> (Maybe.maybeToList (Recipient.objectOf (DamageEvent.target de)), Maybe.maybeToList (Recipient.playerOf (DamageEvent.target de)))
  ProposedEvent.WouldBeDestroyed oid _ _ -> ([oid], [])
  ProposedEvent.WouldPutCounters oid _ -> ([oid], [])
  ProposedEvent.WouldLoseCountersToDamage oid _ _ -> ([oid], [])
  ProposedEvent.WouldPutPlayerCounters pid _ -> ([], [pid])
  ProposedEvent.WouldCreateTokens _ controller _ -> ([], [controller])
  ProposedEvent.WouldBeginPhase _ pid -> ([], [pid])
  ProposedEvent.WouldTurnFaceUp oid _ -> ([oid], [])
  ProposedEvent.WouldBecomeAttached oid -> ([oid], [])
  ProposedEvent.WouldTransform oid -> ([oid], [])
  ProposedEvent.WouldSetInMotion oid -> ([oid], [])
  ProposedEvent.WouldUntap oid -> ([oid], [])
  ProposedEvent.WouldLoseLife _ pid _ -> ([], [pid])
  ProposedEvent.WouldGainLife _ pid _ -> ([], [pid])
  ProposedEvent.WouldDraw pid _ -> ([], [pid])
  ProposedEvent.WouldPerform _ performer pid _ -> (Maybe.maybeToList performer, [pid])
  ProposedEvent.WouldThrow throw -> ([], [Throw.thrower throw])
  ProposedEvent.WouldLoseGame pid -> ([], [pid])
  -- CR 616.1: the spell that would be countered.
  ProposedEvent.WouldCounter countering -> ([Countering.countered countering], [])
  ProposedEvent.WouldPlaneswalk pid _ -> ([], [pid])

-- CR 731.3e: does this filter, failing a merged permanent that is a token (CR
-- 731.2d), still reach the cards among its components? It does when it fails
-- the permanent only for being a token: the rest of what it names is read off
-- the permanent, whose components have no characteristics apart from it until
-- they arrive
-- (docs/decisions/which-rows-cr-731-3e-counts-as-reaching-only-cards.md). The
-- rule's first sentence needs nothing here, since a filter that excludes tokens
-- already admits a merged permanent that is no token.
reachesCardComponents :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> Bool
reachesCardComponents viewOf gs candidate filter_ oid =
  Filter.token (viewOf oid)
    && maybe False (not . Foldable.all Game.componentIsToken . Game.componentsOf . Object.source) (Game.lookupObject oid gs)
    && Filter.matches (candidateContext gs candidate) ((viewOf oid) {Filter.token = False, Filter.isCard = True}) filter_

-- CR 731.3e: is this zone-change row applicable to the moving object only
-- through its card components, so that it moves those and leaves the rest of
-- the merged permanent headed where it was? Asked of a candidate `applicable`
-- already offered, under the same board.
cardComponentsOnly :: Maybe GameState.GameState -> GameState.GameState -> ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Bool
cardComponentsOnly asOf gs event candidate = case (ReplacementCandidate.effect candidate, event) of
  (ReplacementEffect.ZoneChangeR row, ProposedEvent.WouldChangeZone zc _ _ _) ->
    let sources = Maybe.fromMaybe gs asOf
        viewOf = Projection.viewsOf sources
        filter_ = ZoneChangePattern.whatObject (ZoneChangeR.matching row)
        oid = ZoneChange.object zc
     in not (matchesFiltered viewOf sources candidate filter_ oid) && reachesCardComponents viewOf sources candidate filter_ oid
  _ -> False

-- CR 701.9a: does a move carrying this discard cause -- Nothing for a move
-- that is no discard -- pass the pattern's discard test?
admitsDiscard :: Maybe DiscardCause.DiscardCause -> DiscardMatch.DiscardMatch -> Bool
admitsDiscard discarded match = case match of
  DiscardMatch.Only cause -> discarded == Just cause
  DiscardMatch.Except cause -> discarded /= Just cause

-- CR 614.1: does this replacement's printed pattern match this event?
matchesPrinted :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> ProposedEvent.ProposedEvent -> ReplacementCandidate.ReplacementCandidate -> Bool
matchesPrinted viewOf gs event candidate =
  let src = ReplacementCandidate.source candidate
   in case (ReplacementCandidate.effect candidate, event) of
        -- CR 614.1a: which zone changes this redirect intercepts -- the
        -- destination, the moving object's OWNER, and (Anafenza, the Foremost's
        -- "a nontoken creature") what the moving object IS.
        --
        -- A pattern naming NO destination admits every one, which is CR 702.34a's
        -- "instead of putting it anywhere else"; the destinations are not
        -- enumerated, so this is a Maybe rather than a set of zones. A pattern
        -- naming a DISCARD cause admits only, or every move but, a CR 701.9a
        -- discard of that cause (Library of Leng's "if an effect causes you to
        -- discard", Abandoned Sarcophagus's "it wasn't cycled"). A pattern
        -- naming a CAUSE admits only a move made as CR 609.1's effect of a
        -- spell or ability, its controller read live (Scratch.causing) since the
        -- move has not happened yet -- the one Moved.causedBy will record.
        --
        -- CR 614.12 / 616.1c: a pattern naming the battlefield judges the card as
        -- it would exist there, after any copy entry rewrite and under the player
        -- it enters under (CR 110.2a), so it is asked of runEntry's subject
        -- (Event.divertEntry) and not before the move; every other pattern is
        -- asked before it. Before the move, a CR 101.2 prohibition goes first,
        -- which is CR 614.17c. Proved by the scenarios
        -- hallowed-moonlight-exiles-a-card-that-enters-as-a-copy-of-a-creature,
        -- hallowed-moonlight-judges-heliod-on-the-devotion-of-the-player-it-enters-under
        -- and hallowed-moonlight-leaves-a-caged-creature-card-in-the-graveyard.
        --
        -- CR 614.12: the subject's own row applies only where it is confined to
        -- it, as in the entry arm below: Primeval Spawn's does, and Containment
        -- Priest's does not (its ruling of 2021-03-19). Proved by the scenarios
        -- cr-614-12-a-reanimated-primeval-spawn-is-exiled-instead and
        -- thwart-the-grave-s-containment-priest-lets-the-other-creature-enter.
        (ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR pat _ _ _ _ _ _ _), ProposedEvent.WouldChangeZone zc discarded _ resolving) ->
          let oid = ZoneChange.object zc
              entering = Map.member oid (Scratch.enteringSubjects (GameState.scratch gs))
              namesBattlefield = ZoneChangePattern.whenDestination pat == Just Zone.Battlefield
              -- The zone it leaves is the event's, not a characteristic, so
              -- IsInZone still reads it there; the scenario
              -- cr-400-7a-a-spell-that-became-no-permanent-carries-no-text proves it.
              judgedView o = if entering && o == oid then (viewOf o) {Filter.zone = Just (ZoneChange.from zc)} else viewOf o
           in namesBattlefield == entering
                && (not entering || src /= oid || Filter.confinedToSource (ZoneChangePattern.whatObject pat))
                && maybe True (== ZoneChange.to zc) (ZoneChangePattern.whenDestination pat)
                && Foldable.all (admitsDiscard discarded) (ZoneChangePattern.whenDiscarded pat)
                && Foldable.all (\relation -> maybe False (PlayerRelation.holdsFor (Game.teams gs) relation (ReplacementCandidate.controller candidate) . Just . Cause.controller) (Scratch.causing (GameState.scratch gs))) (ZoneChangePattern.causedBy pat)
                && (resolving || not (ZoneChangePattern.duringResolution pat))
                && matchesZoneOwner gs candidate (ZoneChangePattern.whoseObject pat) oid
                && ( matchesFiltered judgedView gs candidate (ZoneChangePattern.whatObject pat) oid
                       || reachesCardComponents judgedView gs candidate (ZoneChangePattern.whatObject pat) oid
                   )
        -- CR 615.1: which events the pattern admits (see matchesDamagePattern),
        -- plus the one fact about the ROW rather than the event -- a shield
        -- spent to nothing is no longer a prevention effect.
        --
        -- CR 614.17's prohibition is asked HERE and not in an inert application,
        -- which is the asymmetry `redirectable` below derives: a redirection a
        -- card forbids is not applicable, so it never reaches CR 616.1's choice.
        (ReplacementEffect.DamageR (DamageR.MkDamageR pat rewrite _ _ _), ProposedEvent.WouldDealDamage de) ->
          matchesDamagePattern viewOf gs (candidateContext gs candidate) pat de
            && unspent rewrite
            && admitsRecipient src rewrite de
            && (not (redirects rewrite) || redirectable viewOf gs de)
            && (not (prevents rewrite) || preventsInRange gs (reachOf gs candidate) pat rewrite de)
        -- CR 614.1a: a printed subject (Pyramids' "target land") is matched as
        -- a Filter; absent one, the rewrite names its subject by identity or by
        -- attachment, which `scopes` reads off the board.
        (ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching rewrite), ProposedEvent.WouldBeDestroyed oid regenerability cause) ->
          maybe (scopes gs rewrite src oid) (\f -> matchesFiltered viewOf gs candidate f oid) matching && admits regenerability cause rewrite
        -- CR 616.1f: every counter row reads "one or more", so an event an
        -- earlier row cut to zero (Vorinclex's halving of one) is no longer
        -- one it would apply to; the player arm below and
        -- matchingEnteringCounters gate likewise. Proved by the scenarios
        -- hardened-scales-adds-nothing-to-counters-vorinclex-already-halved-to-zero
        -- and melira-applies-to-no-poison-counter-vorinclex-already-halved-to-zero.
        (ReplacementEffect.CounterR (CounterR.MkCounterR pat _ _), ProposedEvent.WouldPutCounters oid shares) ->
          -- CR 110.1 / 122.6: the pattern's object is a PERMANENT, so a card
          -- given counters in another zone is none of its business, whatever
          -- its filter says. Proved by the scenario
          -- vorinclex-leaves-the-dream-counter-on-a-card-in-exile-alone.
          --
          -- `onWhat` reads the row's own context, so IsSource names the row's
          -- source (Mowu, Loyal Companion's "on Mowu"). Proved by the scenario
          -- mowu-puts-one-more-plus-one-counter-only-on-itself.
          not (Map.null (matchingShares gs candidate pat (matchingCounters pat) shares))
            && Set.member oid (GameState.battlefield gs)
            && matchesController gs candidate (CounterPattern.whose pat) oid
            && matchesFiltered viewOf gs candidate (CounterPattern.onWhat pat) oid
        -- CR 122.1 / 614.1: the same pattern against a PLAYER recipient.
        (ReplacementEffect.CounterR (CounterR.MkCounterR pat _ _), ProposedEvent.WouldPutPlayerCounters pid shares) ->
          not (Map.null (matchingShares gs candidate pat (matchingPlayerCounters pat) shares))
            && maybe False (\rel -> matchesPlayer gs candidate rel pid) (CounterPattern.onWho pat)
        -- CR 614.16 at the ENTRY level: the counters this permanent is entering
        -- with are a placement this row may scale, and CR 616.1 orders it against
        -- every other row modifying the same entry. What it scales is the PENDING
        -- count; see Scratch.enteringCounters.
        --
        -- The cause is synthesized per share as the one the flush will place it
        -- under (enteringPutter), so matchesPutter still parts Vorinclex's "if
        -- you would put" from CR 614.16's "if an effect would put" (#847), and a
        -- share CR 702.104a's opponent puts answers to that opponent's "you".
        -- Reading it off the flush rather than off the event is what keeps the
        -- two levels answering alike.
        --
        -- CR 614.12, as in the entry arm below: a row naming a general subset
        -- does not apply to its own source entering (Conclave Mentor's, Pir's and
        -- Vizier of Remedies's rulings). The scenario
        -- cr-614-12-conclave-mentor-scales-another-creature-s-entering-counters-and-not-its-own
        -- proves it. `Filter.confinedToSource` is the rule's other half, Mowu, Loyal
        -- Companion's ruling: the scenario
        -- mowu-enters-with-one-more-plus-one-counter proves it.
        (ReplacementEffect.CounterR (CounterR.MkCounterR pat _ _), ProposedEvent.WouldEnter oid) ->
          not (Map.null (matchingEnteringCounters gs candidate pat oid))
            && matchesController gs candidate (CounterPattern.whose pat) oid
            && matchesFiltered viewOf gs candidate (CounterPattern.onWhat pat) oid
            && (src /= oid || Filter.confinedToSource (CounterPattern.onWhat pat))
        -- CR 109.5 / 111.2: "under YOUR control" and "if YOU would create" --
        -- the tokens' controller and their creator, each against the
        -- candidate's "you". The scenario
        -- crafty-cutpurse-leaves-the-opponent-the-creator-for-if-you-would-create
        -- proves the two apart.
        --
        -- And WHAT is being created (Queen Allenal of Ruadach's "creature
        -- tokens"): "one or more" is ANY lot matching, each judged off what the
        -- creating effect gives its token (CR 111.3) since none is minted yet.
        -- An effects-only row skips a cost's lot (reachesLot).
        (ReplacementEffect.TokenR (TokenR.MkTokenR pat _ _ _ _), ProposedEvent.WouldCreateTokens creator controller lots) ->
          matchesPlayer gs candidate (TokenPattern.creator pat) creator
            && matchesPlayer gs candidate (TokenPattern.whose pat) controller
            -- CR 614.1a's "the first time ... each turn" (Mirrormind Crown): any
            -- earlier creation of the player's spends it, one the row declined,
            -- was not there for or that created nothing included (Esix, Fractal
            -- Bloom's rulings, the same wording). An earlier ACTION's: the
            -- register is written as a CR 608.2f action ends
            -- (Event.noteWouldCreate), so every lot of the event being replaced
            -- is still its first time. The scenario
            -- mirrormind-crown-under-hallowed-moonlight-reaches-every-token-of-multiversal-incursion
            -- proves it.
            && not (TokenPattern.firstEachTurn pat && Game.wouldCreateTokensThisTurn creator gs)
            && Foldable.any (\lot -> reachesLot pat lot && matchesTokenLot gs (candidateContext gs candidate) (TokenPattern.whatToken pat) controller lot) lots
        -- CR 614.1b / 500.11: a skip intercepts a step, phase or turn
        -- BEGINNING, and names exactly which one -- and, for a player-scoped
        -- skip, whose.
        --
        -- EQUALITY on the SkipWindow, so a pattern naming a whole phase
        -- (Stonehorn Dignitary) matches only the phase question Engine.runStep
        -- raises at that phase's first step, and one naming a step matches only
        -- the step question. That is what keeps CR 500.1's decomposition of a
        -- phase into steps out of this comparison. The one widening is
        -- skipCovers': a skip of any turn takes an extra turn too.
        --
        -- The event's PlayerId is the ACTIVE player, or for a whole turn the
        -- player who would begin it, which is also whose step this is: every
        -- step and phase in a turn belongs to the player whose turn it is, or
        -- to their team (CR 805.4). So Fatigue is `whosePhase` Among that
        -- player, Necropotence is Related You (CR 109.5, the row's controller),
        -- and Eon Hub is Related AnyPlayer.
        --
        -- CR 805.8: under the shared team turns option a skip naming any player
        -- on the active team is that team's, so a teammate's row matches too.
        (ReplacementEffect.PhaseR (PhaseR.MkPhaseR pat _), ProposedEvent.WouldBeginPhase selector pid) ->
          skipCovers (PhasePattern.whichPhase pat) selector
            && Foldable.any
              (\other -> Turn.sharesTurn gs pid other && matchesPlayer gs candidate (PhasePattern.whosePhase pat) other)
              (GameState.seating gs)
        -- CR 614.1c-d: which entering permanents this replacement watches, as a
        -- Filter over the entering object (see Parun.Types.ReplacementEffect).
        -- 614.1c's self-scope is Filter.IsSource; 614.1d's is a characteristic
        -- filter.
        --
        -- CR 614.12: the entering permanent's own ability applies to it only
        -- where it affects that permanent alone. A creature entering as a copy
        -- of Essence of the Wild has "creatures you control enter as a copy",
        -- which names a subset that includes it, so it is not offered against
        -- its own entry. The scenario
        -- cr-616-1f-grizzly-bears-applying-essence-then-infinite-reflection-enters-a-hill-giant
        -- proves it.
        (ReplacementEffect.EntryR (EntryR.MkEntryR pat rewrite), ProposedEvent.WouldEnter oid) ->
          matchesFiltered viewOf gs candidate pat oid
            && admitsEntry gs oid rewrite
            && (src /= oid || Filter.confinedToSource pat)
        -- CR 614.1e: which permanents turning face up this replacement watches.
        -- The same Filter language the entry arm above uses, and every producer
        -- writes Filter.IsSource -- CR 614.1e's printed wording is always "as
        -- THIS permanent is turned face up".
        --
        -- Matched against the LIVE projection, which for this event is the
        -- permanent as it is turning over: Event.performTurnFaceUp has already
        -- written Facing.FaceUp when it raises the event, so CR 708.11's "would
        -- have ... after it's turned face up" is answered by asking about the
        -- board rather than by a counterfactual.
        --
        -- TurnUpR.requiring and TurnUpR.paying are the second and third
        -- conjuncts, and they are the ROW's own condition rather than the
        -- rewrite class's. CR 702.37b's megamorph counter is the one row that
        -- carries them -- "put a +1/+1 counter on it IF ITS MEGAMORPH COST WAS
        -- PAID to turn it face up" -- so the row is refused down CR 701.40c's
        -- manifest road, off an Effect.TurnFaceUp that names no procedure at
        -- all, and down CR 702.37e's own procedure when it paid a plain morph
        -- cost, none having paid that megamorph cost. Refused
        -- rather than consumed and skipped, which is CR 614.1's own shape for an
        -- ability whose condition is not met.
        --
        -- NOT scoped by rewrite class: CR 614.1e applies down every road, and a
        -- card writing an "as this creature is turned face up, put N counters on
        -- it" clause of its own -- Bubble Smuggler, whose road up is CR 702.168d's
        -- disguise procedure -- states no such condition; see #987. CR 303.4k's
        -- MayAttachTo has none either. Parun.CardSpec holds that no printing
        -- authors a `requiring` or a `paying` at all, which is what keeps a
        -- card's row unconditional here.
        (ReplacementEffect.TurnUpR turnUpR, ProposedEvent.WouldTurnFaceUp oid road) ->
          matchesFiltered viewOf gs candidate (TurnUpR.matching turnUpR) oid
            && maybe True (\required -> fmap fst road == Just required) (TurnUpR.requiring turnUpR)
            && maybe True (\required -> fmap snd road == Just required) (TurnUpR.paying turnUpR)
        -- The TurnUpR arm's reading one event class over: the Filter is matched
        -- against the live projection of the permanent becoming attached, which
        -- Parun.Engine.Event.Core.attach has already moved, and every producer writes
        -- Filter.IsSource ("as THIS Equipment becomes attached").
        (ReplacementEffect.AttachR attachR, ProposedEvent.WouldBecomeAttached oid) ->
          matchesFiltered viewOf gs candidate (AttachR.matching attachR) oid
        -- The AttachR arm's reading one event class over, against the face
        -- Parun.Engine.Event.Core.transformed has already turned up (CR 701.27i).
        (ReplacementEffect.TransformR transformR, ProposedEvent.WouldTransform oid) ->
          matchesFiltered viewOf gs candidate (TransformR.matching transformR) oid
        -- CR 701.32b: the row watches its own scheme, UntapR's self-scope below.
        (ReplacementEffect.SetInMotionR _, ProposedEvent.WouldSetInMotion oid) -> src == oid
        -- CR 122.1d's "a permanent with a stun counter on it" is the self-scope
        -- DestructionR's arm reads one event class over: the row is minted onto
        -- the permanent holding the counters, so `src` IS the rule's subject and
        -- UntapR needs no subject. Bewitching Leechcraft's granted "this
        -- creature" is the same self-scope. A printed subject (Edge of
        -- Malacol's "a creature you control") is matched as a Filter instead.
        --
        -- `during` is the one restriction on WHICH untaps a row reaches, read
        -- off the board as the step the game is in, and that step must be the
        -- permanent's controller's: Seedborn Muse untaps in another player's
        -- untap step (Parun.Engine.Engine.untapAll). Nothing is rule 122.1d's
        -- every untap.
        (ReplacementEffect.UntapR untapR, ProposedEvent.WouldUntap oid) ->
          maybe (src == oid) (\f -> matchesFiltered viewOf gs candidate f oid) (UntapR.matching untapR)
            && maybe True (\phase -> phase == TurnRegisters.phase (GameState.turn gs) && maybe False (Turn.isActive gs) (Projection.controllerOf oid gs)) (UntapR.during untapR)
        -- CR 614.1a / 120.4c: whose life total the row watches (CR 109.5's
        -- "your") and what caused the loss. Whether the loss would actually
        -- carry the player past the total the rewrite leaves them at is a third
        -- conjunct, asked of the live board by `changesLoss`.
        --
        -- That third conjunct is CR 120.4d's own Worship example, which states
        -- it as APPLICABILITY rather than as a rewrite that changes nothing:
        -- "Worship's effect sees that the damage event would not reduce the
        -- player's life total to less than 1, so Worship's effect is not
        -- applied." So a loss the row would leave alone never reaches CR 616.1's
        -- choice, is never spent under CR 614.5, and prompts nobody.
        (ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR pat rewrite), ProposedEvent.WouldLoseLife cause pid _) ->
          maybe True (== cause) (LifeLossPattern.whichCause pat)
            && Foldable.any (matchesPlayer gs candidate (LifeLossPattern.whose pat)) (lossSubjects rewrite pid gs)
        -- CR 614.1a / 120.4c: the kind and the permanent, matched as the damage
        -- is processed, and only a removal that would leave fewer counters than
        -- the floor: Deification's "would result in all loyalty counters on it
        -- being removed" is the row's applicability, LifeLossR's third conjunct
        -- one event class over.
        (ReplacementEffect.CounterLossR row, ProposedEvent.WouldLoseCountersToDamage oid kind n) ->
          kind == CounterLossR.whichKind row
            && matchesFiltered viewOf gs candidate (CounterLossR.onWhat row) oid
            && Natural.minusSaturating (countersOn kind oid gs) n < CounterLossR.leaveAtLeast row
        -- CR 614.1a / 119.10: whose life total the row watches (CR 109.5's
        -- "your"), what caused the gain (CR 609.1), and whether the rewrite
        -- would actually resize the gain. That last conjunct is LifeLossR's
        -- third above, and for its reason: a gain the row would leave alone
        -- never reaches CR 616.1's choice and is never spent under CR 614.5.
        (ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR whose whichCause rewrite), ProposedEvent.WouldGainLife cause pid n) ->
          matchesPlayer gs candidate whose pid
            && gainCaused whichCause cause pid
            && resizes gs candidate rewrite n
        -- CR 121.6 / 614.11: whose card draws the row watches (CR 109.5's "you",
        -- or Plagiarize's target player, baked by CR 601.2c's resolution).
        -- The whole of the pattern, there being nothing else about a draw to
        -- narrow by. The `stocked` conjunct beside it is rule 702.52a's own
        -- condition and NOT a general applicability test: rule 614.11's first
        -- sentence makes a draw replacement apply even when the library is
        -- empty, which is why `stocked` answers True for every rewrite but
        -- dredge.
        --
        -- A FLOATING row's "you" was baked when it resolved and survives the
        -- source leaving the battlefield --
        -- which Ring of Ma'rûf's own cost makes it do; see relationHolds and #2662.
        (ReplacementEffect.DrawR pat, ProposedEvent.WouldDraw pid kind) ->
          let causing = Game.gainOrDrawCause gs
              excepted drawn = DrawR.exceptFirstInDrawStep pat && drawn == DrawKind.TurnBased pid
           in matchesPlayer gs candidate (DrawR.whose pat) pid
                && stocked gs (DrawR.rewrite pat) pid
                -- CR 504.1: "the first one they draw in each of their draw
                -- steps" is the drawer's own turn-based draw, for Alhammarret's
                -- Archive too; see
                -- docs/decisions/which-draw-is-the-first-one-drawn-in-a-draw-step.md.
                && not (excepted kind)
                -- CR 614.1a: "the first time ... each turn", a draw the row
                -- excepts not being one; see
                -- docs/decisions/whether-a-draw-that-is-not-made-spends-reed-richards-first-time.md.
                && (not (DrawR.firstEachTurn pat) || Foldable.all excepted (Game.wouldDrawThisTurn pid gs))
                -- CR 609.1: which spell or ability causes the draw, read live
                -- (Game.gainOrDrawCause), so a draw another replacement
                -- substituted keeps its cause: the keyword
                -- representing it (Unpredictable Cyclone's "a cycling ability", CR
                -- 702.29a) and its source, off CR 113.7a's last known information,
                -- since a cycled card is in the graveyard by then ("of another
                -- nonland card"). A draw nothing causes -- CR 504.1's -- has neither.
                && Foldable.all (\family -> Foldable.any ((== Just family) . Cause.keyword) causing) (DrawR.sourceKeyword pat)
                && Foldable.all (\filter_ -> Foldable.any (\cause -> let oid = Cause.source cause in Filter.matches (candidateContext gs candidate) (Maybe.fromMaybe (viewOf oid) (Projection.viewWithLastKnownAnywhere gs oid)) filter_) causing) (DrawR.sourceFilter pat)
        -- CR 121.2a: whose draw INSTRUCTIONS the row watches (CR 109.5's "you"),
        -- and the number it names. Alms Collector's "two or more" is a condition on
        -- the event rather than a rewrite that changes nothing, LifeLossR's third
        -- conjunct above: an instruction naming one card never reaches CR 616.1's
        -- choice and is never spent under CR 614.5.
        (ReplacementEffect.DrawCountR pat, ProposedEvent.WouldPerform PlayerInstruction.DrawCards _ pid n) ->
          n >= DrawCountR.atLeast pat
            && matchesPlayer gs candidate (DrawCountR.whose pat) pid
        -- CR 614.1a: which instruction the row watches and whose (CR 109.5's
        -- "you"), which is the whole of the pattern -- each instruction concerns
        -- the player it names, CR 705.2's last sentence saying so outright of a
        -- flip, and has no source, amount or destination to narrow by. No
        -- threshold where DrawCountR has one: Bruvac the Grandiloquent's "one or
        -- more" is met by every proposed instruction. No `admits` either: every
        -- printed rewrite changes the event.
        --
        -- A SetTo row watches one performance and not an instruction a row
        -- already made several
        -- (docs/decisions/two-plots-that-span-centuries-set-five-schemes-in-motion.md).
        (ReplacementEffect.InstructionR row, ProposedEvent.WouldPerform instruction _ pid n) ->
          InstructionR.instruction row == instruction
            && matchesPlayer gs candidate (InstructionR.whose row) pid
            && case InstructionR.rewrite row of
              InstructionRewrite.SetTo _ -> n == 1
              InstructionRewrite.Scaled _ -> True
              InstructionRewrite.DrawInstead -> True
              InstructionRewrite.RollD20Instead -> True
              InstructionRewrite.PerformFirst _ -> True
              InstructionRewrite.ReturnSourceInstead -> True
        -- The same, for the one instruction no WouldPerform carries: a flip is a
        -- WouldThrow of coins (Parun.Types.Throw), and a row naming FlipCoin
        -- watches its flipper.
        --
        -- Every rewrite reaches a flip however earlier rows left it (CR 616.2):
        -- Krark's Thumb's ruling has a second Thumb replace each coin of the
        -- first's "flip two coins and ignore one", so Pokey, the Scallywagg's "if
        -- you would flip a coin" reaches each coin of it too.
        (ReplacementEffect.InstructionR row, ProposedEvent.WouldThrow throw) ->
          InstructionR.instruction row == PlayerInstruction.FlipCoin
            && Throw.kind throw == ThrowKind.Coins
            && matchesPlayer gs candidate (InstructionR.whose row) (Throw.thrower throw)
        -- CR 706.1 / 614.1a: whose die rolls the row watches (CR 109.5's "you"),
        -- the InstructionR arm above and for its reason -- an instruction to roll
        -- concerns the roller and nobody else. Pixie Guide's sentence says "one
        -- or more dice" with no dN and no count to narrow by, and always adds a
        -- die, so there is no board on which it would change nothing.
        --
        -- Pokey, the Scallywagg's "if you would roll a d20" reaches every roll of
        -- d20s, however many and however many ignored: the InstructionR arm's
        -- reading of Krark's Thumb's ruling, die for coin.
        (ReplacementEffect.DieRollR (DieRollR.MkDieRollR whose rewrite), ProposedEvent.WouldThrow throw) -> case Throw.kind throw of
          ThrowKind.Coins -> False
          -- CR 901.9d: an effect reading a die's number ignores the planar
          -- die: Pixie Guide ignores the lowest roll, Pokey reads a d20.
          -- Ichor Elixir's "one or more planar dice" reads none.
          ThrowKind.PlanarDie ->
            matchesPlayer gs candidate whose (Throw.thrower throw)
              && case rewrite of
                DieRollRewrite.ExtraIgnoring IgnoredRoll.OnePlanar -> True
                DieRollRewrite.ExtraIgnoring IgnoredRoll.Lowest -> False
                DieRollRewrite.FlipCoinInstead -> False
          ThrowKind.Dice sides ->
            matchesPlayer gs candidate whose (Throw.thrower throw)
              && case rewrite of
                DieRollRewrite.ExtraIgnoring IgnoredRoll.Lowest -> True
                DieRollRewrite.ExtraIgnoring IgnoredRoll.OnePlanar -> False
                DieRollRewrite.FlipCoinInstead -> sides == 20
        -- CR 614.1a: which instruction the row watches and the permanent
        -- carrying it out, judged by the row's Filter (Steamflogger Boss's "a
        -- Rigger you control", Leader, Super-Genius's "a creature you
        -- control"). An instruction a player carries out names no permanent, so
        -- no row of this shape reaches it. No `admits`, InstructionR's reason.
        --
        -- Read through last known information (CR 608.2h, CR 701.50b): a
        -- Rigger that left before its "it assembles" resolved still assembles,
        -- as the Rigger it last was -- damageSourceView's fallback.
        --
        -- An explore a row already made several is one no longer: each of them
        -- is offered on its own (Parun.Engine.Resolve.Common.exploreSpent).
        (ReplacementEffect.PerformerR row, ProposedEvent.WouldPerform instruction (Just oid) _ n) ->
          PerformerR.instruction row == instruction
            && (instruction /= PlayerInstruction.Explore || n == 1)
            && Filter.matches (candidateContext gs candidate) (Maybe.fromMaybe (viewOf oid) (Projection.viewWithLastKnownAnywhere gs oid)) (PerformerR.performer row)
        -- CR 104.3 / 614.1a: whose losses of the game the row watches -- Lich's
        -- Mirror's "you".
        (ReplacementEffect.GameLossR pat, ProposedEvent.WouldLoseGame pid) ->
          matchesPlayer gs candidate (GameLossR.whose pat) pid
        -- CR 701.6a / 614.1a: whose countering of a spell the row watches --
        -- Guile's "a spell or ability you control", read off the controller
        -- the funnel captured as it countered (Parun.Types.Countering).
        (ReplacementEffect.CounteringR pat, ProposedEvent.WouldCounter countering) ->
          matchesPlayer gs candidate (CounteringR.whose pat) (Countering.controller countering)
        -- CR 701.31 / 614.1a: whose planeswalks the row watches, and for which
        -- cause -- Fixed Point in Time's "as a result of rolling the planar die"
        -- (CR 701.31c).
        (ReplacementEffect.PlaneswalkR pat, ProposedEvent.WouldPlaneswalk pid cause) ->
          matchesPlayer gs candidate (PlaneswalkR.whose pat) pid && Foldable.all (== cause) (PlaneswalkR.cause pat)
        -- Every row below falls through to False because an arm ABOVE already
        -- matches every event of that class: a row below fires only for a
        -- MISMATCHED class, where False is the correct answer rather than a
        -- stand-in for "not yet implemented".
        (ReplacementEffect.ZoneChangeR {}, _) -> False
        (ReplacementEffect.EntryR {}, _) -> False
        (ReplacementEffect.DamageR {}, _) -> False
        (ReplacementEffect.DestructionR _, _) -> False
        (ReplacementEffect.CounterR {}, _) -> False
        (ReplacementEffect.TokenR {}, _) -> False
        (ReplacementEffect.TurnUpR {}, _) -> False
        (ReplacementEffect.AttachR {}, _) -> False
        (ReplacementEffect.TransformR {}, _) -> False
        (ReplacementEffect.SetInMotionR {}, _) -> False
        (ReplacementEffect.UntapR _, _) -> False
        (ReplacementEffect.LifeLossR {}, _) -> False
        (ReplacementEffect.CounterLossR {}, _) -> False
        (ReplacementEffect.LifeGainR {}, _) -> False
        (ReplacementEffect.DrawR {}, _) -> False
        (ReplacementEffect.DrawCountR {}, _) -> False
        (ReplacementEffect.InstructionR {}, _) -> False
        (ReplacementEffect.DieRollR {}, _) -> False
        (ReplacementEffect.PerformerR {}, _) -> False
        -- No ProposedEvent carries a mana production: manaRewrites reads ManaR.
        (ReplacementEffect.ManaR {}, _) -> False
        (ReplacementEffect.GameLossR {}, _) -> False
        (ReplacementEffect.CounteringR {}, _) -> False
        (ReplacementEffect.PlaneswalkR {}, _) -> False
        (ReplacementEffect.PhaseR _, _) -> False

-- CR 614.1a: would this rewrite actually change the loss? `admits` and `unspent`
-- above, for the life-total class. A row this answers False for never reaches CR
-- 616.1's choice, is never spent under CR 614.5, and prompts nobody.
--
-- CR 120.4d's own Worship example is where the CR states that posture out loud,
-- and it states it as APPLICABILITY rather than as a rewrite that changes nothing:
-- "Worship's effect sees that the damage event would not reduce the player's life
-- total to less than 1, so Worship's effect is not applied."
--
-- `you` is CR 109.5's, the APPLYING row's controller, which is a different seat
-- from `pid` for any pattern but LifeLossPattern's Related You. Nothing where the row
-- has no controller: an ability whose "you" names nobody states no condition it
-- can meet.
--
-- An arm may read the PROPOSED AMOUNT here rather than in the printed
-- condition (CR 611.3a) a Parun.Types.PrintedReplacement carries, because no
-- Parun.Types.Condition can see it: a condition is asked of the BOARD, and "at
-- least that many" is asked of the event.
-- CR 702.52a / 702.52b: does this draw rewrite's own condition hold? Dredge is
-- the one arm with such a condition -- "as long as you have at least N cards in
-- your library" -- and rule 702.52b is the same sentence read the other way, so a
-- library short of N keeps the row out of CR 616.1's offer entirely rather than
-- offering a dredge that mills nothing.
--
-- The COUNT of the milling player's library, `breaches`'s
-- ExileFromTopOfYourLibrary arm and for its reason. The player asked is the one
-- the EVENT named, which is who rule 702.52a mills; the row reaches this only
-- once ControllerRelation.Related You has made that seat the card's own owner.
stocked :: GameState.GameState -> DrawRewrite.DrawRewrite effect -> PlayerId.PlayerId -> Bool
stocked gs rewrite pid = case rewrite of
  DrawRewrite.Dredge n -> Natural.length (Game.cardsIn Zone.Library pid gs) >= n
  DrawRewrite.GainLife _ -> True
  DrawRewrite.FromOutsideTheGame _ -> True
  DrawRewrite.YouDraw -> True
  DrawRewrite.OthersMayPayLife _ -> True
  -- CR 614.6: replaced even where nothing can be returned; the loss is the rewrite's.
  DrawRewrite.FromGraveyardOrLose _ _ -> True
  DrawRewrite.RevealUntilChosenKind _ -> True
  DrawRewrite.DrawInstead _ -> True
  DrawRewrite.DiscardThenDrawOrMill -> True
  -- CR 614.11: an empty library still looks at nothing and then draws.
  DrawRewrite.KeepOneOfTopThenDraw _ -> True
  DrawRewrite.RunEffects _ _ -> True

-- CR 810.9a: the players a LifeLossR row's "you" may be for this loss. A floor
-- and Enduring Angel's row watch a life total, so they reach a loss by anyone
-- sharing it (Game.lifeSharers; Angel of Grace's ruling of 2019-01-25); every
-- other rewrite watches the player losing the life (CR 810.9). The scenarios
-- cr-810-9a-angel-of-grace-stops-a-teammate-s-damage-at-1-life,
-- cr-120-4d-one-teammate-s-worship-cuts-both-teammates-combat-damage and
-- cr-810-9a-enduring-angel-replaces-its-controller-s-teammate-s-loss prove it.
lossSubjects :: LifeLossRewrite.LifeLossRewrite -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
lossSubjects rewrite pid gs = case rewrite of
  LifeLossRewrite.LeaveAtLeast _ -> Game.lifeSharers pid gs
  LifeLossRewrite.Scaled _ -> [pid]
  LifeLossRewrite.ExileFromTopOfYourLibrary -> [pid]
  LifeLossRewrite.GainInstead -> [pid]
  LifeLossRewrite.TransformSourceOrLose _ -> Game.lifeSharers pid gs

-- CR 810.9a: whether this row replaces the whole reduction of a life total, every
-- loss by a player sharing it, rather than one player's loss:
-- docs/decisions/whether-enduring-angel-replaces-both-teammates-losses.md.
replacesReduction :: ReplacementCandidate.ReplacementCandidate -> Bool
replacesReduction candidate = case ReplacementCandidate.effect candidate of
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ rewrite) -> case rewrite of
    LifeLossRewrite.LeaveAtLeast _ -> False
    LifeLossRewrite.Scaled _ -> False
    LifeLossRewrite.ExileFromTopOfYourLibrary -> False
    LifeLossRewrite.GainInstead -> False
    LifeLossRewrite.TransformSourceOrLose _ -> True
  _ -> False

breaches :: GameState.GameState -> GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> LifeLossRewrite.LifeLossRewrite -> PlayerId.PlayerId -> Natural.Type.Natural -> Bool
breaches before gs candidate rewrite pid n = case rewrite of
  -- Read off the LIVE board rather than off the event, because the event carries
  -- only the loss and the rule's threshold is on the resulting TOTAL.
  --
  -- And off `before`, the total as the damage event began: a player already below
  -- the floor is not reduced to below it, and takes the damage in full (Angel's
  -- Grace's ruling of 2021-03-19). Not off the live total, which another loss in
  -- the same event may have taken below it
  -- (docs/decisions/how-a-life-floor-treats-a-loss-in-the-same-damage-event.md).
  -- Proved by the scenario
  -- cr-120-4c-worship-does-not-shield-a-player-already-below-1-life.
  --
  -- A player id nothing is filed under answers False: no total to compare, so
  -- nothing to replace.
  LifeLossRewrite.LeaveAtLeast floor_ ->
    let lifeOn = fmap Player.life . Map.lookup pid . GameState.players
     in maybe False (>= toInteger floor_) (lifeOn before)
          && maybe False (\life -> life - toInteger n < toInteger floor_) (lifeOn gs)
  -- Only a computed AddMore consults the board (`scale`): a scaling's whole
  -- applicability is arithmetic on the proposed amount, and rule 119.6's own death
  -- check is a state-based action rather than a bound this may not cross.
  --
  -- `Scaled (Multiply 1)` and `Scaled (AddMore 0)` resize nothing and are refused
  -- here. That is the Worship example's posture carried over rather than a rule of
  -- its own -- the CR states applicability only for the floor case -- and no
  -- printing in data/cards/ scales a life loss by an identity, so the refusal is a
  -- fence rather than a proved behaviour.
  LifeLossRewrite.Scaled scaling -> scale gs candidate scaling n /= n
  -- Ashiok, Wicked Manipulator's "while your library has at least that many cards
  -- in it". Its own ruling states the other side: "If you would pay life while
  -- you control Ashiok and your library does not have at least that many cards in
  -- it, you'll just pay life as normal."
  --
  -- A COUNT of the library rather than a check that the top `n` exist, which is
  -- the same question asked of a list -- Parun.Engine.Game.cardsIn is the
  -- library's cards (CR 108.2) in top-first order, and Parun.Engine.Event's
  -- arm takes its cards off the front of that same list.
  LifeLossRewrite.ExileFromTopOfYourLibrary ->
    maybe False (\owner -> Natural.length (Game.cardsIn Zone.Library owner gs) >= n) (ReplacementCandidate.controller candidate)
  -- Strong, the Brutish Thespian's clause states no applicability at all: a loss
  -- turned into a gain of the same size always changes the event, and rule 614.6
  -- removes it whatever the board says. Event.resolveLifeLoss never proposes a
  -- loss of 0, so there is no zero case to refuse.
  LifeLossRewrite.GainInstead -> True
  -- Enduring Angel's "would be reduced to 0 or less", off the live total as
  -- LeaveAtLeast's threshold is.
  LifeLossRewrite.TransformSourceOrLose _ -> case Map.lookup pid (GameState.players gs) of
    Nothing -> False
    Just player -> Player.life player - toInteger n <= 0

-- CR 609.1: whether a gain's cause is the one a row's pattern names. Rain of
-- Gore's "a spell or ability would cause its controller to gain life" is the
-- gaining player controlling the spell or ability; a gain no spell or ability
-- causes (combat damage's lifelink) is not one.
gainCaused :: LifeGainCause.LifeGainCause -> Maybe Cause.Cause -> PlayerId.PlayerId -> Bool
gainCaused whichCause cause pid = case whichCause of
  LifeGainCause.AnyCause -> True
  LifeGainCause.ByOwnSpellOrAbility -> case cause of
    Just c -> Cause.controller c == pid
    Nothing -> False

-- CR 614.1a: would this rewrite actually change the gain? `breaches` above, for
-- the gain class -- and simpler, since no arm of Parun.Types.LifeGainRewrite
-- reads the board beyond a computed AddMore's quantity. A gain the funnel
-- proposes is never 0 (CR 119.10), so DrawInstead and LoseInstead always
-- change it.
--
-- `Scaled (Multiply 1)` and `Scaled (AddMore 0)` resize nothing and are refused,
-- which is `breaches`' Scaled arm carried over word for word: a fence rather than
-- a proved behaviour, no printing in data/cards/ scaling a life gain by an
-- identity.
resizes :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> LifeGainRewrite.LifeGainRewrite -> Natural.Type.Natural -> Bool
resizes gs candidate rewrite n = case rewrite of
  LifeGainRewrite.Scaled scaling -> scale gs candidate scaling n /= n
  LifeGainRewrite.DrawInstead -> True
  LifeGainRewrite.LoseInstead -> True

-- Does the REWRITE itself admit this entry, over and above the pattern matching
-- the entering object? `admits` and `unspent` above, for the entry class.
--
-- Almost every rewrite answers True unconditionally, because almost every
-- producer states its whole applicability in the wording the pattern already
-- carries. An ability that states a further condition of its own is what needs an
-- arm here: rule 702.145b's night-and-double-faced pair, and rule 702.54a's "if
-- an opponent was dealt damage this turn".
--
-- ONLY A RULE'S CONDITION, and every arm below is one. A CARD's condition on its
-- own entry clause -- Dust Animus's "if you control five or more untapped lands",
-- Monstrous War-Leech's "if it was kicked" -- is written where every other
-- card-authored gate on a replacement ability goes, the clause (CR 611.3a) on
-- Parun.Types.PrintedReplacement, which Parun.Engine.Projection.replacementsOf
-- has already asked against the entering permanent (CR 614.12) before a row
-- reaches here. One condition mechanism, not two: no arm below reads a
-- card-authored condition, only a rule's.
--
-- One arm per constructor, no wildcard, so a new rewrite with a condition breaks
-- the build here as well as in bucketOfEffect, readsApplier and Event.apply. A
-- wildcard defaulting to True would silently apply such a rewrite always.
--
-- The GameState is `applies`' own, which for a CR 608.2f batch is the PRE-BATCH
-- board rather than the live one (see `applicable`), but for a WouldEnter the
-- live one with what left in the same event put back (Game.withDeparted), so
-- the designation and the card are read live.
admitsEntry :: GameState.GameState -> ObjectId.ObjectId -> EntryRewrite.EntryRewrite ability effect -> Bool
admitsEntry gs oid rewrite = case rewrite of
  EntryRewrite.AsCopy _ -> True
  EntryRewrite.ChoiceOf _ -> True
  EntryRewrite.ChoiceByCoinFlip _ -> True
  EntryRewrite.ChooseQuality {} -> True
  EntryRewrite.ChoosePlayer {} -> True
  EntryRewrite.ChooseCardNames _ -> True
  EntryRewrite.WithCounters {} -> True
  EntryRewrite.ChoiceOfCounters _ -> True
  EntryRewrite.WithCounterOfEachKind _ -> True
  -- CR 614.1c states no condition of its own: "it enters with flying" is
  -- unconditional, and Faerie Squadron's "if this creature was kicked" is the
  -- CARD's clause, which rides Parun.Types.PrintedReplacement (CR 611.3a) and
  -- has already been asked before this row was collected -- RunEffects' answer
  -- below, and for its reason.
  EntryRewrite.EntersWith _ -> True
  EntryRewrite.UnderControlOf _ -> True
  EntryRewrite.ActOnPermanents {} -> True
  -- CR 614.1a states no condition: too few candidates is the card's "if you
  -- don't" branch, settled in Parun.Engine.Event's arm rather than here.
  EntryRewrite.PayToEnter {} -> True
  -- CR 702.38a / 614.1c state no condition of their own, the arm above's
  -- answer: an empty hand is nothing to reveal rather than a row that does not
  -- apply.
  EntryRewrite.RevealAnyNumber _ -> True
  -- CR 614.1c states no condition of its own: "as this creature enters, exile an
  -- instant or sorcery card from your graveyard" is unconditional. An empty
  -- graveyard is nothing to exile rather than a row that does not apply, which CR
  -- 101.3 settles in Parun.Engine.Event's arm rather than here.
  EntryRewrite.ExileFromGraveyard _ -> True
  -- CR 614.1c states no condition of its own: "as this Equipment enters, choose a
  -- creature you control it could be attached to" is unconditional. No candidate
  -- is CR 301.5e -- it enters unattached -- rather than a row that does not
  -- apply, which Parun.Engine.Event's arm settles rather than this one.
  EntryRewrite.EntersAttachedTo _ -> True
  -- CR 702.155b states no condition of its own -- a Saga with read ahead always
  -- has both intrinsic abilities -- so this admits every entry the row is
  -- collected for. CR 702.155a's turn-scoped narrowing is not a condition on the
  -- ENTRY at all; it gates the chapter TRIGGERS, in Parun.Engine.Saga.
  EntryRewrite.ReadAhead -> True
  EntryRewrite.Riot -> True
  EntryRewrite.Unleash -> True
  -- CR 702.44b's own condition, the ability's rather than the pattern's:
  -- sunburst "adds counters only if the object with sunburst is entering the
  -- battlefield from the stack as a resolving spell and only if one or more
  -- colored mana was spent on its costs". Both halves are one read of
  -- Parun.Engine.Projection.colorsSpentOf: only a resolving spell arrives holding
  -- a payment (see that function), so a non-empty set of colours is the whole
  -- rule.
  --
  -- Asked here rather than in Event's arm for bloodthirst's reason above -- a
  -- rewrite that applied and then placed nothing would still take a CR 616.1e
  -- bucket, and could be handed the entry ahead of a rewrite with something to
  -- do. The counters cannot tell the two readings apart; the bucket can.
  --
  -- A REGRESSION FENCE rather than proved behaviour: no board races sunburst
  -- against a second CR 616.1e row, so answering True unconditionally leaves the
  -- suite green (2026-09-13). Bloodthirst's Kismet case is the shape that would
  -- observe it.
  EntryRewrite.Sunburst -> not (Set.null (Projection.colorsSpentOf oid gs))
  -- CR 702.44c sets modular's number by sunburst, so rule 702.44b's condition
  -- comes with it.
  EntryRewrite.ModularSunburst -> not (Set.null (Projection.colorsSpentOf oid gs))
  -- CR 702.54a's own condition, the ability's rather than the pattern's: "IF AN
  -- OPPONENT WAS DEALT DAMAGE THIS TURN, this permanent enters with N +1/+1
  -- counters on it." Asked here rather than in Event's arm for rule 702.145b's
  -- reason below -- a rewrite that applied and then placed nothing would still
  -- take a CR 616.1e bucket and could be handed the entry ahead of a rewrite with
  -- something to do.
  --
  -- The measurement is Quantity.PlayersDealtDamage, which reads CR
  -- 120.3a's damaged-player record (Parun.Engine.Game.damagedPlayer): damage to
  -- an opponent's creature or to the controller herself is not damage to an
  -- opponent, and CR 119.4's bare life loss is not damage at all. "Was an
  -- opponent dealt damage" is that count compared against zero.
  --
  -- RULE 702.54b'S X FORM STATES NO CONDITION -- "this permanent enters with X
  -- +1/+1 counters on it, where X is the total damage your opponents have been
  -- dealt this turn" -- so Nothing admits the entry whatever the log holds, and X
  -- is read where the row applies (Parun.Engine.Event.Core). Petrified Wood-Kin with no
  -- damage dealt enters with zero counters because X is zero, not because the row
  -- was refused.
  --
  -- The COUNTERS cannot tell the two readings apart: X is a sum over the same
  -- opponents the arm below counts, so X is greater than zero exactly when that
  -- arm answers True, and admitting unconditionally places the same counters as
  -- admitting under rule 702.54a's condition would. CR 616.1's bucket is where
  -- they diverge, and a board does make that visible -- an opponent's Kismet
  -- (EntryRewrite.EntersTapState) is a second CR 616.1e candidate for the entering
  -- Petrified Wood-Kin, so with nothing dealt this turn admitting the row leaves
  -- two rows to race and raises Prompt.ChooseReplacement, where refusing it under
  -- rule 702.54a's condition would leave one row and ask nobody. That prompt is
  -- what Parun.ReplacementSpec's Kismet case asserts.
  --
  -- CR 109.5's "you" is the ENTERING object's controller, read live off the board
  -- rather than off the candidate -- AsCopy's and ActOnPermanents's posture,
  -- and what keeps `readsApplier` honest in answering False for this arm. The two
  -- coincide for a minted row, whose Filter.IsSource makes the entering permanent
  -- its own source; reading the object is what would still be right for a granted
  -- one.
  --
  -- The window is the event log's, which Engine.beginTurnOf clears at the turn
  -- handoff -- so "this turn" costs nothing here.
  EntryRewrite.Bloodthirst Nothing -> True
  EntryRewrite.Bloodthirst (Just _) ->
    let context = Projection.sourceContext gs (Projection.controllerOf oid gs) oid
     in maybe False (> 0) (Quantity.evaluate (Projection.fullView gs) context gs oid (Quantity.Type.PlayersDealtDamage DamageTally.MkDamageTally {DamageTally.dealt = DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.Relative PlayerRelation.Opponent, DealtDamage.kind = Nothing, DealtDamage.by = Nothing}, DamageTally.turn = WhichTurn.ThisTurn}))
  -- CR 702.150a's own first condition, the ability's rather than the pattern's:
  -- "If this permanent WOULD ENTER WITH ONE OR MORE LOYALTY COUNTERS ON IT". The
  -- pending count is what that asks about (Scratch.enteringCounters), so the
  -- row is inapplicable until CR 306.5b's has placed something -- which is also
  -- what makes CR 616.2 sequence the two: this row and CR 614.16's multiplier
  -- become applicable together on the pass after the loyalty row applied.
  --
  -- Rule 702.150a's SECOND condition -- "chose to pay life for any part of its
  -- cost" -- is asked where the row is minted instead
  -- (Parun.Engine.Projection.intrinsicReplacementsOf), since CR 118.13a's
  -- announcement is recorded on the SPELL and this function is handed the
  -- permanent.
  EntryRewrite.Compleated _ -> Foldable.any ((> 0) . Map.findWithDefault 0 CounterKind.Loyalty) (enteringCountersOf gs oid)
  -- CR 702.104a states no condition at all: the ability functions as the creature
  -- enters, and both of the questions it asks are players'.
  EntryRewrite.Tribute _ -> True
  EntryRewrite.EntersTapState _ -> True
  -- CR 723.3a's first gate, "if that permanent has the alternative
  -- characteristics of a prepare spell", read off the copiable values the
  -- entry has settled so far (CR 723.2b).
  EntryRewrite.Prepared -> Prepare.hasPrepareSpell oid gs
  -- CR 508.4's guards (CR 506.3) are Combat's, asked as the queue drains.
  EntryRewrite.EntersAttacking -> True
  EntryRewrite.OrTapped _ -> True
  EntryRewrite.PayAnyLife _ -> True
  -- CR 614.1c's "as [this permanent] enters, [do something]". No condition here
  -- and Bloodthirst above is the contrast: rule 702.54a's condition is a RULE's,
  -- so it has nowhere else to live, while Monstrous War-Leech's "if it was
  -- kicked" is the CARD's and rides the clause (CR 611.3a) on
  -- Parun.Types.PrintedReplacement, which Parun.Engine.Projection.replacementsOf
  -- has already asked before this row was ever collected.
  EntryRewrite.RunEffects _ _ -> True
  -- CR 702.145b's own two conditions, both of them the ability's rather than the
  -- pattern's: "IF IT IS NIGHT and this permanent is REPRESENTED BY A
  -- DOUBLE-FACED CARD, it enters transformed."
  --
  -- Asked here rather than in Event's arm so that CR 616.1 never offers the row:
  -- a rewrite that applied and then did nothing would still take CR 616.1d's
  -- bucket, and CR 616.1's highest-non-empty rule would hand it the entry ahead
  -- of a rewrite that had something to do.
  --
  -- The layout half is Card.backFace, which is Nothing for the cards CR
  -- 712.1 does not count as double-faced, a meld card among them (CR 713.1,
  -- 713.1c) -- the same question CR 712.11a asks one
  -- rule over (Parun.Engine.Event.Move.changeZoneEntering). It is asked at all because
  -- daybound can be GRANTED: nothing stops a static ability from putting it on a
  -- permanent with no second face, and the rule's condition is what says nothing
  -- happens then.
  EntryRewrite.EntersTransformed ->
    GameState.daytime gs == Just Daytime.Night
      && Maybe.isJust (Game.cardOf oid gs >>= Card.backFace)
  -- One ability, so one applicability: every member's rule condition. The
  -- conditional arms above are keyword-minted, and no printed sequence holds one.
  EntryRewrite.InOrder _ rewrites -> Foldable.all (admitsEntry gs oid) rewrites

-- CR 614.16 versus CR 614.1: does this placement's PROVENANCE satisfy the
-- pattern's subject?
--
-- ByEffect is rule 614.16's own subject, "if an EFFECT would put one or more
-- counters" -- so it admits exactly that rule's two causes and no others. CR 609.1
-- makes CR 715.3c's turn-based action neither, which is what keeps Doubling Season
-- off a Saga's advancing lore counter, and it makes a cost paid under CR 601.2h
-- neither for the same reason, which keeps Doubling Season off Soul Immolation's
-- "blight X".
--
-- ByPlayer is a clause naming a PLAYER instead (Vorinclex, Monstrous Raider's "if
-- you would put", "if an opponent would put"). Rule 715.3c has "that player" put
-- the lore counter, so such a clause reaches it: the two subjects disagree about
-- exactly this case, which is why the cause rides the event to here rather than
-- being spent at the funnel's door (#847).
--
-- ByAnything is a clause naming neither (Hardened Scales, Vizier of Remedies).
-- Rule 614.1 gives it nothing to narrow by, so every cause satisfies it -- CR
-- 120.3d's wither and infect counters included, which is the placement no other
-- subject and no other axis of the pattern can reach.
-- CR 614.12b: the FIXED sacrifice an entry rewrite demands, if it demands one
-- -- how many, and matching what. Every other rewrite is optional, "any number"
-- or spends nothing, so no earlier choice can leave it owing what it cannot pay;
-- Mox Diamond's discard is optional.
entryCostOf :: EntryRewrite.EntryRewrite ability effect -> Maybe (Natural.Type.Natural, Filter.Type.Filter Keyword.Type.Keyword)
entryCostOf rewrite = case rewrite of
  EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter count filter_ PayToEnterBy.Sacrificing) -> Just (count, filter_)
  EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter _ _ PayToEnterBy.MayDiscarding) -> Nothing
  EntryRewrite.AsCopy _ -> Nothing
  EntryRewrite.ChoiceOf _ -> Nothing
  EntryRewrite.ChoiceByCoinFlip _ -> Nothing
  EntryRewrite.ChooseQuality {} -> Nothing
  EntryRewrite.ChoosePlayer {} -> Nothing
  EntryRewrite.ChooseCardNames _ -> Nothing
  EntryRewrite.WithCounters _ -> Nothing
  EntryRewrite.ChoiceOfCounters _ -> Nothing
  EntryRewrite.WithCounterOfEachKind _ -> Nothing
  EntryRewrite.EntersWith _ -> Nothing
  EntryRewrite.UnderControlOf _ -> Nothing
  EntryRewrite.ActOnPermanents _ -> Nothing
  EntryRewrite.ExileFromGraveyard _ -> Nothing
  EntryRewrite.EntersAttachedTo _ -> Nothing
  EntryRewrite.Riot -> Nothing
  EntryRewrite.ReadAhead -> Nothing
  EntryRewrite.Unleash -> Nothing
  EntryRewrite.Sunburst -> Nothing
  EntryRewrite.ModularSunburst -> Nothing
  EntryRewrite.Bloodthirst _ -> Nothing
  EntryRewrite.RevealAnyNumber _ -> Nothing
  EntryRewrite.Tribute _ -> Nothing
  EntryRewrite.Compleated _ -> Nothing
  EntryRewrite.EntersTapState _ -> Nothing
  EntryRewrite.Prepared -> Nothing
  EntryRewrite.EntersAttacking -> Nothing
  EntryRewrite.OrTapped _ -> Nothing
  EntryRewrite.PayAnyLife _ -> Nothing
  EntryRewrite.EntersTransformed -> Nothing
  EntryRewrite.RunEffects _ _ -> Nothing
  EntryRewrite.InOrder _ rewrites -> Foldable.asum (fmap entryCostOf rewrites)

-- Every way to take exactly `n` of the candidates, in their order.
subsetsOf :: Natural.Type.Natural -> [a] -> [[a]]
subsetsOf n candidates = case (n, candidates) of
  (0, _) -> [[]]
  (_, []) -> []
  (_, x : xs) -> fmap (x :) (subsetsOf (n - 1) xs) <> subsetsOf n xs

-- CR 614.12b with CR 614.13a: can every demand, each a count out of its own
-- candidates, be paid together, no permanent paying twice?
jointlyPayable :: [(Natural.Type.Natural, [ObjectId.ObjectId])] -> Bool
jointlyPayable demands = case demands of
  [] -> True
  (n, pool) : rest ->
    Foldable.any (\chosen -> jointlyPayable (fmap (fmap (filter (\x -> Foldable.notElem x chosen))) rest)) (subsetsOf n pool)

matchesPutter :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> CounterSubject.CounterSubject -> CounterCause.CounterCause -> Bool
matchesPutter gs candidate subject cause = case (subject, cause) of
  -- CR 609.1: which keyword represents the ability whose effect this is, read
  -- live (Scratch.causing). The scenario
  -- zabaz-adds-a-counter-only-to-what-a-modular-triggered-ability-puts proves it.
  (CounterSubject.ByEffect mFamily, CounterCause.ByEffect _) ->
    Foldable.all (\family -> Foldable.any ((== Just family) . Cause.keyword) (Scratch.causing (GameState.scratch gs))) mFamily
  (CounterSubject.ByEffect _, CounterCause.ByPayment _) -> False
  (CounterSubject.ByEffect _, CounterCause.ByRule _) -> False
  -- The three causes coincide here on purpose, and the rows are written out
  -- rather than collapsed through CounterCause.putter: a player clause asks WHO,
  -- and every cause names a player, but a fourth cause must be read against rule
  -- 614.16 above before it is answered here.
  (CounterSubject.ByPlayer rel, CounterCause.ByEffect pid) -> matchesPlayer gs candidate rel pid
  (CounterSubject.ByPlayer rel, CounterCause.ByPayment pid) -> matchesPlayer gs candidate rel pid
  (CounterSubject.ByPlayer rel, CounterCause.ByRule pid) -> matchesPlayer gs candidate rel pid
  -- Written out for the same reason, and answering True for a reason of its own:
  -- the clause narrows by nothing, not by "any player".
  (CounterSubject.ByAnything, CounterCause.ByEffect _) -> True
  (CounterSubject.ByAnything, CounterCause.ByPayment _) -> True
  (CounterSubject.ByAnything, CounterCause.ByRule _) -> True

-- CR 614.1: the ONE judgement of a ControllerRelation. The readers below each
-- extract the player their rule names -- the event's player, an object's
-- controller or an object's owner -- and ask nothing else, so a new constructor
-- is one arm here that `-Werror` names rather than several it does not (see
-- #2854, where the Opponents arm shipped as `/=` in one reader and CR 102.3 in
-- the other three). The Related arm is Parun.Types.PlayerRelation.holdsFor, the
-- same judge a filter, a trigger condition and a player effect go through.
--
-- CR 109.5's "you" is the CANDIDATE's (ReplacementCandidate.controller), for
-- every reader alike: a permanent's row derives it from its source's controller
-- live, while a FLOATING row baked one at installation because CR 608.2n has
-- already moved its source to another zone as a new object (CR 400.7). Reading
-- the source instead unscopes such a row the moment the source leaves the
-- battlefield, and hands it to its owner on the way; see #2662.
--
-- Nothing matches nothing, on either side, for every relation but AnyPlayer: an
-- effect with no controller states no relation it could satisfy and has no
-- opponents, and an unknown player is nobody's. CR 108.4a's owner fallback is
-- Projection.controllerOf's already, so `theirs` is Nothing only for an id
-- naming no object, which no proposed event carries.
--
-- CR 303.4b / 607.2d's source player is read off the SOURCE (SourceContext.sourcePlayersOf)
-- rather than supplied, because every reader has the source in hand and no
-- segment bakes one: a floating row's source has left the battlefield, so it
-- enchants and chose nobody and the arm admits nothing.
--
-- Unprinted: a row watching the source's chosen player here, which no card
-- prints; Parun.EffectLintSpec's "CR 607.2d no card watches the source's chosen
-- player in a replacement row but a damage recipient" keeps it out.
relationHolds :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ControllerRelation.ControllerRelation -> Maybe PlayerId.PlayerId -> Bool
relationHolds gs candidate rel theirs = case rel of
  ControllerRelation.Related relation -> PlayerRelation.holdsFor (Game.teams gs) relation (ReplacementCandidate.controller candidate) theirs
  ControllerRelation.NamedBySource which -> Foldable.any (\x -> Set.member x (SourceContext.sourcePlayersOf Projection.viewWithLastKnownAnywhere which (ReplacementCandidate.source candidate) gs)) theirs
  -- An InSlot the install never baked names nobody: a printed row has no
  -- resolution whose slots it could read.
  ControllerRelation.InSlot _ -> False
  ControllerRelation.Among players -> maybe False (\x -> Set.member x players) theirs
  -- Unprinted: a pattern watching someone's neighbor, which
  -- Parun.EffectLintSpec's engineOnlyOffends rejects.
  ControllerRelation.Neighbor _ _ -> False

-- CR 109.5 / 614.1: does this PLAYER satisfy a pattern's relation? The players a
-- pattern names outright rather than through an object -- the token's
-- controller (CR 111.2), the player putting counters (CR 122.6a) and the player
-- receiving them (CR 122.1), the drawer, the loser of life.
matchesPlayer :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ControllerRelation.ControllerRelation -> PlayerId.PlayerId -> Bool
matchesPlayer gs candidate rel pid = relationHolds gs candidate rel (Just pid)

-- CR 109.5 / 614.1: does `oid` satisfy this pattern's controller relation?
-- Controller-based, unlike matchesZoneOwner below. The scenario
-- data/scenarios/team/cr-102-4-a-your-team-replacement-reaches-a-teammate-s-permanent-and-not-an-opponent-s.json
-- proves the Related arm through this reader.
matchesController :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ControllerRelation.ControllerRelation -> ObjectId.ObjectId -> Bool
matchesController gs candidate rel oid = relationHolds gs candidate rel (Projection.controllerOf oid gs)

-- CR 614.1 / 615.1: is this DAMAGE coming from a source the pattern admits?
-- Matched through Parun.Engine.Filter, against the PROJECTED view of the damage's
-- own source (CR 113.7a) -- for a resolving spell, the spell on the stack, which
-- is also the object Resolve installs a floating row under.
--
-- Two readings ride one Filter. CR 609.7b's characteristic shield (Luminesce's
-- "black sources and red sources") is a predicate over that view, rechecked here
-- at the event exactly as the rule says rather than locked in when the shield was
-- created; CR 614.15's "own effect(s)" is `Filter.IsSource`, which compares the
-- candidate's identity to the Context's source and so keys Galvanic Blast's
-- metalcraft clause to the damage its own resolution deals. `And []` admits
-- everything and never forces the view, which is what keeps CR 615.10's "if a
-- source would deal damage" free of a projection.
--
-- The Context's source is a MAYBE because CR 615.12's carrier has one: a "damage
-- can't be prevented" effect stored by a resolution has no permanent behind it.
-- Nothing names no object, so IsSource -- the "THIS creature" of a printed clause
-- -- is vacuously False for it, and no printing writes that pair anyway.
--
-- CR 608.2h decides WHICH view: a source no longer in the zone it was expected to
-- be in is read from its last known information, which is CR 113.7a's own
-- sentence from the shield's side and CR 702.2e's from the keyword's. Ghitu
-- Fire-Eater is the case -- it sacrifices itself to pay for the ability that then
-- deals its damage -- and without the fallback Luminesce's colour disjuncts both
-- answer False on the blank view a dead id projects, so a red source's damage
-- goes unprevented. viewWithLastKnownAnywhere rather than viewWithLastKnown: the
-- id in hand IS the source, so there is no second object for the scoped reader to
-- protect from the substitution.
--
-- Nothing from that reader means the object is gone AND nothing was filed, which
-- falls back to the live blank view rather than to False -- today's behaviour,
-- kept because `And []` above must still admit everything when the view is
-- unavailable. No board separates the two: Parun.Engine.Event.Core files a record for
-- every object that leaves a zone, and Parun.Engine.Departure for every object of
-- a departing player.
--
-- Control rides the same view: CR 702.16k judges a departed source by the
-- controller it last had (CR 113.7a), not by CR 108.4a's owner fallback for the
-- card it left behind. Proved by Parun.DamageSpec's "a stolen Fire-Eater sacrificed at a
-- Nemesis naming its owner still deals its damage".
--
-- The context's recipient is the player dealt the damage, or the controller of
-- the permanent dealt it (CR 120.3), so HeldByRecipient relates the source to
-- them: Bitter Feud's "the other chosen player". The scenarios named for Bitter
-- Feud prove it.
matchesDamageSource :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> Filter.Context -> Filter.Type.Filter Keyword.Type.Keyword -> DamageEvent.DamageEvent -> Bool
matchesDamageSource viewOf gs context filter_ de =
  let struck = case Recipient.objectOf (DamageEvent.target de) of
        Just oid -> Filter.controller (viewOf oid)
        Nothing -> Recipient.playerOf (DamageEvent.target de)
   in Filter.matches context {Filter.recipient = struck} (damageSourceView viewOf gs de) filter_

-- CR 113.7a: the damage's source as it deals the damage -- as it last existed
-- if it has departed, zone included, so a dead permanent's record answers a
-- battlefield filter (CR 109.2) and a cycled creature card, in the graveyard
-- or exiled from it since, does not.
--
-- Its colours are the ones its damage is read with (Filter.damageColors):
-- Ghostly Flame's colourless red spell or black permanent, proved by the
-- data/scenarios/ghostly-flame-makes-a-*-past-protection-* pair. A departed
-- source's are read against the effects in play now
-- (Projection.departedDamageColors), never frozen as it left. A trigger or look-back reads DamageEvent.dealtByColors
-- instead, the object's own colours, as the card's ruling says a trigger on a
-- red spell's damage still triggers.
damageSourceView :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> DamageEvent.DamageEvent -> Filter.View
damageSourceView viewOf gs de =
  let oid = DamageEvent.source de
      view = Maybe.fromMaybe (viewOf oid) (Projection.viewWithLastKnownAnywhere gs oid)
      zoned = Count.lastZoned gs oid view
      colors = case Game.lastKnownOf oid gs of
        Just _ -> Projection.departedDamageColors gs oid zoned
        Nothing -> Maybe.fromMaybe (Filter.colors zoned) (Filter.damageColors zoned)
   in zoned {Filter.colors = colors}

-- CR 615.1 / 614.1a: does this damage event have the qualities the pattern
-- names? Six of them: a pattern naming no KIND admits combat and noncombat
-- alike (CR 510.2's dealing versus CR 608's), one narrowing the SOURCE admits
-- only the damage a source it describes is dealing (CR 120.1's "an object that
-- deals damage is the source of that damage" -- CR 609.7b's characteristic, or
-- CR 614.15's identity), one DESCRIBING the recipient admits only damage
-- addressed to an object matching it (Stormwild Capridor's "to this creature"),
-- one NAMING a recipient admits only the damage addressed to the permanent or
-- player the engine baked in (CR 615.7), one NAMING a source admits only the
-- damage the one object a player chose is dealing (CR 609.7a), and one
-- bounding the AMOUNT admits only an event whose amount meets it (amountAdmitted).
--
-- That chosen source is compared by ID and its properties are not re-read here:
-- CR 615.9 splits the question in two, and the property half is the Filter
-- conjunct above, so a shield against "a red source of your choice" whose source
-- has stopped being red matches this conjunct and fails that one.
--
-- ONE reading of what a DamagePattern means, shared by the two questions that
-- ask it: `applies` above, for CR 615.1's shields and CR 614.1a's replacements,
-- and `preventable` below, for CR 615.12's narrowed "can't be prevented"
-- (Excruciator). A second reading would let Excruciator's clause and Fog's
-- disagree about what "combat damage from this source" means.
--
-- The rewrite is NOT asked about here, though `applies` asks `unspent` right
-- after: a spent shield is a row that no longer exists as a prevention effect,
-- which is a fact about the ROW and not about which events the pattern admits.
matchesDamagePattern :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> Filter.Context -> DamagePattern.DamagePattern -> DamageEvent.DamageEvent -> Bool
matchesDamagePattern viewOf gs context pat de =
  maybe True (== DamageEvent.kind de) (DamagePattern.whichKind pat)
    && matchesDamageSource viewOf gs context (DamagePattern.whatSource pat) de
    && matchesPrintedRecipient viewOf gs context de pat
    && maybe True (Recipient.sameReferent (DamageEvent.target de)) (DamagePattern.whichRecipient pat)
    && maybe True (== DamageEvent.source de) (DamagePattern.whichSource pat)
    && Foldable.all (amountAdmitted gs context de) (DamagePattern.whatAmount pat)

-- CR 614.1a: does the event's amount compare thus with the threshold, read
-- against the context's source as the event would happen (Ojer Axonil,
-- Deepest Might)? A threshold that cannot be read admits nothing.
amountAdmitted :: GameState.GameState -> Filter.Context -> DamageEvent.DamageEvent -> ComparedTo.ComparedTo -> Bool
amountAdmitted gs context de (ComparedTo.MkComparedTo comparison threshold) =
  case Filter.source context >>= \src -> Quantity.evaluate (Projection.fullView gs) context gs src threshold of
    Nothing -> False
    Just t -> Filter.compares comparison (toInteger (DamageEvent.amount de)) t

-- CR 615.1: does the damage's recipient satisfy the pattern's PRINTED recipient
-- side, which is the DISJUNCTION of its object half and its player half?
--
-- Divine Deflection's "you and/or permanents you control" is one CR 615.7 shield
-- over both kinds of recipient, so the two halves are joined by `or` and not by
-- the `and` every other conjunct of matchesDamagePattern uses. Reading them as a
-- conjunction would admit nothing at all: CR 120.3's two kinds of recipient are
-- disjoint, so no damage event satisfies an object filter and a player relation
-- at once.
--
-- Neither half is a pattern that says nothing about the recipient: that pattern
-- carries Nothing on BOTH halves and admits every recipient, which is the
-- unrestricted reading DamagePattern documents and the empty disjunction would
-- get backwards.
matchesPrintedRecipient :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> Filter.Context -> DamageEvent.DamageEvent -> DamagePattern.DamagePattern -> Bool
matchesPrintedRecipient viewOf gs context de pat = case (DamagePattern.whatRecipient pat, DamagePattern.whoRecipient pat) of
  (Nothing, Nothing) -> True
  (what, who) ->
    maybe False (matchesDamageRecipient viewOf gs context de) what
      || maybe False (matchesRecipientPlayer gs context de) who

-- CR 120.3a / 109.5: is this damage addressed to a PLAYER the pattern's printed
-- clause names -- Divine Deflection's "dealt to you", Lightning, Army of One's
-- "that player"?
--
-- False for an OBJECT recipient, matchesDamageRecipient's answer with the kinds
-- swapped: the two halves each admit one of CR 120.3's two kinds and neither
-- guesses about the other.
--
-- "You" is the CONTEXT's perspective, which for a floating row is the controller
-- baked when the row was installed (candidateContext) rather than a controller
-- re-derived from a source the resolution has already left behind. A context with
-- no perspective is judged as relationHolds judges a candidate with no "you"; an
-- unbaked InSlot names nobody, and a NamedBySource is read off the context's
-- source, both relationHolds' answers.
matchesRecipientPlayer :: GameState.GameState -> Filter.Context -> DamageEvent.DamageEvent -> ControllerRelation.ControllerRelation -> Bool
matchesRecipientPlayer gs context de rel = case Recipient.playerOf (DamageEvent.target de) of
  Nothing -> False
  Just pid -> case rel of
    ControllerRelation.Related relation -> PlayerRelation.holdsFor (Filter.teams context) relation (Filter.perspective context) (Just pid)
    ControllerRelation.NamedBySource which -> Foldable.any (\oid -> Set.member pid (SourceContext.sourcePlayersOf Projection.viewWithLastKnownAnywhere which oid gs)) (Filter.source context)
    ControllerRelation.InSlot _ -> False
    ControllerRelation.Among players -> Set.member pid players
    ControllerRelation.Neighbor _ _ -> False

-- CR 615.1: does the damage's RECIPIENT have the qualities the pattern's PRINTED
-- clause names -- Stormwild Capridor's "if noncombat damage would be dealt to
-- this creature"?
--
-- Read in the candidate's own Context, matchesDamageSource's but for Evaluated:
-- the two filters of one pattern must agree on what IsSource and CR 109.5's
-- "you" mean, and for a permanent's static ability both are answered off the
-- permanent.
--
-- False for a PLAYER recipient (CR 120.3a), which is the only answer a Filter can
-- give about something that is not an object. Nothing is lost by it: a pattern
-- saying nothing about the recipient carries Nothing rather than a trivial
-- filter, so this is reached only where a card really did describe an object, and
-- a pattern whose sentence ALSO names a player says so in `whoRecipient`, which
-- matchesPrintedRecipient asks beside this one.
--
-- The damage's SOURCE is the Evaluated object here (CR 120.1), so the
-- recipient can be related to it: Well-Laid Plans' "by another creature if
-- they share a color" is Not IsEvaluated and Shares Color Evaluated. The
-- scenarios named for Well-Laid Plans prove it.
--
-- IsTarget asks whether the spell or ability whose effect deals the damage
-- targets the recipient (DamageEvent.causeTargets), Silhouette's "a spell or
-- ability that targets that creature would cause"; the scenarios named for
-- Silhouette prove it.
matchesDamageRecipient :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> Filter.Context -> DamageEvent.DamageEvent -> Filter.Type.Filter Keyword.Type.Keyword -> Bool
matchesDamageRecipient viewOf gs context de filter_ = case Recipient.objectOf (DamageEvent.target de) of
  Nothing -> False
  Just oid ->
    let against = Filter.dealtTargetsContext (DamageEvent.causeTargets de) context {Filter.evaluated = Just (DamageEvent.source de), Filter.evaluatedView = Just (damageSourceView viewOf gs de)}
     in Filter.matches against (viewOf oid) filter_

-- CR 614.1: does this ZONE CHANGE's object satisfy the pattern's relation?
--
-- The subject is the object's OWNER, not its controller, and that is a rules
-- fact rather than a convenience: CR 400.3 and CR 404.1 make the destination
-- zone the owner's, so Leyline of the Void's "an opponent's graveyard" asks who
-- OWNS the card. A creature stolen with Act of Treason still dies to its owner's
-- graveyard, which a controller-based test would get backwards.
--
-- Split out of matchesController, which stays controller-based for CR 109.5's
-- "you" on a counter or token pattern. Leyline of the Void and Anafenza, the
-- Foremost both name Opponents, and Parun.EventSpec's Anafenza group is what makes
-- the relation observable: her controller's own dying creature reaches her own
-- graveyard where an opponent's is exiled. What is NOT exercised is the owner /
-- controller difference itself -- no test steals a creature and then kills it --
-- so the argument for reading the owner stays the rules one above.
--
-- CR 109.5's "you" comes from the CANDIDATE and not from a fresh
-- Projection.controllerOf on the source, because the two segments answer it
-- differently and only the candidate knows which it is: a permanent's row is
-- derived live off the board, while a FLOATING row baked its controller at
-- installation precisely because its source is a spell CR 608.2n has already
-- moved to another zone as a new object. Deriving it here instead silently
-- unscoped every floating "your graveyard" redirect the moment its own source
-- left the stack -- Yawgmoth's Will's second sentence, whose proof is
-- Parun.PlayerEffectSpec's YawgmothsWill group.
--
-- CR 102.3's opponents and not "not mine": a teammate's card reaches their own
-- graveyard, and the scenario
-- data/scenarios/team/cr-102-3-a-teammate-s-card-is-not-put-into-an-opponent-s-graveyard.json
-- is the test that proves it through this reader.
-- CR 303.4b's enchanted player is Wheel of Sun and Moon's, and
-- Parun.ZoneChangeSpec's "Wheel of Sun and Moon reroutes only the enchanted
-- player's cards" is the proof.
matchesZoneOwner :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ControllerRelation.ControllerRelation -> ObjectId.ObjectId -> Bool
matchesZoneOwner gs candidate rel oid = relationHolds gs candidate rel (fmap Object.owner (Game.lookupObject oid gs))

-- Which permanents a pattern admits, matched through Parun.Engine.Filter over the
-- PROJECTED view: creature-ness (CR 205.2b / 300.2 / 613.1d, so an Opalescence'd
-- enchantment counts) and subtype membership (CR 205.3, so Blood Moon is seen).
--
-- The SOURCE is a parameter of its own, apart from `you` below, because the two
-- atoms they decide are not the same question: CR 109.5's "you" is a player
-- and IsSource names an object. Nothing where no object frames the match, which
-- leaves IsSource vacuously False.
--
-- sacrificeCandidates below is the one caller that narrows a whole battlefield
-- with it, and Parun.Engine.Cost, Parun.Engine.Event.Core and Parun.Engine.Resolve's
-- edict all reach it through that -- so there is no duplicate matcher to keep in
-- step (#111).
--
-- `slots` is what the surrounding announcement or resolution bound, for a
-- criterion that names one of them -- "a creature other than the target",
-- Filter.IsBound. A counter pattern is read off a static ability with nothing
-- announced, so its two callers hand over none.
--
-- `you` is CR 109.5's "you" the criterion is read from -- "Sacrifice X
-- Treasures you control" names the payer -- and Nothing for a counter pattern,
-- which names whose permanent through its own field.
--
-- The source's frame rides along (Projection.framedBy), CR 607.2d's
-- link from "choose a creature type" to a cost printed beside it: Doom Cannon's
-- "Sacrifice a creature of the chosen type" (Parun.CostSpec's Doom Cannon group).
matchesPermanent :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> Bool
matchesPermanent viewOf gs you slots source filter_ oid =
  Filter.matches (permanentContext gs you slots source) (viewOf oid) filter_

-- matchesPermanent's Context, which sacrificeCandidates also frames its pool by.
permanentContext :: GameState.GameState -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe ObjectId.ObjectId -> Filter.Context
permanentContext gs you slots source =
  let base = Projection.contextWithSlots gs you source slots
   in maybe base (\asking -> Projection.framedBy asking gs base) source

-- CR 701.21a: the permanents this player may sacrifice for a Filter, ascending --
-- the order Prompt.ChooseSacrifices and Prompt.ChooseAnyNumber offer
-- them in, which is what makes both the elision test and the transcript fallback
-- deterministic.
--
-- Here rather than in Parun.Engine.Cost, which was where it lived while paying a
-- cost was the only way to sacrifice anything: CR 614.1c's as-enters sacrifice
-- (EntryRewrite.ActOnPermanents) asks the same question from Parun.Engine.Event.Core,
-- which is BELOW Cost. One home keeps CR 701.21a's "a permanent they control"
-- answered once.
--
-- The Maybe ObjectId is what the criterion's `Not IsSource` means by "another"
-- -- the permanent whose cost is being paid, whose as-enters ability is
-- asking, or whose resolving edict names it (Lord of the Pit). Gift of Doom is why it is here: its morph cost is "sacrifice ANOTHER
-- creature", and CR 708.2a makes the face-down permanent paying that cost a
-- creature itself, so without the frame it could pay by sacrificing itself.
-- That is the same failure Parun.Engine.Cost.tapCandidates records for CR
-- 702.122a, where a Vehicle that had become a creature could crew itself.
--
-- CR 101.2 subtracts the permanents an effect in force says CAN'T be sacrificed
-- (Garland, Royal Kidnapper), which is what makes such a permanent unofferable
-- rather than merely unsacrificeable: this one function is what
-- Parun.Engine.Cost's CR 118.3 payability count, its Prompt.ChooseSacrifices
-- offer, Parun.Engine.Resolve's edict and Parun.Engine.Event's as-enters offer all
-- read. The other half of the gate is in Event.sacrificeIn, for the instructions
-- that name a victim without consulting a candidate list.
--
-- `slots` is matchesPermanent's: Parun.Engine.Cost hands over CR 601.2c's targets
-- (Cost.announcedSlots) and Parun.Engine.Resolve's edict its Context's, while the
-- as-enters offer has nothing to hand, no announcement being in flight there.
--
-- `you` is matchesPermanent's: the payer of a cost or the controller of the
-- entering permanent, who is also `pid` there, but the edict's CONTROLLER rather
-- than its victim. data/scenarios/grim-hireling-sacrifices-x-treasures.json
-- proves the cost reading.
sacrificeCandidates :: Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
sacrificeCandidates you slots pid source filter_ gs = sacrificeCandidatesGiven (Snapshot.onDemand gs) you slots pid source filter_ gs

-- CR 614.12a: the permanents an as-enters sacrifice may take, sacrificeCandidates
-- read on Projection.boardAsEntering's board, since the choice is made before
-- the permanent enters: no entering permanent is there (CR 614.13a), and none's
-- static ability has made a bystander what the criterion asks. The scenario
-- cr-614-12a-ambush-commander-on-jund-devours-none-of-the-forests-it-will-animate
-- proves it. The criterion's own context is the live state's, which describes
-- the entering permanent.
sacrificeCandidatesOnEntry :: PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
sacrificeCandidatesOnEntry pid entering filter_ gs =
  let board = Projection.boardAsEntering gs
   in filter (\oid -> Set.member oid (GameState.battlefield board)) (sacrificeCandidatesGiven (Snapshot.onDemand board) (Just pid) Map.empty pid (Just entering) filter_ gs)

-- The same pool read off a snapshot of `gs` the caller already took, which is
-- what a gate asking it once per ability wants.
sacrificeCandidatesGiven :: Snapshot.Snapshot -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
sacrificeCandidatesGiven board you slots pid source filter_ gs =
  filter (\oid -> not (Set.member oid (Snapshot.unsacrificeable board))) (sacrificePoolGiven board you slots pid source filter_ gs)

-- sacrificeCandidates before CR 101.2's subtraction: every permanent `pid`
-- controls matching the filter, ascending, a creature that can't be sacrificed
-- still among the creatures that player controls. What a pick nobody makes
-- draws from: Tyrant of Discord's 2012-05-01 ruling has a player who can't
-- sacrifice still choose a permanent at random, and nothing sacrificed.
sacrificePool :: Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
sacrificePool you slots pid source filter_ gs = sacrificePoolGiven (Snapshot.onDemand gs) you slots pid source filter_ gs

-- CR 608.2d: the OfEachOtherCandidate operand compares against the permanents
-- the edict would offer were it absent (Filter.amongCandidates).
sacrificePoolGiven :: Snapshot.Snapshot -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
sacrificePoolGiven board you slots pid source filter_ gs =
  List.sort (Filter.amongCandidates (permanentContext gs you slots source) (Snapshot.views board) filter_ (Projection.controlsGiven (Snapshot.grants board) pid gs))

-- CR 614.1c: the cards in the graveyards of the players `scope` names, read
-- from this player's perspective (CR 109.5), that an as-enters exile may take,
-- ascending -- the order the prompts offer them in, which is what lets a test
-- pin its answer by index (Parun.PowerToughnessSpec's Living Lore) and what
-- makes the transcript fallback deterministic.
--
-- sacrificeCandidates' shape one zone over, and the two differences are the
-- rules': CR 701.21a's restrictions are about sacrificing and reach no card in a
-- graveyard, and the filter is matched against the CARD's projection there (CR
-- 400.7) rather than against a permanent's.
--
-- MINUS Scratch.enteringPending, which is CR 614.13a's "or any other object
-- entering the battlefield at the same time" -- its own example is Sutured
-- Ghoul and Runeclaw Bear entering together out of one graveyard. A batch bound
-- for the battlefield is moved one member at a time (Parun.Engine.Resolve.Effect's
-- MoveToZone folds moveOne, each member's runEntry finishing before the next
-- departs), so the members still to come are sitting in the graveyard this reads.
-- The `batch` set the entry loop carries does not name them: it holds the
-- siblings that have already ARRIVED, whose CR 400.7 incarnations are on the
-- battlefield and so are no candidate here. Parun.PowerToughnessSpec's Sutured
-- Ghoul pair proves it.
--
-- MINUS too a card minted since the batch began (Scratch.enteringSince), the
-- rule's object "leaving any zone at the same time": an earlier member's
-- entry put it there (Thunder-Thrash Elder's devour). The cr-614-13a
-- Victimize scenario in data/scenarios/entry-replacement proves it.
graveyardCandidates :: PlayerId.PlayerId -> PlayerScope.PlayerScope -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
graveyardCandidates pid scope filter_ gs =
  zoneCandidatesOnEntry Zone.Graveyard pid (Maybe.fromMaybe [] (PlayerEffect.playersInScope Nothing (Just pid) (Just pid) gs scope)) filter_ gs

-- An amount an as-enters exile states, for `oid`, with CR 107.3m's announced X
-- in it.
entryExileAmount :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ObjectId.ObjectId -> Quantity.Type.Quantity -> Natural.Type.Natural
entryExileAmount gs candidate oid quantity =
  maybe 0 Integer.toNaturalSaturating (Quantity.evaluate (enteringViewOf gs) (candidateContext gs candidate) (Projection.boardAsEntering gs) oid (Quantity.substituteAnnouncedX (Game.announcedXOf oid gs) quantity))

-- Whether an as-enters exile of an exact count, by this player, finds too few
-- cards. Its two readers say what then: nothing enters (Frankenstein's
-- Monster), or its "may" is not offered (The Mimeoplasm).
tooFewToExile :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ObjectId.ObjectId -> PlayerId.PlayerId -> ExileFromGraveyard.ExileFromGraveyard -> Bool
tooFewToExile gs candidate oid pid exile = case ExileFromGraveyard.count exile of
  HowMany.Exactly q -> Natural.length (graveyardCandidates pid (ExileFromGraveyard.players exile) (ExileFromGraveyard.filter exile) gs) < entryExileAmount gs candidate oid q
  HowMany.UpTo _ -> False

-- CR 406.4 / 614.1c: graveyardCandidates' read of the exiled cards owned within
-- this player's range of influence (CR 801.5a, 108.4a), the cards an
-- EntryPrice.PutExiledIntoGraveyard may put into a graveyard. The
-- cr-614-13a two-Despoilers scenario proves a card re-exiled in the batch is
-- refused.
exiledOnEntry :: PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
exiledOnEntry pid filter_ gs = zoneCandidatesOnEntry Zone.Exile pid (filter (\owner -> Game.inRangeOf pid owner gs) (Game.apnapOrder gs)) filter_ gs

-- The cards `owners` own in `zone` that `filter_` matches from this player's
-- perspective, less CR 614.13a's objects leaving at the same time: the read
-- graveyardCandidates' header describes, ascending.
zoneCandidatesOnEntry :: Zone.Zone -> PlayerId.PlayerId -> [PlayerId.PlayerId] -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
zoneCandidatesOnEntry zone pid owners filter_ gs =
  let context = Filter.contextIn gs (Just pid) Nothing
      viewOf = Projection.viewsOf gs
      scratch = GameState.scratch gs
      movedWithBatch oid = maybe False (<= oid) (Scratch.enteringSince scratch)
      offered oid = not (Map.member oid (Scratch.enteringPending scratch)) && not (movedWithBatch oid) && Filter.matches context (viewOf oid) filter_
   in List.sort (Foldable.concatMap (\owner -> filter offered (Game.cardsIn zone owner gs)) owners)

-- CR 614.1a / 614.1c-d: does the event's subject satisfy this replacement's
-- Filter? Both the ENTERING object of an entry replacement and the MOVING object
-- of a zone-change redirect, which is one question asked of one candidate --
-- CR 614.1a puts no restriction on what a replacement may look at, so the two
-- classes narrow by the same predicate language.
--
-- The same evaluator matchesPermanent uses, over the same projected view, but
-- with a FRAMED Context rather than an empty one, because every filter in the
-- pool that reaches here reads it: CR 614.1c's `IsSource` asks whether the
-- candidate IS the effect's source (Clone, Primal Plasma, CR 306.5b's loyalty,
-- and CR 702.34a's "exile THIS card" on the zone-change side), and CR 614.1d's
-- `HeldBy Controller Opponent` asks who the candidate's controller is relative to CR
-- 109.5's "you" (Gather Specimens as a floating row, Kismet as printed static
-- text). The perspective is the CANDIDATE's controller, which for a floating row
-- is the baked one -- deriving it from the
-- source here would answer Nothing for every row whose spell has resolved, and a
-- Nothing perspective makes HeldBy Controller vacuously False.
--
-- CR 614.12 is why the view is the LIVE projection of the materialized object
-- rather than of the card it came from: a previous iteration's rewrite has to be
-- visible to this one, including CR 616.1b's own change to who would control it.
--
-- CR 608.2h never fires on the zone-change side, and that is why the plain
-- projection is right for a creature that "would die": Parun.Engine.Event.Core runs
-- this loop BEFORE the move, so the dying creature is still on the battlefield in
-- `gs` and is read as it last existed there rather than as the card it becomes in
-- the graveyard (CR 400.7). For a CR 608.2f batch `gs` is the pre-batch board
-- Replacement.applicable passed down, which is that same reading.
--
-- CR 607.5a: a row whose filter reads a choice never made for its source
-- applies to nothing, a negated one (Ashling's Prerogative) included
-- (docs/decisions/a-replacement-about-objects-not-of-an-undefined-quality-applies-to-none.md).
matchesFiltered :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> Bool
matchesFiltered viewOf gs candidate filter_ oid =
  let context = candidateContext gs candidate
   in Filter.matches context (viewOf oid) filter_ && not (Filter.readsUndefinedChoice context filter_)

-- The Context a candidate's own Filters are read in: CR 109.5's "you" is the
-- ROW's controller -- the baked one for a floating row, since deriving it from
-- the source would answer Nothing once the spell that made it has resolved --
-- and the source is what CR 614.1c's and CR 614.15's `IsSource` compares against.
--
-- Shared by matchesFiltered above and by the damage arm of `applies`, so a
-- shield naming its source by characteristic (Luminesce) and an entry
-- replacement naming its own permanent (Clone) read one context.
--
-- The row's own captured slot bindings ride along, which is what lets a floating
-- pattern's Filter.IsBound name the object the INSTALLING resolution bound
-- (Dire Fleet Daredevil's "that spell"); empty for a permanent's static ability,
-- where the atom is vacuously False.
--
-- CR 303.4b's host rides along too, read LIVE off the board rather than carried:
-- the source of a permanent's static replacement is on the battlefield to be
-- asked what it is attached to, which is what lets Pariah's printed redirect
-- destination say "enchanted creature" (Filter.IsHostOfSource). Nothing for a
-- floating row whose source has left, the atom's ordinary vacuous answer.
--
-- CR 201.4's chosen names and CR 123.6's carrier stickers ride along on the same
-- footing. A permanent's static row reads the names, with the colour and subtype
-- beside them, LIVE through Parun.Engine.SourceContext, which falls back to CR
-- 608.2h's last known information for a source already in a graveyard; a
-- floating row and a stored effect's shield read the choices they baked as they
-- were installed instead (ReplacementCandidate.choices, CR 608.2h), so a later
-- choice by the same source cannot rewrite them; `lives` asks a floating row's
-- condition with the same baked choices. The stickers are read live on
-- every row: rule 702.16e's carrier is a permanent on the battlefield whenever its own static
-- ability mints a row.
--
-- CR 614.12: inside an entry loop a holder's board atoms read the board as
-- entering, so Land Equilibrium's "controls at least as many lands" does not
-- count the land being put there. The scenario
-- cr-614-1a-an-opponent-with-fewer-lands-before-the-new-one-keeps-every-land
-- proves it.
candidateContext :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Filter.Context
candidateContext gs candidate =
  let source = ReplacementCandidate.source candidate
      choices = Maybe.fromMaybe (SourceContext.choicesOf (Game.acquisitionOf source gs) source gs) (ReplacementCandidate.choices candidate)
      scratch = GameState.scratch gs
      entering = not (Map.null (Scratch.enteringSubjects scratch) && Set.null (Scratch.enteringBeside scratch))
      base =
        Projection.framedBySlots
          gs
          (ReplacementCandidate.slots candidate)
          (Projection.framedWith choices source gs (Projection.sourceContext gs (ReplacementCandidate.controller candidate) source))
            { Filter.carrierStickers = Game.stickersOn source gs
            }
   in if entering
        then base {Filter.holderMatches = \matchContext pid f -> Count.playerMatches (Projection.viewAsEntering Projection.fullView gs) matchContext (Projection.boardAsEntering gs) f pid}
        else base

-- CR 614.12 / 608.2h: the number an entry row's amount comes to for `oid`, over
-- Projection.boardAsEntering. An amount that is its own source's (Master
-- Biomancer's power) reads what the source last was where an entry of the same
-- event took it (Game.withEntryDeparted), any other the board as it is. Proved
-- by the scenario
-- cr-614-4-thunder-thrash-elder-devouring-master-biomancer-still-enters-with-its-counters.
entryAmount :: Count.ViewOf -> GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ObjectId.ObjectId -> Quantity.Type.Quantity -> Maybe Integer
entryAmount viewOf gs candidate oid quantity =
  let source = ReplacementCandidate.source candidate
      board = Projection.boardAsEntering gs
      lasting = case Snapshots.boardAsEntryBegan (GameState.snapshots gs) of
        Just began | measuresSource quantity && Maybe.isNothing (Game.lookupObject source gs) && Set.member source (GameState.battlefield began) -> Game.putBack (Set.singleton source) began board
        _ -> board
   in Quantity.evaluate viewOf (candidateContext gs candidate) lasting oid quantity

-- Whether an entry row's amount is its own source's measure.
measuresSource :: Quantity.Type.Quantity -> Bool
measuresSource quantity = case quantity of
  Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield _)) criterion _) -> Filter.confinedToSource criterion
  _ -> False

-- `entryAmount`'s reader of a permanent's view, for an entry under way in `gs`.
enteringViewOf :: GameState.GameState -> Count.ViewOf
enteringViewOf = Projection.viewAsEntering Projection.viewWithLastKnownAnywhere

-- An aggregation over the permanents on the battlefield `among` matches.
countAmong :: Filter.Type.Filter Keyword.Type.Keyword -> Aggregation.Aggregation Quantity.Type.Quantity -> Quantity.Type.Quantity
countAmong among = Quantity.Type.Count . Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) among

-- CR 122.1 / 614.12: the kinds of counter on the permanents `among` matches, as
-- an entry row reads them: each kind any object bears that `entryAmount` counts
-- there, so a source the same event took answers as it last was (CR 608.2h).
kindsAmong :: Count.ViewOf -> GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Filter.Type.Filter Keyword.Type.Keyword -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword)
kindsAmong viewOf gs candidate among =
  let borne = foldMap (Map.keysSet . Object.counters) . GameState.objects
      counted kind = entryAmount viewOf gs candidate (ReplacementCandidate.source candidate) (countAmong among (Aggregation.Total (Quantity.Type.ObjectCounters kind)))
   in Set.filter (Foldable.any (> 0) . counted) (borne gs <> foldMap borne (Snapshots.boardAsEntryBegan (GameState.snapshots gs)))

-- CR 614.16: whether a token row's "an effect would create" reaches `lot`: a
-- lot made as CR 118.12's cost is no effect's (Library of Leng's ruling, "costs
-- aren't effects"), while one another replacement appended is. The
-- turntimber-ranger-* scenarios prove both.
reachesLot :: TokenPattern.TokenPattern -> TokenLot.TokenLot -> Bool
reachesLot pat lot = not (TokenPattern.effectsOnly pat) || TokenLot.byEffect lot

-- A lot's token is judged off the characteristics the creating effect gives it
-- (CR 111.3) -- its given text, or for CR 707.1's copy token the copiable values
-- it takes (CR 707.2). The controller is the one the event would create it
-- under, which is what lets a lot say "under your control" on the Filter axis too.
--
-- NOT as it would exist on the battlefield: CR 614.12 reads that for the
-- replacements of CR 614.1c-d, which modify how a permanent enters, and a token
-- replacement modifies its creation instead (Divine Visitation's March of the
-- Machines ruling, Draconic Visitor's Mycosynth Lattice one). So the token's own
-- static abilities, functioning only on the battlefield (CR 113.6, 604.2), grant
-- it nothing yet: every "as long as" clause of its activated abilities is
-- withheld, whatever the board or the creation's status would make of it.
-- data/scenarios/replacement's Synthetic Minting Ledger pair proves the copy
-- arm; the given-text arm is a regression fence, no token in data/cards/ being
-- given such a clause.
matchesTokenLot :: GameState.GameState -> Filter.Context -> Filter.Type.Filter Keyword.Type.Keyword -> PlayerId.PlayerId -> TokenLot.TokenLot -> Bool
matchesTokenLot gs context filter_ pid lot =
  let deploys = Count.deployIn gs Zone.Battlefield
      clausesOf = Set.fromList . Maybe.mapMaybe ActivatedAbility.condition
      view = case fmap TokenCopy.values (TokenLot.copy lot) of
        -- No OWNER, matching the viewOfCard branch below, which has no object to
        -- read CR 108.3 off either: a lot that named one would answer two ways
        -- for the same token depending on whether it was a copy.
        Just snapshot ->
          Count.viewOfSnapshot deploys (Just pid) Nothing True Map.empty Zone.Battlefield Zone.Battlefield (clausesOf (Count.abilitiesOf (Deploy.grants deploys snapshot) snapshot)) snapshot
        -- CR 111.1: what the lot describes is a TOKEN whichever way its
        -- characteristics were given, so `token` is True here as it is in the
        -- copy branch above. Projection.viewOfCard answers False, describing a
        -- printed face rather than the object this lot would mint.
        Nothing ->
          let face = NonEmpty.head (Card.Type.faces (TokenLot.card lot))
           in (Projection.viewOfCardLapsed (clausesOf (Projection.printedAbilitiesOf face)) face) {Filter.controller = Just pid, Filter.token = True, Filter.isCard = False}
   in Filter.matches context view filter_

-- The counters `oid` is so far entering with, by putter, empty outside an entry
-- (see Scratch.enteringCounters).
enteringCountersOf :: GameState.GameState -> ObjectId.ObjectId -> Map.Map (Maybe PlayerId.PlayerId) (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)
enteringCountersOf gs oid = Map.findWithDefault Map.empty oid (Scratch.enteringCounters (GameState.scratch gs))

-- CR 122.6a: the player putting one share of them -- the one the effect named,
-- else the object's controller.
enteringPutter :: GameState.GameState -> ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId
enteringPutter gs oid named = Foldable.asum [named, Projection.controllerOf oid gs]

-- Those of them a row's pattern admits: the shares whose putter its subject
-- admits, each cut to the kind it names (matchingCounters). No empty share is
-- kept.
--
-- Nor a kind the permanent can't have put on it (CR 122.6, 101.2): that placement
-- can't happen, so no row may modify it (CR 614.17c). Judged on the subject as
-- it would exist on the battlefield (CR 614.17d), which is how runEntry has
-- materialized it.
matchingEnteringCounters :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> CounterPattern.CounterPattern -> ObjectId.ObjectId -> Map.Map (Maybe PlayerId.PlayerId) (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)
matchingEnteringCounters gs candidate pat oid =
  let admitted named pending
        | maybe False (matchesPutter gs candidate (CounterPattern.subject pat) . CounterCause.ByEffect) (enteringPutter gs oid named) =
            Map.filterWithKey (\k _ -> not (CounterRestriction.prohibited CounterAct.Put oid k gs)) (matchingCounters pat pending)
        | otherwise = Map.empty
   in Map.filter (not . Map.null) (Map.mapWithKey admitted (enteringCountersOf gs oid))

-- The kinds of one placement a row's pattern reaches, and so the ones it scales.
-- Our own encoding convention, not a rule: `whichKind = Nothing` means any kind,
-- never no kind. A kind at zero is no longer one the event would put (CR 616.1f).
matchingCounters :: CounterPattern.CounterPattern -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural
matchingCounters pat = Map.filterWithKey (\k n -> n > 0 && maybe True (== k) (CounterPattern.whichKind pat))

-- matchingCounters for a player recipient. A pattern naming a kind reaches none
-- of these: `whichKind` is the object kinds, and a player can hold no counter of
-- one (see Parun.Types.CounterPattern), so Hardened Scales stays off a poison
-- counter without saying so. `whichPlayerKind` is the player domain's kind
-- (Melira, the Living Cure's "poison counters").
matchingPlayerCounters :: CounterPattern.CounterPattern -> Map.Map PlayerCounterKind.PlayerCounterKind Natural.Type.Natural -> Map.Map PlayerCounterKind.PlayerCounterKind Natural.Type.Natural
matchingPlayerCounters pat kinds
  | Maybe.isJust (CounterPattern.whichKind pat) = Map.empty
  | otherwise = Map.filterWithKey (\k n -> n > 0 && maybe True (== k) (CounterPattern.whichPlayerKind pat)) kinds

-- The shares of one placement, by cause, a row's pattern reaches: those whose
-- putter its subject admits, each cut to the kinds `admitted` keeps. No empty
-- share is kept.
matchingShares :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> CounterPattern.CounterPattern -> (Map.Map kind Natural.Type.Natural -> Map.Map kind Natural.Type.Natural) -> Map.Map CounterCause.CounterCause (Map.Map kind Natural.Type.Natural) -> Map.Map CounterCause.CounterCause (Map.Map kind Natural.Type.Natural)
matchingShares gs candidate pat admitted =
  Map.filter (not . Map.null) . Map.mapWithKey (\cause kinds -> if matchesPutter gs candidate (CounterPattern.subject pat) cause then admitted kinds else Map.empty)

-- CR 614.5: a counter row applied once to the shares of one placement it
-- reaches. A clause naming a player ("if an opponent would put", Vorinclex,
-- Monstrous Raider) speaks of that player's counters, so it scales each share
-- alone. Any other scales the total, and `reshare` says whose counters a change
-- the text gives nobody is; a multiple of the total is that multiple of each
-- share. Proved by the team scenarios cr-510-2-vizier-of-remedies-*,
-- cr-510-2-winding-constrictor-* and cr-510-2-vorinclex-*.
scaleShares :: (Ord share, Ord kind) => GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> CounterR.CounterR -> (share -> Maybe PlayerId.PlayerId) -> Map.Map share (Map.Map kind Natural.Type.Natural) -> Map.Map share (Map.Map kind Natural.Type.Natural)
scaleShares gs candidate counterR putterOf shares =
  let scaling = CounterR.scaling counterR
      each = fmap (fmap (scale gs candidate scaling)) shares
      together = reshare gs putterOf (\_ total -> scale gs candidate scaling total) shares
      ofTotal = case scaling of
        Scaling.Multiply _ -> each
        Scaling.AddMore _ -> together
        Scaling.Subtract _ -> together
        Scaling.Halve -> together
        Scaling.Exactly _ -> together
   in case CounterPattern.subject (CounterR.matching counterR) of
        CounterSubject.ByPlayer _ -> each
        CounterSubject.ByEffect _ -> ofTotal
        CounterSubject.ByAnything -> ofTotal

-- CR 614.16: a placement's shares once a counter row has applied to `matched`,
-- those it reaches (matchingShares). What the row changed, its own effect now
-- puts, the putter unchanged, so an "if an effect would put" row not applicable
-- to a cost's or a rule's counters is to these (CR 616.2). Proved by the
-- scenarios planeswalker/cr-614-16-doubling-season-doubles-a-loyalty-cost-pir-increased
-- and doubling-season-doubles-a-sagas-turn-based-lore-counter-once-pir-has-increased-it.
replaceShares :: (Ord kind) => GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> CounterR.CounterR -> Map.Map CounterCause.CounterCause (Map.Map kind Natural.Type.Natural) -> Map.Map CounterCause.CounterCause (Map.Map kind Natural.Type.Natural) -> Map.Map CounterCause.CounterCause (Map.Map kind Natural.Type.Natural)
replaceShares gs candidate counterR matched shares =
  let scaled = scaleShares gs candidate counterR (Just . CounterCause.putter) matched
      byTheRow = Map.mapKeysWith (Map.unionWith (+)) (CounterCause.ByEffect . CounterCause.putter) scaled
      untouched = Map.filter (not . Map.null) (Map.unionWith Map.difference shares matched)
   in Map.unionWith (Map.unionWith (+)) untouched byTheRow

-- Change the total of each kind over a placement's shares. No rule says whose
-- counters are added or taken: in APNAP order (CR 101.4) each putter keeps what
-- the new total has room for, and the first puts whatever it adds.
-- docs/decisions/whose-counters-a-replacement-of-two-putters-total-changes.md.
reshare :: (Ord share, Ord kind) => GameState.GameState -> (share -> Maybe PlayerId.PlayerId) -> (kind -> Natural.Type.Natural -> Natural.Type.Natural) -> Map.Map share (Map.Map kind Natural.Type.Natural) -> Map.Map share (Map.Map kind Natural.Type.Natural)
reshare gs putterOf change shares =
  let order = Game.apnapOrder gs
      ranked = List.sortOn (maybe (Foldable.length order) (seatOf order) . putterOf) (Map.keys shares)
      totals = Map.unionsWith (+) (Map.elems shares)
      keep (left, kept) share =
        let mine = Map.intersectionWith min (Map.findWithDefault Map.empty share shares) left
         in (Map.unionWith Natural.minusSaturating left mine, Map.insert share mine kept)
      (added, held) = Foldable.foldl' keep (Map.mapWithKey change totals, Map.empty) ranked
      -- What no share had room for goes to the first putting that kind.
      give (left, given) share =
        let mine = Map.findWithDefault Map.empty share given
         in (Map.difference left mine, Map.insert share (Map.unionWith (+) mine (Map.intersection left mine)) given)
   in snd (Foldable.foldl' give (added, held) ranked)

-- CR 614.1a: apply a scaling to a number. "Plus one" and "twice that many" are
-- the same operation with different data, and so is Furnace of Rath's doubling
-- -- which is why CounterR, TokenR (CR 614.16's two shapes) and DamageR all
-- rewrite through this one function.
--
-- AddMore's quantity is read against the row's own context as the event would
-- happen, and CR 107.1b floors the total at zero: Hawkeye, Young Avenger at
-- negative power adds that negative number. Proved by the scenario
-- hawkeye-adds-his-power-to-a-shock-at-an-opponent.
scale :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Scaling.Scaling -> Natural.Type.Natural -> Natural.Type.Natural
scale gs candidate s n = case s of
  Scaling.Multiply m -> n * m
  Scaling.AddMore quantity -> Integer.toNaturalSaturating (toInteger n + rowQuantity gs candidate quantity)
  -- CR 122.1: saturating, for the reason Parun.Types.Scaling gives -- and one of
  -- the two scalings that can answer zero.
  Scaling.Subtract m -> Natural.minusSaturating n m
  -- CR 107.1a: "half that many . . . rounded down", which `div` on Natural
  -- already is. One is what makes this answer zero, as Subtract above does.
  Scaling.Halve -> div n 2
  -- CR 614.1a's "instead" with a number, floored as AddMore's total is.
  Scaling.Exactly quantity -> Integer.toNaturalSaturating (rowQuantity gs candidate quantity)

-- CR 614.1a: a rewrite's Quantity, read against the row's own context and
-- source as the event would happen; an undeterminable one is 0 (CR 107.2).
rowQuantity :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Quantity.Type.Quantity -> Integer
rowQuantity gs candidate = Maybe.fromMaybe 0 . Quantity.evaluate (Projection.fullView gs) (candidateContext gs candidate) gs (ReplacementCandidate.source candidate)

-- CR 616.1a-e: take the HIGHEST non-empty bucket. Ord on ReplacementBucket is
-- ascending in the CR's own order, so that is the minimum present; the fold seeds
-- from Other (the largest) so it needs no partial `minimum`.
highestBucket :: [ReplacementCandidate.ReplacementCandidate] -> [ReplacementCandidate.ReplacementCandidate]
highestBucket candidates =
  let bucketed = fmap (\c -> (bucketOf c, c)) candidates
      best = Foldable.foldl' min ReplacementBucket.Other (fmap fst bucketed)
   in fmap snd (filter (\entry -> fst entry == best) bucketed)

-- CR 616.1a-e: which bucket a candidate falls in.
--
-- CR 616.1a is asked FIRST and is answered by the candidate's ORIGIN, not by its
-- payload: CR 614.15 defines the self-replacement class by which ability created
-- the effect, so no ReplacementEffect value could answer it (see
-- Parun.Types.ReplacementOrigin). Every remaining step reads the payload's SHAPE,
-- never its identity.
bucketOf :: ReplacementCandidate.ReplacementCandidate -> ReplacementBucket.ReplacementBucket
bucketOf candidate = case ReplacementCandidate.origin candidate of
  ReplacementOrigin.SelfReplacement -> ReplacementBucket.SelfReplacement
  ReplacementOrigin.Other -> bucketOfEffect (ReplacementCandidate.effect candidate)

-- CR 616.1b-e: which bucket an effect that is NOT CR 614.15's falls in.
bucketOfEffect :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> ReplacementBucket.ReplacementBucket
bucketOfEffect re = case re of
  ReplacementEffect.ZoneChangeR {} -> ReplacementBucket.Other
  -- CR 616.1c: entering as a copy is its own, HIGHER bucket. The split only
  -- becomes observable where an AsCopy races another entry replacement of NO
  -- HIGHER bucket in the SAME iteration, which is an entering Clone under an
  -- opponent's Kismet -- proved by Parun.ReplacementSpec's "the copy bucket
  -- outranks Kismet's, so no order is asked", on the absence of the prompt, since
  -- CR 616.1f makes the two orders converge on one board. An entering Clone on
  -- its own does not exercise it: AsCopy is the only applicable candidate on the
  -- first iteration, and what carries the rest is CR 616.1f's re-collection plus CR
  -- 614.5's identity being keyed on the effect VALUE rather than a list
  -- position, which keeps the newly-acquired ChoiceOf distinct from the
  -- already-applied AsCopy. Gather Specimens racing an entering Clone is a real
  -- same-iteration race, but CR 616.1b's bucket outranks this one, so it
  -- exercises that arm instead.
  -- CR 707.9's exceptions do not move the bucket: rule 616.1c asks whether the
  -- object is entering as a copy, which an excepted copy still is.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.AsCopy _)) -> ReplacementBucket.CopyOnEntry
  -- CR 616.1a-d name self-replacement, entering under a control effect, entering
  -- as a copy and entering with the back face up. None of the next eight arms is
  -- any of those, so CR 616.1e is what applies to each.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChoiceOf _)) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChoiceByCoinFlip _)) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChooseQuality {})) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChoosePlayer {})) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChooseCardNames _)) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.WithCounters {})) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChoiceOfCounters _)) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.WithCounterOfEachKind _)) -> ReplacementBucket.Other
  -- CR 616.1e for the arm above's reason, one payload over: what the permanent
  -- enters WITH is neither whose it is, what it copies nor which face is up.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.EntersWith _)) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ActOnPermanents {})) -> ReplacementBucket.Other
  -- CR 616.1e: whether the permanent enters at all is neither whose it is, what
  -- it copies nor which face is up.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.PayToEnter {})) -> ReplacementBucket.Other
  -- CR 616.1e for the arm above's reason: what the permanent enters WITH is
  -- neither whose it is, what it copies nor which face is up.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.RevealAnyNumber _)) -> ReplacementBucket.Other
  -- CR 616.1e for the arm above's reason, one zone over: which card leaves a
  -- graveyard is neither whose the permanent is, what it copies nor which face is
  -- up.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ExileFromGraveyard _)) -> ReplacementBucket.Other
  -- CR 616.1e for the arm above's reason: what the permanent arrives ATTACHED to
  -- is neither whose it is, what it copies nor which face is up.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.EntersAttachedTo _)) -> ReplacementBucket.Other
  -- CR 702.136a is none of CR 616.1a-d either: riot rewrites what the permanent
  -- enters WITH, never whose it is, what it copies or which face is up.
  -- CR 616.1e for CR 702.155b's reason: read ahead rewrites how many lore
  -- counters the Saga enters with, never whose it is, what it copies or which
  -- face is up.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.ReadAhead) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.Riot) -> ReplacementBucket.Other
  -- CR 702.98a is none of CR 616.1a-d for riot's reason, one keyword over.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.Unleash) -> ReplacementBucket.Other
  -- CR 702.44a is none of CR 616.1a-d for riot's reason, one keyword over:
  -- sunburst rewrites what the permanent enters WITH.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.Sunburst) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.ModularSunburst) -> ReplacementBucket.Other
  -- CR 702.54a is none of CR 616.1a-d for riot's reason too: bloodthirst rewrites
  -- what the permanent enters WITH. Its condition does not change the bucket --
  -- `admitsEntry` has already kept an unsatisfied row out of the collection.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.Bloodthirst _)) -> ReplacementBucket.Other
  -- CR 702.104a is none of CR 616.1a-d for bloodthirst's reason above: tribute
  -- rewrites what the permanent enters WITH.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.Tribute _)) -> ReplacementBucket.Other
  -- CR 616.1a-d name self-replacement, control on entry, copy on entry and back
  -- face up; CR 702.150a is none of them -- compleated rewrites HOW MANY loyalty
  -- counters the permanent enters with. So CR 616.1e, the same bucket CR 614.16's
  -- counter multipliers fall in, which is what puts the two rows in one race.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.Compleated _)) -> ReplacementBucket.Other
  -- CR 614.1d is none of CR 616.1a-d either: a tap-state rewrite changes the
  -- STATUS the permanent enters with (CR 110.5b), never whose it is, what it
  -- copies or which face is up. So CR 616.1e.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.EntersTapState _)) -> ReplacementBucket.Other
  -- CR 723.3a's designation is none of CR 616.1a-d either: a marker, not
  -- control, a copy or a face. So CR 616.1e.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.Prepared) -> ReplacementBucket.Other
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.EntersAttacking) -> ReplacementBucket.Other
  -- CR 614.1c's priced variant of the same rewrite is none of CR 616.1a-d
  -- either, and the price does not make it one: what the rewrite changes is still
  -- the STATUS the permanent enters with (CR 110.5b), and CR 701.20b makes a
  -- reveal change nothing at all. So CR 616.1e.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.OrTapped _)) -> ReplacementBucket.Other
  -- CR 616.1e: paying life as it enters is none of CR 616.1a-d -- not whose the
  -- permanent is, what it copies nor which face is up.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.PayAnyLife _)) -> ReplacementBucket.Other
  -- CR 616.1b: a control-on-entry rewrite is one step ABOVE the copy bucket, and
  -- Gather Specimens racing an entering Clone is the board where the two orders
  -- disagree: taking the control rewrite first hands Clone's own CR 109.5 copy
  -- choice to the NEW controller, and taking the copy first hands it to the old
  -- one.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.UnderControlOf _)) -> ReplacementBucket.ControlOnEntry
  -- CR 616.1d, and the only arm that is: "replacement and/or prevention effects
  -- that would cause a card to enter the battlefield with its back face up".
  -- That is the whole of what daybound's rewrite does (CR 702.145b), so it ranks
  -- below CR 616.1c's copy bucket and above everything else.
  --
  -- The ordering is proved by Parun.ReplacementSpec's "the back-face bucket
  -- outranks Kismet's, so no order is asked": a daybound creature entering at
  -- night under an opponent's Kismet, again on the absence of the prompt.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.EntersTransformed) -> ReplacementBucket.BackFaceOnEntry
  -- CR 616.1e: an as-enters rewrite that runs an effect is none of CR 616.1a-d --
  -- it is not a self-replacement, does not change the permanent's controller, is
  -- not a copy and shows no other face -- so it falls to the catch-all bucket
  -- with every other entry rewrite that merely does something.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.RunEffects _ _)) -> ReplacementBucket.Other
  -- CR 616.1: one effect, so it ranks where its most-favoured member would.
  ReplacementEffect.EntryR (EntryR.MkEntryR matching (EntryRewrite.InOrder _ rewrites)) -> Foldable.minimum (fmap (bucketOfEffect . ReplacementEffect.EntryR . EntryR.MkEntryR matching) rewrites)
  ReplacementEffect.DamageR {} -> ReplacementBucket.Other
  ReplacementEffect.DestructionR _ -> ReplacementBucket.Other
  ReplacementEffect.CounterR {} -> ReplacementBucket.Other
  ReplacementEffect.CounterLossR {} -> ReplacementBucket.Other
  ReplacementEffect.TokenR r
    | TokenR.underYourControl r -> ReplacementBucket.ControlOnEntry
    | otherwise -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entering the battlefield; turning face up is not,
  -- so CR 616.1e -- for the copy rewrite too, since CR 616.1c's copy is one made
  -- "as it enters the battlefield".
  ReplacementEffect.TurnUpR {} -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entering the battlefield; becoming attached is
  -- not, so CR 616.1e -- for the copy rewrite too, TurnUpR's reason.
  ReplacementEffect.AttachR {} -> ReplacementBucket.Other
  -- Nor is transforming, so CR 616.1e.
  ReplacementEffect.TransformR {} -> ReplacementBucket.Other
  ReplacementEffect.SetInMotionR {} -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entering the battlefield and copying; becoming
  -- untapped is neither, so CR 616.1e.
  ReplacementEffect.UntapR _ -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entering the battlefield and copying; a life total
  -- is neither, so CR 616.1e.
  ReplacementEffect.LifeLossR {} -> ReplacementBucket.Other
  ReplacementEffect.LifeGainR {} -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entering the battlefield and copying; drawing a
  -- card is neither, so CR 616.1e.
  ReplacementEffect.DrawR {} -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entering the battlefield and copying; an instruction
  -- to draw cards is neither, so CR 616.1e.
  ReplacementEffect.DrawCountR {} -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entering the battlefield and copying; a player's
  -- instruction to mill, flip, proliferate, scry or face a choice is neither, so
  -- CR 616.1e.
  ReplacementEffect.InstructionR {} -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entries and copies; rolling dice is none of them, so
  -- CR 616.1e. InstructionR's answer one rule over.
  ReplacementEffect.DieRollR {} -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entries and copies; assembling is none of them, so
  -- CR 616.1e.
  ReplacementEffect.PerformerR {} -> ReplacementBucket.Other
  -- CR 616.1e: producing mana is neither an entry nor a copy.
  ReplacementEffect.ManaR {} -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entering the battlefield and copying; losing
  -- the game is neither, so CR 616.1e.
  ReplacementEffect.GameLossR {} -> ReplacementBucket.Other
  ReplacementEffect.CounteringR {} -> ReplacementBucket.Other
  ReplacementEffect.PlaneswalkR {} -> ReplacementBucket.Other
  -- CR 616.1b-d are all about entries and copies; a skip is none of those, so it
  -- falls to CR 616.1e.
  ReplacementEffect.PhaseR _ -> ReplacementBucket.Other

-- Does applying this effect read the CANDIDATE that is applying it -- something
-- riding the ReplacementCandidate rather than the ReplacementEffect?
--
-- A CLASSIFICATION of effects, the same genre as bucketOf above: what SHAPE an
-- effect has, never which effect it is. Its sole consumer is `choose` below,
-- which folds CR 109.5's "you" into its indistinguishability test exactly for
-- the arms that answer True.
--
-- Consumption is deliberately NOT what this asks about. Every Event.apply arm spends
-- its own candidate (CR 614.5), but the loop gives each candidate its own
-- opportunity in any order, so which was spent first is not a board difference.
--
-- One arm per constructor, no wildcard, and the EntryR and TurnUpR arms split per
-- rewrite, so a new constructor breaks the build HERE as well as in
-- bucketOfEffect and Event.apply. A wildcard defaulting to False would hand an
-- author who teaches Event.apply a new controller-reading rewrite an unasked choice
-- instead of a build failure.
readsApplier :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
readsApplier re = case re of
  -- The destination zone is the effect's own field, and the pattern is matched
  -- before Event.apply runs (Rest in Peace, Leyline of the Void). CR 701.20's
  -- reveal rider does not change the answer: it shows the MOVING object's owner
  -- (CR 400.3), never the row's controller. An OPTIONAL row does read it:
  -- Event.apply asks the candidate's controller its "you may". So do the riders
  -- and a computed count of arrival counters (CR 109.5: The Darkness Crystal's "you"
  -- gains the life). A fence: every such row in data/cards/ also differs by its
  -- source (readsSource, linkedSource), so no test tells it apart.
  ReplacementEffect.ZoneChangeR r -> ZoneChangeR.optional r || Foldable.any (OwnSource.effectReads OwnSource.Controller) (ZoneChangeR.riders r) || computedCounters r
  -- CR 707.5 / 109.5: the eligible filter's "you" is the candidate's
  -- controller (legalCopyTargets reads candidateContext), but readsSource
  -- already folds the source in for this arm, and two rows on one source share
  -- its controller, so the controller distinguishes nothing more.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.AsCopy _)) -> False
  -- Same chooser, and the options ride the effect: CR 614.1c's "enters as"
  -- (Primal Plasma).
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChoiceOf _)) -> False
  -- NO chooser at all, and the options ride the effect just the same: CR 705.2's
  -- first sentence makes the face nobody's to pick, so two such rows are the same
  -- offer whoever's is applying (Molten Sentry).
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChoiceByCoinFlip _)) -> False
  -- Same chooser again, or one derived from the entering object's controller
  -- as ChooseCardNames' opponent is (Callous Oppressor), and the offer is the
  -- quality's, which rides the effect: CR 105.1's colours, CR 305.6's or
  -- 205.3m's types (Painter's Servant) or CR 201.4a's restriction (Runed Halo).
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChooseQuality {})) -> False
  -- Same chooser again, and the CANDIDATES are the board's rather than the
  -- applier's: the players in the game standing in the relation to the
  -- entering object's controller are the whole offer whoever's row is applying
  -- (Stuffy Doll, Booby Trap).
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChoosePlayer {})) -> False
  -- Two choosers rather than one, and neither is the candidate's: the entering
  -- object's controller is read live off the board for ChooseQuality's reason, and
  -- CR 102.2's opponent is derived from that same player. The restriction rides
  -- the effect (CR 201.4a).
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChooseCardNames _)) -> False
  -- CR 614.1c's "enters with": the counter kind and count are the effect's own
  -- fields, and they land on the entering object (CR 306.5b's loyalty included).
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.WithCounters {})) -> False
  -- The arm above's fields, chosen among by the ENTERING object's controller,
  -- read live off the board for ChooseQuality's reason.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ChoiceOfCounters _)) -> False
  -- The kinds are the source's, not the applier's (`placedCounters`).
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.WithCounterOfEachKind _)) -> False
  -- CR 614.1c's "enters with" one payload over: the counters and the keywords are
  -- the effect's own fields, and the CR 611.2 grant the keywords become names the
  -- ENTERING object as both its source and its affected set, so nothing here is
  -- read off the applier.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.EntersWith _)) -> False
  -- CR 614.1c again, and NO despite sacrificing or removing counters: the acting
  -- player is the ENTERING object's controller, read live off the board at CR
  -- 614.12a's moment for AsCopy's reason, and the criterion and counter kind ride
  -- the effect. Two such rows would offer the same player the same permanents.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ActOnPermanents {})) -> False
  -- CR 614.1a: NO, for the arm above's reason -- the sacrificing player is the
  -- ENTERING object's controller and the criterion rides the effect.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.PayToEnter {})) -> False
  -- CR 614.1c / 702.38a: NO despite showing a card, for the arm above's reason.
  -- The hand looked at is the ENTERING object's controller's, read live off the
  -- board at CR 614.12a's moment, and the criterion and multiplier ride the
  -- effect. Two such rows would
  -- offer the same player the same cards.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.RevealAnyNumber _)) -> False
  -- CR 614.1c: NO despite spending a card, for ActOnPermanents's reason. The
  -- chooser is the ENTERING object's controller, and the graveyards looked at
  -- are the ones the effect's scope names from that player's perspective (CR
  -- 109.5) -- "your graveyard", "a graveyard" -- read live off the board at CR
  -- 614.12a's moment; the criterion, scope and count ride the effect. Two such
  -- rows would offer the same player the same cards.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.ExileFromGraveyard _)) -> False
  -- CR 614.1c: NO, for the arm above's reason. The chooser is the ENTERING
  -- object's controller -- "you control" in an ability the permanent prints
  -- about itself -- read live off the board at CR 614.12a's moment, and the
  -- filter rides the effect. Two such rows would offer the same player the same
  -- creatures.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.EntersAttachedTo _)) -> False
  -- CR 702.155b: the chooser is the ENTERING Saga's controller, read live off
  -- the board for riot's reason below, and the bound is the entering Saga's own
  -- final chapter number (CR 715.2d) rather than anything the row carries -- so
  -- nothing about this rewrite is read off the applier.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.ReadAhead) -> False
  -- CR 702.136a: riot's chooser is the ENTERING object's controller, read live
  -- off the board for AsCopy's reason, and the rewrite carries no payload at all
  -- -- rule 702.136a fixes both halves. Two riot rows are always on the SAME
  -- object, since CR 614.1c's ability is the entering permanent's own, and they
  -- offer that permanent's controller the same two outcomes -- so which applies
  -- first is not a board difference.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.Riot) -> False
  -- CR 702.98a: riot's answer, and every word of its reasoning holds -- the
  -- chooser is the entering object's controller and the rewrite carries no
  -- payload, so two unleash rows offer that player the same counter twice.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.Unleash) -> False
  -- CR 702.44a: no chooser at all, and no payload -- both the count and the
  -- counter kind are read off the ENTERING object, which is the same object
  -- whichever row is applying. Two sunburst rows place the same counters in
  -- either order.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.Sunburst) -> False
  -- CR 702.44c: sunburst's answer, with the counter kind fixed by CR 702.43a.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.ModularSunburst) -> False
  -- CR 702.54a: no chooser at all, and the count rides the effect. The condition
  -- `admitsEntry` asks reads the ENTERING object's controller rather than the
  -- applier, so two bloodthirst rows on one permanent are admitted together and
  -- place the same counters in either order. Rule 702.54b's X is the same answer
  -- for the same reason: Parun.Engine.Event.Core reads its sum off that controller's
  -- opponents, and two X rows on one permanent read one number.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.Bloodthirst _)) -> False
  -- CR 702.104a: the choosers are the ENTERING object's controller and the opponent
  -- they name, read live off the board rather than off the candidate -- so two
  -- tribute rows on one permanent ask the same pair of questions in either order.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.Tribute _)) -> False
  -- CR 702.150a: no chooser at all, and the symbol count rides the effect.
  -- Applying it reads the row's payload and the entering object's pending
  -- counters, nothing off the candidate -- so two compleated rows of equal count
  -- subtract the same amount in either order.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.Compleated _)) -> False
  -- CR 614.1d: no chooser at all, and no payload -- the rewrite sets one status on
  -- the object the event already named (CR 110.5b), so it applies the same way
  -- whoever's row is applying it. Two such rows are the same write twice.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.EntersTapState _)) -> False
  -- CR 723.3a: Tapped's reason -- one marker on the object the event named, and
  -- CR 723.3a's second gate makes a second row a no-op.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.Prepared) -> False
  -- CR 508.4: the chooser is the entering creature's controller, and no payload.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.EntersAttacking) -> False
  -- CR 614.1c: NO despite spending a resource, for ActOnPermanents's reason.
  -- The payer is the ENTERING object's controller -- "you" in an "as this
  -- permanent enters" ability the permanent prints about itself -- read live off
  -- the board at CR 614.12a's moment, and the price rides the effect. The
  -- waiver's "you" is read off the candidate (candidateContext), but only a
  -- printed IsSource row carries this rewrite, so that is the same player. Two
  -- such rows are always on the same object and would offer that object's
  -- controller the same price and ask the same waiver.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.OrTapped _)) -> False
  -- CR 614.1c: NO, for the arm above's reason -- the payer is the ENTERING
  -- object's controller and the cap rides the effect.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.PayAnyLife _)) -> False
  -- THE ENTRY ARM THAT ANSWERS YES. CR 616.1b / 110.2 / 109.5: the rewrite hands
  -- the permanent to the candidate's own `controller`, baked when the row was
  -- installed. Two Gather Specimens are one card, so their `effect` values are
  -- identical while their controllers are not, and applying one puts the
  -- permanent somewhere applying the other does not.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.UnderControlOf _)) -> True
  -- CR 702.145b: no chooser at all, and no payload -- the rewrite shows
  -- the back face of the card the event already named, and which face that is
  -- comes from the card. Two such rows are the same write twice, Tapped's answer.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ EntryRewrite.EntersTransformed) -> False
  -- CR 614.1c's as-enters effects, Bloodthirst's and ActOnPermanents's answer
  -- for their reason: Parun.Engine.Event's arm reads CR 109.5's "you" off the
  -- ENTERING object rather than off the candidate, so two rows alike in `effect`
  -- run the same effects for the same player whoever holds the row.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.RunEffects _ _)) -> False
  -- Reads the applier when any member does.
  ReplacementEffect.EntryR (EntryR.MkEntryR matching (EntryRewrite.InOrder _ rewrites)) -> Foldable.any (readsApplier . ReplacementEffect.EntryR . EntryR.MkEntryR matching) rewrites
  -- The rewritten amount is the effect's (Galvanic Blast, Furnace of Rath), and
  -- a prevention prevents the same event whoever's row it is (Fog). CR 615.7's
  -- shield is no exception: what makes two shields differ is how much each has
  -- LEFT, which rides the effect value and so is already inside `choose`'s
  -- comparison rather than needing the applier to be read.
  --
  -- The exception is a COUNTED ceiling (Shield of the Avatar): Event.apply reads
  -- it against the candidate's Context, whose "you" is the candidate's
  -- controller. Two under different controllers leave the same damage either
  -- way, but not the same CR 615.13 preventions: X=3 then X=1 against 2 damage
  -- is one prevention, the other order two. An OPTIONAL row reads it too:
  -- Event.apply asks the candidate's controller its "you may", ZoneChangeR's
  -- answer. Effects run instead (CR 614.1a) read it where OwnSource says so.
  ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite _ optional _) -> optional || computedAmount rewrite || Foldable.any (OwnSource.effectReads OwnSource.Controller) (runInstead rewrite)
  -- CR 701.19a acts on the creature being destroyed and names no player; an
  -- instead-effect, umbra armor's destruction of its Aura among them, runs as
  -- the row's controller (CR 109.5), GameLossR's answer, and so does a
  -- regeneration's rider (Debt of Loyalty's "you gain control"), proved by
  -- debt-of-loyalty-two-casters-shields-ask-which-applies.
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ rewrite) -> case rewrite of
    DestructionRewrite.RunEffects _ -> True
    DestructionRewrite.UmbraArmor -> True
    DestructionRewrite.Regenerate rider -> not (Seq.null rider)
    DestructionRewrite.RemoveShieldCounter -> False
    DestructionRewrite.Heal _ -> False
  -- The scaling is the effect's, and it rewrites the count on the object the
  -- event already named (Hardened Scales, Doubling Season); a computed AddMore
  -- is read against the candidate's Context, computedScaling's answer.
  ReplacementEffect.CounterR r -> computedScaling (CounterR.scaling r)
  ReplacementEffect.CounterLossR {} -> False
  -- CR 614.16, the same shape one event class over: the player the tokens are
  -- created FOR rides the EVENT, not the candidate, so Doubling Season doubles
  -- the same player's tokens whoever's row applies, CounterR's answer.
  -- CR 109.5: an optional row asks its controller, and a copying one reads
  -- its Filter against the candidate's Context (copiesPermanent). CR 616.1b:
  -- one taking control hands the tokens to its controller, UnderControlOf's
  -- answer.
  ReplacementEffect.TokenR r -> Foldable.any computedScaling (TokenR.scaling r) || TokenR.optional r || TokenR.underYourControl r || copiesPermanent r
  -- CR 702.37b via CR 614.1e: the counter kind and count are the effect's own
  -- fields and they land on the object the event already named, which is
  -- WithCounters' answer one event class over. The inner sum is cased so each
  -- TurnUpRewrite is decided here rather than inheriting this answer.
  ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ (TurnUpRewrite.WithCounters {})) -> False
  -- CR 303.4k: "the AURA's controller" makes the choice, and the Aura is the
  -- object the event already named -- so the player asked is read off the event
  -- rather than off whose row is applying, and two identical rows would put the
  -- same question to the same player. The destination Filter is the effect's own
  -- field, inside `choose`'s comparison already.
  ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ (TurnUpRewrite.MayAttachTo _)) -> False
  -- CR 707.4 / 109.5: the EntryR AsCopy arm's answer on the other event class --
  -- the chooser is the turning permanent's controller, read off the event.
  ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ (TurnUpRewrite.AsCopy _)) -> False
  -- The EntryR ChoiceOf arm's answer on the other event class: the chooser is
  -- the turning permanent's controller, and the options ride the effect.
  ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ (TurnUpRewrite.ChoiceOf _)) -> False
  -- The same answer for an attaching permanent: the chooser is its controller,
  -- read off the event.
  ReplacementEffect.AttachR (AttachR.MkAttachR _ (AttachRewrite.AsCopy _)) -> False
  -- The quality's offer rides the effect whoever's row is applying, the entry
  -- arm's answer.
  ReplacementEffect.AttachR (AttachR.MkAttachR _ (AttachRewrite.ChooseQuality _)) -> False
  -- CR 109.5: the effects run, and the player is chosen, under the
  -- transforming permanent's controller, read off the event --
  -- EntryRewrite.RunEffects' and EntryRewrite.ChoosePlayer's answer.
  ReplacementEffect.TransformR (TransformR.MkTransformR _ _) -> False
  ReplacementEffect.SetInMotionR _ -> False
  -- CR 122.1d acts on the permanent becoming untapped and names no player -- CR
  -- 701.19a's answer one event class over, and for its reason. An
  -- instead-effect runs as the row's controller, DestructionRewrite.RunEffects'
  -- answer.
  ReplacementEffect.UntapR (UntapR.MkUntapR _ _ rewrite) -> case rewrite of
    UntapRewrite.RunEffects _ -> True
    UntapRewrite.RemoveStunCounter -> False
    UntapRewrite.RemoveCounterToUntap _ -> False
  -- The rewrite is the effect's own field and the player is the one the event
  -- already named, so two rows alike in `effect` resize the same loss the same way
  -- whoever holds them. CR 109.5's "your" is read in `applies` rather than in
  -- Event.apply, which is CounterR's split exactly.
  --
  -- The inner sum is cased, TurnUpR's discipline above for its reason: a rewrite
  -- that DOES read the applier has to be decided here rather than inheriting this
  -- answer, and nothing else in this module would break its build.
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ (LifeLossRewrite.LeaveAtLeast _)) -> False
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ (LifeLossRewrite.Scaled scaling)) -> computedScaling scaling
  -- CR 616.1 / 109.5: the exile comes off the CANDIDATE's own controller's
  -- library, so two rows alike in `effect` and unlike in `you` empty different
  -- libraries -- and `breaches` asks that same seat's count, so one may apply
  -- where the other does not. The other arm that answers True,
  -- EntryRewrite.UnderControlOf, answers it under a different rule; what the
  -- two share is reading the candidate's own `controller` to apply.
  --
  -- A FENCE rather than a proved behaviour, and provably so: the only printing
  -- with this rewrite pairs it with LifeLossPattern's Related You, so two such rows
  -- match one loss only if their two controllers are the same seat -- which CR
  -- 704.5j's legend rule does not leave standing. No board can put the two
  -- answers apart, and False would still be the wrong classification.
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ LifeLossRewrite.ExileFromTopOfYourLibrary) -> True
  -- The life goes to the seat the EVENT named and the amount is the event's own,
  -- so two rows alike in `effect` gain the same player the same life whoever holds
  -- them -- the resizing arms' answer, not the exiling arm's.
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ LifeLossRewrite.GainInstead) -> False
  -- CR 109.5: the life set and the loss are the row's controller's, who may be a
  -- teammate of the player losing life (lossSubjects). A FENCE: readsSource
  -- already tells two such rows apart.
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ (LifeLossRewrite.TransformSourceOrLose _)) -> True
  -- The gain side's whole rewrite sum, and the two resizing loss arms' answer:
  -- the scaling is the effect's own field and the player is the one the event
  -- named. Cased on the inner sum, LifeLossR's discipline above for its reason.
  ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR _ _ (LifeGainRewrite.Scaled scaling)) -> computedScaling scaling
  -- The drawer is the player the EVENT named and the count is the event's own,
  -- the arm above's answer.
  ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR _ _ LifeGainRewrite.DrawInstead) -> False
  -- The loser and the amount are the event's own, the arm above's answer; the
  -- two-tainted-remedies scenario in data/scenarios/life-replacement proves it.
  ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR _ _ LifeGainRewrite.LoseInstead) -> False
  -- The player who gains the life is the one the EVENT named, and the amount is
  -- the effect's own field, so two rows alike in `effect` gain the same seat the
  -- same life whoever holds them. CR 109.5's "you" is read in `applies` rather
  -- than in Event.apply, which is CounterR's split exactly.
  --
  -- The inner sum is cased, LifeLossR's discipline above for its reason: a
  -- rewrite that DOES read the applier has to be decided here rather than
  -- inheriting this answer.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.GainLife _)) -> False
  -- The card goes to the player the EVENT named and the filter and the reveal
  -- ride the effect, so GainLife's answer above carries over. The one value this
  -- rewrite reads off the CANDIDATE is `source`, which reaches nothing but the
  -- Filter.Context Event.eligible scans the pool under -- `readsSource`'s
  -- question, not this one.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.FromOutsideTheGame _)) -> False
  -- The miller is the seat the EVENT named and the count is the effect's own
  -- field, so GainLife's answer above carries over. The card returned rides the
  -- CANDIDATE rather than the effect, which is `readsSource`'s question and not
  -- this one.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.Dredge _)) -> False
  -- CR 109.5: "you draw a card" -- the drawer is the row's own controller, so
  -- two rows alike in `effect` and unlike in `you` hand the draw to different
  -- seats. DrawCountRewrite.EachDrawOne's answer, and for its reason.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ DrawRewrite.YouDraw) -> True
  -- The card revealed is the drawer's and the payers are the players OTHER than
  -- the drawer, both read off the EVENT, and the life is the effect's own field.
  -- GainLife's answer, and for its reason.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.OthersMayPayLife _)) -> False
  -- The graveyard searched and the player who loses are both the drawer the
  -- EVENT named. GainLife's answer, and for its reason.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.FromGraveyardOrLose _ _)) -> False
  -- The library walked, the hand reached and the player asked are all the
  -- drawer the EVENT named. GainLife's answer, and for its reason.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.RevealUntilChosenKind _)) -> False
  -- The drawer is the one the EVENT named and the count the effect's own field.
  -- GainLife's answer, and for its reason.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.DrawInstead _)) -> False
  -- CR 609.1: the discard is the row's controller's effect (Event.causedBy), so
  -- two rows under different controllers make different players its cause.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ DrawRewrite.DiscardThenDrawOrMill) -> True
  -- The looker is the drawer the EVENT named. A baked count reads nothing of the
  -- row; any other is read against its Context, computedAmount's answer.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.KeepOneOfTopThenDraw (KeepOneOfTop.BottomOthers (Quantity.Type.Literal _)))) -> False
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.KeepOneOfTopThenDraw (KeepOneOfTop.BottomOthers _))) -> True
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.KeepOneOfTopThenDraw KeepOneOfTop.GraveyardOther)) -> False
  -- CR 109.5: the effects run under the row's controller, GameLossR's answer.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.RunEffects _ _)) -> True
  -- CR 121.2a: "you and that player each draw a card" -- the "you" is the row's
  -- own controller, so two rows alike in `effect` and unlike in `you` hand the
  -- extra card to different seats. LifeLossRewrite.ExileFromTopOfYourLibrary's
  -- answer, and for its reason. Unlike that one this is a PROVED behaviour rather
  -- than a fence: Alms Collector is not legendary, so two of them under different
  -- controllers stand at once, and Parun.ReplacementSpec's "CR 616.1 two collectors
  -- under different controllers are told apart, and the drawer chooses" is what
  -- proves the drawer is asked which one applies.
  ReplacementEffect.DrawCountR (DrawCountR.MkDrawCountR _ _ DrawCountRewrite.EachDrawOne) -> True
  ReplacementEffect.InstructionR row -> instructionRewriteReadsApplier (InstructionR.rewrite row)
  -- The dice are thrown by the seat the EVENT named and the extra die is the
  -- effect's own field, so two rows alike in `effect` leave the same roller the
  -- same number of dice and the same number ignored whoever holds them.
  -- InstructionR's answer, and for its reason.
  ReplacementEffect.DieRollR (DieRollR.MkDieRollR _ (DieRollRewrite.ExtraIgnoring _)) -> False
  -- InstructionR's RollD20Instead answer, and for its reason.
  ReplacementEffect.DieRollR (DieRollR.MkDieRollR _ DieRollRewrite.FlipCoinInstead) -> False
  ReplacementEffect.PerformerR row -> instructionRewriteReadsApplier (PerformerR.rewrite row)
  ReplacementEffect.ManaR {} -> False
  -- CR 109.5: the effects run as the row's own controller, the reset's "you".
  ReplacementEffect.GameLossR {} -> True
  -- GameLossR's answer: Guile's "you may play that card" is the row's
  -- controller's.
  ReplacementEffect.CounteringR {} -> True
  -- Susan Foreman's arrangement is of the planar deck of the player the EVENT
  -- named, who also chooses. InstructionR's answer, and for its reason.
  ReplacementEffect.PlaneswalkR (PlaneswalkR.MkPlaneswalkR _ _ PlaneswalkRewrite.ArrangeTopTwo) -> False
  -- GameLossR's answer, and for its reason.
  ReplacementEffect.PlaneswalkR (PlaneswalkR.MkPlaneswalkR _ _ (PlaneswalkRewrite.RunEffects _)) -> True
  -- CR 614.10: a skip replaces the step, phase or turn with nothing, whoever
  -- applies it; whether a row's "you" is the player it is ABOUT was settled by
  -- `applies`.
  ReplacementEffect.PhaseR (PhaseR.MkPhaseR _ PhaseRewrite.Skip) -> False
  -- CR 109.5: the row's controller decides and the effects run under them,
  -- GameLossR's answer.
  ReplacementEffect.PhaseR (PhaseR.MkPhaseR _ (PhaseRewrite.MaySkipFor _)) -> True

-- readsApplier's answer for an InstructionR's or a PerformerR's rewrite.
instructionRewriteReadsApplier :: InstructionRewrite.InstructionRewrite -> Bool
instructionRewriteReadsApplier rewrite = case rewrite of
  -- The instruction is carried out by the seat the EVENT named, and a resized
  -- count is the effect's own field, so two rows alike in `effect` leave the same
  -- player the same instruction whoever holds them -- Bruvac the Grandiloquent's
  -- "they mill twice that many" names the milling player and nobody else, and
  -- Eligeth's drawer is the scryer. LifeGainRewrite.Scaled's answer, and for its
  -- reason.
  InstructionRewrite.Scaled scaling -> computedScaling scaling
  InstructionRewrite.DrawInstead -> False
  -- Pokey's "you may" is asked of the row's controller, who is the flipper its
  -- "you" names: the seat the EVENT named.
  InstructionRewrite.RollD20Instead -> False
  -- CR 109.5: Leader, Super-Genius's "you draw a card" and Twists and Turns'
  -- "you scry 1" are the row's controller's.
  InstructionRewrite.PerformFirst _ -> True
  -- A fixed count for the seat the event named, Scaled's answer.
  InstructionRewrite.SetTo _ -> False
  -- Retriever Phoenix's "you may" is asked of the row's controller, who is the
  -- learner its "you" names: the seat the EVENT named, RollD20Instead's answer.
  InstructionRewrite.ReturnSourceInstead -> False

-- CR 614.6: does applying this effect replace a coin flip with a die roll or a
-- roll with a flip (Pokey, the Scallywagg), so the funnel that proposed one has
-- to carry out the other? Parun.Engine.Event.Core.proposeFlips keeps such a row out of
-- the offer on a road that cannot. A CLASSIFICATION of the row, one arm per
-- constructor and no wildcard, readsApplier's discipline.
substitutesAction :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
substitutesAction effect = case effect of
  ReplacementEffect.InstructionR row -> instructionRewriteSubstitutes (InstructionR.rewrite row)
  ReplacementEffect.PerformerR row -> instructionRewriteSubstitutes (PerformerR.rewrite row)
  ReplacementEffect.DieRollR row -> case DieRollR.rewrite row of
    DieRollRewrite.ExtraIgnoring _ -> False
    DieRollRewrite.FlipCoinInstead -> True
  ReplacementEffect.DrawR {} -> False
  ReplacementEffect.ZoneChangeR {} -> False
  ReplacementEffect.EntryR {} -> False
  ReplacementEffect.DamageR {} -> False
  ReplacementEffect.DestructionR _ -> False
  ReplacementEffect.CounterR {} -> False
  ReplacementEffect.CounterLossR {} -> False
  ReplacementEffect.TokenR {} -> False
  ReplacementEffect.TurnUpR {} -> False
  ReplacementEffect.AttachR {} -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False
  ReplacementEffect.UntapR _ -> False
  ReplacementEffect.LifeLossR {} -> False
  ReplacementEffect.LifeGainR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.ManaR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False
  ReplacementEffect.PhaseR _ -> False

-- substitutesAction's answer for an InstructionR's or a PerformerR's rewrite.
instructionRewriteSubstitutes :: InstructionRewrite.InstructionRewrite -> Bool
instructionRewriteSubstitutes rewrite = case rewrite of
  InstructionRewrite.Scaled _ -> False
  InstructionRewrite.DrawInstead -> False
  InstructionRewrite.RollD20Instead -> True
  InstructionRewrite.PerformFirst _ -> False
  InstructionRewrite.SetTo _ -> False
  InstructionRewrite.ReturnSourceInstead -> False

-- Is this rewrite's amount not a literal -- a CR 702.64a ceiling, a computed
-- AddMore or Exactly -- so that Event.apply evaluates it against the applying candidate's
-- Context? No wildcard, readsApplier's discipline.
computedAmount :: Rewrite -> Bool
computedAmount rewrite = case rewrite of
  DamageRewrite.PreventUpTo _ (Quantity.Type.Literal _) -> False
  DamageRewrite.PreventUpTo _ _ -> True
  DamageRewrite.PreventHalf _ -> False
  DamageRewrite.PreventAll -> False
  DamageRewrite.PreventRemovingShieldCounter -> False
  DamageRewrite.PreventRemovingCounters _ -> False
  DamageRewrite.PreventNext _ -> False
  DamageRewrite.PreventAllBut _ -> False
  DamageRewrite.Scale scaling -> computedScaling scaling
  DamageRewrite.Redirect _ -> False
  DamageRewrite.RedirectNext _ _ -> False
  DamageRewrite.RedirectMatching _ -> False
  DamageRewrite.RunEffects _ _ -> False
  DamageRewrite.TurnFaceUp -> False
  DamageRewrite.AlsoToSourceController -> False
  DamageRewrite.HealSourceFirst -> False

-- CR 616.1: the rows this player has applied to the token creations of the CR
-- 608.2f action under way, first applied first. Empty outside one.
creationOrder :: PlayerId.PlayerId -> GameState.GameState -> Seq.Seq CandidateId.CandidateId
creationOrder pid gs = maybe Seq.empty (Map.findWithDefault Seq.empty pid . EnteringTogether.creationOrder) (Scratch.enteringTogether (GameState.scratch gs))

-- CR 707.2: does this token row make copies of a permanent it names, rather
-- than tokens whose text it gives?
copiesPermanent :: TokenR.TokenR card -> Bool
copiesPermanent r = case TokenR.plus r of
  Nothing -> False
  Just (TokenPlus.One _) -> False
  Just (TokenPlus.ThatMany _) -> False
  Just (TokenPlus.Instead _) -> False
  Just (TokenPlus.InsteadCopies _) -> True

-- CR 616.1: is this scaling's amount read off the board rather than printed?
-- Hawkeye, Young Avenger's AddMore reads the candidate's source's power, so two
-- such rows of different power resize differently beside a doubler, and both
-- readsApplier and readsSource answer True for it.
computedScaling :: Scaling.Scaling -> Bool
computedScaling scaling = case scaling of
  Scaling.AddMore (Quantity.Type.Literal _) -> False
  Scaling.AddMore _ -> True
  Scaling.Multiply _ -> False
  Scaling.Subtract _ -> False
  Scaling.Halve -> False
  Scaling.Exactly (Quantity.Type.Literal _) -> False
  Scaling.Exactly _ -> True

-- Does applying this effect read the candidate's SOURCE -- the object the row
-- was minted onto -- so that two rows alike in `effect` leave different boards?
--
-- readsApplier's twin one field over, the same genre and the same sole consumer:
-- `choose` folds `source` into its indistinguishability test exactly for the
-- arms that answer True.
--
-- Rule 702.52a's dredge answers True outright: "return THIS CARD from your
-- graveyard to your hand" names the row's own source, so two dredgers in one
-- graveyard return different cards and the drawer must be asked which. A
-- draw-replacing wish answers True only where its filter reads the source's
-- characteristics or choices; every other arm's use of `source` is a test run BEFORE Event.apply --
-- `applies`, `scopes` -- which picks the candidates rather than what one does.
--
-- One arm per CONSTRUCTOR, with only DrawR's inner sum split: a new
-- constructor breaks the build here, and a new REWRITE under an existing
-- constructor is covered by that same argument until one of them names its own
-- source.
readsSource :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
readsSource effect = case effect of
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.Dredge _)) -> True
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.GainLife _)) -> False
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ DrawRewrite.YouDraw) -> False
  -- The source only names the offer (Prompt.ChooseToPay); what is paid and where
  -- the card goes do not depend on it.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.OthersMayPayLife _)) -> False
  -- The source names the prompt and the queued loss, and frames the filter, so
  -- only a filter reading the source's values makes two sources differ.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.FromGraveyardOrLose filter_ _)) -> Filter.readsSourceValues filter_
  -- The source only names the prompt; what is revealed and where it goes do
  -- not depend on it.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.RevealUntilChosenKind _)) -> False
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.DrawInstead _)) -> False
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ DrawRewrite.DiscardThenDrawOrMill) -> False
  -- The source only names the prompt once the count is baked; any other count
  -- is read against it.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.KeepOneOfTopThenDraw (KeepOneOfTop.BottomOthers (Quantity.Type.Literal _)))) -> False
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.KeepOneOfTopThenDraw (KeepOneOfTop.BottomOthers _))) -> True
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.KeepOneOfTopThenDraw KeepOneOfTop.GraveyardOther)) -> False
  -- The effects run from the row's source, GameLossR's answer.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.RunEffects _ _)) -> True
  -- CR 616.1: Event.eligible scans the pool under Projection.sourceContext
  -- framed by this candidate's source, so a filter naming any of the source's
  -- characteristics or choices (Filter.readsSourceValues) can offer different
  -- cards under two sources; every other source-relative atom reads a field of
  -- the candidate (its identity, owner, targets, host, combat or crew record)
  -- that a card outside the game lacks. So two Synthetic Wishful Djinns of
  -- different power offer different cards and the drawer is asked, while two
  -- Rings of Ma'rûf (`And []`) offer the same and are not.
  -- Parun.OutsideTheGameSpec's "CR 616.1 two Djinns of different power are a
  -- choice, and the answer decides what arrives", "CR 616.1 two Rings' wishes
  -- are not a choice" and "CR 616.1 two wishes sharing a colour with
  -- differently coloured sources are a choice" prove them.
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.FromOutsideTheGame payload)) -> Filter.readsSourceValues (FromOutsideTheGame.filter payload)
  -- CR 616.1: a rider acting on its own card (Ravenous Slime's counters). Two
  -- Rests in Peace have none. What a later ability reads of the exile is
  -- `linkedSource`'s. Proved by the scenarios
  -- two-ravenous-slimes-ask-which-one-grows and
  -- stone-of-erech-beside-miserys-shadow-asks-nothing.
  ReplacementEffect.ZoneChangeR r -> Foldable.any (OwnSource.effectReads OwnSource.Source) (ZoneChangeR.riders r) || computedCounters r
  -- CR 707.5: the object copied is read relative to the source (Essence of the
  -- Wild's "this creature", Infinite Reflection's "enchanted creature"), so
  -- two such rows on different sources make different copies and the entering
  -- creature's controller is asked which applies last.
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.AsCopy _)) -> True
  ReplacementEffect.EntryR (EntryR.MkEntryR matching (EntryRewrite.InOrder _ rewrites)) -> Foldable.any (readsSource . ReplacementEffect.EntryR . EntryR.MkEntryR matching) rewrites
  ReplacementEffect.EntryR {} -> False
  -- A computed scaling reads the source (computedScaling), and so do effects
  -- run instead that act on their own card (Force Bubble's counters), though not
  -- Crumbling Sanctuary's. A printed redirection's destination is `movesTo`'s.
  -- Proved by the scenarios
  -- two-force-bubbles-ask-which-takes-the-depletion-counters and
  -- two-crumbling-sanctuaries-ask-nothing.
  ReplacementEffect.DamageR (DamageR.MkDamageR _ (DamageRewrite.Scale scaling) _ _ _) -> computedScaling scaling
  ReplacementEffect.DamageR r -> Foldable.any (OwnSource.effectReads OwnSource.Source) (runInstead (DamageR.rewrite r))
  -- CR 702.89a's "destroy this Aura" and Crackling Emergence's "sacrifice this
  -- Aura" act on the row's own source, so two such Auras on one permanent leave
  -- different boards and its controller is asked which applies (CR 616.1). The
  -- scenarios hyena-umbra-and-lion-umbra-ask-which-aura-is-destroyed and
  -- two-emergences-ask-which-aura-is-sacrificed prove both.
  --
  -- Unprinted: a regeneration rider naming the row's own source would need True
  -- here; Parun.EffectLintSpec's destructionAsksOffends keeps it out of card
  -- data. Debt of Loyalty's names its target.
  ReplacementEffect.DestructionR (DestructionR.MkDestructionR _ rewrite) -> case rewrite of
    DestructionRewrite.UmbraArmor -> True
    DestructionRewrite.RunEffects _ -> True
    DestructionRewrite.Regenerate _ -> False
    DestructionRewrite.RemoveShieldCounter -> False
    DestructionRewrite.Heal _ -> False
  ReplacementEffect.CounterR r -> computedScaling (CounterR.scaling r)
  ReplacementEffect.CounterLossR {} -> False
  -- CR 707.2: the permanent copied is read relative to the source (Mirrormind
  -- Crown's "equipped creature"), AsCopy's answer above. The scenario
  -- mirrormind-crown-on-two-creatures-asks-which-applies-first proves it.
  ReplacementEffect.TokenR r -> Foldable.any computedScaling (TokenR.scaling r) || copiesPermanent r
  ReplacementEffect.TurnUpR {} -> False
  ReplacementEffect.AttachR {} -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False
  -- Instead-effects may name the row's own source, DestructionRewrite.RunEffects'
  -- answer.
  ReplacementEffect.UntapR (UntapR.MkUntapR _ _ rewrite) -> case rewrite of
    UntapRewrite.RunEffects _ -> True
    UntapRewrite.RemoveStunCounter -> False
    UntapRewrite.RemoveCounterToUntap _ -> False
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ (LifeLossRewrite.Scaled scaling)) -> computedScaling scaling
  -- Enduring Angel transforms the row's own source, so two such rows leave
  -- different boards: DestructionRewrite.UmbraArmor's answer.
  ReplacementEffect.LifeLossR (LifeLossR.MkLifeLossR _ (LifeLossRewrite.TransformSourceOrLose _)) -> True
  ReplacementEffect.LifeLossR {} -> False
  ReplacementEffect.LifeGainR (LifeGainR.MkLifeGainR _ _ (LifeGainRewrite.Scaled scaling)) -> computedScaling scaling
  ReplacementEffect.LifeGainR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.InstructionR r -> instructionRewriteReadsSource (InstructionR.rewrite r)
  ReplacementEffect.DieRollR {} -> False
  ReplacementEffect.PerformerR r -> instructionRewriteReadsSource (PerformerR.rewrite r)
  ReplacementEffect.ManaR {} -> False
  -- CR 113.7: the effects run with the candidate's source as theirs, so one
  -- naming its source reaches a different object under each.
  ReplacementEffect.GameLossR {} -> True
  ReplacementEffect.CounteringR {} -> True
  -- The arrangement reads no source; the effects are GameLossR's.
  ReplacementEffect.PlaneswalkR (PlaneswalkR.MkPlaneswalkR _ _ PlaneswalkRewrite.ArrangeTopTwo) -> False
  ReplacementEffect.PlaneswalkR (PlaneswalkR.MkPlaneswalkR _ _ (PlaneswalkRewrite.RunEffects _)) -> True
  ReplacementEffect.PhaseR (PhaseR.MkPhaseR _ PhaseRewrite.Skip) -> False
  -- The effects run from the row's source, GameLossR's answer.
  ReplacementEffect.PhaseR (PhaseR.MkPhaseR _ (PhaseRewrite.MaySkipFor _)) -> True

-- CR 614.1a: the effects a damage rewrite runs in the damage's place, its "If
-- you can't" among them.
runInstead :: Rewrite -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
runInstead rewrite = case rewrite of
  DamageRewrite.RunEffects effects ifCant -> effects <> ifCant
  _ -> Seq.empty

-- Is a count of arrival counters (ZoneChangeR.counters) read against the row
-- rather than printed as a number?
computedCounters :: ZoneChangeR.ZoneChangeR effect -> Bool
computedCounters r = case ZoneChangeR.counters r of
  Nothing -> False
  Just (WithCounters.MkWithCounters counts) -> Foldable.any (\count -> case count of Quantity.Type.Literal _ -> False; _ -> True) counts

instructionRewriteReadsSource :: InstructionRewrite.InstructionRewrite -> Bool
instructionRewriteReadsSource rewrite = case rewrite of
  InstructionRewrite.Scaled scaling -> computedScaling scaling
  InstructionRewrite.DrawInstead -> False
  InstructionRewrite.RollD20Instead -> False
  InstructionRewrite.PerformFirst _ -> False
  InstructionRewrite.SetTo _ -> False
  -- Retriever Phoenix's "return this card" names the row's own source, so two
  -- Phoenixes in one graveyard return different cards: dredge's answer.
  InstructionRewrite.ReturnSourceInstead -> True

-- CR 616.1: the affected object's controller (or its owner if it has none), or
-- the affected player, chooses one to apply. Anything not elided below prompts.
--
-- TWO ELISIONS, both of them choices the rules make indistinguishable:
--
--   * ONE candidate -- there is nothing to choose.
--   * several candidates INDISTINGUISHABLE -- each still gets its own CR 614.5
--     opportunity, so every order produces the same board. Only the PROMPT is
--     elided, never an application.
--
-- Indistinguishable is `interchangeable` below: equal in `effect` and in CR
-- 614.3's `lifetime`, plus -- for the effects whose application READS the
-- applying candidate -- equal in CR 109.5's "you". Candidates equal in `effect`
-- can still differ in `source` and in `controller`, so "equal in `effect`"
-- implies "every order yields the same board" only for effects that apply the
-- same way whoever is applying them. readsApplier is the classification that
-- separates those two.
--
-- `lifetime` is folded in UNCONDITIONALLY, and for a reason that has nothing to
-- do with how an effect applies: `consume` spends the row that applied and
-- leaves the rest standing, so two rows differing in when they die or how often
-- they may fire leave DIFFERENT boards behind whichever way round they are
-- taken. CR 614.10a says so outright for the case that reaches it -- "one effect
-- will be satisfied in skipping the first occurrence, while the other will remain
-- until another occurrence can be skipped" -- and Brine Elemental's Expiry.Never
-- skip beside Savor the Moment's Expiry.AtCleanup one is that case, two PhaseR
-- rows equal in every other field. Two rows alike in `lifetime` are still elided:
-- spending either leaves a store of the same shape.
--
-- Folding `controller` in UNCONDITIONALLY would be sound as well, and wrong the
-- other way: two Rest in Peace under different controllers exile the same card
-- to the same zone whichever applies, so asking about them would raise a
-- question the rules leave nothing to decide.
--
-- `source` is folded in CONDITIONALLY, by `readsSource` above and `movesTo` and
-- `linkedSource` below, for the reason
-- `controller` is: unconditionally would ask about two Rest in Peace that exile
-- the same card to the same zone whichever applies.
--
-- `rider` is folded in UNCONDITIONALLY, `lifetime`'s reason: CR 615.5's
-- additional effect runs only for the row that applied, so Test of Faith beside
-- Healing Salve gives counters under one answer and none under the other. Bar its
-- `source` and the self slot naming it, which `observedSource` asks about.
--
-- `origin` is NOT such a hole: highestBucket has already partitioned by bucket,
-- and CR 616.1a's bucket is exactly an origin of SelfReplacement, so every
-- candidate reaching this comparison shares one origin.
choose :: GameState.GameState -> ProposedEvent.ProposedEvent -> [ReplacementCandidate.ReplacementCandidate] -> Game.Type.Game (Maybe ReplacementCandidate.ReplacementCandidate)
choose gs event candidates = case candidates of
  [] -> pure Nothing
  first : _ ->
    if interchangeable gs candidates
      then pure (Just first)
      else case chooserOf gs event of
        -- No chooser: the affected object is gone. Apply the canonical first
        -- rather than prompt nobody -- and in particular make no choice on behalf
        -- of a player who is not there to make it.
        Nothing -> pure (Just first)
        Just pid -> do
          let decider = Decide.deciderFor pid gs
          answer <- Game.choose (Prompt.ChooseReplacement decider pid (fmap entryOf candidates))
          -- Reject-not-repair, as payment and Engine.permute already do: an
          -- out-of-range index leaves the canonical first standing rather than
          -- dropping the event or crashing.
          pure (Just (at candidates answer first))

-- `choose`'s elision: whether every order of these candidates yields the same
-- board, so CR 616.1 leaves nothing to ask. True of none or one.
interchangeable :: GameState.GameState -> [ReplacementCandidate.ReplacementCandidate] -> Bool
interchangeable gs candidates = Foldable.null (drop 1 (distinguishable gs candidates)) || oneSentenceOfChoices candidates

-- The first of each class of candidates alike in all their application can show.
distinguishable :: GameState.GameState -> [ReplacementCandidate.ReplacementCandidate] -> [ReplacementCandidate.ReplacementCandidate]
distinguishable gs =
  let -- What two candidates must agree on to be interchangeable here.
      distinguishing c =
        ( ReplacementCandidate.effect c,
          ReplacementCandidate.lifetime c,
          -- CR 616.1e: rebound's exile of a spell and its Adventure's are one
          -- effect but for what follows. Proved by the cr-616-1e-stomp-exiled-*
          -- scenarios.
          ReplacementCandidate.spellExile c,
          if readsApplier (ReplacementCandidate.effect c)
            then ReplacementCandidate.controller c
            else Nothing,
          -- `readsSource`'s half of the same test: CR 702.52a's dredge returns
          -- the row's own source, so two dredgers in one graveyard are two
          -- different boards and the drawer is asked which.
          if readsSource (ReplacementCandidate.effect c) || observedSource gs c
            then Just (ReplacementCandidate.source c)
            else Nothing,
          -- CR 608.2h: two rows equal but for the choices they baked (two
          -- Avacyn, Guardian Angel shields) match different sources. The
          -- installing resolution counts only through what it armed to watch
          -- its shield (`watchingShield`).
          fmap (\choices -> choices {SourceChoices.resolution = Nothing}) (ReplacementCandidate.choices c),
          watchingShield gs c,
          movesTo gs c,
          placedCounters gs c,
          performedSlots c,
          linkedSource gs c,
          fmap (\rider -> (PreventionRider.effects rider, Map.delete Binding.triggerSource (PreventionRider.targets rider), PreventionRider.controller rider)) (ReplacementCandidate.rider c)
        )
   in ListUtils.nubOrdOn distinguishing

-- CR 614.9: where a printed redirection would move the damage, so that two
-- Pariahs on one creature are no choice and two on different creatures are.
-- Proved by the scenarios two-pariahs-ask-which-enchanted-creature-takes-the-damage
-- and two-pariahs-on-one-creature-ask-nothing.
movesTo :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Maybe Recipient.Recipient
movesTo gs c = case damageRewriteOf c of
  Just (DamageRewrite.RedirectMatching filter_) -> printedDestination gs c filter_
  _ -> Nothing

-- CR 616.1: what an entry row reading its own source's measure or counters
-- places, so that two Bloodspore Thrinaxes of different counts beside a Doubling
-- Season are a choice and two alike are not. Proved by the scenarios
-- cr-616-1-two-bloodspore-thrinaxes-beside-doubling-season-ask-which-is-doubled
-- and two-blues-with-different-counters-beside-doubling-season-ask-which-is-doubled.
placedCounters :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) (Maybe Integer)
placedCounters gs c = case ReplacementCandidate.effect c of
  ReplacementEffect.EntryR (EntryR.MkEntryR _ rewrite) ->
    let viewOf = enteringViewOf gs
        -- An amount read off the entering permanent is one number under either.
        placed quantity = if measuresSource quantity then entryAmount viewOf gs c (ReplacementCandidate.source c) quantity else Nothing
     in fmap placed (rewriteCounters (kindsAmong viewOf gs c) rewrite)
  _ -> Map.empty

-- CR 601.2c: what the slots its performed effects read hold, for a row whose
-- installing resolution bound them. Proved by the scenarios
-- two-proxy-strikes-on-one-creature-ask-which-victim-is-destroyed and
-- two-words-of-war-activations-ask-which-target-is-damaged.
performedSlots :: ReplacementCandidate.ReplacementCandidate -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
performedSlots c = Map.restrictKeys (ReplacementCandidate.slots c) (slotsNamed (performedEffects c))

-- The effects applying this row runs itself, beside its rewrite: those run in
-- the damage's or the draw's place, or beside a zone change.
performedEffects :: ReplacementCandidate.ReplacementCandidate -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
performedEffects c = case ReplacementCandidate.effect c of
  ReplacementEffect.ZoneChangeR r -> ZoneChangeR.riders r
  ReplacementEffect.DrawR (DrawR.MkDrawR _ _ _ _ _ (DrawRewrite.RunEffects _ effects)) -> effects
  _ -> foldMap runInstead (damageRewriteOf c)

slotsNamed :: Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Set.Set SlotName.SlotName
slotsNamed = foldMap (Mentions.effectNames Mentions.slotReads (const mempty) (Mentions.grantedAbilityNames Mentions.slotReads (const mempty)))

-- CR 607.2b: this row's source, where the source can read what the row does as
-- linked to it: the card a redirect into exile exiles (Step.exiledByAfter), or
-- the cards and counters its performed effects move. Gisa returns only what her
-- own effect exiled, and Stone of Erech reads nothing of its.
linkedSource :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Maybe ObjectId.ObjectId
linkedSource gs c =
  let source = ReplacementCandidate.source c
      performs = not (Foldable.null (performedEffects c))
      exiles = case ReplacementCandidate.effect c of
        ReplacementEffect.ZoneChangeR r -> ZoneChangeR.destination r == Zone.Exile
        _ -> False
   in if ((exiles || performs) && LinkReaders.readsOwnExiles gs source) || (performs && LinkReaders.readsOwnLinks gs source)
        then Just source
        else Nothing

-- CR 603.7 / 616.1: the delayed "when it regenerates this way" abilities
-- (with their sources, CR 603.7e controllers and what the slots they read hold)
-- the resolution that installed this row armed, which only this row's
-- application fires. Two Skeleton Scavengers shields one player activated
-- compare equal, so either order leaves the same board; Matopi Golem's own shield beside a Resuscitate-granted
-- one does not, nor do two whose triggers different players control (CR
-- 603.3b). Proved by
-- matopi-golem-regenerated-by-a-granted-shield-gets-no-counter,
-- skeleton-scavengers-asks-which-shield-when-two-players-activated-it and
-- soldevi-sentry-asks-which-shield-when-they-name-different-opponents.
watchingShield :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> [(TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card), ObjectId.ObjectId, PlayerId.PlayerId, Map.Map SlotName.SlotName Binding.Type.Binding)]
watchingShield gs c = case ReplacementCandidate.choices c >>= SourceChoices.resolution of
  Nothing -> []
  Just resolution ->
    let watches entry =
          SourceChoices.resolution (DelayedTrigger.choices entry) == Just resolution
            && TriggeredAbility.condition (DelayedTrigger.ability entry) == TriggerCondition.SelfRegenerates
        slotsRead = Mentions.triggeredAbilityNames Mentions.slotReads (const mempty) (Mentions.grantedAbilityNames Mentions.slotReads (const mempty)) . DelayedTrigger.ability
     in List.sort
          ( fmap
              (\entry -> (DelayedTrigger.ability entry, DelayedTrigger.source entry, DelayedTrigger.controller entry, Map.restrictKeys (DelayedTrigger.bindings entry) (slotsRead entry)))
              (filter watches (Foldable.toList (StoredEffects.delayedTriggers (GameState.stored gs))))
          )

-- Does which of two rows alike in `effect` applied show through this one's source?
-- Two Mending Hands leave no trace of it, so they are not a choice.
--
-- A rider runs with the row's source as CR 113.7's, and a source still in the game
-- can be told apart (two Vengeful Archons' damage, one with lifelink); a spell CR
-- 400.7 has replaced cannot (two Test of Faith). And CR 615.13's "this way" reads
-- it for a delayed trigger of that source yet to fire or resolve (Sacred Boon
-- beside Healing Salve); one already resolved reads nothing more, and Heal's
-- draw never did.
observedSource :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Bool
observedSource gs c =
  let source = ReplacementCandidate.source c
      stackedReader oid = case fmap Object.source (Game.lookupObject oid gs) of
        Just (Source.OfTrigger triggered) -> TriggeredAbilitySource.source triggered == source && Mentions.readsPrevention (TriggeredAbilitySource.ability triggered)
        _ -> False
   in (Maybe.isJust (ReplacementCandidate.rider c) && Maybe.isJust (Game.lookupObject source gs))
        || Foldable.any (\entry -> DelayedTrigger.source entry == source && Mentions.readsPrevention (DelayedTrigger.ability entry)) (StoredEffects.delayedTriggers (GameState.stored gs))
        || Foldable.any stackedReader (Game.allStacks gs)

-- CR 614.1c: Booby Trap's "as this artifact enters, choose an opponent and a
-- card name" is ONE replacement effect, written as one row per choice, as is
-- Psychic Paper's "as this Equipment becomes attached to a creature, choose a
-- creature card name and a creature type". Rows
-- that each record a choice of the object's controller alone, from one
-- source, commute -- every order leaves the same answers open -- so CR 616.1 has
-- no order to ask. The rows of two separate "as this enters, choose" sentences
-- would be elided too; MTGJSON AtomicCards, regex for two such sentences on one
-- face, 2026-10-24, no hit.
--
-- CR 113.2c: Banner of Kinship's "choose a creature type" and "enters with a
-- counter ... of the chosen type" share a paragraph, so one ability, written as
-- a choice row and then a counter row. The choice goes first, or the count reads
-- no type; a counter row reading no choice makes the same order unobservable.
oneSentenceOfChoices :: [ReplacementCandidate.ReplacementCandidate] -> Bool
oneSentenceOfChoices candidates = case candidates of
  [] -> False
  first : rest ->
    recordsAChoice (ReplacementCandidate.effect first)
      && Foldable.all (\c -> recordsAChoice (ReplacementCandidate.effect c) || placesCounters (ReplacementCandidate.effect c)) rest
      && Foldable.all ((== ReplacementCandidate.source first) . ReplacementCandidate.source) rest

-- Whether a row's whole work is placing counters as its object enters.
placesCounters :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
placesCounters effect = case effect of
  ReplacementEffect.EntryR (EntryR.MkEntryR _ (EntryRewrite.WithCounters {})) -> True
  ReplacementEffect.EntryR (EntryR.MkEntryR matching (EntryRewrite.InOrder _ rewrites)) -> Foldable.all (placesCounters . ReplacementEffect.EntryR . EntryR.MkEntryR matching) rewrites
  _ -> False

-- CR 616.1 / 101.4c: what an entry row reads and changes outside its own
-- object, the pools Event.orderEntries compares to decide whether the order
-- two members apply in can be seen. A pool is the battlefield, the graveyards,
-- exile, the hands, the life totals, or everything else (this turn's damage,
-- the stack, counters on other permanents, what static abilities give them).
data EntryPool = OnBattlefield | InGraveyards | InExile | InHands | LifeTotals | Elsewhere
  deriving (Eq, Ord, Show, Enum, Bounded)

-- `removes` spends from a pool and `adds` puts into one; `records` is what the
-- row's result or its offer depends on, other than a pool it only spends from,
-- and `ownRecords` the part of it confined to what the row's controller
-- controls or owns ("you control", "your graveyard").
-- `shared` is the part of `removes` another seat's member can spend from
-- too: not a sacrifice's battlefield, since a player sacrifices only their own
-- permanents (CR 701.21a). `takes` is the permanents the row can take off the
-- battlefield, every one where it runs a card's effects that do more than
-- choose (Ixidron turns them face down), and `strips` those it can take
-- counters from: what a row of a permanent already there is judged by
-- (`outsideChanged`).
data EntryAccess = MkEntryAccess
  { removes :: Set.Set EntryPool,
    adds :: Set.Set EntryPool,
    records :: Set.Set EntryPool,
    ownRecords :: Set.Set EntryPool,
    shared :: Set.Set EntryPool,
    takes :: Set.Set ObjectId.ObjectId,
    strips :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Show)

instance Semigroup EntryAccess where
  MkEntryAccess r a c y o t s <> MkEntryAccess r' a' c' y' o' t' s' = MkEntryAccess (r <> r') (a <> a') (c <> c') (y <> y') (o <> o') (t <> t') (s <> s')

instance Monoid EntryAccess where
  mempty = MkEntryAccess Set.empty Set.empty Set.empty Set.empty Set.empty Set.empty Set.empty

-- Every pool read and changed: a row whose work is a card's own effects.
touchesEverything :: EntryAccess
touchesEverything = let every = Set.fromList [minBound .. maxBound :: EntryPool] in mempty {removes = every, adds = every, records = every, shared = every}

-- Every pool read: an opponent's choice, or a condition of the board.
seeingEverything :: EntryAccess
seeingEverything = mempty {records = records touchesEverything}

-- CR 616.1 with CR 101.4c: whether applying `first`'s row before `second`'s
-- can leave a different board or different legal choices than the reverse:
-- `first` changes a pool `second` records, or, from another seat, a pool
-- `second` records of its own controller's that `first` can reach (`shared`)
-- or adds to: a sacrifice spends only its own seat's permanents (CR 701.21a,
-- Thunder-Thrash Elder beside a teammate's Frontier Mastodon), though one that
-- can take a static ability's source adds to `Elsewhere` (CR 611.3a). Two members
-- spending from one pool commute when one seat makes both choices
-- (Thunder-Thrash Elder beside Gorger Wurm), though not a sacrifice of
-- "each" one, which is no choice (Sheltered Valley); between two seats the first takes
-- its pick first from a pool both can spend from. What `first` adds to a pool
-- `second` spends from is no candidate for it (CR 614.13a). Or `first` can
-- change what a permanent already there does to `second`'s entry (`changedBy`).
entryConflicts :: EntryMember -> EntryMember -> Bool
entryConflicts firstMember secondMember =
  let seat = memberSeat firstMember
      first = memberAccess firstMember
      otherSeat = memberSeat secondMember
      second = memberAccess secondMember
      meets x y = not (Set.null (Set.intersection x y))
      reaching = if seat == otherSeat then removes first else shared first
   in meets (removes first <> adds first) (records second)
        || meets (reaching <> adds first) (ownRecords second)
        || (seat /= otherSeat && meets (shared first) (removes second))
        || changedBy secondMember first

-- What an entry row touches (`EntryAccess`), read against the board it would
-- enter: a copy entry (CR 707.5) records its domain and may take on any
-- battlefield permanent's entry rows, so it touches what those touch
-- (Copy Enchantment copying Sigarda's Splendor beside Phyrexian Processor).
-- A choice its own controller makes from options no pool limits touches
-- nothing: the same player answers it in either order. An opponent's
-- choice records everything, since it is made seeing the board. A sacrifice
-- by `seat` for `oid` that can take a permanent with a static ability also
-- changes the state of the permanents it affects (`Elsewhere`), another
-- seat's included (Thunder-Thrash Elder devouring Goblin King beside a
-- teammate's Frontier Mastodon). `counting` is what a count of counters reads.
entryAccess :: (Quantity.Type.Quantity -> EntryAccess) -> GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> EntryAccess
entryAccess counting gs seat oid =
  let row onCopy effect = case effect of
        ReplacementEffect.EntryR (EntryR.MkEntryR _ rewrite) -> go onCopy rewrite
        _ -> mempty
      -- The entering object's own copy entry also takes on what it could copy;
      -- a copy entry among those rows looks at the same battlefield, so it adds
      -- only its look.
      asEntering copy = looking copy <> foldMap (\copied -> foldMap (row looking . snd) (Projection.replacementsOf Zone.Battlefield copied gs)) (copiable copy)
      looking copy = case AsCopy.among copy of
        CopyDomain.InZone Zone.Battlefield -> reading [OnBattlefield]
        _ -> touchesEverything
      copiable copy = case AsCopy.among copy of
        CopyDomain.InZone Zone.Battlefield -> GameState.battlefield gs
        _ -> Set.empty
      go onCopy rewrite = case rewrite of
        EntryRewrite.InOrder _ rewrites -> foldMap (go onCopy) rewrites
        EntryRewrite.AsCopy copy -> onCopy copy
        EntryRewrite.ChoiceOf _ -> mempty
        EntryRewrite.ChoiceByCoinFlip _ -> mempty
        EntryRewrite.ChooseQuality PlayerRelation.You _ -> mempty
        EntryRewrite.ChooseQuality {} -> seeingEverything
        EntryRewrite.ChoosePlayer {} -> mempty
        EntryRewrite.ChooseCardNames _ -> seeingEverything
        EntryRewrite.WithCounters counters -> countsFrom (Just counters)
        EntryRewrite.ChoiceOfCounters choice -> countsFrom (Just (ChoiceOfCounters.from choice))
        -- The kinds are read as a count of the permanents bearing them is.
        EntryRewrite.WithCounterOfEachKind among -> counting (countAmong among Aggregation.Members)
        EntryRewrite.EntersWith with -> countsFrom (EntersWith.counters with)
        EntryRewrite.UnderControlOf _ -> mempty
        EntryRewrite.ActOnPermanents (ActOnPermanents.MkActOnPermanents criterion _ _ act extent _) ->
          let acting = case act of
                EntryAct.Sacrifice _ -> sacrificing criterion
                EntryAct.RemoveCounters -> removingCounters criterion
           in acting <> chosenBy extent
        EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter _ criterion PayToEnterBy.Sacrificing) -> sacrificing criterion
        -- Only the row's controller's own hand, so no other seat spends from it.
        EntryRewrite.PayToEnter (PayToEnter.MkPayToEnter _ _ PayToEnterBy.MayDiscarding) -> (spending [InHands] [InGraveyards]) {shared = Set.empty}
        EntryRewrite.ExileFromGraveyard _ -> spending [InGraveyards] [InExile]
        EntryRewrite.EntersAttachedTo _ -> reading [OnBattlefield]
        EntryRewrite.Riot -> mempty
        EntryRewrite.ReadAhead -> mempty
        EntryRewrite.Unleash -> mempty
        EntryRewrite.Sunburst -> mempty
        EntryRewrite.ModularSunburst -> mempty
        EntryRewrite.Bloodthirst _ -> reading [Elsewhere]
        EntryRewrite.RevealAnyNumber _ -> reading [InHands]
        EntryRewrite.Tribute _ -> seeingEverything
        EntryRewrite.Compleated _ -> mempty
        EntryRewrite.EntersTapState _ -> mempty
        EntryRewrite.Prepared -> mempty
        EntryRewrite.EntersAttacking -> reading [OnBattlefield]
        EntryRewrite.OrTapped orTapped ->
          let paid = case OrTapped.price orTapped of
                EntryPrice.PayLife _ -> spending [LifeTotals] []
                EntryPrice.Reveal _ -> reading [InHands]
                EntryPrice.Behold _ -> reading [OnBattlefield, InHands]
                EntryPrice.ReturnToHand filter_ -> leaving InHands (controlledOnEntry seat filter_ gs)
                EntryPrice.PutExiledIntoGraveyard _ -> spending [InExile] [InGraveyards]
           in paid <> foldMap conditionAccess (OrTapped.unless orTapped) <> countsFrom (OrTapped.counters orTapped)
        EntryRewrite.PayAnyLife _ -> spending [LifeTotals] []
        EntryRewrite.EntersTransformed -> mempty
        EntryRewrite.RunEffects EntryRun.AsEnters effects -> touchesEverything {takes = if Foldable.all Children.choosesOnly effects then Set.empty else GameState.battlefield gs}
        -- Runs once the whole batch has entered.
        EntryRewrite.RunEffects EntryRun.ThenByPutter _ -> mempty
      reading pools = mempty {records = Set.fromList pools}
      spending from to = mempty {removes = Set.fromList from, adds = Set.fromList to, shared = Set.fromList from}
      sacrificing criterion = leaving InGraveyards (sacrificeCandidatesOnEntry seat oid criterion gs)
      -- A removal takes counters off any player's permanents, which can change
      -- what those permanents are, and what it can take depends on which are
      -- still there (Sin, Unending Cataclysm beside Thunder-Thrash Elder).
      removingCounters criterion =
        let carrying = Map.keysSet (countersOnEntry seat oid criterion gs)
         in reading [OnBattlefield] <> if Set.null carrying then mempty else (spending [Elsewhere] [OnBattlefield]) {strips = carrying}
      -- CR 616.1: "each" chooses nothing, so its result records its
      -- controller's battlefield, which a same-seat member spending first
      -- changes and no later answer restores (Sheltered Valley beside
      -- Scorched Ruins).
      chosenBy extent = case extent of
        EntryExtent.AnyNumber -> mempty
        EntryExtent.EveryMatching -> mempty {ownRecords = Set.singleton OnBattlefield}
      -- The row's controller's own permanents leaving for `to`, taking any static
      -- abilities they had with them.
      leaving to candidates =
        let statics = do
              Monad.guard (not (Foldable.all (Foldable.null . flip Projection.staticAbilitiesOf gs) candidates))
              [Elsewhere]
         in (spending [OnBattlefield] [to]) {adds = Set.fromList (to : statics), shared = Set.empty, takes = Set.fromList candidates}
      countsFrom :: Maybe WithCounters.WithCounters -> EntryAccess
      countsFrom = foldMap (foldMap counting . WithCounters.counters)
   in row asEntering

-- A member's own count of counters, other than a printed number, reads the
-- board (Banner of Kinship).
ownCount :: Quantity.Type.Quantity -> EntryAccess
ownCount quantity = case quantity of
  Quantity.Type.Literal _ -> mempty
  _ -> seeingEverything

-- A count in a row of something already there: what it reads elsewhere than
-- the battlefield, whose permanents and their measures `outsideChanged`
-- evaluates.
outsideCount :: Quantity.Type.Quantity -> EntryAccess
outsideCount quantity = case quantity of
  Quantity.Type.Count (Count.Type.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield _)) criterion aggregation) ->
    let measured counted = Const.Const $ case counted of
          Quantity.Type.Measure _ -> mempty
          _ -> quantityAccess counted
     in filterAccess criterion <> Const.getConst (Children.aggregationChildren accessChildren {Children.member = measured} aggregation)
  _ -> quantityAccess quantity

-- What a condition (CR 614.1d's "unless") reads, as entry pools: a count of a
-- zone records that zone, confined to the reader's own where the count is of
-- what it controls or owns; a count of the turn's moves records the zone they
-- leave or enter, confined likewise; a count of players records only what its
-- aggregation reads (a life total); a fact of the turn or of the cast no entry
-- changes (whose turn it is, a kicker paid, a spell cast, attackers declared)
-- records nothing, nor do life totals and life changes, which a condition reads
-- as the event began (Game.lifeAsEntryBegan); any other quantity, or a count of
-- anything else, records every pool.
conditionAccess :: Condition.Type.Condition -> EntryAccess
conditionAccess =
  (\access -> access {records = Set.delete LifeTotals (records access)})
    . Const.getConst
    . Children.conditionChildren
      Children.conditionLeaves
        { Children.conditionQuantity = Const.Const . quantityAccess,
          Children.conditionNested = Const.Const . conditionAccess
        }

quantityAccess :: Quantity.Type.Quantity -> EntryAccess
quantityAccess quantity =
  let nested = Const.getConst (Children.quantityChildren accessChildren quantity)
   in case quantity of
        Quantity.Type.Count (Count.Type.MkCount over criterion aggregation) ->
          zoneAccess over criterion <> filterAccess criterion <> Const.getConst (Children.aggregationChildren accessChildren aggregation)
        Quantity.Type.Literal _ -> nested
        Quantity.Type.Arithmetic _ -> nested
        Quantity.Type.AtMost _ -> nested
        Quantity.Type.InSlot _ -> nested
        Quantity.Type.IsActivePlayer _ -> nested
        Quantity.Type.TurnsBegun _ _ -> nested
        Quantity.Type.TurnIs _ -> nested
        Quantity.Type.TimesPaid _ -> nested
        Quantity.Type.CastUsing _ -> nested
        Quantity.Type.ManaSpent _ -> nested
        Quantity.Type.AttackersDeclaredThisTurn _ -> nested
        Quantity.Type.AttackersDeclaredThisCombat -> nested
        Quantity.Type.LifeTotal _ -> mempty {records = Set.singleton LifeTotals}
        Quantity.Type.LifeChanged _ -> mempty {records = Set.singleton LifeTotals}
        -- Every other quantity is read as reading every pool, the answer that asks.
        _ -> seeingEverything

filterAccess :: Filter.Type.Filter Keyword.Type.Keyword -> EntryAccess
filterAccess = Const.getConst . Children.filterChildren accessChildren

-- A nested filter's or quantity's reads; a scope other than a count's own
-- records every pool.
accessChildren :: Children.Children Keyword.Type.Keyword (Const.Const EntryAccess)
accessChildren =
  (Children.descendingQuantities (Const.Const . quantityAccess))
    { Children.connective = Const.Const . filterAccess,
      Children.nest = Const.Const . filterAccess,
      Children.scope = const (Const.Const seeingEverything)
    }

-- The pool a count's scope reaches, with the state of its members
-- (`Elsewhere`): its controller's own where the count is of permanents it
-- controls or of its own zone. A count of the turn's moves reaches the zone
-- an entry row's move spends from or adds to, its controller's own where the
-- mover is (Putrid Pals); of players, nothing where the filter asks nothing of
-- them (Morphic Pool).
zoneAccess :: Scope.Scope Keyword.Type.Keyword -> Filter.Type.Filter Keyword.Type.Keyword -> EntryAccess
zoneAccess over criterion =
  let moves zone
        | controlledByYou criterion = mempty {ownRecords = Set.singleton (poolOf zone)}
        | otherwise = mempty {records = Set.singleton (poolOf zone)}
      asksNothing predicate = case predicate of
        Filter.Type.And conjuncts -> Foldable.all asksNothing conjuncts
        _ -> False
      controlledByYou predicate = case predicate of
        Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You) -> True
        Filter.Type.And conjuncts -> Foldable.any controlledByYou conjuncts
        _ -> False
      poolOf zone = case zone of
        Zone.Battlefield -> OnBattlefield
        Zone.Graveyard -> InGraveyards
        Zone.Exile -> InExile
        Zone.Hand -> InHands
        Zone.Library -> Elsewhere
        Zone.Stack -> Elsewhere
        Zone.Command -> Elsewhere
        Zone.Ante -> Elsewhere
   in case over of
        Scope.InZone (InZone.MkInZone zone player) ->
          let pools = Set.fromList [poolOf zone, Elsewhere]
              yours = case zone of
                Zone.Battlefield -> controlledByYou criterion
                _ -> player == PlayerRef.Relative PlayerRelation.You
           in if yours
                then mempty {ownRecords = pools}
                else mempty {records = pools}
        Scope.InHistory shape -> case shape of
          EventShape.MovedBetween moved -> moves (MovedBetween.from moved)
          EventShape.MovedFrom zone -> moves zone
          EventShape.CardArrivedIn arrived -> moves (CardArrivedIn.to arrived)
          EventShape.Sacrificed -> moves Zone.Battlefield
          EventShape.SpellCast _ -> mempty
          EventShape.AttackerDeclared _ -> mempty
          EventShape.TappedToPay -> mempty
          EventShape.TurnedFaceUp -> mempty
          EventShape.CountersMoved -> seeingEverything
          EventShape.SourceDealtDamage _ -> seeingEverything
          EventShape.PermanentDealtDamage -> seeingEverything
          EventShape.Countered _ -> mempty
          EventShape.Destroyed _ -> moves Zone.Battlefield
        Scope.OverPlayers _
          | asksNothing criterion -> mempty
        _ -> seeingEverything

-- What a member entering the battlefield touches through its entry rows
-- (`entryAccess`), Nothing where it carries none. A printed row's condition
-- (CR 614.1d's "unless") is read again as each member applies, so another
-- member can change it: a conditioned row records what its condition reads
-- (`conditionAccess`), whether or not it is live on the board before the batch
-- (Sunpetal Grove beside Thunder-Thrash Elder devouring Alice's only Forest).
entryMemberAccess :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe EntryAccess
entryMemberAccess gs seat oid = case ownEntryRows gs oid of
  [] -> Nothing
  rows -> Just (foldMap (\(effect, condition) -> entryAccess ownCount gs seat oid effect <> foldMap conditionAccess condition) rows)

-- The entry rows a member carries: those live on the board before the batch,
-- then the conditioned printed ones, each with its condition.
ownEntryRows :: GameState.GameState -> ObjectId.ObjectId -> [(ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)), Maybe Condition.Type.Condition)]
ownEntryRows gs oid =
  let isEntry effect = case effect of
        ReplacementEffect.EntryR _ -> True
        _ -> False
      live = filter isEntry (fmap snd (Projection.replacementsOf Zone.Battlefield oid gs))
      conditioned = do
        pr <- PC.replacementEffects (Projection.project oid gs)
        Monad.guard (Projection.functionsFromZoneOfRow Zone.Battlefield pr)
        Monad.guard (isEntry (PrintedReplacement.effect pr))
        Just condition <- [PrintedReplacement.condition pr]
        pure (PrintedReplacement.effect pr, Just condition)
   in fmap (\effect -> (effect, Nothing)) live <> conditioned

-- One member of a batch entering together, as Event.orderEntries weighs it: the
-- player it enters under, what its entry touches, whether any row applies to it
-- as it enters, and whether an access can change what the rows of permanents
-- already there do to it.
data EntryMember = MkEntryMember
  { memberSeat :: PlayerId.PlayerId,
    memberAccess :: EntryAccess,
    memberCarries :: Bool,
    changedBy :: EntryAccess -> Bool
  }

-- CR 614.12: the members of a batch, each with its own entry rows
-- (`entryMemberAccess`) and those that "come from other sources" (Master
-- Biomancer), read as if it had entered. `arriving` is everything entering in
-- the event, whose own rows reach none of it.
--
-- The second half is skipped where nothing on the board writes such a row,
-- which is almost every board.
entryMembers :: GameState.GameState -> Set.Set ObjectId.ObjectId -> [(ObjectId.ObjectId, PlayerId.PlayerId)] -> Map.Map ObjectId.ObjectId EntryMember
entryMembers gs arriving seated =
  let outside = outsideReaches gs arriving
      alone (oid, seat) =
        let own = entryMemberAccess gs seat oid
            rows = if outside then (let board = boardEntering gs arriving seat oid in fmap fst (outsideRows arriving kinds board oid board)) else []
            kinds = foldMap (entryCounterKinds (const Set.empty) . fst) (ownEntryRows gs oid)
            pools = foldMap (entryAccess outsideCount gs seat oid . ReplacementCandidate.effect) rows
         in ( oid,
              MkEntryMember
                { memberSeat = seat,
                  memberAccess = Maybe.fromMaybe mempty own <> pools,
                  memberCarries = Maybe.isJust own || not (Foldable.null rows),
                  changedBy = \access -> outside && outsideChanged arriving kinds oid (boardEntering gs arriving seat oid) access
                }
            )
      members = Map.fromList (fmap alone seated)
      -- A row that applies only once another member has acted.
      reached oid member =
        member {memberCarries = memberCarries member || Foldable.any (changedBy member . memberAccess) (Map.delete oid members)}
   in if outside then Map.mapWithKey reached members else members

-- Whether any row of the board, but for the arriving objects' own, could apply
-- to a permanent entering beside it: an entry row or a counter-scaling one
-- (Winding Constrictor) of a general subset, a stored one included.
outsideReaches :: GameState.GameState -> Set.Set ObjectId.ObjectId -> Bool
outsideReaches gs arriving =
  let general effect = case effect of
        ReplacementEffect.EntryR (EntryR.MkEntryR matching _) -> not (Filter.confinedToSource matching)
        ReplacementEffect.CounterR (CounterR.MkCounterR pat _ _) -> not (Filter.confinedToSource (CounterPattern.onWhat pat))
        _ -> False
      printed (_, (source, _, effect)) = not (Set.member source arriving) && general effect
   in Foldable.any (general . ActiveReplacement.effect) (StoredEffects.replacements (GameState.stored gs))
        || Foldable.any printed (Projection.replacementsAffecting gs)

-- The board with `oid` materialized under `seat`, as Event.runEntry has it when
-- it collects the rows that apply.
boardEntering :: GameState.GameState -> Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState
boardEntering gs arriving seat oid =
  let entered = Game.arrivingUnder (Just seat) oid gs
      scratch = GameState.scratch entered
   in entered
        { GameState.scratch =
            scratch
              { Scratch.enteringBeside = Set.union (Set.delete oid arriving) (Scratch.enteringBeside scratch),
                Scratch.enteringSubjects = Map.insert oid Nothing (Scratch.enteringSubjects scratch),
                Scratch.enteringPutters = Map.insert oid seat (Scratch.enteringPutters scratch)
              }
        }

-- The rows of anything but the arriving objects that apply to `oid` as it
-- enters `board` (`boardEntering`), each with the counters it puts there, or
-- makes of one, by kind. `kinds` are those its own rows could place, which with
-- the outside rows' are what a counter-scaling row is offered. `lastly` answers
-- for what has left `board` (CR 608.2h).
outsideRows :: Set.Set ObjectId.ObjectId -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword) -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState -> [(ReplacementCandidate.ReplacementCandidate, Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) (Maybe Integer))]
outsideRows arriving kinds lastly oid board =
  let affecting = Projection.replacementsEntering board
      theirs candidate = case ReplacementCandidate.identity candidate of
        CandidateId.OfPermanent _ -> not (Set.member (ReplacementCandidate.source candidate) arriving)
        CandidateId.OfFloating _ -> True
      rowsOn on = filter theirs (applicable affecting (Game.withEntryDeparted on) on (ProposedEvent.WouldEnter oid))
      entries = rowsOn board
      offered = Map.fromSet (const (1 :: Natural.Type.Natural)) (kinds <> foldMap (\c -> entryCounterKinds (kindsAmong viewOf board c) (ReplacementCandidate.effect c)) entries)
      countered = board {GameState.scratch = (GameState.scratch board) {Scratch.enteringCounters = Map.singleton oid (Map.singleton Nothing offered)}}
      -- Event.Counters.placeEntryCounters' reading.
      viewOf x = Projection.viewAsEntering Projection.viewWithLastKnownAnywhere (if Maybe.isJust (Game.lookupObject x board) then board else lastly) x
      evaluated candidate = entryAmount viewOf board candidate oid
      placing candidate = case ReplacementCandidate.effect candidate of
        ReplacementEffect.EntryR (EntryR.MkEntryR _ rewrite) -> fmap (evaluated candidate) (rewriteCounters (kindsAmong viewOf board candidate) rewrite)
        ReplacementEffect.CounterR (CounterR.MkCounterR pat scaling _) ->
          foldMap (fmap (Just . toInteger . scale countered candidate scaling)) (matchingEnteringCounters countered candidate pat oid)
        _ -> Map.empty
   in fmap (\candidate -> (candidate, placing candidate)) (rowsOn countered)

-- Whether an access can change what `outsideRows` answers: one permanent it
-- takes put into a graveyard, or stripped of its counters, or all of them
-- (Master Biomancer without its counters). What a permanent's own rows do
-- outlasts it.
outsideChanged :: Set.Set ObjectId.ObjectId -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword) -> ObjectId.ObjectId -> GameState.GameState -> EntryAccess -> Bool
outsideChanged arriving kinds oid board access =
  let answer on = fmap (Bifunctor.first ReplacementCandidate.identity) (outsideRows arriving kinds board oid on)
      now = answer board
      -- As Event.runEntry has it, so a row of what died still applies
      -- (Projection.replacementsEntering).
      begun = Game.beginEntryEvent (Set.delete oid arriving) oid board
      died subjects = Foldable.foldr toGraveyard begun (subjects :: [ObjectId.ObjectId])
      toGraveyard subject g = case Game.lookupObject subject g of
        Nothing -> g
        Just obj ->
          let (fresh, left) = Game.freshObjectId (Game.removeFromZones subject g)
              card = (Object.newIncarnation obj) {Object.zone = Zone.Graveyard}
           in Game.insertIntoZone Zone.Graveyard LibraryPosition.defaultValue (Object.owner obj) fresh left {GameState.objects = Map.insert fresh card (Map.delete subject (GameState.objects left))}
      stripped subjects = board {GameState.objects = Foldable.foldr (Map.adjust (\obj -> obj {Object.counters = Map.empty})) (GameState.objects board) (subjects :: [ObjectId.ObjectId])}
      changes act subjects =
        let there = Foldable.toList (Set.difference subjects arriving)
            together = case there of
              _ : _ : _ -> [there]
              _ -> []
            groups = fmap pure there <> together
         in Foldable.any ((/= now) . answer . act) groups
   in changes died (takes access) || changes stripped (strips access)

-- The counters an entry rewrite states with their number, `kinds` reading those
-- on the permanents a Filter matches (`kindsAmong`).
rewriteCounters :: (Filter.Type.Filter Keyword.Type.Keyword -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword)) -> EntryRewrite.EntryRewrite ability effect -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Quantity.Type.Quantity
rewriteCounters kinds rewrite = case rewrite of
  EntryRewrite.WithCounters counters -> WithCounters.counters counters
  EntryRewrite.ChoiceOfCounters choice -> WithCounters.counters (ChoiceOfCounters.from choice)
  EntryRewrite.WithCounterOfEachKind among -> Map.fromSet (const (Quantity.Type.Literal 1)) (kinds among)
  EntryRewrite.EntersWith with -> foldMap WithCounters.counters (EntersWith.counters with)
  EntryRewrite.OrTapped orTapped -> foldMap WithCounters.counters (OrTapped.counters orTapped)
  EntryRewrite.InOrder _ rewrites -> foldMap (rewriteCounters kinds) rewrites
  _ -> Map.empty

-- Every kind of counter an entry row could place on what enters: the stated
-- ones and those a choice or a rule buys. None for a copy entry, which already
-- reads the battlefield (`entryAccess`), so its order is asked regardless.
-- `kinds` is `rewriteCounters`'.
entryCounterKinds :: (Filter.Type.Filter Keyword.Type.Keyword -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword)) -> ReplacementEffect.ReplacementEffect card ability effect -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword)
entryCounterKinds kinds effect =
  let plusOne = Set.singleton CounterKind.PlusOnePlusOne
      bought rewrite = case rewrite of
        EntryRewrite.ActOnPermanents acting -> foldMap Set.singleton (ActOnPermanents.kind acting)
        EntryRewrite.ExileFromGraveyard exiling -> Set.fromList (ExileFromGraveyard.kinds exiling)
        EntryRewrite.Riot -> plusOne
        EntryRewrite.Unleash -> plusOne
        EntryRewrite.Sunburst -> Set.insert (CounterKind.Named Keyword.chargeCounter) plusOne
        EntryRewrite.ModularSunburst -> plusOne
        EntryRewrite.Bloodthirst _ -> plusOne
        EntryRewrite.RevealAnyNumber _ -> plusOne
        EntryRewrite.Tribute _ -> plusOne
        EntryRewrite.ReadAhead -> Set.singleton CounterKind.Lore
        EntryRewrite.InOrder _ rewrites -> foldMap bought rewrites
        _ -> Map.keysSet (rewriteCounters kinds rewrite)
   in case effect of
        ReplacementEffect.EntryR (EntryR.MkEntryR _ rewrite) -> bought rewrite
        _ -> Set.empty

-- Whether a row's whole work is a choice its entering or attaching object's controller alone
-- makes and the object records (ObjectChoices.colors, subtype,
-- cardType, players, names, number) -- `oneSentenceOfChoices`' question.
recordsAChoice :: ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
recordsAChoice effect = case effect of
  ReplacementEffect.EntryR (EntryR.MkEntryR matching rewrite) -> case rewrite of
    EntryRewrite.ChooseQuality {} -> True
    EntryRewrite.ChoosePlayer {} -> True
    -- An opponent chooses too (Null Chamber).
    EntryRewrite.ChooseCardNames _ -> False
    -- Writes the copiable values rather than a record (CR 707.2).
    EntryRewrite.AsCopy _ -> False
    EntryRewrite.ChoiceOf _ -> False
    EntryRewrite.ChoiceByCoinFlip _ -> False
    EntryRewrite.WithCounters {} -> False
    EntryRewrite.ChoiceOfCounters _ -> False
    EntryRewrite.WithCounterOfEachKind _ -> False
    EntryRewrite.EntersWith _ -> False
    EntryRewrite.UnderControlOf _ -> False
    EntryRewrite.ActOnPermanents {} -> False
    EntryRewrite.PayToEnter {} -> False
    EntryRewrite.ExileFromGraveyard _ -> False
    EntryRewrite.EntersAttachedTo _ -> False
    EntryRewrite.Riot -> False
    EntryRewrite.ReadAhead -> False
    EntryRewrite.Unleash -> False
    EntryRewrite.Sunburst -> False
    EntryRewrite.ModularSunburst -> False
    EntryRewrite.Bloodthirst _ -> False
    EntryRewrite.RevealAnyNumber _ -> False
    EntryRewrite.Tribute _ -> False
    EntryRewrite.Compleated _ -> False
    EntryRewrite.EntersTapState _ -> False
    EntryRewrite.Prepared -> False
    EntryRewrite.EntersAttacking -> False
    EntryRewrite.OrTapped _ -> False
    -- Records the amount, but spends life to do it.
    EntryRewrite.PayAnyLife _ -> False
    EntryRewrite.EntersTransformed -> False
    EntryRewrite.RunEffects _ _ -> False
    EntryRewrite.InOrder _ rewrites -> Foldable.all (recordsAChoice . ReplacementEffect.EntryR . EntryR.MkEntryR matching) rewrites
  ReplacementEffect.ZoneChangeR {} -> False
  ReplacementEffect.DamageR {} -> False
  ReplacementEffect.DestructionR {} -> False
  ReplacementEffect.CounterR {} -> False
  ReplacementEffect.CounterLossR {} -> False
  ReplacementEffect.TokenR {} -> False
  ReplacementEffect.TurnUpR {} -> False
  ReplacementEffect.AttachR (AttachR.MkAttachR _ rewrite) -> case rewrite of
    AttachRewrite.ChooseQuality _ -> True
    AttachRewrite.AsCopy _ -> False
  ReplacementEffect.TransformR {} -> False
  ReplacementEffect.SetInMotionR {} -> False
  ReplacementEffect.UntapR {} -> False
  ReplacementEffect.LifeLossR {} -> False
  ReplacementEffect.LifeGainR {} -> False
  ReplacementEffect.DrawR {} -> False
  ReplacementEffect.DrawCountR {} -> False
  ReplacementEffect.InstructionR {} -> False
  ReplacementEffect.DieRollR {} -> False
  ReplacementEffect.PerformerR {} -> False
  ReplacementEffect.ManaR {} -> False
  ReplacementEffect.GameLossR {} -> False
  ReplacementEffect.CounteringR {} -> False
  ReplacementEffect.PlaneswalkR {} -> False
  ReplacementEffect.PhaseR {} -> False

-- What a candidate looks like to the player being asked (#74): its source and
-- the effect that distinguishes it from another of the same source. A
-- projection, not a computation -- the candidate already carries each.
entryOf :: ReplacementCandidate.ReplacementCandidate -> ReplacementEntry.ReplacementEntry
entryOf c =
  ReplacementEntry.MkReplacementEntry
    { ReplacementEntry.source = ReplacementCandidate.source c,
      ReplacementEntry.effect = ReplacementCandidate.effect c,
      ReplacementEntry.spellExile = ReplacementCandidate.spellExile c
    }

-- Total index into a list, with a fallback.
at :: [a] -> Natural.Type.Natural -> a -> a
at xs i fallback = case List.genericDrop i xs of
  h : _ -> h
  [] -> fallback

-- CR 616.1 / 108.4: who decides. Projection.controllerOf already falls back to
-- the owner, so CR 616.1's owner clause is free.
--
-- One answer per event, because one proposed event has exactly one affected
-- object. CR 616.1's APNAP clause therefore has nothing to say at this scale and
-- is honoured a level up, where a whole batch of simultaneous events can present
-- choices to two players at once: `orderBatch` sorts the batch by this
-- function's answer before any of it is asked.
--
-- CR 800.4h is applied over the answer: rule 616.1 is a RULE requiring a choice,
-- so one falling to a player who has left goes to the next player in turn order
-- instead (Game.ruleChooser), and Nothing when no seat is left to take it.
-- Parun.DepartureSpec's "a replacement choice inside the departure's exile goes
-- to the next player" proves it for CR 800.4a's exile; CR 800.4c's
-- (Departure.exileOrphanedByEndedControl) reaches the same wrapper.
chooserOf :: GameState.GameState -> ProposedEvent.ProposedEvent -> Maybe PlayerId.PlayerId
chooserOf gs event = affectedChooserOf gs event >>= Game.ruleChooser gs

-- CR 616.1's own question, before rule 800.4h is applied to the answer.
affectedChooserOf :: GameState.GameState -> ProposedEvent.ProposedEvent -> Maybe PlayerId.PlayerId
affectedChooserOf gs event = case event of
  ProposedEvent.WouldChangeZone zc _ _ _ -> Projection.controllerOf (ZoneChange.object zc) gs
  -- CR 616.1's affected object's controller, read LIVE off the materialized
  -- permanent -- which for an entry is the player it WOULD enter under, and
  -- which a CR 616.1b rewrite may already have changed on an earlier iteration.
  ProposedEvent.WouldEnter oid -> Projection.controllerOf oid gs
  -- Read LIVE off the event in hand, as the entry arm above is: CR 614.9's
  -- redirection changes the recipient, so an earlier CR 616.1f iteration may
  -- already have moved the question to another player's object. Event.loop
  -- re-enters with the rewritten event, so this is that player.
  ProposedEvent.WouldDealDamage de -> case DamageEvent.target de of
    Recipient.ToPlayer pid -> Just pid
    Recipient.ToCreature oid -> Projection.controllerOf oid gs
    Recipient.ToPlaneswalker oid -> Projection.controllerOf oid gs
    -- The battle's CONTROLLER, not its protector. CR 616.1 asks for the affected
    -- object's controller and CR 310.9d substitutes the protector only for the
    -- "defending player", which rule 616 nowhere says.
    Recipient.ToBattle oid -> Projection.controllerOf oid gs
    Recipient.ToObject oid -> Projection.controllerOf oid gs
    -- Unreachable: CR 406.4's pile is a candidate at CR 601.2c and never a
    -- target, so nothing deals damage to one.
    Recipient.ToPile _ -> Nothing
  ProposedEvent.WouldBeDestroyed oid _ _ -> Projection.controllerOf oid gs
  ProposedEvent.WouldPutCounters oid _ -> Projection.controllerOf oid gs
  ProposedEvent.WouldLoseCountersToDamage oid _ _ -> Projection.controllerOf oid gs
  -- CR 616.1's affected player is the one the event happens to, which for a
  -- counter put on a PLAYER is that player -- not the one putting it.
  ProposedEvent.WouldPutPlayerCounters pid _ -> Just pid
  ProposedEvent.WouldCreateTokens _ controller _ -> Just controller
  -- CR 616.1's "affected player": a step, phase or turn beginning affects no
  -- object, so the player whose turn it is chooses among applicable skips.
  ProposedEvent.WouldBeginPhase _ pid -> Just pid
  -- CR 616.1's affected object is the permanent turning over, and its controller
  -- is CR 702.37e's "you" -- the player who took the special action.
  ProposedEvent.WouldTurnFaceUp oid _ -> Projection.controllerOf oid gs
  -- CR 616.1's affected object is the permanent becoming attached, and its
  -- controller is the "you" of its own "as this becomes attached" ability.
  ProposedEvent.WouldBecomeAttached oid -> Projection.controllerOf oid gs
  -- CR 616.1's affected object is the permanent transforming, and its
  -- controller is the "you" of its own "as this transforms" ability.
  ProposedEvent.WouldTransform oid -> Projection.controllerOf oid gs
  ProposedEvent.WouldSetInMotion oid -> Projection.controllerOf oid gs
  -- CR 616.1's affected object is the permanent that would become untapped, and
  -- CR 616.1 gives its controller the choice among applicable rows even at CR
  -- 502.3's turn-based action, where that controller is the active player.
  ProposedEvent.WouldUntap oid -> Projection.controllerOf oid gs
  -- CR 616.1's affected player is the one the event happens to, which for a life
  -- loss is the player losing it -- WouldPutPlayerCounters' answer, and for its
  -- reason. Not the damage's source or its controller: by CR 120.4c the damage
  -- is dealt and settled, and what is being replaced is a result of it.
  ProposedEvent.WouldLoseLife _ pid _ -> Just pid
  -- CR 616.1's affected player is the one the event happens to, which for a life
  -- gain is the player gaining it -- WouldLoseLife's answer one direction over.
  -- Not the source causing the gain: CR 119.10 reads the clause as "if a source
  -- would cause [a player] to gain life", and the player is who it happens to.
  ProposedEvent.WouldGainLife _ pid _ -> Just pid
  -- CR 616.1's affected player is the one the event happens to, which for a draw
  -- is the player who would draw the card -- WouldLoseLife's answer, and for its
  -- reason. There is no affected OBJECT: CR 121.1's card is not chosen until the
  -- draw happens.
  ProposedEvent.WouldDraw pid _ -> Just pid
  -- CR 616.1: an instruction is addressed to the player it names, so that is
  -- the seat choosing among applicable rows -- where a Rigger assembles it is
  -- the Rigger's controller. data/scenarios/library-order's "CR
  -- 616.1 Eligeth and Kenessos: the scryer orders them" proves it for a scry.
  ProposedEvent.WouldPerform _ _ pid _ -> Just pid
  -- CR 616.1 / 705.2 / 706.1: the instruction is addressed to the flipper or
  -- the roller, and neither rule involves another seat -- CR 705.2's last
  -- sentence says so outright of a flip ("no other players are involved").
  ProposedEvent.WouldThrow throw -> Just (Throw.thrower throw)
  ProposedEvent.WouldLoseGame pid -> Just pid
  -- CR 616.1: the affected object is the spell that would be countered, so its
  -- controller chooses -- WouldBeDestroyed's answer.
  ProposedEvent.WouldCounter countering -> Projection.controllerOf (Countering.countered countering) gs
  -- CR 616.1 / 701.31a: the planeswalking player, the planar controller.
  ProposedEvent.WouldPlaneswalk pid _ -> Just pid

-- CR 208.2b / 613.2a / 707.2: stamp an entry shape, chosen or totalled, into
-- the object's copiable snapshot. Power and toughness are SET; card types, keywords and subtypes are
-- UNIONED into whatever is already there, which is what Primal Plasma's own
-- Gatherer ruling requires -- a 1/6 with flying and defender is only reachable
-- if the choice ADDS defender to a snapshot that already carries flying from
-- the copy.
--
-- Over the face-up values, layer 1a's: a face-down permanent shows none of the
-- shape until it turns up (CR 613.2b, 708.8).
--
-- WHERE it is written follows layer 1a's reading: a stored copy row covering
-- the object (Vesuvan Shapeshifter's copy, which can end) outranks the stamp, so
-- the choice goes into the newest such row, carved out for this object alone.
-- The stamp otherwise. data/scenarios/copy's "CR 616.2 a Vesuvan Shapeshifter
-- copying a 2/2-flying Plasma" proves the row road.
--
-- The object's own ability came with that copy, and its choice ends with it.
-- Another permanent's (`source`, Displaced Dinosaurs) states no duration (CR
-- 611.2a), so it is stamped beneath the row too: data/scenarios/displaced-dinosaurs'
-- two cr-611-2a cases prove it.
--
-- A double-faced permanent under no copy effect takes the shape on both faces
-- (CR 701.27c), one entering face down included since it may turn up and then
-- transform (CR 712.12a), and a flip card on both halves (CR 710.2):
-- data/scenarios/displaced-dinosaurs proves each.
applyEntryOption :: ObjectId.ObjectId -> ObjectId.ObjectId -> EntryOption.EntryOption -> GameState.GameState -> GameState.GameState
applyEntryOption source oid option gs =
  let shaped base =
        -- Recorded as settled exceptions, so a Room's rebuild keeps them (CR
        -- 709.5). The keywords are not, being no copy exception's for CR
        -- 702.165c to leave out.
        (Projection.withCopyExceptions Nothing Nothing shape base)
          { -- The option's keywords are one card's printed text (CR 208.2b), so
            -- each arrives once; unionWith (+) adds them to whatever the copy
            -- snapshot already carries rather than absorbing a repeat.
            PC.keywords = Map.unionWith (+) (PC.keywords base) (Map.fromSet (const 1) (EntryOption.keywords option)),
            -- CR 707.9d strips the ability for a copy effect alone, so it stays
            -- and applies in layer 7a, over this (CR 613.4a, Master of Etherium).
            PC.characteristicPT = PC.characteristicPT base
          }
      shape =
        [ CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness (EntryOption.power option) (EntryOption.toughness option))),
          CopyException.CardTypes ChangeMode.InAddition (EntryOption.cardTypes option),
          CopyException.AddSubtypes (EntryOption.subtypes option)
        ]
      readOn board =
        (shaped (Projection.copiableCharacteristicsFaceUp oid (Game.withFlipped False oid board)))
          { PC.flipped = if Game.hasFlipHalf oid board then Just (shaped (Projection.copiableCharacteristicsFlipped oid board)) else Nothing
          }
      -- The object's stamp, read off a board no stored row covers it on.
      write board o =
        let ownValues = Seq.null (Game.mergeComponentsOf (Object.source o)) && Maybe.isNothing (Binding.copyEffectOf (Object.bindings o))
            turned = readOn (Game.withFaceTurned oid board) <$ Game.turnedObject (Game.withFacing Facing.FaceUp o) board
         in o {Object.bindings = (if ownValues then Binding.setEntryShape turned else Binding.setCopy) (readOn board) (Object.bindings o)}
      stampOff board = gs {GameState.objects = Map.adjust (write board) oid (GameState.objects gs)}
      -- A row following its source's host is not among them: what an
      -- entering object is attached to is decided as it enters, so no such
      -- row covers it yet.
      fixed row = case ActiveCopy.covers row of
        CopyCoverage.These oids -> Just (row, oids)
        CopyCoverage.SourceHost _ -> Nothing
        CopyCoverage.Attachment _ -> Nothing
      covering = List.sortOn (Ord.Down . ActiveCopy.timestamp . fst) (filter (Set.member oid . snd) (Maybe.mapMaybe fixed (StoredEffects.copyEffects (GameState.stored gs))))
   in case covering of
        (newest, oids) : _ ->
          let others = filter (/= newest) (StoredEffects.copyEffects (GameState.stored gs))
              remaining = Set.delete oid oids
              rest = newest {ActiveCopy.covers = CopyCoverage.These remaining}
              alone = newest {ActiveCopy.covers = CopyCoverage.These (Set.singleton oid), ActiveCopy.snapshot = readOn gs, ActiveCopy.turned = Nothing, ActiveCopy.up = Nothing}
              based = if source == oid then gs else stampOff (Game.supersedeStoredCopies (Set.singleton oid) gs)
           in based
                { GameState.stored =
                    (GameState.stored gs)
                      { StoredEffects.copyEffects =
                          alone
                            : ( do
                                  Monad.guard (not (Set.null remaining))
                                  [rest]
                              )
                              <> others
                      }
                }
        [] -> stampOff gs

-- CR 707.9: fold a copy effect's "except ..." clauses into the snapshot the copy
-- is about to be stamped with. Left fold, so a later clause overrides an earlier
-- one on the same characteristic -- no printed card writes two that collide, and
-- the printed order is the order the sentence reads in.
--
-- Into the SNAPSHOT and not onto the object, which is CR 707.9b: the excepted
-- value "becomes part of the copiable values of the copy", so a token copy of
-- the copy inherits it (CR 707.2) where a CR 613 layer-7b write would be left
-- behind. Parun.CopySpec's "a token copy of an excepted copy keeps the exception"
-- is what proves the two apart: it reads 7/7 here and the copied Tarmogoyf's CDA
-- under the layer reading.
--
-- The first argument is the RESOLVING object's Parun.Types.Source -- what CR
-- 707.9a's "this ability" points at is the ability the copy effect is written
-- inside, and only the caller knows which object that is. A Source and not an
-- ability, because CR 707.9a names no kind: the arm reads a triggered carrier
-- and an activated one out of the same value, and every other arm of CR 113.3's
-- classification has no ability to point at. Nothing on the CR 707.5 entry road,
-- where the copy effect is a replacement effect and no printed card writes those
-- two words (Scryfall @o:"enter as a copy" o:"except it has this ability"@,
-- 2026-09-06, no hit; Copycrook would refute it by quoting an ability instead).
--
-- The second argument is the SUBJECT's own copiable values, read off the board
-- before this copy effect applied -- CR 707.9c's "the affected objects instead
-- retain their original values", which is the one thing an exception cannot get
-- from the copied object. Nothing on the CR 707.1 token road, where the subject
-- did not exist a moment ago. Per subject and not per effect: CR 707.4's road
-- names a set, and two Doppelgangers becoming copies of the same original retain
-- their own colours apart.
--
-- Into BOTH readings of a copy of a flip card, since CR 707.9b makes the
-- exception a copiable value whichever half the copy's status picks (CR 707.3)
-- -- CR 110.5c's flipped Dimir Doppelganger keeps "this ability". Proved by
-- Parun.FlipSpec's flipped Sakashima. The retained value the CR 707.9c arm writes
-- is the subject's UNFLIPPED reading in both, since no flip card prints a
-- decline-to-copy clause.
--
-- `granter` is the source of the copy effect's ability, which a quoted ability
-- may call by name (boundToGranter).
applyCopyExceptions :: ObjectId.ObjectId -> Maybe Source.Source -> Maybe PC.ProjectedCharacteristics -> [CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Type.Card)] -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
applyCopyExceptions granter this own exceptions snapshot =
  let bound exception = case exception of
        CopyException.GainAbility ability -> CopyException.GainAbility (boundToGranter granter ability)
        _ -> exception
      excepted copied = Projection.withCopyExceptions this own (Projection.applicableCopyExceptions copied (fmap bound exceptions)) copied
   in (excepted snapshot) {PC.flipped = fmap excepted (PC.flipped snapshot)}

-- CR 201.5a / 707.9a: an ability a copy effect of `granter` quotes, with its
-- granter written in as Projection's GainAbility arm writes it: baked, and the
-- ability named for it (Binding.acquiredFrom), so a copy of the copy names the
-- same object. Only one that refers to its granter is named, since the name
-- also parts it from its holder's own linked abilities (CR 607.5). The scenario
-- cr-201-5a-a-clone-of-sakashima-returns-the-sakashima-that-granted-its-ability
-- proves it. The triggered arm and the baked filters are a regression fence: no
-- other printing's copy exception names its granter.
--
-- Unprinted: a static, rule, replacement or player ability naming its granter,
-- which Projection's arm binds in no grant either.
boundToGranter :: ObjectId.ObjectId -> GrantedAbility.GrantedAbility Card.Type.Card -> GrantedAbility.GrantedAbility Card.Type.Card
boundToGranter granter ability =
  let named = Just . Binding.acquiredFrom granter
      refers = Maybe.isJust . Referent.granterReferredTo Map.empty
   in case ability of
        GrantedAbility.Activated a ->
          let bound = (Projection.bakeGranterActivated granter a) {ActivatedAbility.name = named (ActivatedAbility.name a)}
           in if refers (Left bound) then GrantedAbility.Activated bound else ability
        GrantedAbility.Triggered t ->
          let bound = t {TriggeredAbility.name = named (TriggeredAbility.name t), TriggeredAbility.modal = Projection.bakeGranter granter (TriggeredAbility.modal t)}
           in if refers (Right bound) then GrantedAbility.Triggered bound else ability
        _ -> ability

-- CR 707.5 / 708.11: does the row make the object entering or turned face up a
-- copy? One making its host a copy instead (Metamorphic Alteration) does not.
copiesSubject :: ReplacementEffect.ReplacementEffect card ability effect -> Bool
copiesSubject effect =
  let onSubject asCopy = AsCopy.recipient asCopy == CopyRecipient.ThisObject
      entering rewrite = case rewrite of
        EntryRewrite.AsCopy asCopy -> onSubject asCopy
        -- The Mimeoplasm exiles two cards and enters as a copy in one ability.
        EntryRewrite.InOrder _ rewrites -> Foldable.any entering rewrites
        _ -> False
   in case effect of
        ReplacementEffect.EntryR (EntryR.MkEntryR _ rewrite) -> entering rewrite
        ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR _ _ _ (TurnUpRewrite.AsCopy asCopy)) -> onSubject asCopy
        _ -> False

-- CR 707.5 / 614.12a: the objects an entering copy may choose. Members of the
-- rewrite's domain matching its printed noun phrase, other than itself, minus
-- anything entering in the same batch (see the CR 614.12a note on
-- Event.applyReplacementsIn for why the batch set, not 614.13a, is what excludes
-- them).
--
-- The Filter comes off the card (Parun.Types.AsCopy's `eligible`) rather than
-- being hardcoded here (#1512): Clone writes "any creature" and Copy Enchantment
-- "any enchantment", and this function must not know which. The domain is the
-- card's too (Parun.Types.AsCopy's `among`): the battlefield for Clone, for
-- Superior Spider-Man's "any creature card in a graveyard" every player's
-- graveyard, for The Master, Formed Anew's "a creature card in exile with a
-- takeover counter on it" every player's exiled cards (no linked pile, CR
-- 607.2a: the text names no exiler), for Dinosaur Headdress's "an exiled
-- creature card used to craft this Equipment" its craft materials
-- (Game.linkedPile), and for Mystic Reflection's "the chosen creature" what the
-- installing resolution's slot named, live or gone (CR 608.2h). Any other zone
-- answers nothing. A gone object's view is blank, so of the Filter only its
-- slot atom (Filter.IsBound) still matches it, which is all Mystic Reflection
-- writes.
--
-- Matched through each candidate's own CR 613 projection, revealableFromHand's
-- reading, so a continuous effect that made a permanent an enchantment reaches
-- it. The Context is the REPLACEMENT's (candidateContext): its source is what
-- "this" names and its controller is CR 109.5's "you". For Clone's own ability
-- that is the entering object; for another permanent's (Essence of the Wild's
-- "a copy of this creature", Filter.IsSource, and Infinite Reflection's "of
-- enchanted creature", Filter.IsHostOfSource) it is that permanent. The linked
-- pile is the source's too (CR 607.2a). The entering object's controller
-- chooses, and only within their range (CR 801.5a).
--
-- A slot's object was chosen by the resolution that named it, its target
-- range-checked then (CR 801.4); nobody chooses at the entry, so the cut is
-- CR 801.10's from the replacement's controller instead, and a gone object is
-- judged by the controller and protector it last had (CR 608.2h, 801.11),
-- with the seats as this turn began (CR 801.2c). Proved by the
-- mystic-reflection-range-* scenarios.
--
-- CR 614.12a: `batch`, what enters beside the object, is excluded from the
-- battlefield alone. A graveyard or exile is read off copyBoard, where such a
-- member is still a card, under the id it had there and not the one in `batch`:
-- docs/decisions/whether-an-entering-copy-can-copy-a-card-returning-beside-it.md.
legalCopyTargets :: Filter.Context -> Set.Set ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> CopyDomain.CopyDomain -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
legalCopyTargets context batch filter_ among self gs =
  let board = copyBoard among gs
      viewOf = Projection.viewsOf board
      grants = Projection.controlGrants board
      inRangeOf you oid = case Game.lastKnownOf oid board of
        Just lk -> Foldable.any (\pid -> Game.wasInRangeOf you pid gs) (LastKnown.controller lk : Maybe.maybeToList (LastKnown.protector lk))
        Nothing -> Projection.objectInRangeGiven grants you oid board
      judge = case among of
        CopyDomain.InSlot _ -> Filter.perspective context
        CopyDomain.InZone _ -> Projection.controllerOf self gs
        CopyDomain.InPile _ -> Projection.controllerOf self gs
      eligible oid =
        oid /= self
          && not (Set.member oid batch)
          && Filter.matches context (viewOf oid) filter_
          && Foldable.all (\you -> inRangeOf you oid) judge
      everyonesCards zone = Foldable.concatMap (\pid -> Game.cardsIn zone pid board) (GameState.seating gs)
      domain = case among of
        CopyDomain.InZone Zone.Battlefield -> Set.toAscList (GameState.battlefield gs)
        CopyDomain.InZone Zone.Graveyard -> everyonesCards Zone.Graveyard
        CopyDomain.InZone Zone.Exile -> everyonesCards Zone.Exile
        CopyDomain.InZone _ -> []
        CopyDomain.InPile pile ->
          let src = Maybe.fromMaybe self (Filter.source context)
           in Game.linkedPile (Filter.perspective context) Nothing (Count.readerAcquisition context src gs) pile src gs
        CopyDomain.InSlot slot -> Set.toAscList (Map.findWithDefault Set.empty slot (Filter.slotObjects context))
   in filter eligible domain

-- CR 614.12a: the board an entry's copy choice finds its original on: the live
-- one, but for the cards of a zone the members entering beside it may have left
-- (Projection.cardsAsEntering).
copyBoard :: CopyDomain.CopyDomain -> GameState.GameState -> GameState.GameState
copyBoard among gs = case among of
  CopyDomain.InZone Zone.Battlefield -> gs
  CopyDomain.InZone _ -> Projection.cardsAsEntering gs
  CopyDomain.InPile _ -> gs
  CopyDomain.InSlot _ -> gs

-- CR 603.11 / 707.9g: the triggered ability linked to a replacement ("When
-- you do, ..."): a CR 707.5 entry replacement's, armed by
-- Parun.Engine.Event.Copy.becomeCopyAs where a copy was made.
-- TriggerCondition.Reflexive: the entry's existence is the "you
-- do", and it fires at the next gather (CR 603.3). Nothing for a row that links
-- none.
linkedTrigger :: Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Maybe (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
linkedTrigger whenYouDo
  | Seq.null whenYouDo = Nothing
  | otherwise = Just (Mint.trigger TriggerCondition.Reflexive whenYouDo)

-- CR 614.1c / 701.20a: the cards a player may reveal from their hand to satisfy
-- an "as this enters, you may reveal a [matching] card from your hand" ability
-- (Rustic Clachan). Beside legalCopyTargets for its reason: an entry rewrite's
-- offer is classification, and this module is what Parun.Engine.Event.Core calls down
-- into for it.
--
-- Matched through each card's own CR 613 projection, the reading Effect.Search's
-- CR 701.23a filter takes one zone over: rule 613.1 starts from the actual object
-- and names no zone, so a continuous effect that made a card a Kithkin card
-- reaches it in a hand.
--
-- No perspective in the context (CR 109.5): the printed filter states a
-- quality of the card ("a Kithkin card") and names no player, so HeldBy
-- Controller is vacuously False. Whose hand is asked by the zone lookup
-- instead, which is the whole of the "from your hand" in the sentence. The
-- ENTERING object is the source, its projected characteristics framed
-- (Projection.withCharacteristicsOf), which is what CR 702.38a's "share a
-- creature type with it" reads as Shares CreatureType Source; the amplify
-- scenarios under data/scenarios/entry-replacement prove it.
--
-- The hand is CR 614.12's, Projection.boardAsEntering's: the choice is made
-- before the permanent enters, so a card entering beside it from that hand is
-- still there to reveal whether its own move came first or not (Arsenal
-- Thresher's and Port Town's rulings), and is judged as that card, projected
-- over the same board. The entering object itself never is:
-- Arsenal Thresher's "other". CoEntering.Unrevealable is CR 702.38a's
-- exclusion of the rest of the move: the members already moved
-- (Scratch.enteringBeside) and those not yet moved (Scratch.enteringPending).
-- The arsenal-thresher(s)-entering-*, port-town-entering-beside-* and
-- cr-702-38a-a-beast-*-together-* scenarios prove each leg. Scratch.enteredFrom
-- adds one that went elsewhere instead, a regression fence.
revealableFromHand :: CoEntering.CoEntering -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
revealableFromHand coEntering pid entering filter_ gs =
  let board = Projection.boardAsEntering gs
      viewOf = Projection.viewsOf board
      context = Projection.withCharacteristicsOf entering gs (Filter.contextIn gs Nothing (Just entering))
      matching oid = Filter.matches context (viewOf oid) filter_
      scratch = GameState.scratch gs
      together = Set.unions [Scratch.enteringBeside scratch, Map.keysSet (Scratch.enteredFrom scratch), Map.keysSet (Scratch.enteringPending scratch)]
      offerable oid = case coEntering of
        CoEntering.Revealable -> oid /= entering
        CoEntering.Unrevealable -> oid /= entering && not (Set.member oid together)
   in filter (\oid -> offerable oid && matching oid) (Game.cardsIn Zone.Hand pid board)

-- CR 701.4a: what a player may behold as a permanent enters -- revealableFromHand
-- above, then the permanents they control matched the same way, in id order.
-- The permanents are Projection.boardAsEntering's, CR 614.12a: the choice is
-- made before the permanent enters, so neither it nor anything entering beside
-- it is there to choose (Drowned Catacomb, Gatherer 2009-10-01: "It won't see
-- lands that are entering at the same time").
-- theorists-sanctum-co-entering-with-jace-enters-tapped proves the batch half.
beholdableOnEntry :: PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
beholdableOnEntry pid entering filter_ gs = revealableFromHand CoEntering.Revealable pid entering filter_ gs <> controlledOnEntry pid filter_ gs

-- The permanents a player controls matching a Filter, on CR 614.12a's board:
-- beholdableOnEntry's board half, and the permanents an
-- EntryPrice.ReturnToHand may return. That board is also CR 614.13a's
-- exclusion, the entering object and its siblings not being on it (Rescuer
-- Sphinx, WAR ruling: "You may choose only permanents that are already on the
-- battlefield").
-- Judging them there too, as sacrificeCandidatesOnEntry does, is a regression
-- fence here and in countersOnEntry: no scenario sees it.
controlledOnEntry :: PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
controlledOnEntry pid filter_ gs =
  let board = Projection.boardAsEntering gs
      viewOf = Projection.viewsOf board
      matching oid = Filter.matches (Filter.contextIn gs Nothing Nothing) (viewOf oid) filter_
   in filter matching (List.sort (Projection.controls pid board))

-- The counters on each permanent matching a Filter, whoever controls it, that an
-- as-enters removal may take (Sin, Unending Cataclysm), on controlledOnEntry's CR
-- 614.12a board. One with none that can be removed (CR 101.2) is left out:
-- choosing it does nothing.
countersOnEntry :: PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)
countersOnEntry pid entering filter_ gs =
  let board = Projection.boardAsEntering gs
      matching = matchesPermanent (Projection.viewsOf board) gs (Just pid) Map.empty (Just entering) filter_
      carried = Map.filter (not . Map.null) (Map.fromSet (CounterRestriction.removable gs) (GameState.battlefield board))
   in Map.filterWithKey (\oid _ -> matching oid) carried

-- CR 614.3: a floating replacement whose `uses` is Once is spent by being
-- applied. A permanent's STATIC replacement ability has no use count at all --
-- it is re-derived from the battlefield every iteration -- so only the floating
-- store is touched here. Parun.ReplacementSpec's "CR 701.19b a static
-- regeneration ability replaces every destruction, not just the next one" is
-- what proves the difference: a Mossbridge Troll and a Drudge Skeletons take the
-- same two destructions, and only the Skeletons' shield is spent.
--
-- An ENTRY row applied inside a simultaneous move (Event.arrivingTogether) is
-- held standing until the move ends (`holdUse`, spent by `spendHeld`): what
-- enters at once enters in one event, so "the next time
-- one or more ... enter" serves each of them, as spendPrevented does for a CR
-- 615.8 damage batch. Each entrant's own CR 616.1 loop still applies the row
-- once. Proved by the scenario
-- storyweave-counters-each-enchantment-creature-entering-together-and-no-later-one.
consume :: CandidateId.CandidateId -> Game.Type.Game ()
consume identity_ = case identity_ of
  CandidateId.OfPermanent {} -> pure ()
  CandidateId.OfFloating floating ->
    State.modify' $ \gs ->
      let entry active = case ActiveReplacement.effect active of
            ReplacementEffect.EntryR {} -> isRow floating active && ActiveReplacement.uses active == Uses.Once
            _ -> False
       in if Foldable.any entry (StoredEffects.replacements (GameState.stored gs))
            then holdFloating floating gs
            else spendOnce floating gs

-- | CR 614.3: `consume` for a row whose use is spent as the simultaneous
-- action under way ends (`spendHeld`), so each of its events meets the row.
-- Every damage batch is inside one (Event.simultaneously).
holdUse :: CandidateId.CandidateId -> Game.Type.Game ()
holdUse identity_ = case identity_ of
  CandidateId.OfPermanent {} -> pure ()
  CandidateId.OfFloating floating -> State.modify' (holdFloating floating)

-- | Hold the row while an Event.arrivingTogether scope is open; spend it now
-- outside one.
holdFloating :: FloatingCandidate.FloatingCandidate -> GameState.GameState -> GameState.GameState
holdFloating floating gs =
  let scratch = GameState.scratch gs
   in if Maybe.isJust (Scratch.arrivals scratch)
        then gs {GameState.scratch = scratch {Scratch.heldUses = Set.insert floating (Scratch.heldUses scratch)}}
        else spendOnce floating gs

-- | The held rows, spent as Event.arrivingTogether's scope ends.
spendHeld :: GameState.GameState -> GameState.GameState
spendHeld gs =
  let held = Scratch.heldUses (GameState.scratch gs)
   in Foldable.foldl' (flip spendOnce) gs {GameState.scratch = (GameState.scratch gs) {Scratch.heldUses = Set.empty}} (Set.toList held)

-- | Drop a floating row whose `uses` is Once.
spendOnce :: FloatingCandidate.FloatingCandidate -> GameState.GameState -> GameState.GameState
spendOnce floating gs =
  let spent active = isRow floating active && ActiveReplacement.uses active == Uses.Once
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.replacements = filter (not . spent) (StoredEffects.replacements (GameState.stored gs))}}

-- | CR 614.5: the floating row this candidate names.
isRow :: FloatingCandidate.FloatingCandidate -> ActiveReplacement.ActiveReplacement -> Bool
isRow floating active =
  ActiveReplacement.source active == FloatingCandidate.source floating
    && ActiveReplacement.timestamp active == FloatingCandidate.timestamp floating

-- CR 615.8: spend each one-use prevention row a settled damage batch applied.
-- "The next time a specific source would deal damage" is every event that
-- source deals at that time -- CR 510.2's combat damage is dealt
-- simultaneously, and CR 120.4's Awe Strike example treats it as one damage
-- event -- so the row stays standing for the whole batch and is spent here,
-- after it, rather than by its first event: a trampler's damage to its blocker
-- and to the player is one instance. Proved by the scenario
-- awe-strike-prevents-a-tramplers-damage-to-its-blocker-and-the-player. A
-- shield describing its source (Circle of Solace) is spent the same way, over
-- every source it covered:
-- docs/decisions/whether-a-described-one-hit-shield-covers-two-sources-at-once.md.
--
-- Only a prevention that prevented some damage spends the row: CR 609.7b /
-- 615.12's shield preventing none is not used up, and `preventionBy` records
-- that application at 0. `consume` is a no-op for a row with no use count. A
-- shield counter comes off either way, so shieldsApplied answers those.
spendPrevented :: [Prevention.Prevention] -> Game.Type.Game ()
spendPrevented = Foldable.traverse_ (consume . Prevention.by) . filter (Foldable.any (Foldable.any (> 0)) . Prevention.amounts)

-- CR 122.1c: the permanents whose shield counters' prevention effect a settled
-- damage batch applied, inertly or not, each once however many events it met
-- (docs/decisions/whether-one-shield-counter-covers-two-simultaneous-hits.md).
shieldsApplied :: [Prevention.Prevention] -> Set.Set ObjectId.ObjectId
shieldsApplied preventions = Set.fromList $ do
  prevention <- preventions
  CandidateId.OfPermanent permanent <- [Prevention.by prevention]
  ReplacementEffect.DamageR damageR <- [PermanentCandidate.effect permanent]
  Monad.guard (DamageR.rewrite damageR == DamageRewrite.PreventRemovingShieldCounter)
  pure (PermanentCandidate.source permanent)

-- CR 615.7: write back what is left of a shield after it prevented some damage,
-- and drop the row entirely once nothing is -- a row that can prevent nothing is
-- not a prevention effect (`unspent` above refuses it either way).
--
-- The floating twin of `consume`, and a separate function rather than a case in
-- it, because the two spend a row in different UNITS: `consume` spends CR
-- 614.3's use per application, this spends CR 615.7's shield per point of
-- damage. Both key on (source, timestamp), the row's CR 614.5 identity, which is
-- untouched by rewriting its `effect` -- so a partly-spent shield is the same
-- instance to the applied-set the CR 616.1 loop carries.
--
-- A permanent's static replacement ability is a no-op here, as in `consume`, and
-- for a stronger reason than having no row to write: CR 615.10's static shields
-- are deliberately NOT reduced, since they apply separately to each event. No
-- card can print a PreventNext at all (see Parun.Types.DamageRewrite), so this
-- arm has no producer.
--
-- The caller passes the rewrite with the new remainder already written in --
-- PreventNext for a shield, RedirectNext for Harm's Way's counted redirection,
-- which is spent in the same unit -- and the 0 that drops the row is read off
-- `remainingOf`, so the two counted rewrites cannot disagree about when a row
-- is used up.
setShield :: CandidateId.CandidateId -> DamageR.DamageR (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Rewrite -> Game.Type.Game ()
setShield identity_ damageR spent = case identity_ of
  CandidateId.OfPermanent {} -> pure ()
  CandidateId.OfFloating floating ->
    State.modify' $ \gs ->
      let src = FloatingCandidate.source floating
          ts = FloatingCandidate.timestamp floating
          mine active =
            ActiveReplacement.source active == src
              && ActiveReplacement.timestamp active == ts
          rewrite active
            | not (mine active) = Just active
            | remainingOf spent == Just 0 = Nothing
            | otherwise = Just active {ActiveReplacement.effect = ReplacementEffect.DamageR damageR {DamageR.rewrite = spent}}
       in gs {GameState.stored = (GameState.stored gs) {StoredEffects.replacements = Maybe.mapMaybe rewrite (StoredEffects.replacements (GameState.stored gs))}}

-- CR 615.7's remaining amount, for the two rewrites that count one down --
-- Mending Hands' shield and Harm's Way's counted redirection -- and Nothing for
-- every rewrite that has no such number. `unspent` reads the same field through
-- its own arms and `allocations` reads it through this one; this is the
-- write-back's reading.
--
-- A CLASSIFICATION of effects, in `prevents`' genre: one arm per constructor,
-- no wildcard, so a third counted rewrite is asked here rather than never
-- dropped at 0.
remainingOf :: Rewrite -> Maybe Natural.Type.Natural
remainingOf rewrite = case rewrite of
  DamageRewrite.PreventNext remaining -> Just remaining
  DamageRewrite.RedirectNext remaining _ -> Just remaining
  DamageRewrite.PreventAll -> Nothing
  DamageRewrite.PreventAllBut _ -> Nothing
  -- CR 702.64a's ceiling stores no remainder for the same reason: rule 702.64b
  -- renews it rather than counting it down.
  DamageRewrite.PreventUpTo _ _ -> Nothing
  DamageRewrite.PreventHalf _ -> Nothing
  DamageRewrite.PreventRemovingShieldCounter -> Nothing
  -- Its count is on the permanent, so `allocationSupply` reads the board for it.
  DamageRewrite.PreventRemovingCounters _ -> Nothing
  DamageRewrite.Scale _ -> Nothing
  DamageRewrite.Redirect _ -> Nothing
  DamageRewrite.RedirectMatching _ -> Nothing
  DamageRewrite.RunEffects _ _ -> Nothing
  DamageRewrite.TurnFaceUp -> Nothing
  DamageRewrite.AlsoToSourceController -> Nothing
  DamageRewrite.HealSourceFirst -> Nothing

-- CR 614.9 over the counted shape CR 615.7 states for preventions -- the
-- redirect's own countdown rests on Harm's Way's rulings: how much of this
-- damage event the candidate's rewrite will actually MOVE, where that is less
-- than the whole event. Harm's Way's "the next 2 damage ... is dealt to any
-- target instead" meeting a 5-damage event moves 2 and leaves 3 on the original
-- recipient, and that residue is a second EVENT rather than a smaller one --
-- which is what separates this from PreventNext, whose residue is the same
-- event shrunk and is handled inside its own arm of Event.apply. Event.loop
-- splits the event on this answer before applying the candidate to the covered
-- part.
--
-- Nothing for every rewrite that takes the event whole, for a counted redirect
-- large enough to cover all of it, and for one CR 614.9's guard has made inert
-- (a destination that left): that one hands the event back unchanged and
-- spends nothing (CR 609.7b), so there is nothing to split.
--
-- `allowances` is the batch's CR 615.7 allocation for THIS event (`orderBatch`),
-- empty for a lone proposal and for a batch nothing is contested in; where it
-- names a countdown, that share caps what the countdown covers here, which is
-- how the shielded side's division of the points is carried into the loop.
--
-- A CLASSIFICATION of effects, in `prevents`' genre: one arm per constructor,
-- no wildcard.
partialCoverage :: GameState.GameState -> Allowances -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Maybe Natural.Type.Natural
partialCoverage gs allowances candidate event = case (ReplacementCandidate.effect candidate, event) of
  (ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite _ _ _), ProposedEvent.WouldDealDamage de) -> case rewrite of
    DamageRewrite.RedirectNext remaining dest ->
      let covered = min remaining (maybe (DamageEvent.amount de) mostOf (Map.lookup (ReplacementCandidate.identity candidate) allowances))
       in if Maybe.isJust (redirectDestination gs candidate de dest) && covered < DamageEvent.amount de
            then Just covered
            else Nothing
    -- CR 615.7's shield does its own arithmetic (Event.apply), shrinking the
    -- event rather than splitting it -- so nothing to split UNLESS the batch's
    -- allocation gave it less than the whole event, which is the one share it
    -- must not exceed here.
    DamageRewrite.PreventNext _ -> shareBelowEvent allowances candidate de
    -- Counted in the same unit, so the same one share.
    DamageRewrite.PreventRemovingCounters _ -> shareBelowEvent allowances candidate de
    DamageRewrite.PreventAll -> Nothing
    DamageRewrite.PreventAllBut _ -> Nothing
    -- A ceiling spanning recipients is divided in the same unit
    -- (`allocationPools`, `reservations`); one per recipient is never allocated.
    DamageRewrite.PreventUpTo _ _ -> shareBelowEvent allowances candidate de
    DamageRewrite.PreventHalf _ -> Nothing
    DamageRewrite.PreventRemovingShieldCounter -> Nothing
    DamageRewrite.Scale _ -> Nothing
    DamageRewrite.Redirect _ -> Nothing
    -- CR 614.1a's "instead [do something]" takes the event whole, however large:
    -- the effects replace it rather than covering some of its damage.
    DamageRewrite.RunEffects _ _ -> Nothing
    DamageRewrite.RedirectMatching _ -> Nothing
    -- Illusionary Mask's rewrite leaves the event whole: the damage it lets
    -- through is all of it.
    DamageRewrite.TurnFaceUp -> Nothing
    DamageRewrite.AlsoToSourceController -> Nothing
    DamageRewrite.HealSourceFirst -> Nothing
  _ -> Nothing

-- CR 615.7: the share of a countdown the batch's allocation gave this event,
-- where that is less than the whole event.
shareBelowEvent :: Allowances -> ReplacementCandidate.ReplacementCandidate -> DamageEvent.DamageEvent -> Maybe Natural.Type.Natural
shareBelowEvent allowances candidate de = Monad.mfilter (< DamageEvent.amount de) (fmap mostOf (Map.lookup (ReplacementCandidate.identity candidate) allowances))

-- The two halves of a damage event `partialCoverage` split: the covered part,
-- which the candidate is applied to, and the residue, which continues through
-- the loop as an event of its own with the same source, recipient and riders.
-- Nothing for an event that is not damage or a cover that is not smaller than
-- it; the caller has already asked `partialCoverage`, so neither arises.
splitDamage :: Natural.Type.Natural -> ProposedEvent.ProposedEvent -> Maybe (ProposedEvent.ProposedEvent, ProposedEvent.ProposedEvent)
splitDamage covered event = case event of
  ProposedEvent.WouldDealDamage de
    | covered < DamageEvent.amount de ->
        Just
          ( ProposedEvent.WouldDealDamage de {DamageEvent.amount = covered},
            ProposedEvent.WouldDealDamage de {DamageEvent.amount = DamageEvent.amount de - covered}
          )
  _ -> Nothing

-- Parun's damage event, whose granularity is one source, one recipient, one
-- moment: the events of one moment that name the same recipient are summed into
-- one. Char's "4 damage to any target and 2 damage to you", aimed at its own
-- caster, deals that caster one event of 6; Harm's Way pointed AT the permanent
-- its chosen source is already damaging moves 2 of a 3 back where they started,
-- and the recipient is dealt 3 once.
--
-- Nothing in the CR individuates simultaneous damage more finely than by
-- source. CR 615.7 puts its allocation question only to damage dealt "by two or
-- more applicable sources at the same time"; CR 120.4a computes excess against
-- "damage from other sources that would be dealt at the same time"; CR 120.9
-- scopes a trigger's "damage dealt" to the sources it names. CR 701.14c is the
-- rule's own worked instance of this collapse: a creature that fights itself
-- "deals damage to itself equal to twice its power" -- one blow, not its power
-- twice.
-- docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md.
--
-- Keyed on the whole event but its amount, so two events merge only when their
-- source, their recipient (the player or object, whichever tag names it: the
-- scenario hungry-flames-naming-one-creature-planeswalker-twice-deals-one-damage-event),
-- their kind and every CR 702 deal-time rider agree --
-- the source among them, so this could not merge two dealers' damage even if it
-- were handed some. The first occurrence keeps its place: the batch's order is
-- the order its events are offered in when CR 615.7 asks which of them a shield
-- prevents.
--
-- Its callers. A CR 510.2 batch holds several dealers, and the key's source
-- component is what keeps them apart: two blockers striking one creature stay
-- two events.
--
--   * Parun.Engine.Resolve's DealDamage arm, over ONE instruction, which has
--     one moment (CR 608.2f) and whose several dealers (Allies at Last) the
--     key's source keeps apart the same way. Combat must NOT
--     come through there -- two attacking creatures hitting one player are two
--     sources, so CR 615.10's floor applies to each -- and neither must a fight,
--     whose two blows have different dealers (CR 701.14a).
--   * Resolve.Common.settlePool, over every member's part of a loop's one action,
--     one moment as well.
--   * Damage.dealWave, for a creature blocked by the planeswalker it attacks.
--   * Event.resolveDamageBatch, over what the batch's CR 616.1 loops came out with:
--     joining what a redirect landed on a recipient beside another of the same
--     source's damage (a split that moved nothing is rejoined earlier, by
--     Event.chooseAndApply). Without it that recipient is recorded as taking
--     two events.
--
-- Parun.ReplacementSpec's Ajani Steadfast emblem case proves
-- the first: CR 615.10's floor applies once per event, so 4 and 2 at one
-- recipient deal 1 as one event and would deal 2 as two. No test proves the
-- last: an unmoved split rejoins in Event.chooseAndApply, and halves two
-- redirects land together join earlier, in Event.settleThreads.
oneEventPerRecipient :: [DamageEvent.DamageEvent] -> [DamageEvent.DamageEvent]
oneEventPerRecipient = fmap fst . oneThreadPerRecipient (\_ _ -> Set.empty) . fmap (\event -> (event, Set.empty))

-- `oneEventPerRecipient` over threads still to settle: the joined thread
-- carries every effect that applied to any part, since each modified the one
-- event (CR 614.5), except the rows `perPlayer` names for it, whose controller
-- may decline them: Battletide Alchemist's choice is made for each player
-- separately (its ruling), so a part moved off another player carries no answer
-- for this one, and `earlierAnswer` supplies one already given here.
-- `perPlayer` is told whether parts joined: a lone part joins only an event
-- this recipient already settled in the batch, so it drops just the rows
-- answered there, and keeps the rest under CR 614.5.
-- docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md.
-- Event.settleThreads joins what redirects landed together before their next CR
-- 616.1 loop, so a flat bonus there applies once.
oneThreadPerRecipient :: (Bool -> DamageEvent.DamageEvent -> Set.Set CandidateId.CandidateId) -> [DamageThread] -> [DamageThread]
oneThreadPerRecipient perPlayer threads =
  let key event = event {DamageEvent.amount = 0, DamageEvent.target = Recipient.referent (DamageEvent.target event)}
      sharing event = filter (\(other, _) -> key other == key event) threads
      join thread = case sharing (fst thread) of
        parts@(_ : _ : _) ->
          let joined = (fst thread) {DamageEvent.amount = Foldable.sum (fmap (DamageEvent.amount . fst) parts)}
           in (joined, Set.difference (Set.unions (fmap snd parts)) (perPlayer True joined))
        _ -> (fst thread, Set.difference (snd thread) (perPlayer False (fst thread)))
   in fmap join (ListUtils.nubOrdOn (key . fst) threads)

-- CR 615.1a: is this damage rewrite a PREVENTION effect, rather than one of CR
-- 614.1a's replacements? "Effects that use the word 'prevent' are prevention
-- effects", and that word is what CR 615.13's trigger watches for -- so a
-- Scale (Exactly 1) that cuts an event from 3 to 1 has prevented nothing, though it
-- shrank the event exactly as a shield would.
--
-- A CLASSIFICATION of effects -- what SHAPE a rewrite has, never which effect it
-- is -- in the same genre as bucketOf and readsApplier above. One arm per
-- constructor, no wildcard, so a new rewrite that prevents damage breaks the
-- build here rather than silently going unreported.
--
-- A question about the REWRITE alone, and deliberately not about the event: CR
-- 615.12's unpreventable damage is still met by a prevention effect, which is
-- still a prevention effect for having prevented nothing of it. `preventable`
-- below is the other half, and `inertPrevention` asks them together.
prevents :: Rewrite -> Bool
prevents rewrite = case rewrite of
  DamageRewrite.PreventNext _ -> True
  DamageRewrite.PreventAll -> True
  -- Temple Altisaur says "prevent all but 1 of that damage", so CR 615.1a makes
  -- this one a prevention too -- which is the whole reason it is not Scale (Exactly 1).
  DamageRewrite.PreventAllBut _ -> True
  -- Rule 702.64a says "prevent N of that damage", so CR 615.1a makes absorb a
  -- prevention too -- which is what keeps it out of Scale.
  DamageRewrite.PreventUpTo _ _ -> True
  DamageRewrite.PreventHalf _ -> True
  -- CR 122.1c says "prevent that damage", so CR 615.1a makes this one too.
  DamageRewrite.PreventRemovingShieldCounter -> True
  -- Rock Hydra says "prevent that 1 damage".
  DamageRewrite.PreventRemovingCounters _ -> True
  DamageRewrite.Scale _ -> False
  -- CR 614.9's redirection is a rule-614 replacement. Turn the Tables never says
  -- "prevent" -- the damage is still dealt, one recipient over -- so this False
  -- is what keeps `preventionBy`, `inertPrevention` and CR 615.13's trigger away
  -- from it.
  DamageRewrite.Redirect _ -> False
  -- Harm's Way counts its damage down as a shield does and still never says
  -- "prevent": the 2 it moves is dealt, one recipient over.
  DamageRewrite.RedirectNext _ _ -> False
  DamageRewrite.RedirectMatching _ -> False
  -- Kill-Suit Cultist says "destroy that creature instead" and never "prevent",
  -- so CR 615.1a keeps this one out too -- though, unlike a redirect, no damage
  -- is dealt anywhere. CR 615.13's trigger does not see it.
  DamageRewrite.RunEffects _ _ -> False
  -- Illusionary Mask says "instead it's turned face up and ... is dealt damage":
  -- the damage is dealt, so CR 615.1a has nothing to call a prevention.
  DamageRewrite.TurnFaceUp -> False
  DamageRewrite.AlsoToSourceController -> False
  DamageRewrite.HealSourceFirst -> False

-- CR 615.12: applied to damage that CAN'T be prevented, does this rewrite still
-- spend what `allocations` counts? The rule's middle and
-- last sentences disagree by rewrite, which is why this is not `prevents`: Rock
-- Hydra's counters are an ADDITIONAL effect and come off either way ("any
-- additional effects they have will take place"), where CR 615.7's stored amount is an "existing damage
-- prevention shield" and is explicitly not reduced.
--
-- Must agree arm for arm with Parun.Engine.Event.Step.applyInertly, which is where the
-- spending actually happens; True here without a corresponding action there would
-- contest a resource nothing consumes.
--
-- A CLASSIFICATION of effects, in `prevents`' genre: one arm per constructor, no
-- wildcard, so a new prevention rewrite with an additional effect breaks the
-- build here.
spentInertly :: Rewrite -> Bool
spentInertly rewrite = case rewrite of
  -- CR 122.1c's counter comes off for the batch (`shieldsApplied`) rather than
  -- for an event, so nothing contends for it.
  DamageRewrite.PreventRemovingShieldCounter -> False
  -- Rock Hydra's ruling: the counters go for damage that can't be prevented.
  DamageRewrite.PreventRemovingCounters _ -> True
  DamageRewrite.PreventNext _ -> False
  -- CR 615.10's static shield has no stored amount at all, and no additional
  -- effect of its own, so there is nothing for CR 615.12's middle clause to run
  -- and nothing for its last clause to protect.
  DamageRewrite.PreventAllBut _ -> False
  -- CR 702.64a's ceiling stores nothing and carries no additional effect
  -- either, and `allocations` reads one spanning recipients off its tally.
  DamageRewrite.PreventUpTo _ _ -> False
  DamageRewrite.PreventHalf _ -> False
  -- Fog has no resource to spend at all, so this could answer either way.
  DamageRewrite.PreventAll -> False
  -- CR 614.1a's replacements are not preventions, are applied in full to
  -- unpreventable damage, and have no contested resource either.
  DamageRewrite.Scale _ -> False
  DamageRewrite.Redirect _ -> False
  DamageRewrite.RedirectNext _ _ -> False
  DamageRewrite.RedirectMatching _ -> False
  DamageRewrite.RunEffects _ _ -> False
  DamageRewrite.TurnFaceUp -> False
  DamageRewrite.AlsoToSourceController -> False
  DamageRewrite.HealSourceFirst -> False

-- CR 801.13b: does this prevention reach this damage from its controller's
-- range? One naming the source reaches only an in-range source, one naming the
-- recipient only an in-range recipient, and one naming neither (Fog) only
-- damage whose source and recipient are both in range. Always under an
-- unlimited range, and for a row with no controller.
--
-- A pattern names the source by `whichSource` or a `whatSource` narrower than
-- every source; the recipient by any of its recipient halves, or by CR
-- 122.1c's shield, whose recipient is its own permanent (`admitsRecipient`).
-- A source with no controller cuts nothing.
preventsInRange :: GameState.GameState -> Maybe PlayerId.PlayerId -> DamagePattern.DamagePattern -> Rewrite -> DamageEvent.DamageEvent -> Bool
preventsInRange gs controller pat rewrite de = case controller of
  Nothing -> True
  Just you ->
    let namesSource = Maybe.isJust (DamagePattern.whichSource pat) || DamagePattern.whatSource pat /= Filter.Type.And []
        namesRecipient =
          Maybe.isJust (DamagePattern.whatRecipient pat)
            || Maybe.isJust (DamagePattern.whoRecipient pat)
            || Maybe.isJust (DamagePattern.whichRecipient pat)
            || Maybe.isJust (DamagePattern.boundRecipient pat)
            || rewrite == DamageRewrite.PreventRemovingShieldCounter
        sourceWithin = case Foldable.asum [DamageEvent.dealtByController de, Projection.controllerOf (DamageEvent.source de) gs] of
          Nothing -> True
          Just pid -> Game.inRangeOf you pid gs
        recipientWithin = recipientInRange gs you (DamageEvent.target de)
     in (sourceWithin || (namesRecipient && not namesSource))
          && (recipientWithin || (namesSource && not namesRecipient))

-- CR 801.2d: is this damage recipient within @you@'s range -- a player in
-- range, or an object controlled (a battle, or protected) by one? A pile of
-- face-down cards names no one, so it is.
recipientInRange :: GameState.GameState -> PlayerId.PlayerId -> Recipient.Recipient -> Bool
recipientInRange gs you recipient = case (Recipient.objectOf recipient, Recipient.playerOf recipient) of
  (Just oid, _) -> Projection.objectInRangeGiven (Projection.controlGrants gs) you oid gs
  (Nothing, Just pid) -> Game.inRangeOf you pid gs
  (Nothing, Nothing) -> True

-- CR 614.9: the destination a redirection effect may still use, re-derived
-- against the CURRENT state at redirect time. Nothing is the rule's guard --
-- "if one of those permanents is no longer on the battlefield ... or is no
-- longer a battle, creature, or planeswalker ... the effect does nothing" --
-- and Event.apply then hands the event back UNCHANGED rather than dropping it.
--
-- BOTH of the rule's conditions. A destination that LEFT is caught by the
-- card-type one already, because CR 400.7 mints a new object on a zone change
-- and the dead id then projects no card types at all. The membership test covers
-- what CR 400.7 does not, CR 702.26b's phased-out permanent, which keeps its id
-- and its zone. No redirection observes it; the scenario
-- divine-deflection-deals-nothing-to-a-phased-out-target proves it for dealt
-- damage.
--
-- Damage.damageRecipient asks the same of an object an effect deals damage to,
-- through liveDestination.
--
-- Re-TAGGED off the live projection rather than merely tested, so a destination
-- that stopped being a creature and became a planeswalker is redirected to as
-- what it now is (CR 613.1d).
--
-- The rule's last sentence, a player destination who has left the game, is
-- Game.stillPlaying. Proven by data/scenarios/damage-replacement/cr-614-9-the-destination-left-the-game-all-5-stays-on-alice.json. Its "from" half needs no guard: no damage is dealt
-- to a departed player (CR 102.1), so none is redirected away from one --
-- Parun.DepartureSpec's Fanatic of Mogis proves it for each opponent.
--
-- CR 801.10: a destination outside the redirecting effect's controller's
-- range is no destination either, so the effect does nothing; one outside the
-- damage source's controller's range is `sourceReaches`' instead.
-- docs/decisions/which-range-bounds-a-damage-redirections-destination.md.
--
-- A destination naming a controller is settled against this event first.
redirectDestination :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> DamageEvent.DamageEvent -> RedirectDestination.RedirectDestination Recipient.Recipient -> Maybe Recipient.Recipient
redirectDestination gs candidate de destination = do
  dest <- case destination of
    RedirectDestination.Fixed recipient -> Just recipient
    RedirectDestination.ControllerOf DamageDirection.DealtBy -> Recipient.ToPlayer <$> sourceController gs de
    -- CR 614.9 / 611.3a: the damaged permanent's controller as the damage would
    -- be dealt, so a creature that changed control redirects to its new
    -- controller.
    --
    -- Unprinted: a player recipient, who has no controller, so there is no
    -- destination and the effect does nothing. Parun.EffectLintSpec's
    -- controllerOfDealtToOffends keeps card data off it.
    RedirectDestination.ControllerOf DamageDirection.DealtTo -> do
      oid <- Recipient.objectOf (DamageEvent.target de)
      Recipient.ToPlayer <$> Projection.controllerOf oid gs
  Monad.mfilter (withinRangeOf gs (reachOf gs candidate)) $ case Recipient.objectOf dest of
    Nothing -> Monad.mfilter (maybe True (\x -> Foldable.elem x (Game.stillPlaying gs)) . Recipient.playerOf) (Just dest)
    Just oid -> liveDestination gs oid

-- | CR 108.4a: the damage source's controller as the damage is dealt, or its
-- owner if it has none (no scenario reaches a source with no controller).
-- Controller over owner is proved by
-- data/scenarios/aegis-of-honor-deals-a-stolen-spell-s-damage-to-its-controller-not-its-owner.json.
sourceController :: GameState.GameState -> DamageEvent.DamageEvent -> Maybe PlayerId.PlayerId
sourceController gs de = case DamageEvent.dealtByController de of
  Just controller -> Just controller
  Nothing -> Filter.owner =<< Projection.viewWithLastKnownAnywhere gs (DamageEvent.source de)

-- CR 801.13a / 801.18: is this redirected destination within the range of the
-- damage source's controller (CR 108.4a, `sourceController`)? Captain's
-- Maneuver's example: when it is not, the redirected portion is dealt to no one
-- (Parun.Engine.Event.Core.apply), where CR 614.9's guard leaves it on the
-- original recipient. Always for a planar source, or one with no controller.
-- Proved by
-- data/scenarios/range-of-influence/cr-801-13a-a-redirection-outside-the-damage-source-s-range-deals-nothing.json.
sourceReaches :: GameState.GameState -> DamageEvent.DamageEvent -> Recipient.Recipient -> Bool
sourceReaches gs de dest
  | Plane.exemptFromRange (DamageEvent.source de) gs = True
  | otherwise = maybe True (\controller -> recipientInRange gs controller dest) (sourceController gs de)

-- CR 801.13a / 801.18: whose range of influence bounds this replacement's
-- reach -- its controller's, or nobody's for a planar card's
-- (Plane.exemptFromRange), which every reader then treats as a row with no
-- controller. Parun.PlanechaseSpec's "CR 614.6 The Doctor's Tomb exiles ..."
-- proves it through `reaches`; no plane in `data/cards/` prints a damage
-- redirection.
reachOf :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Maybe PlayerId.PlayerId
reachOf gs candidate
  | Plane.exemptFromRange (ReplacementCandidate.source candidate) gs = Nothing
  | otherwise = ReplacementCandidate.controller candidate

-- CR 801.10: may a redirection controlled by this player send damage here?
-- Always for a row with no controller.
withinRangeOf :: GameState.GameState -> Maybe PlayerId.PlayerId -> Recipient.Recipient -> Bool
withinRangeOf gs controller dest = maybe True (\you -> recipientInRange gs you dest) controller

-- CR 614.9's two conditions asked of ONE object id, and the CR 613.1d re-tag
-- beside them. Split out of redirectDestination above so the PRINTED
-- destination below reaches the same three lines: a description and a baked id
-- must agree about what a live destination is, or Pariah and Turn the Tables
-- would disagree about a phased-out creature.
liveDestination :: GameState.GameState -> ObjectId.ObjectId -> Maybe Recipient.Recipient
liveDestination gs oid
  | not (Set.member oid (GameState.battlefield gs)) = Nothing
  | Projection.isCreatureOf oid gs = Just (Recipient.ToCreature oid)
  | Projection.isPlaneswalkerOf oid gs = Just (Recipient.ToPlaneswalker oid)
  | Projection.isBattleOf oid gs = Just (Recipient.ToBattle oid)
  | otherwise = Nothing

-- CR 614.9: which recipient a PRINTED redirection sends the damage to --
-- Pariah's "is dealt to enchanted creature instead".
--
-- The battlefield's UNIQUE match, read live at the damage event rather than
-- swept when the ability began, by CR 611.3a: a static ability's destination is
-- a description, so an Aura that changes what it enchants redirects somewhere
-- else from then on.
--
-- None is CR 614.9's "the effect does nothing", which Parun.Engine.Event.Core.apply
-- turns into the event handed back unchanged -- the same answer a baked
-- destination that left the battlefield gets, and for the same sentence.
-- SEVERAL is that answer too, and no card in the pool reaches it: the pool's
-- printed destinations are Filter.IsHostOfSource (Pariah) and Filter.IsSource
-- (Palisade Giant), and each names at most one permanent. Nothing in the type
-- stops a card describing several, so this is the answer the rule leaves for that shape -- it redirects to "another battle,
-- creature, planeswalker, or player" and never to a set.
--
-- The battlefield rather than every object, because that is where CR 614.9's
-- own guard puts a destination; liveDestination then answers the rest.
--
-- The Filter is read in the candidate's Context (candidateContext), and CR
-- 801.10 asked as redirectDestination asks it.
printedDestination :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Filter.Type.Filter Keyword.Type.Keyword -> Maybe Recipient.Recipient
printedDestination gs candidate filter_ =
  let viewOf = Projection.viewsOf gs
      context = candidateContext gs candidate
   in Monad.mfilter (withinRangeOf gs (reachOf gs candidate)) $ case filter (\oid -> Filter.matches context (viewOf oid) filter_) (Set.toList (GameState.battlefield gs)) of
        [oid] -> liveDestination gs oid
        _ -> Nothing

-- CR 614.9: is this row a redirection that would do nothing to this event,
-- its destination gone? Parun.Engine.Event.Core.apply then asks no one whether
-- to apply an optional one: both answers leave the event as proposed, so CR
-- 800.4g has no choice to hand on when its controller has left (Blood of the
-- Martyr's "you"). Proved by
-- data/scenarios/blood-of-the-martyr-asks-no-one-once-its-controller-has-left.json.
--
-- A CLASSIFICATION of effects, in `prevents`' genre: one arm per constructor,
-- no wildcard.
inertRedirect :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> DamageEvent.DamageEvent -> DamageRewrite.DamageRewrite effect -> Bool
inertRedirect gs candidate de rewrite = case rewrite of
  DamageRewrite.Redirect dest -> Maybe.isNothing (redirectDestination gs candidate de dest)
  DamageRewrite.RedirectNext _ dest -> Maybe.isNothing (redirectDestination gs candidate de dest)
  DamageRewrite.RedirectMatching filter_ -> Maybe.isNothing (printedDestination gs candidate filter_)
  DamageRewrite.PreventAll -> False
  DamageRewrite.PreventRemovingShieldCounter -> False
  DamageRewrite.PreventRemovingCounters _ -> False
  DamageRewrite.PreventNext _ -> False
  DamageRewrite.PreventAllBut _ -> False
  DamageRewrite.PreventUpTo _ _ -> False
  DamageRewrite.PreventHalf _ -> False
  DamageRewrite.Scale _ -> False
  DamageRewrite.RunEffects _ _ -> False
  DamageRewrite.TurnFaceUp -> False
  DamageRewrite.AlsoToSourceController -> False
  DamageRewrite.HealSourceFirst -> False

-- CR 615.12: could a prevention effect prevent any of this damage event, or is
-- this damage that "can't be prevented" (Spider-Punk)?
--
-- FALSE does not mean the prevention effect is inapplicable, and the rule is
-- emphatic about the difference: "any applicable prevention effects are STILL
-- APPLIED to it. Those effects won't prevent any damage, but any additional
-- effects they have will take place." So `applies` is untouched by this
-- question, the CR 616.1 loop still offers the row and still marks it applied --
-- which is CR 615.12a's "just once", falling straight out of the applied-set the
-- loop already carries -- and what changes is only that the event survives
-- undiminished and the shield is not spent ("existing damage prevention shields
-- won't be reduced by damage that can't be prevented"). The application's
-- ADDITIONAL effect still happens, in Parun.Engine.Event.Step.applyInertly.
--
-- An event can carry the fact itself (DamageEvent.unpreventable), Volcano
-- Hellion's "the damage can't be prevented" said of one instruction's damage.
--
-- Asked per EVENT, because that is what the rule's own subject is and what the
-- printed clauses narrow: Spider-Punk's sentence admits every event, and
-- Excruciator's admits only the ones its own 7/7 is the source of, on the same
-- board and in the same batch.
--
-- A DISJUNCTION over the standing effects, for CR 101.2's reason and the shape
-- every prohibition takes: one applicable "can't" is enough and nothing outvotes
-- it. `any` rather than a count because AnyPlayer puts one effect on the list
-- once per seat.
--
-- Delegated to Parun.Engine.PlayerEffect, which owns the CR 613.10/613.11 axis
-- this lives on, so this module never sees a PlayerEffect constructor -- it
-- reads only the DamagePattern each effect hands back, with the same
-- matchesDamagePattern that reads a shield's.
--
-- CR 109.5's "you" for one of these patterns is the controller of the ability's
-- own source (Questing Beast's "creatures you control"), derived here rather than
-- carried: unlike a floating shield row, both carriers of such a pattern name a
-- source to derive it from -- the printed static ability's permanent, and the
-- object a CR 611.2c stored effect resolved off (Lava Burst's own spell, still on
-- the stack while the damage it deals is proposed).
preventable :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> DamageEvent.DamageEvent -> Bool
preventable viewOf gs de = not (DamageEvent.unpreventable de) && not (Foldable.any (\(src, pat) -> matchesDamagePattern viewOf gs (patternContext gs src) pat de) (PlayerEffect.unpreventable gs))

-- CR 120.3 / 613.11: the keywords this damage event is dealt as though its source
-- had (Phyrexian Unlife), `preventable`'s reading of a pattern in its source's
-- context, one entry per matching effect. A Set first, since AnyPlayer lists one
-- effect once per seat.
dealtAsThough :: GameState.GameState -> DamageEvent.DamageEvent -> [Keyword.Type.Keyword]
dealtAsThough gs de =
  fmap (\(_, _, keyword) -> keyword) (filter (\(src, pat, _) -> matchesDamagePattern (Projection.viewsOf gs) gs (patternContext gs src) pat de) (Set.toList (Set.fromList (PlayerEffect.damageAsThough gs))))

-- CR 109.5's Context for a CR 613.10/613.11 pattern: the perspective is the
-- controller of the effect's own source, derived off the board rather than
-- carried. Shared by the two questions of that shape so they cannot disagree
-- about what "you" and IsSource mean.
patternContext :: GameState.GameState -> Maybe ObjectId.ObjectId -> Filter.Context
patternContext gs src = maybe id (\x -> Projection.framedBy x gs) src (Filter.contextIn gs (src >>= \oid -> Projection.controllerOf oid gs) src)

-- CR 614.9: is this rewrite a REDIRECTION -- "dealt instead to another permanent
-- or player"? The classification `redirectable` below is gated on, in the genre
-- of `prevents` and `spentInertly` above: one arm per constructor, no wildcard,
-- so a second rewrite that moves a damage event's recipient is asked here rather
-- than silently escaping a card's prohibition.
redirects :: Rewrite -> Bool
redirects rewrite = case rewrite of
  DamageRewrite.Redirect _ -> True
  -- The same rule with the destination described rather than named, so a card
  -- forbidding redirection (Lava Burst) stops both.
  DamageRewrite.RedirectMatching _ -> True
  -- And the same rule counted down, so it stops Harm's Way too.
  DamageRewrite.RedirectNext _ _ -> True
  DamageRewrite.PreventNext _ -> False
  DamageRewrite.PreventAll -> False
  DamageRewrite.PreventAllBut _ -> False
  DamageRewrite.PreventUpTo _ _ -> False
  DamageRewrite.PreventHalf _ -> False
  DamageRewrite.PreventRemovingShieldCounter -> False
  DamageRewrite.PreventRemovingCounters _ -> False
  -- CR 614.1a's two amount rewrites leave the recipient where it was, so neither
  -- deals the damage "instead to another permanent or player".
  DamageRewrite.Scale _ -> False
  -- The effects run in the damage's place, so nothing is dealt to anybody: no
  -- recipient moves and CR 614.17's prohibition has nothing to stop.
  DamageRewrite.RunEffects _ _ -> False
  -- The damage reaches the recipient it was proposed for.
  DamageRewrite.TurnFaceUp -> False
  DamageRewrite.AlsoToSourceController -> False
  DamageRewrite.HealSourceFirst -> False

-- CR 614.9: may a redirection effect move this damage event, or does a card
-- forbid it (Lava Burst)?
--
-- FALSE means the redirection is NOT APPLICABLE, and that is where this parts
-- company with `preventable` beside it. CR 615.12 keeps an inapplicable
-- prevention in the applicable set -- "any applicable prevention effects are
-- still applied to it ... any additional effects they have will take place" --
-- and rule 614.9 states no twin of that sentence; its only "the effect does
-- nothing" case is a destination that left the battlefield or a player who left
-- the game (redirectDestination above). So `applies` drops the row instead, and
-- CR 616.1's loop never offers it as a choice.
--
-- Asked per EVENT for `preventable`'s reason, and read through the same
-- matchesDamagePattern, so one reading of what a DamagePattern means serves CR
-- 615.1's shields, CR 615.12's prohibition and this one.
--
-- Delegated to Parun.Engine.PlayerEffect, which owns the CR 613.10/613.11 axis:
-- this module sees a DamagePattern and never a PlayerEffect constructor.
redirectable :: (ObjectId.ObjectId -> Filter.View) -> GameState.GameState -> DamageEvent.DamageEvent -> Bool
redirectable viewOf gs de = not (Foldable.any (\(src, pat) -> matchesDamagePattern viewOf gs (patternContext gs src) pat de) (PlayerEffect.unredirectable gs))

-- CR 615.12: is this the pairing the rule describes -- a PREVENTION effect
-- chosen against damage that CAN'T BE PREVENTED? Just means the application
-- happens and prevents nothing: Parun.Engine.Event's CR 616.1 loop hands the event
-- back undiminished and marks the row applied, spending neither a use nor a point
-- of shield.
--
-- The REWRITE comes back rather than a Bool, because CR 615.12's middle clause --
-- "any additional effects they have will take place" -- makes the inert
-- application's remaining obligation a question about which prevention this is.
-- Parun.Engine.Event.Step.applyInertly is where that is answered, per constructor, so
-- the classification stays here and the doing stays there.
--
-- The two halves above, asked together, and asked HERE so that the loop reads
-- one classification rather than composing two. `prevents` is the effect half
-- and refuses CR 614.1a's Scale, which prevents nothing and is not
-- what the rule is about: Furnace of Rath doubles unpreventable damage like any
-- other.
--
-- The wildcard is over (effect, event) PAIRS, where it is the only way to say
-- "this pair is not a prevention of damage" -- preventionBy's arrangement, for
-- preventionBy's reason: the per-constructor obligation is discharged by
-- `prevents`, which this delegates to.
inertPrevention :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Maybe Rewrite
inertPrevention gs candidate event = case (ReplacementCandidate.effect candidate, event) of
  (ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite _ _ _), ProposedEvent.WouldDealDamage de)
    | prevents rewrite && not (preventable (Projection.viewsOf gs) gs de) ->
        Just rewrite
  _ -> Nothing

-- CR 615.5 / 615.13: the application of a prevention effect that just happened,
-- carrying how much of the event it prevented and the additional effect it owes.
-- Nothing means the pair is not a prevention of damage at all.
--
-- `before` is the event as it was offered to Event.apply and `after` what came back,
-- so the amount is the CR 615.6 arithmetic read off the pair: Nothing means the event
-- does not happen at all, which is the whole of it prevented.
--
-- `inert` is Event.loop's own `inertPrevention` answer, Just when CR 615.12 made
-- this application prevent nothing, and it is what makes an UNDIMINISHED event
-- still report a prevention -- at an amount of 0. The rule is emphatic that such
-- an effect is still applied and that "any additional effects they have will take
-- place", and CR 615.5's rider travels on this record. Passed in rather than
-- re-derived: this function is handed no board, and the board it would have to
-- ask is not the one the classification was made against -- `applyInertly` has
-- run in between.
--
-- What the event OFFERED is recorded beside it, which an inert application's
-- rider still reads ("remove that many"; Parun.Types.Prevention.offered).
--
-- ZERO is therefore a load-bearing amount, and the two consumers in
-- Parun.Engine.Damage read it differently. The CR 615.5 rider queue takes every
-- entry, the rule owing the rider nothing about how much was prevented; CR
-- 615.13's DamagePrevented record is gated above 0, which is that rule's own
-- condition -- such an ability triggers each time a prevention effect is applied
-- "and prevents some or all of that damage".
--
-- The wildcard is over (effect, event) PAIRS, where it is the only way to say
-- "this pair is not a prevention of damage"; the per-constructor obligation this
-- module carries is discharged by `prevents` above, which the guard delegates to.
preventionBy :: Maybe Rewrite -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Maybe ProposedEvent.ProposedEvent -> Maybe Prevention.Prevention
preventionBy inert candidate before after = case (ReplacementCandidate.effect candidate, before) of
  (ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite _ _ _), ProposedEvent.WouldDealDamage de)
    | prevents rewrite ->
        let was = DamageEvent.amount de
            -- The event that did not happen prevented all of it (CR 615.6).
            now = maybe 0 DamageEvent.amount (after >>= asDamageEvent)
         in if Maybe.isJust inert || was > now
              then
                Just
                  Prevention.MkPrevention
                    { Prevention.by = ReplacementCandidate.identity candidate,
                      -- ONE ENTRY, this event's own: CR 120.1's source and the
                      -- recipient of the event as PROPOSED, which is the reading
                      -- CR 615.13 asks for --
                      -- its ability watches "damage that WOULD be dealt [and] is
                      -- prevented". Damage CAN now be redirected
                      -- (DamageRewrite.Redirect), and the two readings still
                      -- never diverge, because a redirect prevents nothing (CR
                      -- 615.1a) -- `prevents` refuses it above, so no redirect
                      -- ever reaches here. `groupPreventions` is what widens the
                      -- map, one batch at a time.
                      --
                      -- Zero on the CR 615.12 path, which `applyInertly` makes
                      -- exact: it hands the event back whole, so `now` is `was`.
                      Prevention.amounts = Map.singleton (DamageEvent.source de) (Map.singleton (DamageEvent.target de) (was - now)),
                      Prevention.offered = Map.singleton (DamageEvent.source de) (Map.singleton (DamageEvent.target de) was),
                      -- CR 615.5's additional effect, carried out of the loop
                      -- so a caller that CAN run effects finds it. Copied, not
                      -- inspected: this module never asks what the rider is.
                      Prevention.rider = ReplacementCandidate.rider candidate
                    }
              else Nothing
  _ -> Nothing

-- CR 615.13's "prevented THIS WAY": which object's own PRINTED prevention effect
-- an application was, or Nothing when no card printed it. What
-- TriggerCondition.SelfPreventsDamage compares against its bearer.
--
-- A floating row is always a card's: CR 615.3's shields are installed by the
-- resolution of a spell or ability, and `source` is the object whose text said
-- so. Proved by Parun.ReplacementSpec's "CR 615.9 / 615.13 samite ministration
-- gains life from a black source it named", where the shield and the delayed
-- trigger are both the instant's, so answering Nothing here withholds the life.
--
-- A permanent's is too, unless the row was minted onto it by a rule rather than
-- printed on its card -- CR 122.1c's shield-counter pair and CR 702.16e's
-- protection are the preventions that reach here that way. Neither is text the
-- card set up, so a "prevented this way" trigger on that same permanent is not
-- about either: the counter or the keyword prevented the damage and the printed
-- effect never applied. Rule 702.16e holds even where the card PRINTS the
-- keyword, "this way" pointing at the preceding sentence rather than at the
-- object.
--
-- READ OFF THE CANDIDATE rather than inferred from its effect, because rule
-- 702.16e's row is a plain PreventAll naming the permanent itself -- the same
-- value Phyrexian Vindicator and Stormwild Capridor print, so no reading of the
-- effect can separate them. The mark is made where the row is built and the
-- segments are still apart -- Parun.Engine.Projection.replacementsOf for the
-- keyword's permanent half, `collect`'s player segment for rule 702.16e's other
-- one; see Parun.Types.ReplacementProvenance.
printedBy :: CandidateId.CandidateId -> Maybe ObjectId.ObjectId
printedBy candidate = case candidate of
  CandidateId.OfFloating floating -> Just (FloatingCandidate.source floating)
  CandidateId.OfPermanent permanent -> case PermanentCandidate.provenance permanent of
    ReplacementProvenance.Minted -> Nothing
    ReplacementProvenance.Printed -> Just (PermanentCandidate.source permanent)

-- CR 615.13: collapse a batch's per-event preventions to one entry per applying
-- INSTANCE, carrying what that instance prevented from each source to each
-- recipient.
--
-- Keyed on the instance alone, which is the rule's own unit: 615.13 counts one
-- application of one prevention effect "to one or more simultaneous damage
-- events", whoever those events were addressed to. A shield over a player and
-- the permanents they control is the producer that tells the two readings
-- apart: one source's hits on both run CR 615.5's rider ONCE with that source's
-- total, which Parun.DamageReplacementSpec's Comeuppance "come back as ONE 5"
-- proves by counting the rider's damage events rather than summing them.
--
-- The recipients survive as the KEYS of the collapsed amount rather than as part
-- of the key, because a trigger scoped to one of them still has to read its own
-- share -- Selfless Squire's "damage that would be dealt to you", where the same
-- shield also covered a permanent.
--
-- Ascending by key, so the CR 608.2i record -- and therefore the CR 603.3b order
-- these triggers are offered in -- is canonical rather than gather-dependent.
--
-- A CR 615.12 entry, whose amount is 0, merges harmlessly and is the rule: one
-- application of one prevention effect to several simultaneous events reports
-- what it prevented across all of them, which the unpreventable ones added
-- nothing to. So a batch mixing the two still records CR 615.13's trigger --
-- some of the damage WAS prevented -- and a batch of only inert ones sums to 0,
-- which Parun.Engine.Damage's record then leaves out.
--
-- Only the two amounts are summed. CR 615.5's rider is a property of the
-- INSTANCE, and the key already fixes the instance, so every entry merged here
-- carries the same rider and taking either side is taking the same value.
--
-- The SOURCE is not keyed on either: it is the OUTER key of the collapsed amount,
-- beside the recipients within it, so one application covering two sources --
-- Comeuppance stopping two attackers in one combat damage step -- is still ONE
-- prevention under rule 615.13, and keeps both sources and each one's share.
-- data/scenarios/damage-replacement/cr-615-5-one-shield-stopping-two-attackers-deals-each-the-damage-prevented-from.json
-- proves the rider's per-source read and
-- data/scenarios/damage-replacement/cr-615-13-one-application-over-two-attackers-fires-once-naming-both.json
-- the trigger's, and Parun.DamageReplacementSpec's Comeuppance "ONE prevention
-- was recorded" the one record holding both.
groupPreventions :: [Prevention.Prevention] -> [Prevention.Prevention]
groupPreventions ps =
  let merge (a1, o1, r1) (a2, o2, _) = (Map.unionWith (Map.unionWith (+)) a1 a2, Map.unionWith (Map.unionWith (+)) o1 o2, r1)
      keyed =
        Map.fromListWith
          merge
          (fmap (\p -> (Prevention.by p, (Prevention.amounts p, Prevention.offered p, Prevention.rider p))) ps)
      rebuild (by, (amounts, offered, rider)) =
        Prevention.MkPrevention {Prevention.by = by, Prevention.amounts = amounts, Prevention.offered = offered, Prevention.rider = rider}
   in fmap rebuild (Map.toAscList keyed)

-- CR 615.7: when two or more applicable sources would deal damage to a shielded
-- recipient at the same time, that recipient chooses which damage the shield
-- prevents.
--
-- Asked as an allocation (`allocations`), the countdowns being counted in
-- points and so divisible.
--
-- CR 616.1's APNAP clause is honoured here too, and over the WHOLE batch rather
-- than only over the shield questions: `byApnap` groups the batch by chooser
-- before anything is asked, and the batch is walked turn by turn (CR 101.4):
-- `askSeat` asks one seat's divisions, then `settle` runs the threads
-- taking that turn (`turnOf`, Event.Damage.settlingSeat), whose CR 616.1
-- choices and "may" questions are asked there, before the next seat's division.
-- A lone ProposedEvent still has exactly one affected object and therefore one
-- chooser, which is why the batch is the only place the clause can be honoured
-- at all. Proved by the scenario
-- battletide-alchemist-asks-its-active-controller-before-a-later-seat-divides-a-shield.
--
-- The two rules settle DIFFERENT LEVELS and so cannot contend for this list. CR
-- 615.7's freedom is entirely within one chooser: `allocations` splits
-- a row's contested hits by whoever CR 616.1 asks about each of them -- both
-- read the chooser off the recipient through `chooserOf` -- so a row covering
-- recipients with two different choosers contributes one group each rather than
-- one group asked of the wrong player, and `askAllocation` divides only within
-- that player's own positions.
--
-- `asked` narrows the questions to those touching a thread it admits, and only
-- those threads are settled (Event.settleThreads); answers what `settle` built
-- and the threads left waiting, in batch order. Every question is read off the
-- board as this round began, with `tally` the batch's record of earlier rounds
-- (Event.Deal.settleThreads): a division is of what each shield had then, less
-- what earlier seats committed (`askAllocation`), though their threads have
-- since spent some of it.
orderBatch :: [PlayerId.PlayerId] -> Tally -> (DamageThread -> Bool) -> (DamageThread -> Int) -> (a -> (DamageThread, Allowances) -> Game.Type.Game a) -> a -> [DamageThread] -> Game.Type.Game (a, [DamageThread])
orderBatch order tally asked turnOf settle start threads = do
  gs <- State.gets Game.eventBoard
  -- Sorted FIRST: `allocations` reports batch positions.
  let sorted = byApnap order gs threads
      byPosition :: Map.Map Natural.Type.Natural DamageThread
      byPosition = Map.fromList (zip [0 ..] sorted)
      divisions = batchQuestions tally asked gs sorted
      seats = List.sortOn (seatOf order) (ListUtils.nubOrd (fmap (\(_, _, pid, _, _) -> pid) divisions))
      turns = Set.toAscList (Set.fromList (fmap (seatOf order) seats <> fmap turnOf (filter asked sorted)))
      takeTurn (allowances, built) turn = do
        divided <- Foldable.foldlM (askSeat asked sorted divisions) allowances (filter ((== turn) . seatOf order) seats)
        let -- When a position settles: its turn, waiting threads last, then
            -- batch order.
            settles j = fmap (\thread -> (if asked thread then turnOf thread else maxBound, j)) (Map.lookup j byPosition)
            shares = Map.unionWith Map.union (fmap (fmap (\n -> (n, n, 0))) divided) (reservations tally gs (\i j -> settles j > settles i) sorted)
            due = fmap (\(i, thread) -> (thread, Map.findWithDefault Map.empty i shares)) (filter (\(_, thread) -> asked thread && turnOf thread == turn) (zip [0 ..] sorted))
        settled <- Foldable.foldlM settle built due
        pure (divided, settled)
  (_, result) <- Foldable.foldlM takeTurn (Map.empty, start) turns
  pure (result, filter (not . asked) sorted)

-- A damage event settling in a batch, with the rows CR 614.5 keeps from applying
-- to it again. Two equal events can differ in the second, so the pair travels
-- together.
type DamageThread = (DamageEvent.DamageEvent, Set.Set CandidateId.CandidateId)

-- The threads some seat's question is about, before any narrowing.
questioned :: [PlayerId.PlayerId] -> Tally -> GameState.GameState -> [DamageThread] -> [DamageThread]
questioned order tally gs threads =
  let sorted = byApnap order gs threads
      positions = Set.fromList (Foldable.concatMap (\(_, _, _, ps, _) -> ps) (batchQuestions tally (const True) gs sorted))
   in fmap snd (filter (\(i, _) -> Set.member i positions) (zip [0 ..] sorted))

-- Every division one seat is owed about this batch, `divisions` being read off
-- the board as the batch began (`orderBatch`), and asked before the next seat's:
-- CR 616.1's APNAP clause.
--
-- Reading the live board instead is proved wrong by the scenario
-- eye-for-an-eye-added-after-a-shared-shield-takes-what-is-left.
--
-- CR 616.1 / 616.1e: where the order of the divisions shows (`contending`), the
-- seat chooses which row is divided next, over the whole batch:
-- docs/decisions/whether-two-shields-on-one-recipient-are-divided-together.md.
-- Not raised for rows `interchangeable` over the same hits. Proved by the
-- scenarios test-of-faith-divided-before-healing-salve-pays-three-counters and
-- healing-salve-divided-before-test-of-faith-leaves-one-counter.
askSeat :: (DamageThread -> Bool) -> [DamageThread] -> [Division] -> Divided -> PlayerId.PlayerId -> Game.Type.Game Divided
askSeat asked batch divisions allowances pid = do
  gs <- State.gets Game.eventBoard
  let viewOf = Projection.viewsOf gs
      preventions = Set.fromList (fmap (\(candidate, _, _, _, _) -> ReplacementCandidate.identity candidate) (filter (\(candidate, _, _, _, _) -> Foldable.any prevents (damageRewriteOf candidate)) divisions))
      -- A share of damage that can't be prevented stops none of it (CR 615.12).
      stops event identity_ = Set.notMember identity_ preventions || preventable viewOf gs event
      rowOf (candidate, _, _, _, _) = candidate
      positionsOf (_, _, _, positions, _) = positions
      identityOf = ReplacementCandidate.identity . rowOf . NonEmpty.head
      -- One entry per row, holding its divisions.
      rows = Maybe.mapMaybe NonEmpty.nonEmpty (List.groupBy (\a b -> ReplacementCandidate.identity (rowOf a) == ReplacementCandidate.identity (rowOf b)) (filter (\(_, _, chooser, _, _) -> chooser == pid) divisions))
      go divided waiting = case waiting of
        [] -> pure divided
        first : _ -> do
          let offered = contending stops batch divided waiting
              candidates = fmap (rowOf . NonEmpty.head) offered
              alike = interchangeable gs candidates && Foldable.all (\row -> fmap positionsOf row == fmap positionsOf first) offered
          next <-
            if alike
              then pure first
              else do
                answer <- Game.choose (Prompt.ChooseReplacement (Decide.deciderFor pid gs) pid (fmap entryOf candidates))
                pure (at offered answer first)
          after <- Foldable.foldlM (askAllocation stops asked batch) divided next
          go after (filter ((/= identityOf next) . identityOf) waiting)
  go allowances rows

-- The rows, among those a seat has still to divide, whose order against the
-- first one shows, itself included, in the order given: two that share a hit,
-- one of them holding more than the others might leave it, and whatever
-- contends with either in turn. Rows that together hold no more than the damage
-- all spend what they hold whichever is divided first.
contending :: (DamageEvent.DamageEvent -> CandidateId.CandidateId -> Bool) -> [DamageThread] -> Divided -> [NonEmpty.NonEmpty Division] -> [NonEmpty.NonEmpty Division]
contending stops batch divided rows =
  let indexed :: [(Natural.Type.Natural, NonEmpty.NonEmpty Division)]
      indexed = zip [0 ..] rows
      damage :: Map.Map Natural.Type.Natural DamageEvent.DamageEvent
      damage = Map.fromList (zipWith (\i (event, _) -> (i, unstopped stops divided i event)) [0 ..] batch)
      amountOver keep = Foldable.sum . fmap DamageEvent.amount . filter keep . Maybe.mapMaybe (\i -> Map.lookup i damage)
      holds (candidate, left, _, _, pool) = uncommitted divided (ReplacementCandidate.identity candidate) left pool
      -- The most `row` could stop of what `division` covers.
      mayStop row (_, _, _, positions, _) =
        Foldable.sum
          ( fmap
              (\other@(candidate, _, _, theirs, _) -> min (holds other) (amountOver (\event -> stops event (ReplacementCandidate.identity candidate)) (List.intersect positions theirs)))
              row
          )
      -- Whether the rows but `i`, its own, could leave a division less than it holds.
      squeezed i division@(_, _, _, positions, _) =
        holds division + Foldable.sum (fmap (\(_, other) -> mayStop other division) (filter ((/= i) . fst) indexed)) > amountOver (const True) positions
      squeezes (_, other) (i, row) = Foldable.any (\division -> holds division > 0 && mayStop other division > 0 && squeezed i division) row
      contends a b = squeezes a b || squeezes b a
      grow found waiting = case List.partition (\entry -> Foldable.any (contends entry) found) waiting of
        ([], _) -> found
        (joining, others) -> grow (found <> joining) others
   in fmap snd (List.sortOn fst (grow (take 1 indexed) (drop 1 indexed)))

-- A hit less what the divisions already made stop of it.
unstopped :: (DamageEvent.DamageEvent -> CandidateId.CandidateId -> Bool) -> Divided -> Natural.Type.Natural -> DamageEvent.DamageEvent -> DamageEvent.DamageEvent
unstopped stops divided i event =
  let stopped = Foldable.sum (Map.filterWithKey (\row _ -> stops event row) (Map.findWithDefault Map.empty i divided))
   in event {DamageEvent.amount = DamageEvent.amount event - min (DamageEvent.amount event) stopped}

-- What a row's pool has left beyond what the divisions already made give it.
uncommitted :: Divided -> CandidateId.CandidateId -> Natural.Type.Natural -> [Natural.Type.Natural] -> Natural.Type.Natural
uncommitted divided row left pool =
  let committed = Foldable.sum (fmap (\i -> Map.findWithDefault 0 row (Map.findWithDefault Map.empty i divided)) pool)
   in left - min left committed

-- `allocations`, narrowed to the questions touching a thread `asked` admits.
batchQuestions :: Tally -> (DamageThread -> Bool) -> GameState.GameState -> [DamageThread] -> [Division]
batchQuestions tally asked gs batch =
  let byPosition :: Map.Map Natural.Type.Natural DamageThread
      byPosition = Map.fromList (zip [0 ..] batch)
      touches = Foldable.any asked . Maybe.mapMaybe (\i -> Map.lookup i byPosition)
   in filter (\(_, _, _, positions, _) -> touches positions) (allocations tally gs batch)

-- CR 615.7's own sentence -- "the player or the controller of the permanent
-- chooses which damage the shield prevents" -- asked as an ALLOCATION: how many
-- of the countdown's points go to each event it is contested over. Harm's Way's
-- rulings say the same of the counted redirect, and say it in points: "If you
-- like, you can choose to redirect 1 damage that would be dealt by the chosen
-- source to each of two different recipients."
--
-- What there is to divide is the pool's remainder (`allocationPools`) less
-- whatever an earlier seat has already committed of it, capped at what this
-- seat's hits could absorb -- CR 615.7's "once the shield has been reduced to 0, any remaining damage is
-- dealt normally" read forwards. A shield is neither optional nor declinable, so
-- the answer must spend all of that; a division that does not, or that gives an
-- event more than its own amount as proposed, is rejected rather than repaired
-- and the canonical division stands. The proposed amount, not what a CR 616.1
-- choice later makes of it:
-- docs/decisions/whether-a-ceiling-divided-across-recipients-meets-damage-a-replacement-adds.md.
--
-- Several rows' divisions over the same hits are made one after another, in the
-- order `askSeat` asks for, each of what the earlier ones leave of the damage as
-- proposed, so no two shields are given the same damage:
-- docs/decisions/whether-two-shields-on-one-recipient-are-divided-together.md.
-- Proved by the scenarios two-healing-salves-on-one-player-stop-two-hill-giants
-- and a-second-shield-divides-only-what-the-first-leaves. What a row's share
-- finds taken by some other row goes back to the damage left
-- (Event.Deal.reopened).
--
-- Where some of the chooser's hits wait for a later round (`asked`), which
-- divides again what is left (`allocationPools`), only the hits settling now
-- are asked about: how much they take, from what the waiting hits cannot
-- absorb up to what they can, then how that divides over them. The rest stays
-- reserved for the waiting hits against a later seat's division. Proved by the
-- scenario cover-of-winter-divides-only-what-is-left-of-x-after-an-earlier-round.
--
-- Elided on the two readings the rule cannot tell apart: one hit, where the
-- whole share is forced onto it, and a share large enough for every hit, where
-- every division covers everything.
askAllocation :: (DamageEvent.DamageEvent -> CandidateId.CandidateId -> Bool) -> (DamageThread -> Bool) -> [DamageThread] -> Divided -> Division -> Game.Type.Game Divided
askAllocation stops asked ordered allowances (candidate, left, pid, positions, pool) = do
  gs <- State.get
  let identity_ = ReplacementCandidate.identity candidate
      source = ReplacementCandidate.source candidate
      byPosition :: Map.Map Natural.Type.Natural DamageThread
      byPosition = Map.fromList (zip [0 ..] ordered)
      (covered, located) = List.partition ((== 0) . DamageEvent.amount . snd . snd) (Maybe.mapMaybe (\i -> fmap (\thread -> (i, (thread, unstopped stops allowances i (fst thread)))) (Map.lookup i byPosition)) positions)
      group = fmap (snd . snd) located
      share = min (uncommitted allowances identity_ left pool) (Foldable.sum (fmap DamageEvent.amount group))
      (now, later) = List.partition (asked . fst . snd) located
      record :: [(Natural.Type.Natural, Natural.Type.Natural)] -> Divided
      record = Foldable.foldl' (\acc (i, n) -> Map.insertWith (<>) i (Map.singleton identity_ n) acc) (Foldable.foldl' (\acc (i, _) -> Map.insertWith (<>) i (Map.singleton identity_ 0) acc) allowances covered)
  if Foldable.length group < 2 || share >= Foldable.sum (fmap DamageEvent.amount group)
    then pure (record (zip (fmap fst located) (spendDown share group)))
    else
      if Foldable.null later
        then record . zip (fmap fst located) <$> divide source pid gs share group
        else do
          let nowEvents = fmap (snd . snd) now
              laterEvents = fmap (snd . snd) later
              laterTotal = Foldable.sum (fmap DamageEvent.amount laterEvents)
              lo = share - min share laterTotal
              hi = min share (Foldable.sum (fmap DamageEvent.amount nowEvents))
          taken <-
            if hi > lo
              then do
                answer <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor pid gs) pid source lo NumberFloor.Least (Just hi) Set.empty)
                pure (max lo (min hi answer))
              else pure hi
          nowDivision <- divide source pid gs taken nowEvents
          pure (record (zip (fmap fst now) nowDivision <> zip (fmap fst later) (spendDown (share - taken) laterEvents)))

-- CR 615.7: `askAllocation`'s division of `share` over `group`, asked where two
-- or more divisions differ.
divide :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural -> [DamageEvent.DamageEvent] -> Game.Type.Game [Natural.Type.Natural]
divide source pid gs share group =
  let canonical = spendDown share group
   in if Foldable.length group < 2 || share >= Foldable.sum (fmap DamageEvent.amount group)
        then pure canonical
        else do
          answer <- Game.choose (Prompt.AllocateDamage (Decide.deciderFor pid gs) pid source group share)
          pure
            ( if Foldable.length answer == Foldable.length group && Foldable.sum answer == share && Foldable.and (zipWith (\n event -> n <= DamageEvent.amount event) answer group)
                then answer
                else canonical
            )

-- Spend a countdown down a list of events in their own order, each taking as
-- much as it can. The canonical division, and the one parun settled a contested
-- batch by before the division became the shielded side's to choose.
spendDown :: Natural.Type.Natural -> [DamageEvent.DamageEvent] -> [Natural.Type.Natural]
spendDown countdown =
  snd . Traversable.mapAccumL (\left event -> let spend = min left (DamageEvent.amount event) in (left - spend, spend)) countdown

-- CR 615.7 / Harm's Way's rulings: the countdowns a batch cannot satisfy, one
-- entry per (row, pool, chooser) as (the row, what the pool has
-- left, whose choice it is, the batch positions it is contested over, and every
-- position drawing on that pool, whoever's).
--
-- The counted rewrites and no others, read off `allocationPools`, so another
-- counted rewrite is allocated rather than silently ordered.
--
-- The CONTEST is judged over the whole pool before the split by chooser, which is
-- the rule's own unit: the pool is exhausted by everything it admits, not by one
-- seat's share of it. Two seats sharing one row are then asked in APNAP order,
-- each seeing what is left (`askAllocation`).
allocations :: Tally -> GameState.GameState -> [DamageThread] -> [Division]
allocations tally gs threads =
  let viewOf = Projection.viewsOf gs
   in do
        (candidate, rewrite, left, hits) <- countedPools tally gs threads
        -- Nothing left divides one way only: no question. Proved by the scenario
        -- cover-of-winter-asks-no-division-once-an-earlier-round-spends-x.
        Monad.guard (left > 0 && left < Foldable.sum (fmap (DamageEvent.amount . snd) hits))
        -- Damage that can't be prevented is all dealt, whichever event spends the
        -- counters (CR 615.12), so a batch of nothing else divides nothing.
        Monad.guard (not (prevents rewrite) || Foldable.any (preventable viewOf gs . snd) hits)
        fmap
          (\(pid, ps) -> (candidate, left, pid, Set.toAscList (Set.fromList ps), fmap fst hits))
          (Map.toList (Map.fromListWith (<>) (Maybe.mapMaybe (\(position, event) -> fmap (\pid -> (pid, [position])) (chooserOf gs (ProposedEvent.WouldDealDamage event))) hits)))

-- Every pool of two or more hits a counted rewrite draws on in this batch, as
-- (the row, its rewrite, what the pool has left, the hits): `allocations`
-- divides those it cannot satisfy, `reservations` fixes the rest of a spanning
-- ceiling.
countedPools :: Tally -> GameState.GameState -> [DamageThread] -> [(ReplacementCandidate.ReplacementCandidate, Rewrite, Natural.Type.Natural, [(Natural.Type.Natural, DamageEvent.DamageEvent)])]
countedPools tally gs threads =
  let indexed :: [(Natural.Type.Natural, DamageThread)]
      indexed = zip [0 ..] threads
      viewOf = Projection.viewsOf gs
      grants = Projection.controlGrants gs
   in do
        candidate <- collect (Projection.replacementsAffecting gs) (const True) gs (StoredEffects.replacements (GameState.stored gs))
        Just rewrite <- [damageRewriteOf candidate]
        (left, hits) <- allocationPools tally gs candidate rewrite (hitsOf viewOf grants gs indexed candidate)
        Monad.guard (Foldable.length hits >= 2)
        pure (candidate, rewrite, left, hits)

-- A ceiling spanning a source's recipients (CeilingSpan.AcrossRecipients) that
-- covers every hit as proposed is divided too, before any CR 616.1 choice: each
-- event takes at most its own amount and whatever the ceiling has beyond the
-- proposed total, so a replacement raising one event afterward meets no more
-- of the ceiling than that, the share `partialCoverage` caps it at, and
-- `ceilingLeft` holds the total to the ceiling. Where a hit of the pool settles
-- after this one (`settlesAfter`), what this one takes of that
-- surplus is open, down to its own amount, and asked as it meets the row
-- (`claimSurplus`).
-- docs/decisions/whether-a-ceiling-divided-across-recipients-meets-damage-a-replacement-adds.md.
-- Keyed by batch position, as `askAllocation` records.
reservations :: Tally -> GameState.GameState -> (Natural.Type.Natural -> Natural.Type.Natural -> Bool) -> [DamageThread] -> Map.Map Natural.Type.Natural Allowances
reservations tally gs settlesAfter threads =
  Map.fromListWith
    (<>)
    ( do
        (candidate, rewrite, left, hits) <- countedPools tally gs threads
        let proposed = Foldable.sum (fmap (DamageEvent.amount . snd) hits)
            surplus = left - proposed
        Monad.guard (spansRecipients rewrite && left >= proposed)
        (position, event) <- hits
        let share = DamageEvent.amount event + surplus
            later = Foldable.sum (fmap (DamageEvent.amount . snd) (filter (settlesAfter position . fst) hits))
            open = surplus > 0 && Foldable.any (settlesAfter position . fst) hits
        pure (position, Map.singleton (ReplacementCandidate.identity candidate) (if open then DamageEvent.amount event else share, share, later))
    )

-- Cover of Winter's ruling: how much of this event a spanning ceiling's open
-- share (`reservations`) prevents, asked of the event's chooser as the row
-- meets it, from the event's amount as proposed up to its share, the event
-- itself and the surplus still unclaimed: what is left of the ceiling
-- (`ceilingLeft`) beyond the proposed amounts of the hits settling later, which
-- get it next. Proved by the scenario
-- cover-of-winter-leaves-a-later-hit-its-own-proposed-share-of-x-though-an-earlier-claims-surplus.
-- Elided where the event has not
-- risen past its amount as proposed, the one answer then.
-- docs/decisions/whether-a-ceiling-divided-across-recipients-meets-damage-a-replacement-adds.md.
claimSurplus :: Tally -> Allowances -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Game.Type.Game Allowances
claimSurplus tally allowances candidate event = case (Map.lookup (ReplacementCandidate.identity candidate) allowances, event) of
  (Just (least, most, later), ProposedEvent.WouldDealDamage de) | least < most -> do
    gs <- State.gets Game.eventBoard
    let amount = DamageEvent.amount de
        lo = min amount least
        unclaimed left = left - min left later
        hi = Foldable.minimum (amount : most : fmap unclaimed (Maybe.maybeToList (ceilingLeft gs tally candidate event)))
    claimed <- case chooserOf gs event of
      Just pid
        | hi > lo -> do
            answer <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor pid gs) pid (ReplacementCandidate.source candidate) lo NumberFloor.Least (Just hi) Set.empty)
            pure (max lo (min hi answer))
      _ -> pure hi
    pure (Map.insert (ReplacementCandidate.identity candidate) (claimed, claimed, 0) allowances)
  _ -> pure allowances

-- CR 615.7: what a batch's division gives each counted row on one event, as
-- (the least it may take there, the most, what the pool's hits settling after
-- it proposed), the first two equal except for an open share of a spanning
-- ceiling's surplus (`reservations`), and the third read only there.
type Allowances = Map.Map CandidateId.CandidateId (Natural.Type.Natural, Natural.Type.Natural, Natural.Type.Natural)

-- The most an allowance lets its row take of the event.
mostOf :: (Natural.Type.Natural, Natural.Type.Natural, Natural.Type.Natural) -> Natural.Type.Natural
mostOf (_, most, _) = most

-- Whether a rewrite's ceiling spans its source's recipients.
spansRecipients :: Rewrite -> Bool
spansRecipients rewrite = case rewrite of
  DamageRewrite.PreventUpTo span_ _ -> span_ == CeilingSpan.AcrossRecipients
  _ -> False

-- What the divisions made so far give each counted row, by batch position.
type Divided = Map.Map Natural.Type.Natural (Map.Map CandidateId.CandidateId Natural.Type.Natural)

-- One division question: `allocations`' entry.
type Division = (ReplacementCandidate.ReplacementCandidate, Natural.Type.Natural, PlayerId.PlayerId, [Natural.Type.Natural], [Natural.Type.Natural])

-- What a counted rewrite's hits draw on, as (what is left, the hits): one pool
-- for a row's countdown, and one per source for a ceiling spanning that
-- source's recipients (CeilingSpan.AcrossRecipients), read as the batch
-- begins, less what the row prevented of that source in the batch's earlier
-- rounds (`ceilingLeft`; Event.Deal.settleThreads). None for a rewrite with
-- nothing to divide. Proved by the scenarios
-- cover-of-winter-shares-only-what-is-left-of-x-after-an-earlier-round and
-- cover-of-winter-divides-only-what-is-left-of-x-after-an-earlier-round.
allocationPools :: Tally -> GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Rewrite -> [(Natural.Type.Natural, DamageEvent.DamageEvent)] -> [(Natural.Type.Natural, [(Natural.Type.Natural, DamageEvent.DamageEvent)])]
allocationPools tally gs candidate rewrite hits = case rewrite of
  DamageRewrite.PreventUpTo CeilingSpan.AcrossRecipients _ ->
    do
      pool <- Map.elems (Map.fromListWith (flip (<>)) (fmap (\hit -> (DamageEvent.source (snd hit), [hit])) hits))
      hit <- take 1 pool
      left <- Maybe.maybeToList (ceilingLeft gs tally candidate (ProposedEvent.WouldDealDamage (snd hit)))
      pure (left, pool)
  _ -> foldMap (\left -> [(left, hits)]) (allocationSupply gs candidate rewrite)

-- What a counted rewrite has left to divide: the number on its row
-- (`remainingOf`), or the counters on its permanent for one spending those.
allocationSupply :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Rewrite -> Maybe Natural.Type.Natural
allocationSupply gs candidate rewrite = case rewrite of
  DamageRewrite.PreventRemovingCounters kind -> Just (Projection.counterCount kind (ReplacementCandidate.source candidate) gs)
  _ -> remainingOf rewrite

-- Whether a batch divides this row's count (`allocationPools`) and some of it is
-- left; a spanning ceiling with none left is never offered (`ceilingLeft`).
hasCountdown :: GameState.GameState -> ReplacementCandidate.ReplacementCandidate -> Bool
hasCountdown gs candidate = case damageRewriteOf candidate of
  Just rewrite -> spansRecipients rewrite || Foldable.any (> 0) (allocationSupply gs candidate rewrite)
  Nothing -> False

-- The damage rewrite a candidate carries, and Nothing for a candidate that
-- rewrites some other class of event.
damageRewriteOf :: ReplacementCandidate.ReplacementCandidate -> Maybe Rewrite
damageRewriteOf candidate = case ReplacementCandidate.effect candidate of
  ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite _ _ _) -> Just rewrite
  _ -> Nothing

-- The indexed batch entries one candidate admits, CR 615.12's filter included.
--
-- CR 615.12's filter is a PREVENTION's: a redirect never prevents, so
-- unpreventable damage contends for Harm's Way's 2 exactly as any other damage
-- does, and `applies` alone says whether the row reaches it.
hitsOf :: (ObjectId.ObjectId -> Filter.View) -> [Projection.ControlGrant] -> GameState.GameState -> [(Natural.Type.Natural, DamageThread)] -> ReplacementCandidate.ReplacementCandidate -> [(Natural.Type.Natural, DamageEvent.DamageEvent)]
hitsOf viewOf grants gs indexed candidate =
  let contends event = case damageRewriteOf candidate of
        Just rewrite -> not (prevents rewrite) || preventable viewOf gs event || spentInertly rewrite
        Nothing -> False
   in do
        (position, (event, spent)) <- indexed
        Monad.guard (contends event)
        Monad.guard (not (Set.member (ReplacementCandidate.identity candidate) spent))
        Monad.guard (applies viewOf grants gs (ProposedEvent.WouldDealDamage event) candidate)
        pure (position, event)

-- CR 615.7: a candidate the batch's allocation gave none of its countdown to
-- covers none of this event, so CR 616.1 never offers it. Event.Step.freshCandidates's
-- filter, which is why the Map's shape stays here rather than being read there.
allocatedOut :: Allowances -> ReplacementCandidate.ReplacementCandidate -> Bool
allocatedOut allowances candidate = fmap mostOf (Map.lookup (ReplacementCandidate.identity candidate) allowances) == Just 0

-- A damage batch's record so far: the preventions CR 615.13 reports, and what
-- each CR 615.10 floor or half, and each row taking damage whole (`takesWhole`),
-- let through (a Passage: the row, and the event as it left that row, of 0 where
-- it took it). A redirect can land a second event of one source on one
-- recipient at one time, which
-- docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md
-- makes one event, so a row's amount spans both (`ceilingLeft`, `floorLeft`,
-- `halfLeft`). Beside them, what rows run in the damage's place (`insteadBy`).
type Tally = ([Prevention.Prevention], [Passage], [Instead])

type Passage = (CandidateId.CandidateId, DamageEvent.DamageEvent)

-- One event's share of what a row runs in the damage's place, under the key
-- `joinInsteads` joins by.
type Instead = (InsteadKey, PendingReplacementEffect.PendingReplacementEffect)

-- The row, then the source and the recipient (an object or a player) where the
-- row runs once for each.
type InsteadKey = (CandidateId.CandidateId, Maybe ObjectId.ObjectId, Maybe (Maybe ObjectId.ObjectId, Maybe PlayerId.PlayerId))

-- CR 614.1a: what a DamageRewrite.RunEffects row runs in this event's place, for
-- this event's amount; Nothing where the event stands or the row has no
-- controller to perform it (CR 109.5). `spent` is the rows CR 614.5 has used on
-- the event, this one included, and `cause` the event's own.
--
-- The row's slots carry CR 601.2c's target forward (Kill-Suit Cultist's "that
-- creature"). Beside them go the event's object recipient under
-- Binding.sparedPermanent, its player recipient under Binding.triggerPlayer, its
-- amount under Binding.eventAmount and the row's source under
-- Binding.triggerSource (CR 614.6, 113.7): Soul-Scar Mage's "that many -1/-1
-- counters on that creature".
insteadBy :: Set.Set CandidateId.CandidateId -> Maybe Cause.Cause -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Maybe ProposedEvent.ProposedEvent -> Maybe Instead
insteadBy spent cause candidate before after = case (ReplacementCandidate.effect candidate, before, after) of
  (ReplacementEffect.DamageR (DamageR.MkDamageR _ (DamageRewrite.RunEffects effects ifCant) _ _ eachSource), ProposedEvent.WouldDealDamage de, Nothing) -> do
    controller <- ReplacementCandidate.controller candidate
    let target = DamageEvent.target de
        namesRecipient = not (Set.disjoint (slotsNamed (effects <> ifCant)) (Set.fromList [Binding.sparedPermanent, Binding.triggerPlayer]))
    pure
      ( ( ReplacementCandidate.identity candidate,
          Monad.guard eachSource *> Just (DamageEvent.source de),
          Monad.guard namesRecipient *> Just (Recipient.objectOf target, Recipient.playerOf target)
        ),
        PendingReplacementEffect.MkPendingReplacementEffect
          { PendingReplacementEffect.effects = effects,
            PendingReplacementEffect.ifCant = ifCant,
            PendingReplacementEffect.targets =
              maybe id (Map.insert Binding.sparedPermanent . Set.singleton . Recipient.ToObject) (Recipient.objectOf target)
                . maybe id (Map.insert Binding.triggerPlayer . Set.singleton . Recipient.ToPlayer) (Recipient.playerOf target)
                . Map.insert Binding.triggerSource (Set.singleton (Recipient.ToObject (ReplacementCandidate.source candidate)))
                $ ReplacementCandidate.slots candidate,
            PendingReplacementEffect.controller = controller,
            PendingReplacementEffect.source = ReplacementCandidate.source candidate,
            PendingReplacementEffect.origin = PendingOrigin.Ordinary,
            PendingReplacementEffect.replaced = cause,
            PendingReplacementEffect.amount = Just (DamageEvent.amount de),
            PendingReplacementEffect.spent = spent
          }
      )
  _ -> Nothing

-- CR 510.2 / 700.1: the runs a settled batch owes, in the order each first
-- arose, `groupPreventions`' twin: one per row over the sum of what it
-- replaced, but one per source for "if a source would deal damage" (Soul-Scar
-- Mage) and one per recipient where the effects name it (Crumbling Sanctuary's
-- "that player"), each with that share.
-- docs/decisions/how-many-times-a-preventions-additional-effect-runs.md.
joinInsteads :: [Instead] -> [PendingReplacementEffect.PendingReplacementEffect]
joinInsteads insteads =
  let -- One recipient's slots stand for all: effects naming it are keyed by it.
      -- CR 614.5: a row spent on any part is spent on the whole.
      merge a b =
        a
          { PendingReplacementEffect.amount = (+) <$> PendingReplacementEffect.amount a <*> PendingReplacementEffect.amount b,
            PendingReplacementEffect.spent = Set.union (PendingReplacementEffect.spent a) (PendingReplacementEffect.spent b)
          }
      joined = Map.fromListWith (flip merge) insteads
   in Maybe.mapMaybe (\key -> Map.lookup key joined) (ListUtils.nubOrd (fmap fst insteads))

-- One source's damage to one player or object, whichever tag names it.
sameHit :: DamageEvent.DamageEvent -> DamageEvent.DamageEvent -> Bool
sameHit a b = DamageEvent.source a == DamageEvent.source b && Recipient.sameReferent (DamageEvent.target a) (DamageEvent.target b)

-- CR 702.64b / 615.10: what is left of a PreventUpTo row's ceiling for this
-- event's source and recipient (every recipient, for a CeilingSpan.AcrossRecipients
-- row), given what the row has prevented of it earlier
-- in the batch (`Tally`). A PreventRemovingCounters row's is the counters its
-- permanent still has ("if it has a +1/+1 counter on it"), each spent as it is
-- applied so the batch needs no tally. Nothing for every other rewrite;
-- Event.Step.freshCandidates withholds a row at Just 0, so CR 616.1 never
-- offers it, and Event.loop records it as applied (CR 614.5).
ceilingLeft :: GameState.GameState -> Tally -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Maybe Natural.Type.Natural
ceilingLeft gs (earlier, _, _) candidate event = case (ReplacementCandidate.effect candidate, event) of
  (ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite _ _ _), ProposedEvent.WouldDealDamage de) -> case rewrite of
    DamageRewrite.PreventUpTo span_ quantity ->
      let ceiling_ = Integer.toNaturalSaturating (rowQuantity gs candidate quantity)
          recipients byRecipient = case span_ of
            CeilingSpan.EachRecipient -> Recipient.atReferent (DamageEvent.target de) byRecipient
            CeilingSpan.AcrossRecipients -> Map.elems byRecipient
          spent =
            Foldable.sum
              ( do
                  prevention <- earlier
                  Monad.guard (Prevention.by prevention == ReplacementCandidate.identity candidate)
                  Just byRecipient <- [Map.lookup (DamageEvent.source de) (Prevention.amounts prevention)]
                  recipients byRecipient
              )
       in Just (ceiling_ - min ceiling_ spent)
    DamageRewrite.PreventRemovingCounters kind -> Just (Projection.counterCount kind (ReplacementCandidate.source candidate) gs)
    DamageRewrite.PreventAll -> Nothing
    DamageRewrite.PreventRemovingShieldCounter -> Nothing
    DamageRewrite.PreventNext _ -> Nothing
    DamageRewrite.PreventAllBut _ -> Nothing
    DamageRewrite.PreventHalf _ -> Nothing
    DamageRewrite.Scale _ -> Nothing
    DamageRewrite.Redirect _ -> Nothing
    DamageRewrite.RunEffects _ _ -> Nothing
    DamageRewrite.RedirectNext _ _ -> Nothing
    DamageRewrite.RedirectMatching _ -> Nothing
    DamageRewrite.TurnFaceUp -> Nothing
    DamageRewrite.AlsoToSourceController -> Nothing
    DamageRewrite.HealSourceFirst -> Nothing
  _ -> Nothing

-- CR 615.10: what is left of a PreventAllBut row's floor for this event's source
-- and recipient, given what the row has let through of it earlier in the batch
-- (`Tally`). Nothing for every other rewrite. Unlike the ceiling, a floor at
-- Just 0 is still offered: it prevents the whole event.
floorLeft :: Tally -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Maybe Natural.Type.Natural
floorLeft (_, passed, _) candidate event = case (ReplacementCandidate.effect candidate, event) of
  (ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite _ _ _), ProposedEvent.WouldDealDamage de) -> case rewrite of
    DamageRewrite.PreventAllBut surviving ->
      let through =
            Foldable.sum
              (fmap (\(_, earlier) -> DamageEvent.amount earlier) (filter (\(by, earlier) -> (by == ReplacementCandidate.identity candidate) && sameHit earlier de) passed))
       in Just (surviving - min surviving through)
    DamageRewrite.PreventAll -> Nothing
    DamageRewrite.PreventRemovingShieldCounter -> Nothing
    DamageRewrite.PreventRemovingCounters _ -> Nothing
    DamageRewrite.PreventNext _ -> Nothing
    DamageRewrite.PreventUpTo _ _ -> Nothing
    DamageRewrite.PreventHalf _ -> Nothing
    DamageRewrite.Scale _ -> Nothing
    DamageRewrite.Redirect _ -> Nothing
    DamageRewrite.RunEffects _ _ -> Nothing
    DamageRewrite.RedirectNext _ _ -> Nothing
    DamageRewrite.RedirectMatching _ -> Nothing
    DamageRewrite.TurnFaceUp -> Nothing
    DamageRewrite.AlsoToSourceController -> Nothing
    DamageRewrite.HealSourceFirst -> Nothing
  _ -> Nothing

-- CR 615.1a / 107.1a: how much of this event a PreventHalf row stops, given
-- what it stopped and let through of this source's damage to this recipient
-- earlier in the batch (`Tally`): half of the whole, rounded as printed, less
-- what it already stopped.
halfLeft :: Rounding.Rounding -> Tally -> ReplacementCandidate.ReplacementCandidate -> DamageEvent.DamageEvent -> Natural.Type.Natural
halfLeft rounding (earlier, passed, _) candidate de =
  let mine = (== ReplacementCandidate.identity candidate)
      stopped =
        Foldable.sum
          ( do
              prevention <- earlier
              Monad.guard (mine (Prevention.by prevention))
              Just byRecipient <- [Map.lookup (DamageEvent.source de) (Prevention.amounts prevention)]
              Recipient.atReferent (DamageEvent.target de) byRecipient
          )
      through = Foldable.sum (fmap (DamageEvent.amount . snd) (filter (\(by, e) -> mine by && sameHit e de) passed))
      whole = stopped + through + DamageEvent.amount de
      half = case rounding of
        Rounding.Up -> div (whole + 1) 2
        Rounding.Down -> div whole 2
   in min (DamageEvent.amount de) (half - min half stopped)

-- CR 615.10 / 615.1a / 614.9: what a floor, half, optional row or one taking
-- damage whole (`takesWhole`) just let through of `before` to its recipient,
-- read off the event before and after as `preventionBy` reads a prevention;
-- Nothing for any other row (`floorLeft`, `halfLeft`, `earlierAnswer`). Damage a redirection moved
-- elsewhere (Blood of the Martyr) was not let through, so it counts 0.
passageBy :: ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Maybe ProposedEvent.ProposedEvent -> Maybe Passage
passageBy candidate before after = case (ReplacementCandidate.effect candidate, before) of
  (ReplacementEffect.DamageR (DamageR.MkDamageR _ rewrite _ optional _), ProposedEvent.WouldDealDamage de)
    | tallied rewrite || takesWhole rewrite || optional ->
        Just (ReplacementCandidate.identity candidate, de {DamageEvent.amount = maybe 0 DamageEvent.amount (Monad.mfilter (Recipient.sameReferent (DamageEvent.target de) . DamageEvent.target) (after >>= asDamageEvent))})
  _ -> Nothing

-- CR 615.1a: what this optional row's controller already answered for this
-- event's source and recipient earlier in the batch (`Tally`): True if the row
-- prevented or moved some of it, False if it let it all through, Nothing if unasked or
-- if nobody may decline the row, whose passages a floor or half keeps for CR
-- 615.10 (`passageBy`; the scenario
-- temple-altisaurs-prevent-all-of-a-part-moved-onto-a-dinosaur-they-let-1-through-to
-- proves it). A redirect landing more of that damage there joins the one event
-- (docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md),
-- so the answer covers it: Battletide Alchemist's choice for each player is
-- made once (its ruling). Proved by the scenarios
-- battletide-alchemist-asks-once-per-player-though-more-damage-joins-hers and
-- battletide-alchemist-declined-once-stays-declined-for-more-damage-joining-it.
earlierAnswer :: Tally -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Maybe Bool
earlierAnswer (earlier, passed, _) candidate event = case (ReplacementCandidate.effect candidate, event) of
  (ReplacementEffect.DamageR r, ProposedEvent.WouldDealDamage de)
    | DamageR.optional r ->
        let mine = (== ReplacementCandidate.identity candidate)
            prevented = Foldable.any (\prevention -> mine (Prevention.by prevention) && Foldable.any (not . Foldable.null . Recipient.atReferent (DamageEvent.target de)) (Map.lookup (DamageEvent.source de) (Prevention.amounts prevention))) earlier
            passages = fmap (DamageEvent.amount . snd) (filter (\(by, e) -> mine by && sameHit e de) passed)
            -- CR 614.9: a passage of 0 is an optional redirection that moved
            -- all of it (`passageBy`).
            redirected = Foldable.elem 0 passages
            through = Foldable.any (> 0) passages
         in if prevented || redirected then Just True else if through then Just False else Nothing
  _ -> Nothing

-- CR 616.1: an optional row whose controller already let this source's damage
-- to this recipient through in the batch (`earlierAnswer`) modifies nothing, so
-- it is no effect "attempting to modify" the event: neither offered in CR
-- 616.1's choice nor counted among a thread's rows (Event.loop, which records
-- it as applied under CR 614.5, and Event.Damage.threadRows). Proved by the scenarios
-- battletide-alchemist-declined-once-raises-no-order-question-for-more-damage-joining-it
-- and battletide-alchemist-declined-once-lets-more-damage-wait-to-join-a-later-seat-s-move.
declinedEarlier :: Tally -> ReplacementCandidate.ReplacementCandidate -> ProposedEvent.ProposedEvent -> Bool
declinedEarlier tally candidate event = earlierAnswer tally candidate event == Just False

-- Is this a floating row good for one use (CR 614.3)?
isOneUse :: ReplacementCandidate.ReplacementCandidate -> Bool
isOneUse candidate = fmap snd (ReplacementCandidate.lifetime candidate) == Just Uses.Once

-- CR 616.1 / 700.1: the rows offered for this event, without each row passed
-- over for another earlier in the batch. A row whose text takes everything dealt
-- at once as its one event (`sweeps`) and took one hit takes every simultaneous
-- hit it reaches, so a second such row that reached the hit taken is left
-- nothing of this one, and a one-use row keeps its use. One answer covers one
-- chooser's hits, and another player's are theirs to choose for:
-- docs/decisions/which-simultaneous-hits-the-chosen-of-two-one-use-replacements-covers.md
-- and docs/decisions/whether-one-choice-between-damage-replacements-covers-simultaneous-damage.md.
--
-- A prevention applied to damage that can't be prevented (CR 615.12) took its
-- hit too, though it let all of it through: it was chosen, so it applies to
-- every hit before the row chosen after it does. Proved by the scenario
-- angel-of-suffering-chosen-before-pariah-mills-for-every-unpreventable-hit.
--
-- The earlier hit is asked about at this event's amount, its own being recorded
-- as 0. The first row to have taken a hit is never passed over, so some row of
-- those here always stays. A row speaking of one damaged creature (Vigor)
-- neither passes over nor is passed over for another recipient's hit
-- (`everyRecipient`).
withoutPassedOver :: GameState.GameState -> Tally -> ProposedEvent.ProposedEvent -> [ReplacementCandidate.ReplacementCandidate] -> [ReplacementCandidate.ReplacementCandidate]
withoutPassedOver gs (earlier, passed, _) event rows = case event of
  ProposedEvent.WouldDealDamage de ->
    let -- `preventionBy` records an inert application at 0.
        appliedInertly by left =
          Foldable.any
            (\prevention -> Prevention.by prevention == by && Foldable.any (not . Foldable.null . Recipient.atReferent (DamageEvent.target left)) (Map.lookup (DamageEvent.source left) (Prevention.amounts prevention)))
            earlier
        chooser = chooserOf gs . ProposedEvent.WouldDealDamage
        covers row left = everyRecipient row || Recipient.sameReferent (DamageEvent.target left) (DamageEvent.target de)
        taken = do
          (by, left) <- passed
          Monad.guard ((DamageEvent.amount left == 0 || appliedInertly by left) && chooser left == chooser de)
          row <- filter ((== by) . ReplacementCandidate.identity) rows
          Monad.guard (sweeps row && covers row left)
          pure (by, left)
        viewOf = Projection.viewsOf gs
        grants = Projection.controlGrants gs
        reached row (_, left) = applies viewOf grants gs (ProposedEvent.WouldDealDamage left {DamageEvent.amount = DamageEvent.amount de}) row
        passedOver row =
          sweeps row
            && Foldable.any (\hit -> covers row (snd hit) && reached row hit) (takeWhile ((/= ReplacementCandidate.identity row) . fst) taken)
     in if Foldable.null taken then rows else filter (not . passedOver) rows
  _ -> rows

-- CR 700.1: does this row take all the damage dealt at once as its one event? A
-- one-use row does (CR 614.3), and so does one worded "if damage would be dealt"
-- or "all damage that would be dealt"; not one worded for a source
-- (DamageR.eachSource), nor a "may" (`earlierAnswer`). Proved by the scenarios
-- force-bubble-beside-pariah-is-one-choice-for-simultaneous-combat-damage and
-- nine-lives-beside-pariah-is-a-choice-for-each-source.
sweeps :: ReplacementCandidate.ReplacementCandidate -> Bool
sweeps row = case ReplacementCandidate.effect row of
  ReplacementEffect.DamageR r -> takesWhole (DamageR.rewrite r) && (isOneUse row || not (DamageR.optional r || DamageR.eachSource r))
  _ -> False

-- CR 700.1: is every recipient's damage one event to this row? Not to one whose
-- additional effect names the damaged creature, Vigor's "another creature you
-- control" (Parun.Engine.Resolve.Effect.preventionRuns runs it once for each).
-- Proved by the scenarios two-vigors-are-a-choice-for-each-damaged-creature and
-- two-gideons-sacrifices-are-one-choice-for-a-player-and-their-creature.
everyRecipient :: ReplacementCandidate.ReplacementCandidate -> Bool
everyRecipient row = isOneUse row || not (Set.member Binding.became (foldMap (slotsNamed . PreventionRider.effects) (ReplacementCandidate.rider row)))

-- Does this rewrite take all of an event's damage off its recipient: preventing
-- it, moving it or running effects instead? The rows `withoutPassedOver` weighs.
takesWhole :: Rewrite -> Bool
takesWhole rewrite = case rewrite of
  DamageRewrite.PreventAll -> True
  DamageRewrite.Redirect _ -> True
  DamageRewrite.RunEffects _ _ -> True
  DamageRewrite.RedirectMatching _ -> True
  DamageRewrite.RedirectNext _ _ -> False
  DamageRewrite.PreventAllBut _ -> False
  DamageRewrite.PreventHalf _ -> False
  DamageRewrite.PreventRemovingShieldCounter -> True
  DamageRewrite.PreventRemovingCounters _ -> False
  DamageRewrite.PreventNext _ -> False
  DamageRewrite.PreventUpTo _ _ -> False
  DamageRewrite.Scale _ -> False
  DamageRewrite.TurnFaceUp -> False
  DamageRewrite.AlsoToSourceController -> False
  DamageRewrite.HealSourceFirst -> False

-- Does `passageBy` record what this row lets through, `takesWhole` aside? No
-- wildcard, so a later rewrite spanning a batch is asked here.
tallied :: Rewrite -> Bool
tallied rewrite = case rewrite of
  DamageRewrite.PreventAllBut _ -> True
  DamageRewrite.PreventHalf _ -> True
  DamageRewrite.PreventAll -> False
  DamageRewrite.PreventRemovingShieldCounter -> False
  DamageRewrite.PreventRemovingCounters _ -> False
  DamageRewrite.PreventNext _ -> False
  DamageRewrite.PreventUpTo _ _ -> False
  DamageRewrite.Scale _ -> False
  DamageRewrite.Redirect _ -> False
  DamageRewrite.RunEffects _ _ -> False
  DamageRewrite.RedirectNext _ _ -> False
  DamageRewrite.RedirectMatching _ -> False
  DamageRewrite.TurnFaceUp -> False
  DamageRewrite.AlsoToSourceController -> False
  DamageRewrite.HealSourceFirst -> False

-- CR 616.1 / 101.4: group a batch by whose CR 616.1 choice each event is, in
-- `order`, Game.apnapOrder or the order the active team named (CR 805.6,
-- Event.settleThreads). A stable sort, so events sharing a chooser keep their gather
-- order.
--
-- An event with no chooser -- its affected object has left -- sorts last with
-- the unseated, since `choose` will not prompt for it either.
byApnap :: [PlayerId.PlayerId] -> GameState.GameState -> [DamageThread] -> [DamageThread]
byApnap order gs = List.sortOn (apnapRank order gs . fst)

-- How far down `order` this event's CR 616.1 chooser sits.
apnapRank :: [PlayerId.PlayerId] -> GameState.GameState -> DamageEvent.DamageEvent -> Int
apnapRank order gs de = maybe (Foldable.length order) (seatOf order) (chooserOf gs (ProposedEvent.WouldDealDamage de))

-- CR 101.4: how far down `order`, usually Game.apnapOrder, a player sits. A
-- player off it sorts last, the fallback Resolve.objectRefObjects takes for the
-- same lookup.
seatOf :: [PlayerId.PlayerId] -> PlayerId.PlayerId -> Int
seatOf order pid = Maybe.fromMaybe (Foldable.length order) (List.elemIndex pid order)

-- CR 101.4 / 616.1: these in the APNAP order of the seat each one's choices
-- are, the given order kept within a seat. A team sharing a turn goes in seat
-- order (CR 805.6, Game.apnapOrder).
bySeat :: GameState.GameState -> (a -> Maybe PlayerId.PlayerId) -> [a] -> [a]
bySeat gs seat =
  let order = Game.apnapOrder gs
   in List.sortOn (maybe (Foldable.length order) (seatOf order) . seat)

asDamageEvent :: ProposedEvent.ProposedEvent -> Maybe DamageEvent.DamageEvent
asDamageEvent event = case event of
  ProposedEvent.WouldDealDamage de -> Just de
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

asDestruction :: ProposedEvent.ProposedEvent -> Maybe ObjectId.ObjectId
asDestruction event = case event of
  ProposedEvent.WouldBeDestroyed target _ _ -> Just target
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

-- asDestruction's twin one event class over: the permanent that actually becomes
-- untapped, or Nothing when a replacement took the event.
asUntap :: ProposedEvent.ProposedEvent -> Maybe ObjectId.ObjectId
asUntap event = case event of
  ProposedEvent.WouldUntap oid -> Just oid
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

-- asUntap's twin one event class over: the player who actually draws a card,
-- and which draw it still is (DrawKind), or Nothing when a replacement took the
-- event (CR 614.6).
asDraw :: ProposedEvent.ProposedEvent -> Maybe (PlayerId.PlayerId, DrawKind.DrawKind)
asDraw event = case event of
  ProposedEvent.WouldDraw pid kind -> Just (pid, kind)
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing

-- asDraw's twin one event class up: who was instructed to carry out THIS
-- instruction and how many times once CR 616.1's loop has settled it, or Nothing
-- when a row replaced it outright (CR 614.6). A row that turns one instruction
-- into another (Eligeth, Crossroads Augur's draw instead of a scry) proposes the
-- new one as an event of its own, so a different instruction here is none.
asPerformed :: PlayerInstruction.PlayerInstruction -> ProposedEvent.ProposedEvent -> Maybe (PlayerId.PlayerId, Natural.Type.Natural)
asPerformed instruction event = case event of
  ProposedEvent.WouldPerform performed _ pid n
    | performed == instruction -> Just (pid, n)
    | otherwise -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing

-- asPerformed one rule over. Answers the WHOLE payload rather than a pair, since
-- Parun.Types.Throw's fields are all read back by Parun.Engine.Event's flip and
-- roll funnels and naming them beats ordering them.
asThrow :: ProposedEvent.ProposedEvent -> Maybe Throw.Throw
asThrow event = case event of
  ProposedEvent.WouldThrow throw -> Just throw
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing

asCounters :: ProposedEvent.ProposedEvent -> Maybe (ObjectId.ObjectId, Map.Map CounterCause.CounterCause (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural))
asCounters event = case event of
  ProposedEvent.WouldPutCounters oid shares -> Just (oid, shares)
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

-- asCounters' player half.
asPlayerCounters :: ProposedEvent.ProposedEvent -> Maybe (PlayerId.PlayerId, Map.Map CounterCause.CounterCause (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Type.Natural))
asPlayerCounters event = case event of
  ProposedEvent.WouldPutPlayerCounters pid shares -> Just (pid, shares)
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

-- asPlayerCounters' sibling one event class over: the player who would lose life
-- and how much of the loss has survived, or Nothing when a replacement took the
-- event outright. The CAUSE is dropped for that function's reason -- what the
-- funnel needs back is the loss to carry out, and the provenance has already been
-- read by every row that could apply.
asLifeLoss :: ProposedEvent.ProposedEvent -> Maybe (PlayerId.PlayerId, Natural.Type.Natural)
asLifeLoss event = case event of
  ProposedEvent.WouldLoseLife _ pid n -> Just (pid, n)
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

-- asLifeLoss one event class over: the permanent losing counters to damage, the
-- kind, and how many of them the replacements left the removal at.
asCounterLoss :: ProposedEvent.ProposedEvent -> Maybe (ObjectId.ObjectId, CounterKind.CounterKind Keyword.Type.Keyword, Natural.Type.Natural)
asCounterLoss event = case event of
  ProposedEvent.WouldLoseCountersToDamage oid kind n -> Just (oid, kind, n)
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

-- CR 122.1: how many counters of one kind an object has, zero for an object with
-- none and zero for one that is not there.
countersOn :: CounterKind.CounterKind Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
countersOn kind oid gs = maybe 0 (Map.findWithDefault 0 kind . Object.counters) (Game.lookupObject oid gs)

-- asLifeLoss the other direction: the player who would gain life and how much of
-- the gain has survived, or Nothing when a replacement took the event outright.
asLifeGain :: ProposedEvent.ProposedEvent -> Maybe (PlayerId.PlayerId, Natural.Type.Natural)
asLifeGain event = case event of
  ProposedEvent.WouldGainLife _ pid n -> Just (pid, n)
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

asTokens :: ProposedEvent.ProposedEvent -> Maybe (PlayerId.PlayerId, PlayerId.PlayerId, Seq.Seq TokenLot.TokenLot)
asTokens event = case event of
  ProposedEvent.WouldCreateTokens creator controller lots -> Just (creator, controller, lots)
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldBeginPhase {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

-- CR 500.7 / 614.10a: whether a skip naming `named` takes the beginning the
-- engine offers. A skip of any turn takes an extra turn too (Magosi, the
-- Waterveil's ruling); every other window only itself.
skipCovers :: SkipWindow.SkipWindow -> SkipWindow.SkipWindow -> Bool
skipCovers named offered = case (named, offered) of
  (SkipWindow.WholeTurn TurnKind.AnyTurn, SkipWindow.WholeTurn _) -> True
  _ -> named == offered

-- CR 500.11 / 614.1b: an extra turn is beginning, so the steps and phases IT
-- skips become floating replacement effects, one per selector. Called by
-- Engine.takeNextTurn at the moment the turn actually begins, and only for a turn
-- that does begin (CR 800.4k).
--
-- Here rather than in Parun.Engine.Resolve, which installs Effect.SkipPhase's
-- rows: the two differ only on WHEN the row exists, and this module is the one
-- that reads StoredEffects.replacements. The row is the shape Resolve builds for a
-- "next" skip -- PhaseR, scoped to the taker, Uses.Once -- so
-- Event.beginsPhase answers a turn-scoped skip and a next-occurrence skip
-- through one mechanism, and CR 616.1's loop orders them against each other
-- for free.
--
-- Installed AT THE TURN'S START rather than at the resolution that created the
-- turn, which is the whole point: CR 614.10a's "next" would otherwise name
-- whatever step came first in the meantime, and CR 500.7 lets that be a different
-- turn entirely. CR 614.10 bars skipping a step, phase or turn that has already
-- started; nothing of this turn has started yet, since Engine.beginTurnOf has
-- only scheduled it and Engine.runStep asks Event.beginsPhase before the untap step's
-- first observable moment.
--
-- Expiry.AtCleanup, not Never, and not because of CR 514.2 -- the card states no
-- duration. The skip names ONE turn and cannot apply to another, so the last
-- moment of that turn is the last moment it could matter, and AtCleanup is the
-- store for exactly that. Uses.Once is CR 614.10a's per-occurrence spend, and it
-- is what actually fires for the one card in the pool. The sweep reaches a turn
-- whose ending phase was skipped too, Engine.cleanupSecondAction running it on
-- that road as well, so an unspent row is held to its turn there as here.
installTurnSkips :: ExtraTurn.ExtraTurn -> GameState.GameState -> GameState.GameState
installTurnSkips entry gs =
  let install g selector =
        let (ts, g1) = Game.freshTimestamp g
            active =
              ActiveReplacement.MkActiveReplacement
                { ActiveReplacement.effect =
                    ReplacementEffect.PhaseR
                      PhaseR.MkPhaseR
                        { PhaseR.phases =
                            PhasePattern.MkPhasePattern
                              { PhasePattern.whichPhase = SkipWindow.PartOfTurn selector,
                                -- The turn's taker, which for a step or phase OF that
                                -- turn is also whose step it is (see PhasePattern).
                                PhasePattern.whosePhase = ControllerRelation.Among (Set.singleton (ExtraTurn.taker entry))
                              },
                          PhaseR.rewrite = PhaseRewrite.Skip
                        },
                  -- CR 113.7: the source of the effect that created the turn.
                  ActiveReplacement.source = ExtraTurn.source entry,
                  -- CR 109.5's "you" for this row. Nothing reads it: Among
                  -- names its player outright, relationHolds asking the "you"
                  -- only of Related. The TAKER rather than the effect's controller,
                  -- because these skips ride the turn (see Parun.Types.ExtraTurn)
                  -- and the effect that created it is long gone by the time the
                  -- turn begins.
                  ActiveReplacement.controller = ExtraTurn.taker entry,
                  ActiveReplacement.timestamp = ts,
                  ActiveReplacement.expiry = Expiry.AtCleanup,
                  ActiveReplacement.uses = Uses.Once,
                  ActiveReplacement.origin = ReplacementOrigin.Other,
                  ActiveReplacement.spellExile = Nothing,
                  -- No clause: the skip is unconditional (see
                  -- Parun.Types.ActiveReplacement).
                  ActiveReplacement.condition = Nothing,
                  ActiveReplacement.rider = Nothing,
                  ActiveReplacement.slots = Map.empty,
                  -- CR 608.2h, for every row's reason; a PhaseR reads none.
                  ActiveReplacement.choices = SourceContext.choicesOf (Game.acquisitionOf (ExtraTurn.source entry) g) (ExtraTurn.source entry) g
                }
         in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored g1)}}
   in Foldable.foldl' install gs (Set.toAscList (ExtraTurn.skipped entry))

-- CR 608.2n's move is what all four of these rows watch, and
-- Parun.Engine.Resolve.finishSpell mints them immediately before it proposes that
-- move, so each rewrite and every other row watching the same move reach CR
-- 616.1's loop together and the spell's controller orders them (CR 616.1e). Rest
-- in Peace over a bought-back Elvish Fury is the board that observes it: buyback
-- first puts the card in its owner's hand, Rest in Peace first exiles it and CR
-- 614.6 leaves buyback nothing to replace. Parun.CastSpec's "CR 616.1e buyback
-- taken before Rest in Peace puts the spell into its owner's hand" and "CR 616.1e
-- Rest in Peace taken first exiles the bought-back spell instead" drive both
-- orders.
--
-- MINTED AT THE MOVE rather than gathered off the stack as printed rows, which is
-- how each rule's "as it resolves" is scoped: all four leave a countered (CR
-- 701.6a) or a fizzled (CR 608.2b) spell in the graveyard, and neither road
-- reaches finishSpell, so a standing row keyed on a graveyard destination would
-- over-apply to both.
--
-- installTurnSkips' shape in every other respect. Uses.Once and Expiry.Never are
-- flashback's pair (Parun.Engine.Cast.armCastFromGraveyard): the move happens
-- once, and none of the four rules states a duration. A row another is taken
-- ahead of is left unspent and is inert, CR 400.7 giving the moved card a new id
-- that Filter.IsSource cannot match -- and `rowApplied` reads that leftover back
-- out.
--
-- ReplacementOrigin.Other, not SelfReplacement: CR 604.2 has a static ability
-- create the continuous effect, and CR 614.15 scopes a self-replacement to an
-- effect of a RESOLVING spell replacing that spell's own effect. So CR 616.1a
-- buckets neither these nor Rest in Peace, and CR 616.1e is the step that applies.
installSpellMoveRow :: Maybe SpellExile.SpellExile -> Zone.Zone -> Bool -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> (Timestamp.Timestamp, GameState.GameState)
installSpellMoveRow spellExile destination shuffling spellId caster gs =
  let (ts, gs1) = Game.freshTimestamp gs
      active =
        ActiveReplacement.MkActiveReplacement
          { ActiveReplacement.effect =
              ReplacementEffect.ZoneChangeR
                ( ZoneChangeR.MkZoneChangeR
                    ZoneChangePattern.MkZoneChangePattern
                      { -- Each of the four rules names the destination it
                        -- replaces, so the pattern does too -- and a row that
                        -- named none would re-fire on its own output.
                        ZoneChangePattern.whenDestination = Just Zone.Graveyard,
                        ZoneChangePattern.whoseObject = ControllerRelation.Related PlayerRelation.AnyPlayer,
                        -- Each says "this spell", so the row is scoped to the
                        -- object it was minted for -- castFromGraveyardExile's
                        -- Filter.IsSource, and for its reason.
                        ZoneChangePattern.whatObject = Filter.Type.IsSource,
                        ZoneChangePattern.whenDiscarded = Nothing,
                        ZoneChangePattern.causedBy = Nothing,
                        ZoneChangePattern.duringResolution = False
                      }
                    destination
                    False
                    shuffling
                    LibraryPosition.defaultValue
                    False
                    Nothing
                    Seq.empty
                ),
            -- CR 113.7: the spell itself, which the pattern's IsSource is
            -- compared against.
            ActiveReplacement.source = spellId,
            -- CR 109.5's "you". Nothing in these rewrites reads it -- each
            -- destination is the OWNER's zone, which Event.changeZone decides off
            -- the moving object (CR 400.3) -- but the row carries it as every
            -- other row does, armCastFromGraveyard's posture.
            ActiveReplacement.controller = caster,
            ActiveReplacement.timestamp = ts,
            ActiveReplacement.expiry = Expiry.Never,
            ActiveReplacement.uses = Uses.Once,
            ActiveReplacement.origin = ReplacementOrigin.Other,
            ActiveReplacement.spellExile = spellExile,
            -- No clause: each rule's own condition is a fact finishSpell has
            -- already read before minting the row (see
            -- Parun.Types.ActiveReplacement).
            ActiveReplacement.condition = Nothing,
            ActiveReplacement.rider = Nothing,
            ActiveReplacement.slots = Map.empty,
            -- CR 608.2h, for every row's reason; no pattern here reads one.
            ActiveReplacement.choices = SourceContext.choicesOf (Game.acquisitionOf spellId gs) spellId gs
          }
   in (ts, gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored gs1)}})

-- CR 702.27a's second static ability: "if the buyback cost was paid, put this
-- spell into its owner's hand instead of into that player's graveyard as it
-- resolves". Its condition is the designation Parun.Engine.Cast.stampBoughtBack
-- wrote.
installBuybackReturn :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> (Timestamp.Timestamp, GameState.GameState)
installBuybackReturn = installSpellMoveRow Nothing Zone.Hand False

-- CR 702.88a's static ability: "if this spell was cast from your hand, instead of
-- putting it into your graveyard as it resolves, exile it".
--
-- The DELAYED ABILITY rule 702.88a creates is not this row's: a ZoneChangeR
-- rewrites a destination and nothing else, so finishSpell arms it after the move
-- lands, against the incarnation CR 400.7 minted -- and only where `rowApplied`
-- says THIS row is what moved the card, CR 614.6 leaving an outraced rule 702.88a
-- nothing to apply.
installReboundExile :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> (Timestamp.Timestamp, GameState.GameState)
installReboundExile = installSpellMoveRow (Just SpellExile.Rebound) Zone.Exile False

-- CR 716.3d's first sentence: "Instead of putting a spell that was cast as an
-- Adventure into its owner's graveyard as it resolves, its controller exiles it."
-- Its second sentence -- the permission on the exiled card -- is finishSpell's,
-- armed off `rowApplied` the way rule 702.88a's delayed ability is.
installAdventureExile :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> (Timestamp.Timestamp, GameState.GameState)
installAdventureExile = installSpellMoveRow (Just SpellExile.Adventure) Zone.Exile False

-- CR 721.3d: "As an Omen spell resolves, its controller shuffles it into its
-- owner's library instead of putting it into its owner's graveyard as it
-- resolves." CR 701.24a's randomisation is the row's own `shuffling` rider --
-- Nexus of Fate's -- which is what keeps the shuffle from happening on an order
-- that sent the card somewhere other than a library.
installOmenShuffle :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> (Timestamp.Timestamp, GameState.GameState)
installOmenShuffle = installSpellMoveRow Nothing Zone.Library True

-- CR 614.3 / 614.6: is the row installSpellMoveRow minted at `ts` what moved the
-- card? `consume` deletes a spent Uses.Once row, so a row still standing is one
-- CR 616.1's loop never chose -- which is how finishSpell tells rule 702.88a's own
-- exile from Rest in Peace's, the two being the same destination.
rowApplied :: ObjectId.ObjectId -> Timestamp.Timestamp -> GameState.GameState -> Bool
rowApplied spellId ts gs =
  let standing active = ActiveReplacement.source active == spellId && ActiveReplacement.timestamp active == ts
   in not (Foldable.any standing (StoredEffects.replacements (GameState.stored gs)))

asPhaseBegin :: ProposedEvent.ProposedEvent -> Maybe (SkipWindow.SkipWindow, PlayerId.PlayerId)
asPhaseBegin event = case event of
  ProposedEvent.WouldBeginPhase selector pid -> Just (selector, pid)
  ProposedEvent.WouldChangeZone {} -> Nothing
  ProposedEvent.WouldEnter _ -> Nothing
  ProposedEvent.WouldDealDamage _ -> Nothing
  ProposedEvent.WouldBeDestroyed {} -> Nothing
  ProposedEvent.WouldPutCounters {} -> Nothing
  ProposedEvent.WouldLoseCountersToDamage {} -> Nothing
  ProposedEvent.WouldPutPlayerCounters {} -> Nothing
  ProposedEvent.WouldCreateTokens {} -> Nothing
  ProposedEvent.WouldTurnFaceUp {} -> Nothing
  ProposedEvent.WouldBecomeAttached {} -> Nothing
  ProposedEvent.WouldTransform {} -> Nothing
  ProposedEvent.WouldSetInMotion {} -> Nothing
  ProposedEvent.WouldUntap _ -> Nothing
  ProposedEvent.WouldLoseLife {} -> Nothing
  ProposedEvent.WouldGainLife {} -> Nothing
  ProposedEvent.WouldDraw _ _ -> Nothing
  ProposedEvent.WouldPerform {} -> Nothing
  ProposedEvent.WouldThrow _ -> Nothing
  ProposedEvent.WouldLoseGame {} -> Nothing
  ProposedEvent.WouldCounter {} -> Nothing
  ProposedEvent.WouldPlaneswalk {} -> Nothing

-- CR 614.3: one floating row from `src`, controlled by `controller`, with
-- `slot` bound to `oid`, and the timestamp it was stored at.
replacementRow :: ObjectId.ObjectId -> PlayerId.PlayerId -> SlotName.SlotName -> ObjectId.ObjectId -> ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> GameState.GameState -> (Timestamp.Timestamp, GameState.GameState)
replacementRow src controller slot oid = floatingRow ReplacementOrigin.Other src controller (Map.singleton slot oid)

-- replacementRow with its CR 614.15 origin and its slots given. Uses.Once with
-- expiry Never, since the object it names enters or leaves the stack once and
-- the rider states no duration.
floatingRow :: ReplacementOrigin.ReplacementOrigin -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName ObjectId.ObjectId -> ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> GameState.GameState -> (Timestamp.Timestamp, GameState.GameState)
floatingRow origin src controller slots effect gs =
  let (ts, stamped) = Game.freshTimestamp gs
      active =
        ActiveReplacement.MkActiveReplacement
          { ActiveReplacement.effect = effect,
            ActiveReplacement.source = src,
            ActiveReplacement.controller = controller,
            ActiveReplacement.timestamp = ts,
            ActiveReplacement.expiry = Expiry.Never,
            ActiveReplacement.uses = Uses.Once,
            ActiveReplacement.origin = origin,
            ActiveReplacement.spellExile = Nothing,
            ActiveReplacement.condition = Nothing,
            ActiveReplacement.rider = Nothing,
            ActiveReplacement.slots = fmap (Set.singleton . Recipient.ToObject) slots,
            ActiveReplacement.choices = SourceContext.choicesOf (Game.acquisitionOf src gs) src gs
          }
   in (ts, stamped {GameState.stored = (GameState.stored stamped) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored stamped)}})

-- Drop the row `floatingRow` stored at `ts`, spent or not: the event it was
-- minted for is over.
forgetRow :: Timestamp.Timestamp -> GameState.GameState -> GameState.GameState
forgetRow ts gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.replacements = filter ((/= ts) . ActiveReplacement.timestamp) (StoredEffects.replacements (GameState.stored gs))}}

-- CR 614.15: a rider the instruction conditions on the entrant ("if a land
-- enters this way"), over `entrant`, already materialized. A self-replacement, so
-- CR 616.1a applies it ahead of every other entry rewrite (Spelunking's untaps a
-- land after it), and offered through CR 616.1f's loop, so an entrant that comes
-- to match by copying is rewritten too (CR 614.12, 616.2). Scoped by
-- Filter.IsSource, installSpellMoveRow's way. The silver-surfer scenarios prove
-- all three.
installEntrantRow :: ObjectId.ObjectId -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> EntryRewrite.EntryRewrite (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> GameState.GameState -> (Timestamp.Timestamp, GameState.GameState)
installEntrantRow entrant controller gate rewrite =
  floatingRow ReplacementOrigin.SelfReplacement entrant controller Map.empty $
    ReplacementEffect.EntryR (EntryR.MkEntryR (Filter.Type.And [Filter.Type.IsSource, gate]) rewrite)

-- CR 614.1d: rewriting the entry of the object `slot` binds.
entryRewriting :: SlotName.SlotName -> EntryRewrite.EntryRewrite (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> ReplacementEffect.ReplacementEffect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
entryRewriting slot rewrite = ReplacementEffect.EntryR (EntryR.MkEntryR (Filter.Type.IsBound slot) rewrite)
