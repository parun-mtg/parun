{-# LANGUAGE Safe #-}

module Parun.Types.Action where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

-- | What a player with priority may do. The SPECIAL actions CR 116.2 lists that
-- are here are CR 116.2a's land play, CR 116.2b's turning a face-down permanent
-- face up, CR 116.2c's paying to end a continuous effect and paying life for mana, CR 116.2d's ignoring a
-- static ability's effect, CR 116.2e's Circling Vultures discard, CR 116.2h's
-- foretell, CR 116.2f's suspend, CR 116.2i's planar die, CR 116.2j's
-- conspiracy, CR 116.2k's plot and CR 116.2m's unlock cost. Grows.
data Action
  = Pass
  | -- | CR 305.1's special action: put this land card onto the battlefield, as
    -- CR 712.9's chosen face. Nothing where no face was chosen, which
    -- Parun.Engine.Game.resolveFace reads as CR 712.6a's default.
    Play ObjectId.ObjectId (Maybe CardName.CardName)
  | -- | CR 709.3: cast this card as this half, in this facing. Both are chosen
    -- BEFORE the card is put onto the stack, so they ride on the ACTION rather
    -- than becoming prompts partway through the announcement (CR 601.2b).
    --
    -- A CardName, not an index into Card.faces: a name either resolves to a
    -- face or fails loudly, where an index silently replays as the WRONG half
    -- if the card data is ever reordered (CR 709.4a).
    --
    -- The Facing is CR 702.37c / 708.4's face-down cast, FaceUp every ordinary
    -- one. The name still says WHICH HALF is underneath, whose morph cost CR
    -- 702.37e reads when the permanent is turned face up.
    Cast ObjectId.ObjectId CardName.CardName Facing.Facing
  | -- | CR 602: activate the source permanent's ability. Carries the ability
    -- VALUE (validated by membership in Projection.abilitiesOf), never an
    -- index.
    Activate ObjectId.ObjectId (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))
  | -- | CR 605.3a's first window: activate one of this permanent's mana
    -- abilities while holding priority, with no payment in flight and off the
    -- stack (CR 605.3b).
    --
    -- Carries the source alone, because CR 305.6's intrinsic "{T}: Add [type]"
    -- is no member of the permanent's activated abilities, so an ability value
    -- cannot name it. Prompt.ChooseManaYield asks which mana ability, mode and
    -- color, as inside a payment.
    ActivateManaAbility ObjectId.ObjectId
  | -- | CR 116.2b / 702.37e: turn a face-down permanent you control face up. A
    -- special action, off the stack.
    --
    -- Carries the PROCEDURE, which CR 701.40c makes a choice at two different
    -- prices, so each is its own legal action. Parun.Engine.FaceDown reads the
    -- price off the card, asking Prompt.ChooseCost only when it prints two
    -- morph costs.
    TurnFaceUp ObjectId.ObjectId TurnUpProcedure.TurnUpProcedure
  | -- | CR 116.2j / 702.106c: turn a face-down conspiracy you control face up,
    -- revealing its chosen name. Not a TurnFaceUp procedure: CR 116.2b and CR
    -- 116.2j are separate special actions, 116.2b's subject is a permanent, and a
    -- conspiracy is never one (CR 315.3).
    TurnConspiracyFaceUp ObjectId.ObjectId
  | -- | CR 116.2m / 709.5e: pay a locked half's mana cost to give this
    -- permanent the matching unlocked designation. A special action, off the
    -- stack.
    --
    -- Carries the DOOR, a Room with both doors shut offering two actions at two
    -- prices, by name for Cast's reason (CR 709.4a). Parun.Engine.Room reads
    -- the price off the card.
    Unlock ObjectId.ObjectId CardName.CardName
  | -- | CR 116.2e: discard a card in your hand whose own text grants the
    -- permission. A special action, off the stack (CR 116.1).
    DiscardFromHand ObjectId.ObjectId
  | -- | CR 116.2d: pay a cost to ignore, until end of turn, the effect of the
    -- static abilities this permanent grants the permission on. A special
    -- action, off the stack (CR 116.1).
    --
    -- Carries the source permanent and the name of the ability being ignored,
    -- so a permanent granting the permission on two unrelated abilities offers
    -- two actions. Parun.Engine.Ignore.canIgnore says who is offered it.
    Ignore ObjectId.ObjectId AbilityName.AbilityName
  | -- | CR 116.2k / 702.170a: pay a card's plot cost and exile it from your
    -- hand, or from the zone CR 702.170f lets plot function in, making it a
    -- plotted card. A special action, off the stack (CR 702.170b).
    --
    -- Carries the PLOT COST, since a card with two plot abilities offers two
    -- actions at two prices (Fblthp, Lost on the Range). Validated by
    -- membership in Parun.Engine.Plot.plotCostsOf; two equal costs are one
    -- action. No half is named: CR 702.170a exiles "this card".
    Plot ObjectId.ObjectId (Cost.Cost Keyword.Keyword)
  | -- | CR 116.2h / 702.143a: pay {2} and exile a card with foretell from your
    -- hand face down, making it a foretold card. A special action, off the
    -- stack (CR 702.143b).
    --
    -- Which half is not carried, for Plot's reason: no printing has foretell on
    -- a multi-faced card.
    Foretell ObjectId.ObjectId
  | -- | CR 116.2f / 702.62a: pay a card's suspend cost and exile it from your
    -- hand with N time counters on it, making it a suspended card. A special
    -- action, off the stack.
    --
    -- Which half is not carried, for Plot's reason: no printing has suspend on
    -- a multi-faced card.
    Suspend ObjectId.ObjectId
  | -- | CR 116.2g / 702.139a: pay {3} and put your chosen companion into your
    -- hand from outside the game. A special action, off the stack.
    --
    -- Carries nothing: the card is Player.companion (CR 103.2b), and outside
    -- the game is not a zone (CR 400.11), so there is no ObjectId to carry.
    PutCompanionIntoHand
  | -- | CR 116.2c: pay a cost an effect named to END that effect, "You may pay
    -- {U} to end this effect" (every Licid). A special action: it does not use
    -- the stack (CR 116.1).
    --
    -- Carries the effect's SOURCE and the RESOLUTION that stored it. One
    -- printed sentence stores several effects at once and the payment must
    -- reach all of them together, while two offers from one object can coexist
    -- (Nafs Asp's third ruling).
    --
    -- The price and the seat are read off the stored effect (Expiry.WhenPaid;
    -- Parun.Engine.EndEffect.canEnd).
    EndEffect ObjectId.ObjectId ObjectId.ObjectId
  | -- | CR 116.2c: pay what a Parun.Types.LaterPayment asks, running its effects
    -- without the stack. Carries the row's source and the row's identity. Not
    -- EndEffect: nothing ends, so the offer stays for another payment.
    MakeLaterPayment ObjectId.ObjectId Timestamp.Timestamp
  | -- | CR 307.5: take the sorcery-timed special action this object grants
    -- (SpecialAction.PerformAsASorcery, Talon Gates), running its effects without
    -- the stack. Carries only the source: no printing grants two.
    PerformAsASorcery ObjectId.ObjectId
  | -- | CR 116.2c / 605.3a / Channel: pay this much life to add one mana of this
    -- type, at priority; Prompt.PayLifeForMana is the same action inside a payment.
    PayLifeForMana Natural.Natural ManaType.ManaType
  | -- | CR 116.2i / 901.9: roll the planar die, costing {1} for each time this
    -- player has taken this action this turn.
    RollPlanarDie
  | -- | Pippa, Duchess of Dice's ruling: take the reroll a die-roll modifier
    -- offers (Wall of Fortune) on a permanent that is a die, at priority and
    -- without the stack. Carries the modifier's object and the die's.
    RerollShownDie ObjectId.ObjectId ObjectId.ObjectId
  | -- | CR 733.2a: propose repeating a pass of a loop just played.
    RepeatPass
  | -- | CR 733.2a: propose that every player passes up to a later place.
    PassAhead
  deriving (Eq, Ord, Show)
