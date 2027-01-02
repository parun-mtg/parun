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
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

-- | What a player with priority may do, CR 116.2's special actions included. Grows.
data Action
  = Pass
  | -- | CR 305.1: play this land as CR 712.9's chosen face; Nothing is CR 712.6a's default.
    Play ObjectId.ObjectId (Maybe CardName.CardName)
  | -- | CR 709.3: cast this card as this half, face up or in CR 702.37c / 708.4's face-down cast.
    --
    -- A name, never an index, which would silently replay as the WRONG half if
    -- the card data were reordered (CR 709.4a). Face down, it still names the
    -- half underneath (CR 702.37e).
    Cast ObjectId.ObjectId CardName.CardName Facing.Facing
  | -- | CR 201.4 / 601.3: cast or play this card as another to be named, as this permanent allows.
    CastAsAnother ObjectId.ObjectId ObjectId.ObjectId
  | -- | CR 602: activate this permanent's ability, by its VALUE and never an index.
    Activate ObjectId.ObjectId (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))
  | -- | CR 605.3a: activate a mana ability of this permanent with no payment in flight (CR 605.3b).
    --
    -- The source alone, because CR 305.6's intrinsic ability is no member of
    -- its activated abilities, so an ability value cannot name it.
    ActivateManaAbility ObjectId.ObjectId
  | -- | CR 116.2b / 702.37e: turn a face-down permanent face up by this procedure (CR 701.40c).
    TurnFaceUp ObjectId.ObjectId TurnUpProcedure.TurnUpProcedure
  | -- | CR 116.2j / 702.106c: turn a face-down conspiracy, never a permanent (CR 315.3), face up.
    TurnConspiracyFaceUp ObjectId.ObjectId
  | -- | CR 116.2m / 709.5e: pay the mana cost of the locked half so named to unlock it (CR 709.4a).
    Unlock ObjectId.ObjectId CardName.CardName
  | -- | CR 116.2e: discard this card from your hand, as its own text permits.
    DiscardFromHand ObjectId.ObjectId
  | -- | CR 116.2d: pay to ignore, until end of turn, this permanent's static ability so named.
    Ignore ObjectId.ObjectId AbilityName.AbilityName
  | -- | CR 116.2k / 702.170a: pay this one of the card's plot costs and exile it, plotted.
    Plot ObjectId.ObjectId (Cost.Cost Keyword.Keyword)
  | -- | CR 116.2h / 702.143a: pay {2} and exile this card with foretell from your hand face down.
    --
    -- No half is carried: no printing has foretell on a multi-faced card.
    Foretell ObjectId.ObjectId
  | -- | CR 116.2f / 702.62a: pay this card's suspend cost and exile it, suspended.
    --
    -- No half is carried: no printing has suspend on a multi-faced card.
    Suspend ObjectId.ObjectId
  | -- | CR 116.2g / 702.139a: pay {3} to put this one of Player.companions into your hand.
    PutCompanionIntoHand OutsideCard.OutsideCard
  | -- | CR 116.2c: pay a cost to END an effect, by its source, then the resolution that stored it.
    --
    -- One payment ends every effect that resolution stored; two offers from one
    -- source can coexist (Nafs Asp's ruling, 2004-10-04).
    EndEffect ObjectId.ObjectId ObjectId.ObjectId
  | -- | CR 116.2c: pay this source's Parun.Types.LaterPayment of this identity; no effect ends.
    MakeLaterPayment ObjectId.ObjectId Timestamp.Timestamp
  | -- | CR 116.2c: take the special action of instructions this object grants (Parun.Types.Performance); no printing grants two.
    Perform ObjectId.ObjectId
  | -- | Keyword.Motivate: pay this creature's motivate cost, once for each player.
    Motivate ObjectId.ObjectId
  | -- | Keyword.SuperHaste: put this card from your hand onto the battlefield tapped and attacking.
    SuperHaste ObjectId.ObjectId
  | -- | CR 116.2c / 605.3a: at priority, pay this much life to add one mana of this type.
    PayLifeForMana Natural.Natural ManaType.ManaType
  | -- | CR 116.2i / 901.9: roll the planar die, for {1} per time you have done so this turn.
    RollPlanarDie
  | -- | Take this modifier's reroll of this permanent that is a die (Pippa, Duchess of Dice).
    RerollShownDie ObjectId.ObjectId ObjectId.ObjectId
  | -- | CR 733.2a: propose repeating a pass of a loop just played.
    RepeatPass
  | -- | CR 733.2a: propose that every player passes up to a later place.
    PassAhead
  deriving (Eq, Ord, Show)
