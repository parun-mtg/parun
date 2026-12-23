{-# LANGUAGE Safe #-}

-- | CR 701.70, recruit: "draw a card, then discard a card", plus the token the
-- rule prints, and the whole of the keyword action.
--
-- Parun.Engine.Populate's sibling, and standing on the same ground: rule 701 is a
-- keyword-action rule exactly as rule 702 is a keyword rule, so both the
-- procedure and the token CR 701.70a prints live in the engine rather than in
-- card data. The closed\/open invariant forbids the rules core casing on an
-- EFFECT's identity, and nothing here does -- Parun.Engine.Resolve.Effect's
-- Effect.Recruit arm calls in without saying which effect it is.
--
-- Rule 701.70 has no second clause, so there is no "whenever a player recruits",
-- no GameEvent and no trigger condition to hang one on -- Parun.Engine.Forage
-- records its PlayerAction.Forage only because Corpseberry Cultivator watches it.
-- Scryfall @o:"recruits"@, 2026-09-18, returns no card; a printing worded that
-- way is what would need one.
module Parun.Engine.Recruit where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone

-- | CR 701.70a's token: a 1\/1 white Human Soldier creature. Minted here rather
-- than carried in card data, Parun.Engine.Amass.armyToken's terms -- its
-- characteristics are printed in the comprehensive rules, not on Long Lake
-- Nuisance.
--
-- CR 111.4 supplies the name, rule 701.70a naming none: the subtypes plus the
-- word "Token", so the token is named "Human Soldier Token".
--
-- White is a colorIndicator (CR 202.2e), since CR 105.2 makes a token with no
-- mana cost colorless without one.
soldierToken :: Card.Card
soldierToken =
  Card.MkCard
    { Card.layout = Layout.Normal,
      Card.synthetic = False,
      Card.faces =
        NonEmpty.singleton
          Face.MkFace
            { Face.name = CardName.MkCardName (Text.pack "Human Soldier Token"),
              Face.oracleText = Nothing,
              Face.manaCost = Nothing,
              Face.typeLine =
                TypeLine.MkTypeLine
                  Set.empty
                  (Set.singleton CardType.Creature)
                  [Subtype.Human, Subtype.Soldier],
              Face.power = Just (Power.MkPower (Quantity.Literal 1)),
              Face.toughness = Just (Toughness.MkToughness (Quantity.Literal 1)),
              Face.loyalty = Nothing,
              Face.defense = Nothing,
              Face.startingIntensity = Nothing,
              Face.vanguard = Nothing,
              Face.canBeYourCommander = False,
              Face.claimsStartingPlayer = False,
              Face.additionalHand = Nothing,
              Face.anteOnly = False,
              Face.circlesTwo = False,
              Face.deckLimit = Nothing,
              Face.commanderDeckRules = Set.empty,
              Face.pregameExile = Nothing,
              Face.countsAsNamedFor = Set.empty,
              Face.keywords = Map.empty,
              Face.colorIndicator = Set.singleton Color.White,
              Face.characteristicPT = Nothing,
              Face.characteristicColors = Nothing,
              Face.staticAbilities = [],
              Face.spell = Face.defaultSpell,
              Face.activatedAbilities = [],
              Face.replacementEffects = [],
              Face.triggeredAbilities = [],
              Face.delayedAbilities = Map.empty,
              Face.lentKeywords = [],
              Face.rooms = Seq.empty,
              Face.dungeonEntryQuality = Nothing,
              Face.castingPermissions = [],
              Face.castingRestrictions = [],
              Face.enchant = [],
              Face.counterability = Counterability.Counterable,
              Face.copyability = Copyability.Copyable,
              Face.additionalCosts = [],
              Face.additionalCostChoices = [],
              Face.optionalCosts = [],
              Face.modeCosts = Map.empty,
              Face.modeChooser = PlayerRelation.You,
              Face.maximumX = [],
              Face.minimumX = 0,
              Face.definedX = Nothing,
              Face.chosenPlayer = Nothing,
              Face.alternativeCosts = [],
              Face.costReductions = [],
              Face.playerAbilities = [],
              Face.blockRequirements = [],
              Face.blockPermissions = [],
              Face.attackRequirements = [],
              Face.combatRestrictions = [],
              Face.objectRestrictions = [],
              Face.untapRestrictions = [],
              Face.attachRestrictions = [],
              Face.counterRestrictions = [],
              Face.keywordCostRestrictions = [],
              Face.targetRestrictions = [],
              Face.rulePermissions = [],
              Face.activationProhibitions = [],
              Face.entryRestrictions = [],
              Face.attackCosts = [],
              Face.blockCosts = [],
              Face.counterLimits = [],
              Face.mulliganActions = [],
              Face.openingHandActions = [],
              Face.gameStartActions = [],
              Face.specialActions = []
            }
    }

-- | CR 701.70a: this player recruits. The whole keyword action, in the order
-- rule 701.70a fixes -- the draw first, so the card just drawn is among the
-- cards the discard may choose.
--
-- Parun.Engine.Resolve.Common.conniveOne's body one clause at a time, CR 701.50d
-- being the same two sentences with N of one and a counter where this has a
-- token:
--
-- 1. The draw goes through CR 121.2a's replacement funnel, so a replacement on
--    the draw gets its opportunity.
-- 2. CR 701.9b: the discarding player chooses which card, and only where they
--    hold more than one -- a one-card hand leaves nothing to ask, and CR 609.3
--    discards nothing out of an empty one.
-- 3. "Nonland" is asked of the card the discard funnel MINTED, through its CR 613
--    projection: the hand incarnation is gone by then, and a double-faced card in
--    a graveyard has only its front face's characteristics (CR 712.6a). One
--    discarded unrevealed into a hidden zone has no type to answer with (CR
--    701.9c; docs/decisions/whether-a-hidden-discard-is-a-nonland-card.md).
--
-- CR 609.3 rather than CR 608.2d: an empty library or an empty hand makes a
-- step do as much as possible rather than stopping the action, so
-- Parun.Engine.Resolve.Common.effectIsImpossible never refuses this arm.
--
-- `settle` is Event.drawSeries' (CR 614.11a).
recruit :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
recruit settle pid = do
  -- CR 121.2a: the one-card draw is one replaceable instruction.
  Event.drawInstruction settle DrawKind.Other Set.empty pid 1
  drawn <- State.get
  let held = Game.cardsIn Zone.Hand pid drawn
  chosen <- case held of
    -- CR 609.3: an empty hand discards nothing, doing as much as possible. A
    -- one-card hand discards that card. Neither leaves a choice, so neither
    -- prompts.
    [] -> pure []
    [sole] -> pure [sole]
    first : second : more -> do
      -- CR 701.9b: the discarding player chooses which card. Filtered,
      -- completed and deduplicated, Parun.Engine.Resolve.Effect.conniveOne's
      -- posture; this branch is reached only when the hand holds more than one,
      -- so every omitted card is one the player could have discarded.
      let offered = first : second : more
      answer <- Game.choose (Prompt.ChooseDiscard (Decide.deciderFor pid drawn) pid offered 1 Seq.empty)
      let valid = ListUtils.nubOrd (filter (\c -> Foldable.elem c offered) answer)
          filler = filter (\c -> Foldable.notElem c valid) offered
      pure (take 1 (valid <> filler))
  cause <- State.gets Event.resolvingDiscardCause
  moved <- fmap (Foldable.concatMap Foldable.toList) (traverse (Event.discardReturning settle cause Nothing pid) chosen)
  after <- State.get
  let nonland c = Count.findableAfterMove after c && not (Set.member CardType.Land (Filter.cardTypes (Projection.viewOfObject c after)))
  -- CR 701.70a's second sentence: one token, and only where a nonland card was
  -- discarded this way. A hand that held only lands, or no cards at all, creates
  -- nothing.
  Monad.when (Foldable.any nonland moved) $ do
    -- CR 603.8: the card is discarded before the token is created.
    State.modify' Trigger.fileBoards
    Monad.void (Event.createTokens settle pid (NonEmpty.singleton (soldierToken, Nothing, 1)) Nothing TapState.Untapped Map.empty Nothing Set.empty)
