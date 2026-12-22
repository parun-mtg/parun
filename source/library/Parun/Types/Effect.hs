{-# LANGUAGE Safe #-}

module Parun.Types.Effect where

import qualified Parun.Types.ActivateManaAbilities as ActivateManaAbilities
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
import qualified Parun.Types.Bid as Bid
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.Blight as Blight
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseCastSpell as ChooseCastSpell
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
import qualified Parun.Types.GrantCopyCast as GrantCopyCast
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.InitiativeTarget as InitiativeTarget
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.LifeExchange as LifeExchange
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.MakeForetold as MakeForetold
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManifestDread as ManifestDread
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
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.Planeswalk as Planeswalk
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
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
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
import qualified Parun.Types.SpeedDecrease as SpeedDecrease
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TurnFaceDown as TurnFaceDown
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.WaiveRule as WaiveRule

-- | The ISA (design.md section 1): first-order, non-recursive in CONTROL FLOW
-- -- no branches and no recursive calls -- and with no functions in any field.
-- The ONLY module that may case on a constructor is Parun.Engine.Resolve; the
-- rules core asks classifications, never identities.
--
-- ForEach and ForEachNumber iterate over a set or a number fixed before the
-- first pass (CR 608.2h), so their count is data an analysis can read off the
-- instruction, as a counted Repeat's is. An asking Repeat and RepeatIf are the
-- loops whose count is not: each run ends in a question -- a player's choice
-- (CR 608.2d) or a printed condition (CR 608.2c) -- and the body stays
-- first-order either way.
--
-- The `card` parameter lets an opcode embed a card's characteristics WITHOUT a
-- module cycle: Card embeds [Effect Card], and ties the knot by instantiating
-- `Effect Card`. The resulting data nesting is structural, not a recursive CALL.
--
-- Two field conventions recur. An opcode takes an ObjectRef rather than a bare
-- SlotName once a card names a SET (Murder beside Day of Judgment); only
-- ObjectRef.InSlot is ever a target (CR 115.10a), and the ones that STORE a
-- continuous effect additionally owe CR 611.2c a frozen sweep, where the
-- one-shots under CR 608.2c/608.2f store nothing. An opcode takes a PlayerRef
-- rather than a SlotName once a rule reaches players the card did not target
-- (Draw's `Relative You` beside Ancestral Recall's `InSlot`).
data Effect card ability
  = -- | CR 120.1: deal damage to what the payload's clauses name, each clause
    -- carrying its own amount and all of them one CR 608.2f action.
    DealDamage DealDamage.DealDamage
  | -- | CR 701.14: the two slots' creatures fight, or a paired fight's pairs,
    -- CR 701.14b making each a condition on its pair rather than two
    -- independent damage instructions.
    Fight Fight.Fight
  | -- | CR 611: create a continuous effect on the objects the ObjectRef names,
    -- for a duration, over the set CR 611.2c freezes as the effect begins, or
    -- the class it keeps live for a rules-modifying effect.
    ModifyTarget (ModifyTarget.ModifyTarget ability)
  | -- | CR 612: rewrite subtype words in the target spell or permanent, the
    -- pair announced as the effect applies (CR 608.2d).
    ChangeText ChangeText.ChangeText
  | -- | CR 605: the players the payload names add mana of the type its
    -- ManaProduction names -- one fixed type, or one colour the recipient
    -- chooses (CR 105.4).
    AddMana ManaAddition.ManaAddition
  | -- | CR 605.3: each player the payload names activates a mana ability of each
    -- permanent they control that its filter matches (Drain Power).
    ActivateManaAbilities ActivateManaAbilities.ActivateManaAbilities
  | -- | CR 106.13: the players one reference names lose all their unspent mana,
    -- and the players the other names add the mana lost this way, as whole units.
    MoveMana MoveMana.MoveMana
  | -- | CR 701.23: the players Search.searcher names each search the
    -- Search.zones of each player Search.owner names for cards matching
    -- Search.filter and Search.descriptions, put them where
    -- Search.destination says, then shuffle any library searched.
    Search Search.Search
  | -- | CR 701.13 / Rest in Peace: exile every card in every graveyard.
    -- Targetless and bulk; a general exile-from-zone is future.
    ExileAllGraveyards
  | -- | CR 728.1 / 728.1a: restart the game, with the resolving controller as
    -- the new game's starting player; the ObjectRef is CR 728.5's exemption.
    RestartGame (Maybe ObjectRef.ObjectRef)
  | -- | CR 724.1: you control the slot's player during their next turn
    -- (Mindslaver) or next combat phase (Secret of Bloodbending).
    ControlPlayerNext ControlPlayerNext.ControlPlayerNext
  | -- | CR 724.2: you control the slot's player until this object finishes
    -- resolving (Word of Command). Its second span, while the forced spell
    -- resolves, is Parun.Types.OfferCast's controlWhileResolving.
    ControlPlayerThisResolution ControlPlayer.ControlPlayer
  | -- | CR 701.8 / 702.12b: destroy the permanents the ObjectRef names, through
    -- the CR 616.1 loop so a regeneration shield (CR 701.19a) can catch it; the
    -- Regenerability is CR 701.19c's rider.
    Destroy Destroy.Destroy
  | -- | CR 701.21 / 701.21a: a player is instructed to sacrifice the permanents
    -- the ObjectRef names, moving each to its owner's graveyard and consulting neither
    -- indestructible nor a regeneration shield. WHICH player is the payload's
    -- Sacrificer, because rule 701.21a lets only a permanent's controller
    -- sacrifice it and the two printed templates address different seats: an
    -- ordinary "sacrifice it" instructs this effect's controller, so a permanent
    -- that has changed hands since is not sacrificed at all, where CR 701.54c's
    -- "the blocking creature's controller sacrifices it" instructs whoever holds
    -- it now.
    Sacrifice SacrificeEffect.SacrificeEffect
  | -- | CR 701.3 / 702.6a: attach this permanent (the effect's source) to the
    -- slot's object or player, a target or one an earlier instruction chose
    -- (Kudzu, Curse of Leeches).
    Attach SlotName.SlotName
  | -- | CR 702.6e: Attach, with the slot's planeswalker treated as though it were
    -- a creature for CR 301.5's legality test.
    AttachAsThoughCreature SlotName.SlotName
  | -- | CR 701.3 / 303.4j: attach the slot's target -- an attachment already on
    -- the battlefield -- to an object the Filter admits, chosen as this resolves
    -- (Crown of the Ages).
    AttachTarget AttachTarget.AttachTarget
  | -- | CR 303.4d / 301.5c: attach the slot's target to each permanent the
    -- Filter matches, which Parun.Engine.Attach.arbitrate reduces to the one the
    -- attachment's controller picks.
    AttachTargetToEach AttachTarget.AttachTarget
  | -- | CR 701.3a, the third arrangement: a bound object moves, to a targeted
    -- destination chosen at CR 603.3d (Sigarda's Aid).
    AttachBound AttachBound.AttachBound
  | -- | CR 701.3a: every object the ObjectRef names moves to one permanent
    -- chosen as this resolves (Glamer Spinners, Balan, Wandering Knight).
    AttachAll AttachAll.AttachAll
  | -- | CR 701.3d: each object the ObjectRef names stops being attached to
    -- anything and stays on the battlefield (Disarm, reconfigure's second ability).
    Unattach ObjectRef.ObjectRef
  | -- | CR 400.7: move the objects the ObjectRef names to a zone through the
    -- changeZone funnel; the destination, the entry riders, the binding for CR
    -- 400.7j's new incarnations, CR 113.6m's stated origin zone and CR 401.2's
    -- library placement are all payload fields.
    MoveToZone (MoveToZone.MoveToZone ability)
  | -- | CR 121.1: the players the PlayerRef names each draw this many cards, one
    -- at a time (CR 121.2), an empty library being a loss (CR 104.3c). The slot
    -- remembers which cards, for a later clause of the same resolution (#1899).
    Draw Draw.Draw
  | -- | CR 701.17: the players the PlayerRef names each mill this many, a short
    -- library milling fewer with no penalty (CR 701.17b). The MillTally
    -- remembers how many counted, read back as Quantity.InSlot.
    Mill Mill.Mill
  | -- | CR 701.20a: the cards the ObjectRef names are revealed -- shown to all
    -- players -- and nothing moves (CR 701.20b). Its "for as long as necessary"
    -- ends with the resolution (Event.revealResolving).
    Reveal Reveal.Reveal
  | -- | CR 400.11c: the resolving controller puts as many cards they own from
    -- outside the game as the payload's count allows where its destination
    -- says, showing each first where the card prints CR 701.20a's reveal
    -- (Burning Wish). The Filter is evaluated against the printed face, no
    -- object existing out there to project.
    --
    -- Not implemented: where the reveal is printed it happens as the card
    -- arrives at its destination rather than before the move, GameEvent.Revealed being
    -- keyed on an ObjectId and outside the game having none to key it on
    -- (#2450).
    FromOutsideTheGame FromOutsideTheGame.FromOutsideTheGame
  | -- | CR 608.2n: this spell goes to exile as this instruction runs, rather
    -- than to its owner's graveyard at the end of its resolution (Burning Wish).
    -- A spell only, an ability's resolving object being no card (CR 405.1).
    ExileThisSpell
  | -- | CR 701.20e: the cards the ObjectRef names are looked at -- shown to one
    -- player rather than all -- and bound into the slot, so a later clause of
    -- the same resolution can act on what was seen (Into the Wilds).
    LookAt LookAt.LookAt
  | -- | CR 608.2c / 608.2d: the cards the ObjectRef names go back into the pile
    -- they lie in -- their owner's library (Ponder's "then put them back in any
    -- order") or graveyard (CR 404.2, Fossil Find's "reorder your graveyard as
    -- you choose") -- at the positions they already occupy, in an order the
    -- payload's chooser states.
    --
    -- The cards never leave the pile, so this is a rewrite of its order and
    -- no zone change at all -- Scry's road (Parun.Engine.Resolve.Effect's
    -- reorderLibrary) rather than MoveToZone's. That is also why no
    -- LibraryPlacement rides here: the cards resume their own positions, so
    -- there is no end for one to state.
    --
    -- Scry, Surveil and Fateseal split the looked-at cards two ways; this asks
    -- for ONE ordered list back, which is a third question and not a special
    -- case of theirs.
    Arrange Arrange.Arrange
  | -- | CR 701.22a: the players the PlayerRef names each scry this many, the
    -- ordered partition being theirs (Prompt.ChooseScry). One library rewrite
    -- and no zone change.
    Scry PlayerQuantity.PlayerQuantity
  | -- | CR 701.25a: the players the PlayerRef names each surveil this many, the
    -- unwanted cards crossing into their graveyard where Scry's go to the bottom
    -- of the library. CR 701.25b's extra cards come from
    -- Parun.Types.PlayerEffect's AdditionalSurveilCards.
    Surveil Surveil.Surveil
  | -- | CR 701.29a: the players the PlayerRef names each fateseal this many --
    -- Scry's library rewrite over an opponent's library, that opponent chosen as
    -- the effect applies.
    Fateseal PlayerQuantity.PlayerQuantity
  | -- | CR 701.30b: the resolving controller chooses an opponent, and the two of
    -- them clash (Parun.Engine.Resolve.Common's clash), the outcome and the
    -- opponent bound for a later clause of the same resolution.
    Clash Clash.Clash
  | -- | CR 702.85b: the resolving controller takes each "as you cascade" action
    -- (Parun.Types.PlayerEffect's PutTappedAsYouCascade) over the cards the slot
    -- holds.
    AsYouCascade SlotName.SlotName
  | -- | CR 701.44a: the permanents the ObjectRef names each explore, ordered
    -- across seats by CR 701.44d.
    Explore ObjectRef.ObjectRef
  | -- | CR 701.50a and CR 701.50d: the permanents the ObjectRef names each
    -- connive that many, ordered across seats by CR 701.50c.
    Connive Connive.Connive
  | -- | CR 701.9: the slot's target player discards this many, choosing which
    -- (CR 701.9b); a hand smaller than the count discards all of it (CR 609.3).
    Discard Discard.Discard
  | -- | CR 119.3: the players the LifeLoss names each lose this much life -- not
    -- damage aimed at a player, CR 119.2 running one way only -- and, for rule
    -- 729.1's ability alone, say so as CR 729.1a's loss rather than as CR 119.3's.
    LoseLife LifeLoss.LifeLoss
  | -- | CR 119.3: the players the PlayerRef names each gain this much life,
    -- LoseLife's mirror but for the sign.
    GainLife PlayerQuantity.PlayerQuantity
  | -- | CR 701.12c: the two players the LifeExchange names exchange life
    -- totals, each reaching the other's previous total.
    ExchangeLifeTotals LifeExchange.LifeExchange
  | -- | CR 701.12g: two numerical values -- a life total, a power, a toughness --
    -- each become the other's previous value.
    ExchangeValues ExchangeValues.ExchangeValues
  | -- | CR 701.12d / 701.12f: the named players each exchange the cards in two
    -- of their own zones, even where one is empty.
    ExchangeZones ExchangeZones.ExchangeZones
  | -- | CR 701.12d: the one card each ref names exchange zones.
    ExchangeCardZones ExchangeCardZones.ExchangeCardZones
  | -- | CR 108.3 / 407.3: a player becomes the owner of the named objects.
    SetOwner SetOwner.SetOwner
  | -- | CR 701.12a / 108.3: the objects two refs name trade owners.
    ExchangeOwnership ExchangeOwnership.ExchangeOwnership
  | -- | CR 119.5: the players the PlayerRef names each gain or lose the
    -- necessary amount to end up with this life total (Magister Sphinx).
    SetLifeTotal PlayerQuantity.PlayerQuantity
  | -- | CR 104.3e: the players the PlayerRef names each lose the game (Door to
    -- Nothingness).
    LoseGame PlayerRef.PlayerRef
  | -- | CR 104.2b / 801.14: the players the PlayerRef names each win the game --
    -- each of their opponents within their range loses it (Felidar Sovereign).
    WinGame PlayerRef.PlayerRef
  | -- | CR 104.4c / 801.15: the game is a draw -- for the controller and each
    -- player within their range, who leave it (Divine Intervention).
    DrawGame
  | -- | Reverse the Sands' "redistribute any number of players' life totals":
    -- CR 119.7 / 119.8's assignment, each new total a CR 119.5 gain or loss.
    -- Choose, not target, so the permutation is picked on resolution.
    RedistributeLifeTotals
  | -- | CR 702.179c: the players the PlayerRef names each have their speed
    -- increased by this much, which for a player with no speed sets it to that
    -- value.
    IncreaseSpeed PlayerQuantity.PlayerQuantity
  | -- | The other direction: the named players each have their speed reduced by
    -- this much, never below the card's printed floor (Spikeshell Harrier).
    --
    -- Whether an effect may push speed past 4 is IncreaseSpeed's question;
    -- docs/synthetic-readings/whether-an-effect-can-raise-speed-past-4.md.
    DecreaseSpeed SpeedDecrease.SpeedDecrease
  | -- | CR 111: create this many tokens with the given effect-defined
    -- characteristics (CR 111.3), the `card` being the token's text embedded
    -- literally. Create.slot binds EVERY token minted (Resolve.bindObjects), so
    -- CR 603.7c's "it" reaches the ones CR 614.16 added too.
    Create (Create.Create card ability)
  | -- | Alchemy's conjure keyword action: create a card that was in nobody's
    -- deck and put it into a zone (Emporium Thopterist). Digital-only, so there
    -- is no rule to cite; unlike CR 111.1's token, the result is a card.
    Conjure (Conjure.Conjure card)
  | -- | CR 707.1 / 111.3: create this many tokens per original that are copies
    -- of it (Cackling Counterpart), entering simultaneously.
    --
    -- The payload carries CR 707.9's exceptions, BecomeCopy's arm below: the
    -- excepted value joins the token's copiable values (Multiversal Recruitment).
    CreateCopy (CreateCopy.CreateCopy card ability)
  | -- | CR 707.4 / 613.1a: make a permanent already on the battlefield a copy of
    -- another object (Unstable Shapeshifter), by writing CR 707.2's copiable
    -- values themselves.
    --
    -- The payload carries CR 707.9's exceptions, so the Shapeshifter keeps the
    -- trigger that copied and can copy again.
    --
    -- The payload's `duration` picks the road: absent, the copiable values are
    -- stamped onto the subject and last for good; stated (Mirrorweave), they are
    -- stored as a Parun.Types.ActiveCopy row that Parun.Engine.Expiry can end.
    BecomeCopy (BecomeCopy.BecomeCopy card ability)
  | -- | CR 707.10: put a copy of a spell or of an activated or triggered ability
    -- on the stack onto the stack (Twincast, Lithoform Engine), cloning the
    -- original stack object so CR 707.10's "all decisions made for it" carries
    -- over.
    --
    -- The payload carries CR 707.9's exceptions, BecomeCopy's arm above (Double
    -- Major), and CR 707.10's own answer to who puts the copy onto the stack
    -- (Meletis Charlatan).
    CopyStackObject (CopyStackObject.CopyStackObject ability)
  | -- | CR 107.3a: the announced X of each spell or ability on the stack the
    -- reference names takes a new value (Unbound Flourishing, Glava,
    -- Five-Advents Mage).
    SetX SetX.SetX
  | -- | CR 614.3 / 615.3: install a floating replacement effect for a duration,
    -- with a use count, an origin and an optional condition asked as the event
    -- would happen (CR 614.1). Targetless.
    Replace (Replace.Replace card ability (Effect card ability))
  | -- | CR 614.10: each player the PlayerRef names skips this step, phase or
    -- turn, once or within a window (Fatigue, False Peace, Meditate).
    SkipPhase SkipPhase.SkipPhase
  | -- | CR 615.7: install a prevention shield of the printed size over the
    -- recipients an ObjectRef or a described recipient side names, for a
    -- duration (Mending Hands). PreventNextDamage.riders is CR 615.5's
    -- additional effect.
    PreventNextDamage (PreventNextDamage.PreventNextDamage (Effect card ability))
  | -- | CR 116.2c: for a duration, its controller may pay a cost, any time they
    -- have priority and however many times, to run effects without the stack
    -- (Guardian Angel).
    LaterPayment (LaterPayment.LaterPayment (Effect card ability))
  | -- | CR 615.1 / 615.3: install an unbounded prevention shield over the same
    -- recipients (Selfless Squire) -- PreventNextDamage with the Quantity
    -- removed, so it ends only when its duration does.
    PreventAllDamage (PreventAllDamage.PreventAllDamage (Effect card ability))
  | -- | CR 615.8 / 614.1a: install a shield over ONE instance of damage from the
    -- source CR 609.7a had its controller choose, whatever that instance's size,
    -- used up by it (Deflecting Palm, Eye for an Eye). Between the two above: no
    -- counted amount, and no second application. NextDamageInstance.riders is CR
    -- 615.5's additional effect.
    NextDamageInstance (NextDamageInstance.NextDamageInstance (Effect card ability))
  | -- | CR 614.9: install a floating redirection effect (Turn the Tables); the
    -- Maybe DamageKind is printed rather than assumed.
    RedirectDamage RedirectDamage.RedirectDamage
  | -- | CR 701.6 / 701.6a: counter the objects the ObjectRef names via the
    -- Event.counter funnel, which carries the can't-be-countered gates and
    -- decides each subject's ending. The optional slot is how many it countered.
    Counter Counter.Counter
  | -- | CR 122.6: put this many counters of this kind on the permanents the
    -- ObjectRef names, with any further placements of the same instruction
    -- (CR 608.2f), each permanent's counters one event to CR 614.16.
    PutCounters PutCounters.PutCounters
  | -- | CR 608.2d: divide an amount among any number of the objects a ref
    -- names, as a player chooses, bound for a later instruction to read.
    Divide Divide.Divide
  | -- | CR 122: remove this many counters of this kind from the slot's target
    -- permanent; asking for more than are present removes what is there.
    RemoveCounters RemoveCounters.RemoveCounters
  | -- | CR 608.2d: remove counters of one kind, or any, from among the permanents an
    -- ObjectRef names, the resolving controller dividing them.
    RemoveCountersAmong RemoveCountersAmong.RemoveCountersAmong
  | -- | CR 122.5: move counters from the permanents an ObjectRef names onto the
    -- one a slot does, atomically -- the rule's four impossibilities are checked
    -- before either half runs.
    MoveCounters MoveCounters.MoveCounters
  | -- | CR 122.8: put the counters the slot's object had onto the permanents the
    -- ObjectRef names (Iron Apprentice). A put and not a move, CR 122.2 having
    -- already made the first object's counters cease.
    PutCountersFrom PutCountersFrom.PutCountersFrom
  | -- | CR 122.6: put one counter of each kind among the permanents one
    -- ObjectRef names on what another names, that one read per kind (Exotic
    -- Pets).
    PutCounterOfEachKind PutCounterOfEachKind.PutCounterOfEachKind
  | -- | CR 122 / 107.14: the players the PlayerRef names each get N counters of
    -- a player-counter kind (energy, experience, poison, rad).
    GainPlayerCounters PlayerCounters.PlayerCounters
  | -- | CR 122: the players the PlayerRef names each lose N counters of a
    -- player-counter kind (CR 729.1); removing more than they have removes what
    -- they have.
    RemovePlayerCounters RemovePlayerCounters.RemovePlayerCounters
  | -- | CR 107.14 / 119.4 / 118.3: "you may pay any amount of {E}", "of life"
    -- or "of mana", or a mana cost "any number of times", the payload's payer
    -- naming the amount (Harnessed Lightning, Plague of Vermin, Intrepid
    -- Adversary). Not a cost.
    --
    -- Parun.VariableEffectSpec's "CR 118.12 paying nothing declines the offer" is
    -- what proves paying zero does not take a gate hung off this opcode.
    PayAny PayAny.PayAny
  | -- | CR 107.1c / 608.2d: the resolving controller, or randomness, names a
    -- number, zero included and at most the payload's bound, bound for a later
    -- effect to read.
    ChooseNumber ChooseNumber.ChooseNumber
  | -- | CR 608.2h: bind the quantity's value, determined once, under the slot
    -- for a later effect to read.
    BindAmount BindAmount.BindAmount
  | -- | CR 608.2c: bind the players the PlayerRef names under the slot for a
    -- later effect to read.
    BindPlayers BindPlayers.BindPlayers
  | -- | CR 608.2c: bind the objects the ObjectRef names under the slot for a
    -- later effect to read, acting on none of them.
    BindObjects BindObjects.BindObjects
  | -- | CR 608.2c: bind under the slot the players owning the objects the
    -- `among` slot holds that measure greatest, ties included.
    BindLeaders BindLeaders.BindLeaders
  | -- | CR 701.26a: tap the permanents the ObjectRef names, leaving an already
    -- tapped one alone.
    Tap Tap.Tap
  | -- | CR 701.26b: untap the permanents the ObjectRef names.
    Untap ObjectRef.ObjectRef
  | -- | CR 701.35a: detain the permanents the ObjectRef names, that rule fixing
    -- the duration and all three limbs.
    Detain ObjectRef.ObjectRef
  | -- | CR 701.15a: goad the permanents the ObjectRef names, until the next turn
    -- of this resolution's controller; CR 701.15b's two requirements are one
    -- opcode.
    Goad ObjectRef.ObjectRef
  | -- | CR 702.95a: pair this effect's source with the one permanent the
    -- ObjectRef names, under the resolution's controller. CR 702.95c's recheck
    -- and CR 702.95d's "only one other creature" are the opcode's own gate, in
    -- Parun.Engine.Soulbond.
    Pair ObjectRef.ObjectRef
  | -- | CR 502.3 / 611.2a: the permanents named don't untap during their
    -- controller's next untap step or steps (Elvish Hunter, Telekinesis). CR
    -- 701.43a's exert is a different clause, riding Object.exertedBy.
    DoesNotUntapNext DoesNotUntapNext.DoesNotUntapNext
  | -- | CR 502.3 / 611.2a: return the permanents named to their owners' hands
    -- during this resolution's controller's next untap step, whoever controls
    -- them then (Undiscovered Paradise; CR 109.5).
    ReturnDuringNextUntap ObjectRef.ObjectRef
  | -- | CR 701.27a: turn the permanents the ObjectRef names over, so each shows
    -- its other face. The transform wording only; CR 701.28's convert is Convert
    -- below.
    Transform ObjectRef.ObjectRef
  | -- | CR 701.28a: the Transformers cards' word for Transform above, kept a
    -- second opcode because CR 701.28d-g restate the gates in convert's own
    -- words, and sharing one implementation so the two cannot drift.
    Convert ObjectRef.ObjectRef
  | -- | CR 710.2: flip the permanents the ObjectRef names, so each shows its
    -- alternative characteristics. Not Transform above: CR 710.1's flip card has
    -- the normal Magic card back, so CR 701.27d withholds a turn from it, and
    -- what changes here is a status (CR 110.5) rather than which face is up.
    Flip ObjectRef.ObjectRef
  | -- | CR 701.42a: meld the cards the payload's ObjectRef names -- put them
    -- onto the battlefield with their back faces up and combined, as one
    -- permanent (CR 713.6).
    Meld (Meld.Meld card ability)
  | -- | CR 702.26b: the permanents the payload names phase out, until CR
    -- 702.26a's untap step or CR 610.4's stated event. Not a zone change (CR
    -- 702.26d).
    PhaseOut PhaseOut.PhaseOut
  | -- | CR 708.2: turn the named permanents face down with the copiable values
    -- the effect lists for them, CR 708.2a's 2/2 supplying them where it lists
    -- none.
    TurnFaceDown (TurnFaceDown.TurnFaceDown ability)
  | -- | CR 708: turn the named face-down permanents face up, which CR 708.8
    -- makes argumentless -- not CR 116.2b's special action, so no cost is
    -- paid; and CR 406.3: turn the named cards exiled face down face up.
    TurnFaceUp ObjectRef.ObjectRef
  | -- | CR 506.4: an effect that specifically removes the named permanents from
    -- combat (Labyrinth of Skophos), and CR 509.1h's unblocking of the
    -- attackers they alone had blocked (False Orders).
    RemoveFromCombat RemoveFromCombat.RemoveFromCombat
  | -- | CR 509.1h's escape clause: an effect says an attacking creature becomes
    -- blocked (Curtain of Light), blocked by nothing.
    BecomesBlocked SlotName.SlotName
  | -- | CR 509.3a: the named creature blocks an attacking creature of the
    -- resolving controller's choice (False Orders).
    BlockAttacker ObjectRef.ObjectRef
  | -- | CR 508.4: an effect states that the named creatures are attacking, each
    -- what the payload says (Tahngarth, First Mate; Midnight Crusader Shuttle).
    JoinAttack JoinAttack.JoinAttack
  | -- | CR 508.7: the resolving controller may reselect what each named
    -- attacking creature is attacking, among the kinds the payload allows
    -- (Capricopian, Portal Mage).
    ReselectAttack ReselectAttack.ReselectAttack
  | -- | CR 509.3b's third road onto the battlefield's blocking side: an effect
    -- makes creatures ALREADY in combat block the other of two attacking
    -- creatures (General Jarkeld). The slot holds both attackers, one instance
    -- of the word "target" taking exactly two (CR 601.2c), as
    -- Parun.Types.ExchangeSides.BetweenTargets does.
    --
    -- Neither a declaration (CR 509.1a) nor an entry (CR 509.4), which is the
    -- distinction Parun.Types.BlockProducer draws: this road records that event
    -- under BlockProducer.ByEffect, so CR 509.3b and CR 509.3d both fire off it.
    --
    -- General Jarkeld's hypothetical legality test over CR 509.1b's restrictions
    -- rides inside
    -- Parun.Engine.Combat.switchBlockers rather than being a Condition here: the
    -- printed "if each of those creatures could be blocked by all creatures that
    -- the other is blocked by" asks a question about the reassignment this
    -- opcode is, so no clause ahead of it can be handed the pairs to ask about.
    SwitchBlockers SlotName.SlotName
  | -- | CR 509.3a's effect road: remove two blocking creatures from combat, then
    -- each blocks what the other was blocking (Sorrow's Path), if each could.
    ExchangeBlocks ExchangeBlocks.ExchangeBlocks
  | -- | CR 500.8: add phases to a turn, directly after the specified phase, in
    -- written order (Aggravated Assault, World at War). Targetless.
    AddPhases AddPhases.AddPhases
  | -- | CR 500.9: add this step directly after the step the effect resolves in
    -- (Paradox Haze). Targetless.
    AddStep Phase.Phase
  | -- | CR 725.1: end the turn (Time Stop). Nullary, that rule's six steps
    -- fixing the whole procedure, including CR 725.1f's suppression of priority.
    EndTurn
  | -- | CR 725.2: end the combat phase (Mandate of Peace, which rule 725.2 says
    -- is the only card that does). EndTurn's shape, differing in what CR 725.2d
    -- leaves at the head of the schedule.
    EndCombatPhase
  | -- | CR 613.1b / 611.2c: install a layer-2 control effect giving one player
    -- the objects the ObjectRef names, for a duration; each object whose
    -- controller changed is re-Sicked (CR 302.6).
    GainControl GainControl.GainControl
  | -- | CR 701.12b: the two sides the ControlSides names swap controllers
    -- indefinitely (Switcheroo, Avarice Totem, Cultural Exchange); one
    -- controller means the exchange does nothing.
    ExchangeControl ControlSides.ControlSides
  | -- | CR 603.7: create the delayed triggered ability the arm carries, or the
    -- one this card declares under its name (Face.delayedAbilities), capturing
    -- the resolving object's bindings so CR 603.7c's "it" survives this
    -- resolution.
    ArmDelayedTrigger (ArmDelayedTrigger.ArmDelayedTrigger ability)
  | -- | CR 611.1 / 613.11: install a stored player- or rules-modifying
    -- continuous effect on some players for a duration (Silence, Cease-Fire),
    -- with its controller baked in (CR 109.5).
    AffectPlayers AffectPlayers.AffectPlayers
  | -- | CR 509.1c / 613.11: install a stored blocking requirement for a
    -- duration, one instance per (blocker, attacker) pair -- provoke (CR
    -- 702.39a), Alluring Scent.
    RequireBlock RequireBlock.RequireBlock
  | -- | CR 508.1d / 613.11: install a stored attacking requirement for a
    -- duration (Alluring Siren), one instance per (attacker, defender) pair --
    -- rule 508.1d's two axes being a creature and what CR 508.1b lets it attack.
    RequireAttack RequireAttack.RequireAttack
  | -- | CR 611.2a / 613.11: install a stored prohibition over the permanents
    -- named or a class of objects, for a duration (Hurr Jackal, Exhaustion,
    -- Bad Wolf Bay).
    Prohibit Prohibit.Prohibit
  | -- | CR 508.1c / 613.11: install a stored attacking restriction for a
    -- duration (Netter en-Dal).
    ForbidAttack ForbidAttack.ForbidAttack
  | -- | CR 509.1b / 611.2c: install a stored restriction that a class of
    -- attackers can't be blocked, for a duration (Veiling Oddity).
    ForbidBeingBlocked ForbidBeingBlocked.ForbidBeingBlocked
  | -- | CR 611.2c / 613.11: install a stored rule permission over a class of
    -- creatures for a duration (Johan).
    WaiveRule WaiveRule.WaiveRule
  | -- | CR 114.2: the players the PlayerRef names each get an emblem with the
    -- given abilities, put into the command zone. The abilities ride a Card so
    -- the emblem reuses the whole ability pipeline.
    CreateEmblem (CreateEmblem.CreateEmblem card)
  | -- | CR 726: a player the MonarchTarget names takes the crown.
    BecomeMonarch (Crowned.Crowned Crown.Crown MonarchTarget.MonarchTarget)
  | -- | CR 727.1: a player the InitiativeTarget names takes the initiative.
    TakeTheInitiative InitiativeTarget.InitiativeTarget
  | -- | CR 310.9f: the resolving controller becomes the protector of the slot's battle.
    BecomeProtector SlotName.SlotName
  | -- | The permanents in the slot gain this designation -- CR 702.112a's
    -- renown, CR 701.37a's monstrous, CR 701.60a's suspect and CR 720.3a's
    -- solved. Writes Object.designations, which CR 613 could not carry, and is
    -- idempotent (CR 702.112c, CR 701.60d). CR 701.37c's X rides along in the
    -- payload's `value` and is written to Object.designationValues on the same
    -- transition.
    Designate Designate.Designate
  | -- | CR 717.2a's first half: "[Cost]: This Class's level becomes N." Writes
    -- Object.classLevel, CR 717.2b making a level a designation; the "only if
    -- this Class is level N-1" half rides the ability's own
    -- ActivationRestriction.OnlyIf, CR 602.5's rider.
    SetClassLevel SetClassLevel.SetClassLevel
  | -- | CR 701.60a and CR 723.3b: the named permanents lose a designation.
    Undesignate Undesignate.Undesignate
  | -- | CR 709.5f and CR 709.5g: lock or unlock halves of the slot's permanent
    -- (Keys to the House). One opcode over a setting, the two rules being one
    -- sentence with two words swapped; which half is asked at resolution (CR
    -- 608.2d) and how many is the payload. General, never Room-shaped.
    SetHalfLocked SetHalfLocked.SetHalfLocked
  | -- | CR 702.100b and CR 702.149c: put a +1/+1 counter on the slot's
    -- permanent, and if one or more land, it performs the action (evolves,
    -- trains). One opcode because both rules make the marker the placement.
    CounterAndMark (PermanentActed.PermanentActed () () () SlotName.SlotName)
  | -- | CR 702.134a and CR 702.134c together: put a +1/+1 counter on the slot's
    -- creature, and record that the source mentored it. Not CounterAndMark: rule
    -- 702.134c's marker is the resolution, and it names two creatures.
    Mentor SlotName.SlotName
  | -- | CR 702.189a and CR 702.189b together: add the mana, and record that
    -- this ability's controller firebent. CounterAndMark's shape: one opcode so a
    -- firebending ability resolving is told apart from any other red added.
    Firebend ManaAddition.ManaAddition
  | -- | CR 702.110a's sacrifice and CR 702.110b's marker together: this effect's
    -- controller sacrifices a creature they control, chosen as the effect is
    -- applied (CR 608.2d), and that records the source as having exploited it.
    -- Mentor's shape, one opcode because rule 702.110b's marker names the creature
    -- the sacrifice picked and nothing else can say which that was.
    --
    -- NULLARY where the siblings take a slot: rule 702.110a states no parameter,
    -- and the creature is chosen rather than targeted, so there is no slot to name.
    Exploit
  | -- | CR 702.174c's marker: this effect's controller gives a gift. Last in
    -- both of rule 702.174b's abilities, after the gift's own effect
    -- (Parun.Engine.Keyword.gift, Parun.Engine.Resolve.giftOnSpellResolution).
    GiveGift
  | -- | CR 732.1: "it becomes day" / "it becomes night" -- the game gains that
    -- designation, which CR 702.145c and CR 702.145f make daybound and
    -- nightbound permanents transform for.
    ItBecomes Daytime.Daytime
  | -- | CR 702.55a: exile the object the ObjectRef names, haunting the creature
    -- the SlotName's target names; the link is filed in GameState.haunting,
    -- which CR 702.55b reads.
    ExileHaunting ExileHaunting.ExileHaunting
  | -- | CR 730.1 / 730.1b: play a Magic subgame, then bind its winner into this
    -- slot; nothing is bound for a draw. A definition, never a target.
    PlaySubgame SlotName.SlotName
  | -- | CR 608.2d: the resolving controller chooses one player from the payload's
    -- scope, and the player chosen is bound into its slot for a later effect of
    -- the same resolution to name -- Skullwinder's "choose an opponent", Stadium
    -- Vendors' "choose a player". Choose, not target; elided at one candidate.
    ChoosePlayer ChoosePlayer.ChoosePlayer
  | -- | ChoosePlayer's twin with the decision replaced by randomness (Ruhan of
    -- the Fomori's "choose an opponent at random", Strax, Sontaran Nurse's
    -- "choose a player at random"), so Prompt's RandomPlayer carries no Decider.
    -- Elided at one candidate.
    ChoosePlayerAtRandom ChoosePlayerAtRandom.ChoosePlayerAtRandom
  | -- | CR 608.2d / 700.3: the payload's chooser picks matching permanents, or a
    -- pile of them, bound into its slot for a later effect of the same
    -- resolution to act on.
    ChoosePermanents ChoosePermanents.ChoosePermanents
  | -- | CR 609.7a: the resolving controller chooses a source, bound into the
    -- payload's slot for a later effect of the same resolution to name.
    ChooseDamageSource ChooseDamageSource.ChooseDamageSource
  | -- | CR 608.2d: the resolving controller chooses a player who cast a matching
    -- spell this turn, then one of those spells, each bound into its slot for a
    -- later effect of the same resolution to name. Elided at one candidate.
    ChooseCastSpell ChooseCastSpell.ChooseCastSpell
  | -- | CR 702.158d / 700.3: a player chooses a sector or a pile, or randomness
    -- draws a pile, whose permanents are bound into the slot.
    ChooseGroup ChooseGroup.ChooseGroup
  | -- | CR 706.1: roll dice of the stated kind and number, and bind the result
    -- as an amount at the payload's slot for a later effect to read as
    -- Quantity.InSlot (Ancient Copper Dragon, Valiant Endeavor).
    --
    -- CR 706.3's results table needs no arm here: a striation is one Clause of
    -- the same mode gated on a Condition.Compares over this slot, which CR
    -- 706.3b's "all part of one ability" is exactly, and Djinni Windseer in
    -- Parun.DiceSpec is what proves it. CR 706.3c's "Roll again" is Repeat with
    -- the roll in its body and the striation as its gate (Delina, Wild Mage).
    RollDie RollDie.RollDie
  | -- | CR 706.2b / 705.1: throw again the die whose modification step is
    -- open, or the coin just flipped, discarding what it came up, or with
    -- neither, a permanent that is a die (Goblin Bookie's "reflip any coin or
    -- reroll any die", Pippa, Duchess of Dice's rulings).
    Rethrow
  | -- | CR 706.8b: the controller chooses any number of the stored results on
    -- the slot's permanent and rerolls them (Centaur of Attention). Choose, not
    -- target.
    RerollStoredResults SlotName.SlotName
  | -- | CR 705.1: flip a coin, and bind CR 705.2's outcome at the payload's slot
    -- for a later clause of the same resolution to gate on (Winter Sky). The
    -- call is a choice and the outcome is not, so the two prompts differ in
    -- whether they carry a Decider.
    FlipCoin FlipCoin.FlipCoin
  | -- | CR 608.2c: a player guesses whether a proposition holds of a card
    -- hidden from them, or a number secretly chosen, the outcome bound for a
    -- later clause to gate on (Master of Predicaments, The Toymaker's Trap).
    Guess Guess.Guess
  | -- | CR 103.5b (Serum Powder): exile every card in the resolving controller's
    -- hand, then draw that many -- "that many" being the hand size before the
    -- exile, which is why it is one opcode.
    ExileHandThenDraw
  | -- | CR 607.1 / 607.2e: record this for the source's linked ability to read (GameState.notes).
    Note NoteKind.NoteKind
  | -- | Give each recipient one additional counter of a kind it already has
    -- (CR 122.1): 'Nothing' is CR 701.34a's proliferate, every kind, the
    -- recipients chosen on resolution; 'Just' is the targets in a slot (CR
    -- 115.1), which is not a proliferate, and may instead take one away
    -- (Parun.Types.KindStep).
    Proliferate (Maybe AnotherCounter.AnotherCounter)
  | -- | CR 201.4 via CR 608.2c: the players the payload's PlayerRef names each
    -- choose a card name, written to Object.chosenNames on the resolving object
    -- (Ancient Vendetta, Petra Sphinx). The Filter is CR 201.4a's restriction,
    -- carried to the prompt for the answerer to obey;
    -- Parun.Interpreter.policingCardNames is what judges the answer, the engine
    -- being unable to resolve a name at all.
    ChooseCardName ChooseCardName.ChooseCardName
  | -- | CR 608.2d: the resolving controller chooses this quality for the source (Persecute, Mystic Compass).
    ChooseQuality ChooseQuality.ChooseQuality
  | -- | CR 701.39a: "bolster N" -- choose a creature the resolving controller
    -- controls with the least toughness, or tied for least, then put that many
    -- +1\/+1 counters on it. Choose, not target.
    Bolster Quantity.Quantity
  | -- | CR 701.46a: "adapt N" -- the effect's source, if it is a permanent with
    -- no +1\/+1 counters on it, gets N of them (Sauroform Hybrid).
    Adapt Quantity.Quantity
  | -- | CR 701.47a / 701.71a: "amass [subtype] N" or "empower Jace N", performed
    -- by Parun.Engine.Amass.amass as one procedure that cannot stop early (CR
    -- 701.47b). Choose, not target.
    Amass Amass.Amass
  | -- | CR 701.68a: "blight N" -- the players the PlayerRef names each put N
    -- -1\/-1 counters on a creature they control, each asked separately. Choose,
    -- not target.
    Blight Blight.Blight
  | -- | CR 701.66a: "earthbend N" -- the land the payload names becomes a 0\/0
    -- land creature with haste in addition to its other types, takes N +1\/+1
    -- counters, and a CR 603.7 delayed ability returns it tapped when it dies or
    -- is exiled. Performed by Parun.Engine.Earthbend as one procedure. Targets.
    Earthbend Earthbend.Earthbend
  | -- | CR 701.65a: "airbend" -- the objects the ObjectRef names are exiled, and
    -- each CARD exiled this way may be cast by its OWNER for {2} rather than its
    -- mana cost for as long as it stays exiled. Performed by Parun.Engine.Airbend
    -- as one procedure. Targets, Earthbend's shape one rule over, and a bare
    -- ObjectRef because rule 701.65a fixes everything else.
    Airbend ObjectRef.ObjectRef
  | -- | CR 701.72a / 701.72b: assimilate the objects the ObjectRef names --
    -- gain control of each permanent, or put each card from another zone onto
    -- the battlefield under the resolving controller's control, with a +1\/+1
    -- counter, as a Borg artifact creature. Performed by Parun.Engine.Assimilate
    -- as one procedure. May target, Airbend's shape.
    Assimilate ObjectRef.ObjectRef
  | -- | CR 701.54a: the Ring tempts the resolving controller, performed by
    -- Parun.Engine.Ring.tempt as one procedure that cannot stop early (CR
    -- 701.54d). Nullary, rule 701.54a fixing everything.
    TemptWithTheRing
  | -- | CR 701.51b: the resolving controller opens an Attraction, performed by
    -- Parun.Engine.Attraction.open.
    OpenAttraction
  | -- | CR 701.52a: the resolving controller rolls to visit their Attractions,
    -- performed by Parun.Engine.Resolve.Effect.rollToVisit.
    RollToVisit
  | -- | The Unstable FAQ's assemble, which CR 701.45a leaves out of the rules:
    -- the resolving controller puts the top card of their Contraption deck onto
    -- a sprocket they choose, performed by Parun.Engine.Contraption.assemble. The
    -- ObjectRef is the permanent that assembles it (Wrench-Rigger's "it
    -- assembles"), Nothing where the player does (First Pick).
    Assemble (Maybe ObjectRef.ObjectRef)
  | -- | The Unstable FAQ's reassemble: the resolving controller moves each
    -- Contraption the ObjectRef names onto another of their sprockets, gaining
    -- control of it first where they lack it, performed by
    -- Parun.Engine.Contraption.reassemble.
    Reassemble ObjectRef.ObjectRef
  | -- | The Unstable FAQ's crank, outside the upkeep (Clock of
    -- DOOOOOOOOOOOOM!): the resolving controller's CRANK! counter moves to
    -- their next sprocket and they crank any number of its Contraptions,
    -- performed by Parun.Engine.Contraption.crank.
    Crank
  | -- | CR 701.31: the resolving controller planeswalks, performed by
    -- Parun.Engine.Planechase.planeswalk.
    Planeswalk Planeswalk.Planeswalk
  | -- | CR 311.7: chaos ensues, which a face-up plane's chaos ability triggers
    -- on; for each object the ObjectRef names, where it ensues for a
    -- particular object (Pools of Becoming).
    ChaosEnsues (Maybe ObjectRef.ObjectRef)
  | -- | CR 901.9: the resolving controller rolls the planar die (Fractured
    -- Powerstone), performed by Parun.Engine.Planechase.rollFor.
    RollPlanarDie
  | -- | CR 701.33: abandon this scheme -- the effect's source (CR 314.7) --
    -- performed by Parun.Engine.Archenemy.abandon.
    Abandon
  | -- | CR 701.32b: the resolving controller sets the named scheme in motion,
    -- performed by Parun.Engine.Archenemy.setInMotion.
    SetInMotion ObjectRef.ObjectRef
  | -- | CR 702.159b: the resolving controller claims the prize; the actions
    -- after the long dash are the effects that follow this one.
    ClaimPrize
  | -- | CR 701.61a: the resolving controller forages, performed by
    -- Parun.Engine.Forage.forage as one procedure. Nullary, rule 701.61a fixing
    -- everything but the forager's own two choices.
    Forage
  | -- | CR 701.36a: the resolving controller populates, performed by
    -- Parun.Engine.Populate.populate; the slot, if any, binds the token created
    -- (CR 603.7c), as Create.slot does.
    Populate (Maybe SlotName.SlotName)
  | -- | CR 701.48a: the resolving controller learns, performed by
    -- Parun.Engine.Learn.learn as one procedure. Nullary, rule 701.48a fixing
    -- everything but the learner's own choices.
    Learn
  | -- | CR 701.56a: the resolving controller time travels, performed by
    -- Parun.Engine.TimeTravel.timeTravel as one procedure. Nullary, rule 701.56a
    -- fixing everything but which objects are chosen and which way each goes.
    TimeTravel
  | -- | CR 701.70a: the resolving controller recruits, performed by
    -- Parun.Engine.Recruit.recruit as one procedure. Nullary, rule 701.70a
    -- fixing everything but which card is discarded.
    Recruit
  | -- | CR 701.57a: the payload's player discovers, the process
    -- Parun.Engine.Discover's walk and afterWalk, then CR 701.57b's event.
    Discover Discover.Discover
  | -- | CR 701.58a: the instructed players each cloak the top card of their
    -- library or the cards the payload names, each performed by
    -- Parun.Engine.Cloak.cloak as one procedure.
    Cloak Cloak.Cloak
  | -- | CR 701.62a: the players the payload names each manifest dread this many
    -- times, each performed by Parun.Engine.ManifestDread.manifestDread as one
    -- procedure.
    ManifestDread ManifestDread.ManifestDread
  | -- | CR 701.49: the resolving controller ventures into the dungeon,
    -- performed by Parun.Engine.Dungeon.venture. The payload is CR 701.49d's
    -- "[quality]", a CR 205.3p dungeon type rather than a Filter.
    Venture (Maybe Subtype.Subtype)
  | -- | CR 701.21a: the players the slot names each sacrifice this many
    -- permanents matching the Filter, each chosen by that player (Diabolic
    -- Edict) in APNAP order (CR 101.4) before anything leaves the battlefield.
    PlayerSacrifices PlayerSacrifices.PlayerSacrifices
  | -- | CR 701.38a: each player, starting with the seat the payload names and
    -- proceeding in turn order, votes for one of the choices it lists;
    -- Parun.Types.VoteChoices says what the tally then decides (Council's
    -- Judgment, Plea for Power).
    Vote Vote.Vote
  | -- | CR 608.2d: the players bid in turn order until the high bid stands,
    -- binding the high bid and the high bidder (Illicit Auction).
    Bid Bid.Bid
  | -- | CR 500.7: the players the PlayerRef names each get the payload's count
    -- of extra turns (Ral Zarek's "for each coin that comes up heads"), added
    -- directly after the turn this resolves in. CR 500.11 / 614.1b: the
    -- PhaseSelectors are the steps and phases each such turn skips (Savor the
    -- Moment).
    TakeExtraTurn TakeExtraTurn.TakeExtraTurn
  | -- | CR 101.4: reverse the game's turn order, seating unchanged (Aeon
    -- Engine).
    ReverseTurnOrder
  | -- | CR 701.24: the referenced objects are shuffled into their owners'
    -- libraries (Riftsweeper), and CR 701.24c shuffles even where they are gone;
    -- ShuffleIntoLibrary.library names the library where the card's words do not
    -- derive it.
    ShuffleIntoLibrary ShuffleIntoLibrary.ShuffleIntoLibrary
  | -- | CR 407.4: ante the objects the payload names, each by its owner.
    Ante Ante.Ante
  | -- | CR 123.3: put a sticker on each named object.
    PutSticker PutSticker.PutSticker
  | -- | CR 701.24a on its own: the libraries the PlayerRef names are randomized,
    -- and nothing moves. A second arm rather than an empty ref on the one above,
    -- which would send cards through the CR 400.7 funnel.
    Shuffle PlayerRef.PlayerRef
  | -- | CR 608.2g: offer a player the cast of the objects the ObjectRef names (CR
    -- 310.12b), at most one of them. The reference is a read, not a definition;
    -- CR 601.3's permission comes from the offer itself, and an offer is never a
    -- cast.
    OfferCast OfferCast.OfferCast
  | -- | CR 707.13: create copies of cards defined by name outside the game, and
    -- offer their controller the cast of one or a token copy of one (Garth
    -- One-Eye, Jhoira of the Ghitu Avatar, Maelstrom Archangel Avatar).
    OfferNamedCopy OfferNamedCopy.OfferNamedCopy
  | -- | CR 707.14: create a copy of the card noted for the source
    -- (GameState.notedCards) outside the game, from its last graveyard values,
    -- and offer its controller the cast (Magar of the Magic Strings).
    OfferNotedCopy CastOffer.CastOffer
  | -- | CR 601.3: grant the permission to play the objects the ObjectRef names,
    -- for a duration (Victor Mancha, Runaway) -- a standing permission where
    -- OfferCast is one cast now. The `spending` rider is CR 118.14's.
    --
    -- Not implemented: a beneficiary other than CR 109.5's "you". The owner-side
    -- grants (Release to the Wind, Soul Partition) each carry a second clause
    -- parun cannot yet spell; rule 701.65a's owner-side permission is the
    -- rulebook's and is minted by Parun.Engine.Airbend rather than through this
    -- opcode.
    GrantPlayFromExile GrantPlayFromExile.GrantPlayFromExile
  | -- | CR 601.3 / 707.12: grant a standing permission to cast one copy of the
    -- card with the name the resolution chose, created outside the game as CR
    -- 707.13's is (Discord, Lord of Disharmony).
    GrantCopyCast GrantCopyCast.GrantCopyCast
  | -- | CR 406.3: the payload's player (CR 109.5's "you" unless it names
    -- another) may look at the face-down exiled cards the payload names, for
    -- as long as they remain in exile (Extract Power), and
    -- CR 702.75a's rider names the exiling permanent's controller besides
    -- (Windbrisk Heights).
    --
    -- A separate opcode from GrantPlayFromExile above, and rule 406.3 is why the
    -- two do not merge: the permission it states outlives the instruction that
    -- gave it, where a play permission takes CR 611.2a's stated duration, and
    -- the printings come apart as well (Rogue Class grants the look at level 1
    -- and the play at level 3).
    GrantLookAtExiled GrantLookAtExiled.GrantLookAtExiled
  | -- | CR 702.170c: the objects the ObjectRef names each become plotted
    -- (Kellan Joins Up). Not named Plot, CR 702.170e reserving that verb for CR
    -- 116.2k's special action; CR 702.170d fixes the beneficiary and the timing.
    MakePlotted ObjectRef.ObjectRef
  | -- | CR 702.143d: the objects the payload names each become FORETOLD cards,
    -- stamped with the current turn, and the payload's reduction is the foretell
    -- cost the effect gives them (Ethereal Valkyrie). MakePlotted's shape one
    -- designation over, carrying a cost because rule 702.143d's second sentence
    -- states one where CR 702.170c has none.
    --
    -- Not named Foretell, CR 702.143c reserving that verb for CR 116.2h's
    -- special action; rule 702.143d fixes the beneficiary and the timing.
    MakeForetold MakeForetold.MakeForetold
  | -- | CR 702.185b: the objects the ObjectRef names each become WARPED cards,
    -- stamped with the current turn -- which is what rule 702.185a's "after the
    -- current turn has ended" is compared against. MakePlotted's shape one
    -- designation over, and separate for the reason Object.warped is separate
    -- from Object.plotted: rule 702.185a's permission charges the printed cost
    -- where rule 702.170d's charges nothing.
    --
    -- ONE PRODUCER, and it is the rulebook's: rule 702.185a's own delayed
    -- triggered ability (Parun.Engine.Keyword.warpExile), which exiles the
    -- permanent and stamps the card the exile mints in the same clause. No card
    -- states it, rule 702.185b defining a warped card as one "exiled by the
    -- delayed triggered ability created by a warp ability" and nothing else.
    MakeWarped ObjectRef.ObjectRef
  | -- | CR 608.2f: take the swept set one member at a time and run the body for
    -- each, with that member bound under the payload's slot for that iteration.
    -- The one arm that runs a sequence per member; every other set-naming opcode
    -- applies itself across the set, so reach for those first. Ordered APNAP,
    -- then by the resolving controller's choice.
    ForEach (ForEach.ForEach (Effect card ability))
  | -- | CR 608.2c: run the body once for each number from 1 up to the payload's
    -- quantity, that number bound under the payload's slot.
    ForEachNumber (ForEachNumber.ForEachNumber (Effect card ability))
  | -- | CR 608.2c / 608.2d: run the body, then again until the payload's
    -- chooser declines or its count of further runs is spent.
    Repeat (Repeat.Repeat (Effect card ability))
  | -- | CR 608.2c: run the process, then run it again for as long as the
    -- payload's condition holds after a run -- Grist, the Hunger Tide's "if an
    -- Insect card was milled this way, put a loyalty counter on Grist and repeat
    -- this process".
    RepeatIf (RepeatIf.RepeatIf (Effect card ability))
  | -- | CR 701.69a: remove all marked damage from the permanents the ObjectRef
    -- names.
    Heal ObjectRef.ObjectRef
  | -- | CR 115.7d: a player may choose new targets for each spell or ability
    -- on the stack the payload names (Redirect, Psychic Battle).
    ChooseNewTargets ChooseNewTargets.ChooseNewTargets
  | -- | CR 115.7a / 115.7b: the resolving controller changes the targets of
    -- each spell or ability on the stack the payload names (Deflection, Mizzium
    -- Meddler).
    ChangeTargets ChangeTargets.ChangeTargets
  deriving (Eq, Ord, Show)
