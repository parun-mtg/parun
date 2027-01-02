{-# LANGUAGE Safe #-}

module Parun.Types.Effect where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ActivateManaAbilities as ActivateManaAbilities
import qualified Parun.Types.ActivateWithoutPaying as ActivateWithoutPaying
import qualified Parun.Types.AddPhases as AddPhases
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AnotherCounter as AnotherCounter
import qualified Parun.Types.Ante as Ante
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.BecomesBlocked as BecomesBlocked
import qualified Parun.Types.Bid as Bid
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.Blight as Blight
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.ChangeCommander as ChangeCommander
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseCastSpell as ChooseCastSpell
import qualified Parun.Types.ChooseCounterKind as ChooseCounterKind
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Clash as Clash
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.Combine as Combine
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.Connive as Connive
import qualified Parun.Types.ControlPlayer as ControlPlayer
import qualified Parun.Types.ControlPlayerNext as ControlPlayerNext
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Discover as Discover
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.ExchangeBlocks as ExchangeBlocks
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Types.ExchangeOwnership as ExchangeOwnership
import qualified Parun.Types.ExchangeValues as ExchangeValues
import qualified Parun.Types.ExchangeZones as ExchangeZones
import qualified Parun.Types.ExileHaunting as ExileHaunting
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.ForbidAttack as ForbidAttack
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GiveFromOutsideTheGame as GiveFromOutsideTheGame
import qualified Parun.Types.GrantCopyCast as GrantCopyCast
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.InitiativeTarget as InitiativeTarget
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.LifeExchange as LifeExchange
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.MakeForetold as MakeForetold
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManifestDread as ManifestDread
import qualified Parun.Types.MarkTracker as MarkTracker
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveMana as MoveMana
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.NoteKind as NoteKind
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.Pair as Pair
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.Planeswalk as Planeswalk
import qualified Parun.Types.PlaySubgame as PlaySubgame
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PreventAllDamage as PreventAllDamage
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.RemoveCommanderDamage as RemoveCommanderDamage
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Types.RemoveFromGame as RemoveFromGame
import qualified Parun.Types.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.RequireAttack as RequireAttack
import qualified Parun.Types.RequireBlock as RequireBlock
import qualified Parun.Types.ReselectAttack as ReselectAttack
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RollDie as RollDie
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.SetOwner as SetOwner
import qualified Parun.Types.SetX as SetX
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpecializeInto as SpecializeInto
import qualified Parun.Types.SpeedDecrease as SpeedDecrease
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.Transform as Transform
import qualified Parun.Types.TriggerAbilityOf as TriggerAbilityOf
import qualified Parun.Types.TurnFaceDown as TurnFaceDown
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.WaiveRule as WaiveRule

-- | The ISA (design.md section 1): first-order, non-recursive in control flow
-- and with no functions in any field. The rules core asks an effect's
-- classification, never its identity; performing one belongs to
-- Parun.Engine.Resolve's modules.
--
-- ForEach, ForEachNumber and a counted Repeat iterate over a set or a number
-- fixed before the first pass (CR 608.2h). An asking Repeat and RepeatIf are
-- the only loops whose count is not.
--
-- Only ObjectRef.InSlot is ever a target (CR 115.10a), and an opcode that
-- stores a continuous effect owes CR 611.2c a frozen sweep.
data Effect card ability
  = -- | CR 120.1 / 608.2f: deal damage, each clause carrying its own amount and all one action.
    DealDamage DealDamage.DealDamage
  | -- | CR 701.14: the two slots' creatures fight, or each pair of a paired fight.
    Fight Fight.Fight
  | -- | CR 611 / 611.2c: create a continuous effect on the objects named, for a duration.
    ModifyTarget (ModifyTarget.ModifyTarget ability)
  | -- | CR 612: rewrite subtype words in the target, the pair announced as it applies (CR 608.2d).
    ChangeText ChangeText.ChangeText
  | -- | CR 605: the players named add mana of a fixed type or a colour each chooses (CR 105.4).
    AddMana ManaAddition.ManaAddition
  | -- | CR 605.3: the players named activate a mana ability of each match they control.
    ActivateManaAbilities ActivateManaAbilities.ActivateManaAbilities
  | -- | CR 602.2: you activate the ability with this cost of each match, its cost unpaid.
    ActivateWithoutPaying ActivateWithoutPaying.ActivateWithoutPaying
  | -- | CR 106.13: some players lose all their unspent mana and others add it, as whole units.
    MoveMana MoveMana.MoveMana
  | -- | CR 701.23: players search zones for matching cards, put them somewhere, then shuffle.
    Search Search.Search
  | -- | CR 701.13: exile every card in every graveyard, targetless and in bulk.
    ExileAllGraveyards
  | -- | CR 728.1 / 728.1a: restart the game, the ObjectRef naming what stays where it is (CR 728.5).
    RestartGame (Maybe ObjectRef.ObjectRef)
  | -- | CR 724.1: a player controls the slot's player during their next turn or combat phase.
    ControlPlayerNext ControlPlayerNext.ControlPlayerNext
  | -- | CR 724.2: you control the slot's player until this object finishes resolving.
    ControlPlayerThisResolution ControlPlayer.ControlPlayer
  | -- | CR 701.8: destroy the permanents named; the Regenerability is CR 701.19c's rider.
    Destroy Destroy.Destroy
  | -- | CR 701.21a: the Sacrificer sacrifices those of the permanents named that they control.
    Sacrifice SacrificeEffect.SacrificeEffect
  | -- | CR 701.3 / 702.6a: attach this effect's source to the slot's object or player.
    Attach SlotName.SlotName
  | -- | CR 702.6e: Attach, the slot's planeswalker treated as a creature for CR 301.5's test.
    AttachAsThoughCreature SlotName.SlotName
  | -- | CR 701.3a / 608.2d: attach the slot's target to a matching object chosen on resolution.
    AttachTarget AttachTarget.AttachTarget
  | -- | CR 303.4d / 301.5c: attach the slot's target to each match, its controller picking one.
    AttachTargetToEach AttachTarget.AttachTarget
  | -- | CR 701.3a: attach the objects one slot binds to what another names.
    AttachBound AttachBound.AttachBound
  | -- | CR 701.3a: attach every object named to one permanent chosen on resolution.
    AttachAll AttachAll.AttachAll
  | -- | CR 701.3d: each object named becomes unattached and stays on the battlefield.
    Unattach ObjectRef.ObjectRef
  | -- | Each object named is hosted at the source, a Realm, and no longer at another.
    Host ObjectRef.ObjectRef
  | -- | CR 400.7: move the objects named to a zone, as the payload says.
    MoveToZone (MoveToZone.MoveToZone ability)
  | -- | CR 121.1: the players named each draw this many cards, one at a time (CR 121.2).
    Draw Draw.Draw
  | -- | CR 701.17: the players named each mill this many, or all they have (CR 701.17b).
    Mill Mill.Mill
  | -- | CR 701.20a: reveal the cards named until this resolution ends; nothing moves (CR 701.20b).
    Reveal Reveal.Reveal
  | -- | CR 400.11c: fetch cards you own from outside the game, the Filter read on the printed face.
    FromOutsideTheGame (FromOutsideTheGame.FromOutsideTheGame Keyword.Keyword)
  | -- | CR 608.2n: this spell goes to exile now, instead of to its owner's graveyard afterwards.
    ExileThisSpell
  | -- | CR 701.20e: one player looks at the cards named, which the slot binds for later clauses.
    LookAt LookAt.LookAt
  | -- | CR 608.2c / 608.2d: the cards named are reordered where they lie, or as a hand's slot names them.
    Arrange Arrange.Arrange
  | -- | CR 701.22a: the players named each scry this many.
    Scry PlayerQuantity.PlayerQuantity
  | -- | CR 701.25a: the players named each surveil this many.
    Surveil Surveil.Surveil
  | -- | CR 701.29a: the players named each fateseal this many, the opponent chosen on resolution.
    Fateseal PlayerQuantity.PlayerQuantity
  | -- | CR 701.30b: clash with an opponent chosen or named, binding the outcome and the opponent.
    Clash Clash.Clash
  | -- | CR 702.85b: take each "as you cascade" action over the cards the slot holds.
    AsYouCascade SlotName.SlotName
  | -- | CR 701.44a: the permanents named each explore, ordered across seats by CR 701.44d.
    Explore ObjectRef.ObjectRef
  | -- | CR 701.50a / 701.50d: the permanents named each connive, ordered by CR 701.50c.
    Connive Connive.Connive
  | -- | CR 701.9: players discard a number they choose, a set the card names, or any number.
    Discard Discard.Discard
  | -- | CR 119.3: the players named each lose this much life, or CR 729.1a's loss if it says so.
    LoseLife LifeLoss.LifeLoss
  | -- | CR 119.3: the players named each gain this much life.
    GainLife PlayerQuantity.PlayerQuantity
  | -- | CR 701.12c: the two players named exchange life totals.
    ExchangeLifeTotals LifeExchange.LifeExchange
  | -- | CR 701.12g: two numerical values each become the other's previous value.
    ExchangeValues ExchangeValues.ExchangeValues
  | -- | CR 701.12d / 701.12f: the players named each exchange the cards in some of their zones.
    ExchangeZones ExchangeZones.ExchangeZones
  | -- | CR 701.12d: the one card each ref names exchange zones.
    ExchangeCardZones ExchangeCardZones.ExchangeCardZones
  | -- | CR 108.3 / 407.3: a player becomes the owner of the named objects.
    SetOwner SetOwner.SetOwner
  | -- | CR 108.3b: give an opponent a card you own from outside the game, where it stays.
    GiveFromOutsideTheGame GiveFromOutsideTheGame.GiveFromOutsideTheGame
  | -- | CR 702.139a: add a card of each of these names as a companion of the controller's.
    AddCompanions (NonEmpty.NonEmpty CardName.CardName)
  | -- | CR 701.12a / 108.3: the objects two refs name trade owners.
    ExchangeOwnership ExchangeOwnership.ExchangeOwnership
  | -- | CR 119.5: the players named each gain or lose life to end up with this total.
    SetLifeTotal PlayerQuantity.PlayerQuantity
  | -- | CR 104.3e: the players named each lose the game.
    LoseGame PlayerRef.PlayerRef
  | -- | CR 104.2b / 801.14: the players named each win the game, within their range.
    WinGame PlayerRef.PlayerRef
  | -- | CR 103.1: the player named becomes the starting player, before the first turn.
    BecomeStartingPlayer PlayerRef.PlayerRef
  | -- | CR 903.8: how often the players named have cast each commander from the command zone becomes 0.
    ResetCommanderTax PlayerRef.PlayerRef
  | -- | CR 903.10a: the damage these commanders have dealt the players named is counted no more.
    RemoveCommanderDamage RemoveCommanderDamage.RemoveCommanderDamage
  | -- | Un-cards: cards are removed from this game, or from the match (CR 100.6a), to no zone.
    RemoveFromGame RemoveFromGame.RemoveFromGame
  | -- | CR 104.4c / 801.15: the game is a draw for the controller and each player in range.
    DrawGame
  | -- | Playtest (Snap Judgment): the player who wins this game also wins the match (CR 100.6a).
    WinnerWinsMatch
  | -- | CR 119.7 / 119.8: redistribute any number of players' life totals, picked on resolution.
    RedistributeLifeTotals
  | -- | CR 702.179c: the players named each have their speed increased by this much.
    IncreaseSpeed PlayerQuantity.PlayerQuantity
  | -- | The players named each have their speed reduced by this much, never below a printed floor.
    --
    -- Whether an effect may push speed past 4 is IncreaseSpeed's question;
    -- docs/synthetic-readings/whether-an-effect-can-raise-speed-past-4.md.
    DecreaseSpeed SpeedDecrease.SpeedDecrease
  | -- | The players named each have this percentage for their coolness (Player.coolness).
    SetCoolness PlayerQuantity.PlayerQuantity
  | -- | CR 111: create this many tokens of this text, binding every one made (CR 603.7c, 614.16).
    Create (Create.Create card ability)
  | -- | Alchemy's conjure: create a card in a zone, which unlike CR 111.1's token is a card.
    Conjure (Conjure.Conjure card)
  | -- | CR 707.1: create this many token copies of each original, with CR 707.9's exceptions.
    CreateCopy (CreateCopy.CreateCopy card ability)
  | -- | CR 707.4 / 613.1a: make an object a copy of another, with CR 707.9's exceptions.
    BecomeCopy (BecomeCopy.BecomeCopy card ability)
  | -- | CR 707.10: copy a spell or ability on the stack, with CR 707.9's exceptions.
    CopyStackObject (CopyStackObject.CopyStackObject ability)
  | -- | CR 107.3a: the announced X of each spell or ability named takes a new value.
    SetX SetX.SetX
  | -- | CR 614.3 / 615.3: install a floating replacement effect for a duration. Targetless.
    Replace (Replace.Replace card ability (Effect card ability))
  | -- | CR 614.10: each player named skips this step, phase or turn, once or within a window.
    SkipPhase SkipPhase.SkipPhase
  | -- | CR 615.7: install a prevention shield of this size over the recipients, for a duration.
    PreventNextDamage (PreventNextDamage.PreventNextDamage (Effect card ability))
  | -- | CR 116.2c: for a duration, its controller may pay a cost to run effects without the stack.
    LaterPayment (LaterPayment.LaterPayment (Effect card ability))
  | -- | CR 615.1 / 615.3: install an unbounded prevention shield over the recipients.
    PreventAllDamage (PreventAllDamage.PreventAllDamage (Effect card ability))
  | -- | CR 615.8 / 609.7a: install a shield over one instance of damage from the chosen source.
    NextDamageInstance (NextDamageInstance.NextDamageInstance (Effect card ability))
  | -- | CR 614.9: install a floating redirection effect.
    RedirectDamage RedirectDamage.RedirectDamage
  | -- | CR 701.6a: counter the objects named; the slot, if any, is how many it countered.
    Counter Counter.Counter
  | -- | CR 122.6 / 614.16: put counters on the permanents named, each permanent's one event.
    PutCounters PutCounters.PutCounters
  | -- | CR 608.2d: divide an amount among some of the objects named, bound for a later read.
    Divide Divide.Divide
  | -- | CR 122: remove this many counters from the slot's permanent, or what is there.
    RemoveCounters RemoveCounters.RemoveCounters
  | -- | CR 608.2d: remove counters from among the permanents named, the controller dividing them.
    RemoveCountersAmong RemoveCountersAmong.RemoveCountersAmong
  | -- | CR 122.5: move counters from the permanents named onto the slot's, both halves or neither.
    MoveCounters MoveCounters.MoveCounters
  | -- | CR 122.8: put the counters the slot's object had onto the permanents named.
    PutCountersFrom PutCountersFrom.PutCountersFrom
  | -- | CR 122.6: put a counter of each kind some permanents have, or a chosen kind, on others.
    PutCounterOfEachKind PutCounterOfEachKind.PutCounterOfEachKind
  | -- | CR 122 / 107.14: the players named each get N counters of a player-counter kind.
    GainPlayerCounters PlayerCounters.PlayerCounters
  | -- | CR 122: the players named each lose N counters of a player-counter kind, or all they have.
    RemovePlayerCounters RemovePlayerCounters.RemovePlayerCounters
  | -- | CR 107.14 / 119.4 / 118.3: the payer pays any amount of a resource, which is not a cost.
    --
    -- (data/scenarios/variable-effect/cr-118-12-paying-nothing-declines-the-offer-so-no-power-matches-at-all.json)
    PayAny PayAny.PayAny
  | -- | CR 107.1c / 608.2d: choose or randomize a number from zero to the payload's bound.
    ChooseNumber ChooseNumber.ChooseNumber
  | -- | CR 608.2d: a player chooses one of these kinds of counter, bound for a later instruction.
    ChooseCounterKind ChooseCounterKind.ChooseCounterKind
  | -- | CR 608.2h: bind the quantity's value, determined once.
    BindAmount BindAmount.BindAmount
  | -- | CR 608.2c: bind the players the PlayerRef names.
    BindPlayers BindPlayers.BindPlayers
  | -- | CR 608.2c: bind the objects the ObjectRef names, acting on none of them.
    BindObjects BindObjects.BindObjects
  | -- | CR 608.2c: bind the owners of the `among` slot's greatest objects, ties included.
    BindLeaders BindLeaders.BindLeaders
  | -- | CR 701.26a: tap the permanents the ObjectRef names.
    Tap Tap.Tap
  | -- | CR 701.26b: untap the permanents the ObjectRef names.
    Untap Untap.Untap
  | -- | CR 701.35a: detain the permanents the ObjectRef names.
    Detain ObjectRef.ObjectRef
  | -- | CR 701.15a: goad the permanents named, until this resolution's controller's next turn.
    --
    -- The slot names the creatures this goaded, "goaded this way".
    Goad ObjectRef.ObjectRef (Maybe SlotName.SlotName)
  | -- | CR 603.2: a triggered ability of the permanent named, or several, triggers under your control.
    TriggerAbilityOf TriggerAbilityOf.TriggerAbilityOf
  | -- | Each object's controller puts it to the left or right of the source (Problematic Volcano).
    ChooseSides ObjectRef.ObjectRef
  | -- | CR 702.95a: pair the source with the permanent named, if CR 702.95c and CR 702.95d allow.
    Pair Pair.Pair
  | -- | CR 502.3: the permanents named don't untap in their controller's next untap step or steps.
    DoesNotUntapNext DoesNotUntapNext.DoesNotUntapNext
  | -- | CR 502.3: return those named to hand in your next untap step, whoever controls them.
    ReturnDuringNextUntap ObjectRef.ObjectRef
  | -- | CR 701.27a: transform the permanents the ObjectRef names, to their other face or a third side.
    Transform (Transform.Transform card)
  | -- | CR 701.28a: convert the permanents named, by Transform's implementation.
    Convert ObjectRef.ObjectRef
  | -- | CR 710.2: flip the permanents the ObjectRef names, a status change (CR 110.5).
    Flip ObjectRef.ObjectRef
  | -- | CR 701.42a: meld the cards the payload's ObjectRef names into one permanent (CR 713.6).
    Meld (Meld.Meld card ability)
  | -- | CR 702.26b: phase out the permanents named, until CR 702.26a or CR 610.4's stated event.
    PhaseOut PhaseOut.PhaseOut
  | -- | CR 708.2 / 406.3: turn the permanents, as listed or a 2/2, or exiled cards named face down.
    TurnFaceDown (TurnFaceDown.TurnFaceDown ability)
  | -- | CR 708 / 406.3: turn the permanents or exiled cards named face up, at no cost.
    TurnFaceUp ObjectRef.ObjectRef
  | -- | CR 506.4: remove the permanents named from combat; may unblock attackers (CR 509.1h).
    RemoveFromCombat RemoveFromCombat.RemoveFromCombat
  | -- | CR 509.1h: the slot's attacking creature becomes blocked, by nothing.
    BecomesBlocked BecomesBlocked.BecomesBlocked
  | -- | CR 509.3a: the creature named blocks an attacking creature the controller chooses.
    BlockAttacker ObjectRef.ObjectRef
  | -- | CR 508.4: the creatures named are now attacking, each what the payload says.
    JoinAttack JoinAttack.JoinAttack
  | -- | CR 508.7: each attacking creature named now attacks what the payload says.
    ReselectAttack ReselectAttack.ReselectAttack
  | -- | CR 509.3b: the blockers of the slot's two attackers trade attackers, if all could.
    SwitchBlockers SlotName.SlotName
  | -- | CR 509.3a: two blocking creatures trade what they block, if each could.
    ExchangeBlocks ExchangeBlocks.ExchangeBlocks
  | -- | CR 500.8: add phases to a turn after the specified phase, in written order.
    AddPhases AddPhases.AddPhases
  | -- | CR 500.9: add this step directly after the step the effect resolves in.
    AddStep Phase.Phase
  | -- | CR 725.1: end the turn.
    EndTurn
  | -- | CR 725.2: end the combat phase.
    EndCombatPhase
  | -- | CR 613.1b / 611.2c: one player gains control of the objects named, for a duration.
    GainControl GainControl.GainControl
  | -- | CR 701.12b: the two sides swap controllers indefinitely, unless one controls both.
    ExchangeControl ControlSides.ControlSides
  | -- | CR 603.7: create a delayed triggered ability, capturing this object's bindings (CR 603.7c).
    ArmDelayedTrigger (ArmDelayedTrigger.ArmDelayedTrigger ability)
  | -- | CR 611.1 / 613.11: install a stored player- or rules-modifying effect, for a duration.
    AffectPlayers AffectPlayers.AffectPlayers
  | -- | CR 509.1c: install a blocking requirement for a duration, one per (blocker, attacker) pair.
    RequireBlock RequireBlock.RequireBlock
  | -- | CR 508.1d: install an attacking requirement for a duration, per (attacker, defender) pair.
    RequireAttack RequireAttack.RequireAttack
  | -- | CR 611.2a / 613.11: install a prohibition over permanents or a class, for a duration.
    Prohibit Prohibit.Prohibit
  | -- | CR 508.1c / 613.11: install an attacking restriction for a duration.
    ForbidAttack ForbidAttack.ForbidAttack
  | -- | CR 509.1b / 611.2c: a class of attackers can't be blocked, for a duration.
    ForbidBeingBlocked ForbidBeingBlocked.ForbidBeingBlocked
  | -- | CR 611.2c / 613.11: install a rule permission over a class of creatures, for a duration.
    WaiveRule WaiveRule.WaiveRule
  | -- | CR 114.2: the players named each get an emblem with the abilities the Card carries.
    CreateEmblem (CreateEmblem.CreateEmblem card)
  | -- | CR 114.1: the emblems named cease to exist (Puresteel Angel).
    LoseEmblem ObjectRef.ObjectRef
  | -- | CR 726: a player the MonarchTarget names takes the crown, or nobody has it.
    BecomeMonarch (Crowned.Crowned Crown.Crown MonarchTarget.MonarchTarget)
  | -- | CR 727.1: a player the InitiativeTarget names takes the initiative.
    TakeTheInitiative InitiativeTarget.InitiativeTarget
  | -- | CR 310.9f: the resolving controller becomes the protector of the slot's battle.
    BecomeProtector SlotName.SlotName
  | -- | CR 702.112a / 701.37a / 701.60a / 720.3a: the slot's permanents gain this designation.
    Designate Designate.Designate
  | -- | CR 717.2a: this Class's level becomes N; "only if level N-1" is the ability's own OnlyIf.
    SetClassLevel SetClassLevel.SetClassLevel
  | -- | CR 701.60a, CR 723.3b and CR 701.15b: the named permanents lose a designation.
    Undesignate Undesignate.Undesignate
  | -- | CR 709.5f / 709.5g: lock or unlock halves of the slot's permanent, chosen on resolution.
    SetHalfLocked SetHalfLocked.SetHalfLocked
  | -- | CR 702.100b / 702.149c: put a +1/+1 counter on it, and it evolves or trains if any land.
    CounterAndMark (PermanentActed.PermanentActed () () () () SlotName.SlotName)
  | -- | Alchemy's "perpetually specializes" and "unspecializes": it becomes another card, in every zone.
    Specialize SpecializeInto.SpecializeInto
  | -- | Augment: a card joins a host as one permanent (docs/decisions/what-a-host-and-its-augment-card-become.md).
    Combine Combine.Combine
  | -- | CR 702.134a / 702.134c: a +1/+1 counter, the creature mentored even if none lands.
    Mentor SlotName.SlotName
  | -- | CR 702.189a / 702.189b: add the mana and record that this ability's controller firebent.
    Firebend ManaAddition.ManaAddition
  | -- | CR 702.110a / 702.110b: sacrifice a creature chosen here, the source having exploited it.
    Exploit
  | -- | CR 702.174c: this effect's controller gives a gift; last, after the gift's own effect.
    GiveGift
  | -- | CR 732.1: it becomes day or night, or for Nothing stops being either (The Weekly Princess).
    ItBecomes (Maybe Daytime.Daytime)
  | -- | CR 702.55a: exile the object named, haunting the creature the slot names.
    ExileHaunting ExileHaunting.ExileHaunting
  | -- | CR 730.1 / 730.1b: play a subgame and bind its winner.
    PlaySubgame PlaySubgame.PlaySubgame
  | -- | CR 608.2d: the controller chooses a player in scope, not a target, unasked at one.
    ChoosePlayer ChoosePlayer.ChoosePlayer
  | -- | ChoosePlayer with the decision replaced by randomness, unasked at one candidate.
    ChoosePlayerAtRandom ChoosePlayerAtRandom.ChoosePlayerAtRandom
  | -- | CR 608.2d / 700.3: a player picks matching permanents, or a pile of them, and binds them.
    ChoosePermanents ChoosePermanents.ChoosePermanents
  | -- | CR 609.7a: the resolving controller chooses a source, bound into the payload's slot.
    ChooseDamageSource ChooseDamageSource.ChooseDamageSource
  | -- | CR 608.2d: choose a player who cast a matching spell this turn, then one of those spells.
    ChooseCastSpell ChooseCastSpell.ChooseCastSpell
  | -- | CR 702.158d / 700.3: choose a sector or a pile, or draw a pile at random, and bind it.
    ChooseGroup ChooseGroup.ChooseGroup
  | -- | CR 706.1: roll dice, binding the result for a later read as Quantity.InSlot.
    --
    -- A results table (CR 706.3) is clauses gated on a Condition.Compares over
    -- the slot (Parun.DiceSpec's Djinni Windseer case).
    RollDie RollDie.RollDie
  | -- | CR 706.2b / 705.1: rethrow the open die or coin, or failing both a permanent that is a die.
    Rethrow
  | -- | CR 706.8b: reroll any number of the stored results on the slot's permanent, chosen here.
    RerollStoredResults SlotName.SlotName
  | -- | CR 705.1: flip a coin and bind CR 705.2's outcome for a later clause to gate on.
    FlipCoin FlipCoin.FlipCoin
  | -- | CR 608.2c: a player guesses whether something hidden from them holds, the outcome bound.
    Guess Guess.Guess
  | -- | CR 103.5b: exile the controller's hand, then draw as many as it held before the exile.
    ExileHandThenDraw
  | -- | CR 607.1 / 607.2e: record this for the source's linked ability to read (Links.notes).
    Note NoteKind.NoteKind
  | -- | Have a place on the source's own tracker, which is no object, hold a number.
    MarkTracker (MarkTracker.MarkTracker Quantity.Quantity)
  | -- | CR 122.1: one more counter of a kind each already has; Nothing is CR 701.34a's proliferate.
    --
    -- Just is that proliferate binding who got one, or the targets in a slot
    -- (CR 115.1), which is not a proliferate and may take one away instead.
    Proliferate (Maybe AnotherCounter.AnotherCounter)
  | -- | CR 201.4: the players named each choose a card name, for the source's ObjectChoices.names.
    --
    -- The Filter (CR 201.4a) is only carried to the prompt: the engine cannot
    -- resolve a name, so Parun.Interpreter.policingCardNames judges the answer.
    ChooseCardName ChooseCardName.ChooseCardName
  | -- | CR 608.2d: the resolving controller chooses this quality for the source.
    ChooseQuality ChooseQuality.ChooseQuality
  | -- | CR 701.39a: bolster N.
    Bolster Bolster.Bolster
  | -- | CR 701.46a: the effect's source adapts N.
    Adapt Quantity.Quantity
  | -- | CR 701.47a / 701.71a: amass [subtype] N, or empower Jace N.
    Amass Amass.Amass
  | -- | CR 701.68a: the players named each blight N.
    Blight Blight.Blight
  | -- | CR 701.66a: earthbend N, on the land the payload names.
    Earthbend Earthbend.Earthbend
  | -- | CR 701.65a: airbend the objects the ObjectRef names.
    Airbend ObjectRef.ObjectRef
  | -- | CR 701.72a / 701.72b: assimilate the objects the ObjectRef names.
    Assimilate ObjectRef.ObjectRef
  | -- | CR 608.1: the spells the ObjectRef names resolve now, within this resolution.
    ResolveSpell ObjectRef.ObjectRef
  | -- | CR 701.54a: the Ring tempts the resolving controller.
    TemptWithTheRing
  | -- | CR 701.51b: the resolving controller opens an Attraction.
    OpenAttraction
  | -- | CR 701.52a: the resolving controller rolls to visit their Attractions.
    RollToVisit
  | -- | The Unstable FAQ's assemble (CR 701.45a), by the permanent named; Nothing is the player.
    Assemble (Maybe ObjectRef.ObjectRef)
  | -- | The Unstable FAQ's reassemble: take each Contraption named onto another of your sprockets.
    Reassemble ObjectRef.ObjectRef
  | -- | The Unstable FAQ's crank, outside the upkeep: advance the CRANK! counter, then crank.
    Crank
  | -- | CR 701.31: the resolving controller planeswalks.
    Planeswalk Planeswalk.Planeswalk
  | -- | CR 311.7: chaos ensues, for each object the ObjectRef names where there is one.
    ChaosEnsues (Maybe ObjectRef.ObjectRef)
  | -- | CR 901.9: the resolving controller rolls the planar die.
    RollPlanarDie
  | -- | CR 701.33: abandon this scheme, the effect's source (CR 314.7).
    Abandon
  | -- | CR 700.2b: the resolving ability's modes already chosen may all be chosen again.
    ResetModes
  | -- | CR 701.32b: the resolving controller sets the scheme named in motion.
    SetInMotion ObjectRef.ObjectRef
  | -- | CR 702.159b: claim the prize; its actions are the effects that follow this one.
    ClaimPrize
  | -- | CR 701.61a: the resolving controller forages.
    Forage
  | -- | CR 701.36a: the resolving controller populates, the slot binding the token (CR 603.7c).
    Populate (Maybe SlotName.SlotName)
  | -- | CR 701.48a: the resolving controller learns.
    Learn
  | -- | CR 701.56a: the resolving controller time travels.
    TimeTravel
  | -- | CR 611.2b: a chosen "until end of turn" or "this turn" effect doesn't end while the source stays tapped.
    HoldTurnEffect
  | -- | CR 701.70a: the resolving controller recruits.
    Recruit
  | -- | CR 701.57a: the payload's player discovers.
    Discover Discover.Discover
  | -- | CR 701.58a: the players named each cloak their library's top card, or the cards named.
    Cloak Cloak.Cloak
  | -- | CR 701.62a: the players named each manifest dread this many times.
    ManifestDread ManifestDread.ManifestDread
  | -- | CR 701.49: venture into the dungeon, the Subtype being CR 701.49d's "[quality]".
    Venture (Maybe Subtype.Subtype)
  | -- | CR 701.21a: the slot's players each sacrifice this many matching permanents they choose.
    PlayerSacrifices PlayerSacrifices.PlayerSacrifices
  | -- | CR 701.38a: each player votes in turn order, from the seat the payload names.
    Vote Vote.Vote
  | -- | CR 608.2d: the players bid in turn order, binding the high bid and the high bidder.
    Bid Bid.Bid
  | -- | CR 500.7 / 500.11: the players named each get extra turns, which may skip steps or phases.
    TakeExtraTurn TakeExtraTurn.TakeExtraTurn
  | -- | CR 101.4: reverse the game's turn order, seating unchanged.
    ReverseTurnOrder
  | -- | CR 701.24: shuffle the objects named into their libraries, even if gone (CR 701.24c).
    ShuffleIntoLibrary ShuffleIntoLibrary.ShuffleIntoLibrary
  | -- | CR 407.4: ante the objects the payload names, each by its owner.
    Ante Ante.Ante
  | -- | CR 123.3: put a sticker on each named object.
    PutSticker PutSticker.PutSticker
  | -- | CR 701.24a: the libraries the PlayerRef names are shuffled, and nothing moves.
    Shuffle PlayerRef.PlayerRef
  | -- | CR 608.2g / 601.3: offer a player the cast of at most one of the objects named.
    OfferCast OfferCast.OfferCast
  | -- | CR 707.13: copy cards defined by name, offering the cast, or a token copy, of one.
    OfferNamedCopy OfferNamedCopy.OfferNamedCopy
  | -- | CR 707.14: copy the card noted for the source (Links.notedCards) and offer its cast.
    OfferNotedCopy CastOffer.CastOffer
  | -- | CR 601.3: grant permission to play the objects named, for a duration.
    GrantPlayFromExile GrantPlayFromExile.GrantPlayFromExile
  | -- | CR 601.3 / 707.12: grant permission to cast one copy of the card whose name was chosen.
    GrantCopyCast GrantCopyCast.GrantCopyCast
  | -- | CR 406.3: a player may look at the face-down exiled cards named while they stay exiled.
    GrantLookAtExiled GrantLookAtExiled.GrantLookAtExiled
  | -- | CR 702.170c: the objects the ObjectRef names each become plotted.
    MakePlotted ObjectRef.ObjectRef
  | -- | CR 903.3: the cards representing the objects named become, or stop being, their owners' commanders.
    ChangeCommander ChangeCommander.ChangeCommander
  | -- | CR 702.143d: the objects named each become foretold this turn, with this reduction.
    MakeForetold MakeForetold.MakeForetold
  | -- | CR 702.185b: the objects named each become warped this turn. Engine-minted, never authored.
    MakeWarped ObjectRef.ObjectRef
  | -- | CR 608.2f: run the body once per member of a swept set, each bound in turn, APNAP first.
    ForEach (ForEach.ForEach (Effect card ability))
  | -- | CR 608.2c: run the body once for each number from 1 to the quantity, bound in turn.
    ForEachNumber (ForEachNumber.ForEachNumber (Effect card ability))
  | -- | CR 608.2c / 608.2d: run the body, then again until the chooser declines or the count ends.
    Repeat (Repeat.Repeat (Effect card ability))
  | -- | CR 608.2c: run the process, then again for as long as the condition holds after a run.
    RepeatIf (RepeatIf.RepeatIf (Effect card ability))
  | -- | CR 701.69a: heal the permanents the ObjectRef names.
    Heal ObjectRef.ObjectRef
  | -- | CR 115.7d: a player may choose new targets for each spell or ability named.
    ChooseNewTargets ChooseNewTargets.ChooseNewTargets
  | -- | CR 115.7a / 115.7b: the controller changes the targets of each spell or ability named.
    ChangeTargets ChangeTargets.ChangeTargets
  deriving (Eq, Ord, Show)
