{-# LANGUAGE Safe #-}

-- Card-agnostic classifications only (CR 110.1 / 305.6, the closed half), and
-- where a Card is resolved to the Face whose characteristics are live, a
-- question about the card's layout (CR 709.4 / 712.6a / 716.4) and never about
-- which card it is.
module Parun.Engine.Card where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Star as Star
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GraveyardPartner as GraveyardPartner
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine

-- CR 708.2: a face-down object's characteristics are the ones listed by
-- whatever allowed it to be face down, `listed`.
--
-- A SUBSTITUTION and not a continuous effect: the listed characteristics are
-- the object's COPIABLE VALUES (CR 708.2), so this replaces the printed face at
-- Parun.Engine.Game.faceOf (layer 1b, CR 613.2b) and layers 2-7 run on top of
-- it.
--
-- Every field below is written out rather than inherited, so a field added to
-- Parun.Types.Face has to be decided here rather than defaulting to the card's.
--
-- Each listed ability joins the Face list that holds its kind (CR 113.3d,
-- 614.1a). A listed KEYWORD is an ordinary Face.keywords entry at one instance.
--
-- `spell` is not empty: a face-down creature spell still has to RESOLVE (CR
-- 608.3), and Face.defaultSpell is one mode with no effects and no targets.
--
-- The empty name is CR 708.2a's "no name". It matches no printed card, so a
-- prohibition that names one (Parun.Engine.PlayerEffect.prohibitsCasting) misses
-- a face-down spell, as CR 708.4 asks.
faceDownFace :: FaceDownCharacteristics.FaceDownCharacteristics (GrantedAbility.GrantedAbility Card.Card) -> Face.Face Card.Card
faceDownFace listed =
  let listedAbilities = FaceDownCharacteristics.abilities listed
      listedRules =
        mconcat
          ( do
              GrantedAbility.Rules a <- listedAbilities
              pure a
          )
   in Face.MkFace
        { Face.name = CardName.MkCardName Text.empty,
          -- CR 708.2a: no text, listed abilities or not, so none is made of them
          -- (RulesText.ofFace).
          Face.oracleText = Just Text.empty,
          Face.manaCost = Nothing,
          Face.typeLine = FaceDownCharacteristics.typeLine listed,
          Face.power = FaceDownCharacteristics.power listed,
          Face.toughness = FaceDownCharacteristics.toughness listed,
          Face.loyalty = Nothing,
          Face.defense = Nothing,
          Face.startingIntensity = Nothing,
          Face.vanguard = Nothing,
          Face.canBeYourCommander = False,
          Face.commanderLife = Nothing,
          Face.claimsStartingPlayer = False,
          Face.hidesCommanders = False,
          Face.additionalHand = Nothing,
          Face.startingHandSize = Nothing,
          Face.anteOnly = False,
          Face.circles = 0,
          Face.deckOptions = Nothing,
          Face.deckLimit = Nothing,
          Face.banned = False,
          Face.deckRules = Set.empty,
          Face.pregameExile = Nothing,
          Face.draftAbilities = [],
          Face.countsAsNamedFor = Set.empty,
          Face.countsAsCreatures = Nothing,
          Face.keywords = Map.fromSet (const 1) (FaceDownCharacteristics.keywords listed),
          Face.colorIndicator = Set.empty,
          Face.characteristicPT = Nothing,
          Face.characteristicColors = Nothing,
          Face.staticAbilities = do
            GrantedAbility.Static a <- listedAbilities
            pure a,
          Face.spell = Face.defaultSpell,
          Face.activatedAbilities = do
            GrantedAbility.Activated a <- listedAbilities
            pure a,
          Face.replacementEffects = do
            GrantedAbility.Replacement a <- listedAbilities
            pure a,
          Face.triggeredAbilities = do
            GrantedAbility.Triggered a <- listedAbilities
            pure a,
          Face.delayedAbilities = Map.empty,
          Face.lentKeywords = [],
          Face.rooms = Seq.empty,
          Face.dungeonEntryQuality = Nothing,
          Face.castingPermissions = [],
          Face.castingRestrictions = [],
          Face.enchant = [],
          Face.counterability = Counterability.Counterable,
          Face.copyability = Copyability.Copyable,
          Face.castingCosts =
            CastingCosts.none
              { CastingCosts.alternativeCosts = do
                  GrantedAbility.SelfAlternativeCost a <- listedAbilities
                  pure a,
                CastingCosts.costReductions = do
                  GrantedAbility.SelfCostReduction a <- listedAbilities
                  pure a
              },
          Face.modeCosts = Map.empty,
          Face.modeChooser = PlayerRelation.You,
          Face.maximumX = [],
          Face.minimumX = 0,
          Face.definedX = Nothing,
          Face.chosenPlayer = Nothing,
          Face.playerAbilities = do
            GrantedAbility.Player a <- listedAbilities
            pure a,
          Face.blockRequirements = RuleAbilities.blockRequirements listedRules,
          Face.blockPermissions = RuleAbilities.blockPermissions listedRules,
          Face.attackRequirements = RuleAbilities.attackRequirements listedRules,
          Face.combatRestrictions = RuleAbilities.combatRestrictions listedRules,
          Face.objectRestrictions = RuleAbilities.objectRestrictions listedRules,
          Face.untapRestrictions = RuleAbilities.untapRestrictions listedRules,
          Face.attachRestrictions = RuleAbilities.attachRestrictions listedRules,
          Face.counterRestrictions = RuleAbilities.counterRestrictions listedRules,
          Face.keywordCostRestrictions = RuleAbilities.keywordCostRestrictions listedRules,
          Face.targetRestrictions = RuleAbilities.targetRestrictions listedRules,
          Face.rulePermissions = RuleAbilities.rulePermissions listedRules,
          Face.activationProhibitions = RuleAbilities.activationProhibitions listedRules,
          Face.entryRestrictions = RuleAbilities.entryRestrictions listedRules,
          Face.attackCosts = RuleAbilities.attackCosts listedRules,
          Face.blockCosts = RuleAbilities.blockCosts listedRules,
          Face.counterLimits = RuleAbilities.counterLimits listedRules,
          Face.mulliganActions = [],
          Face.openingHandActions = [],
          Face.gameStartActions = [],
          Face.specialActions = []
        }

-- The face a card shows where nothing has singled out one half for itself (CR
-- 709.4, 712.6a, 716.4).
--
-- Not the answer for a Room PERMANENT, whose locked halves are subtracted (CR
-- 709.5, `roomFace` below); Parun.Engine.Game.resolveFaceFor chooses between
-- the two.
--
-- The layout case analysis is combinedFaces, so that this view and its names
-- (CR 709.4a, combinedNames) cannot disagree about which halves contribute.
combined :: Card.Card -> Face.Face Card.Card
combined = foldSplit . combinedFaces

-- CR 709.4a: the names CR 709.4's combined view has, one per contributing half,
-- and never the "//"-joined string Face.name carries, which is a rendering of
-- the two and not a name the object has.
combinedNames :: Card.Card -> Set.Set CardName.CardName
combinedNames = Set.fromList . fmap Face.name . NonEmpty.toList . combinedFaces

-- | What the data files know a card by: its faces' names joined with " // ",
-- as MTGJSON names it (a meld card's own face alone), and its variant in
-- brackets after them ("Joven and Chandler (Unknown Event)"). Not a name the
-- card has (CR 709.4a).
cardKey :: Card.Card -> Text.Text
cardKey card =
  Text.intercalate (Text.pack " // ") (fmap (CardName.unwrap . Face.name) (NonEmpty.toList (Card.faces card)))
    <> foldMap (\variant -> Text.pack " (" <> variant <> Text.singleton ')') (Card.variant card)

-- | Whether a bare name means this card: it is no variant (Card.variant), or the
-- first of the variants an un-set letters ("Ineffable Blessing (a)").
-- (docs/decisions/which-of-several-cards-of-one-name-a-name-means.md)
ownsName :: Card.Card -> Bool
ownsName = Foldable.all (== Text.singleton 'a') . Card.variant

-- | A name a registry answers this very card by (Parun.Registry.index): its
-- first face's, or a variant's key, since another card has its name.
lookupName :: Card.Card -> CardName.CardName
lookupName card
  | Maybe.isJust (Card.variant card) = CardName.MkCardName (cardKey card)
  | otherwise = Face.name (NonEmpty.head (Card.faces card))

-- | 'cardKey' of the card a printing is of, whatever name was chosen for it as
-- its deck was built.
printingKey :: Printing.Printing -> Text.Text
printingKey printing = maybe (cardKey (Printing.card printing)) CardName.unwrap (Printing.filedAs printing)

-- | The name a deck holds a printing under, its copies counted by it (CR
-- 100.2a): its card's own, whatever name was chosen for it as the deck was built
-- (docs/decisions/which-name-a-deck-holds-a-renamed-card-under.md).
deckName :: Printing.Printing -> CardName.CardName
deckName printing = Maybe.fromMaybe (Face.name (combined (Printing.card printing))) (Printing.filedAs printing)

-- CR 612.7 / 108.1: each name a card of the Oracle card reference has, paired
-- with the characteristics a "nonlegendary creature card" test judges it by. A
-- card is judged as it is off the stack (CR 709.4, 712.6a), so a split card's
-- two names share its combined view and a type line from either half (CR
-- 709.4a/c). Spy Kit's ruling adds each back face of a double-faced card,
-- judged alone.
referenceViews :: Card.Card -> [(CardName.CardName, Face.Face Card.Card)]
referenceViews card =
  let whole = combined card
      shown = fmap (\name -> (name, whole)) (Set.toList (combinedNames card))
      backs = fmap (\face -> (Face.name face, face)) (NonEmpty.tail (Card.faces card))
   in shown <> case Card.layout card of
        Layout.Transforming -> backs
        Layout.ModalDoubleFaced -> backs
        Layout.Normal -> []
        Layout.Split -> []
        Layout.Room _ -> []
        -- CR 710.2 / 716.4 / 721.4 / 723.4: the inset or flipped half is no
        -- characteristic of the card where the reference holds it.
        Layout.Flip -> []
        Layout.Adventure -> []
        Layout.Omen -> []
        Layout.Preparation -> []
        -- The combined back face is the melded card's own printing, not a face of
        -- either meld card (CR 713.1a).
        Layout.Meld {} -> []

-- Which halves `combined` folds.
combinedFaces :: Card.Card -> NonEmpty.NonEmpty (Face.Face Card.Card)
combinedFaces card = case Card.layout card of
  Layout.Normal -> pure (NonEmpty.head (Card.faces card))
  -- CR 709.4. Written over the whole NonEmpty because docs/design.md §2.11 is a
  -- standing rule against baking arity into the card model: Who // What // When
  -- // Where // Why has five halves.
  Layout.Split -> Card.faces card
  -- CR 709.4 again: off the battlefield a Room has no unlocked designations (CR
  -- 709.5c), so nothing is taken back out. See roomFace below.
  Layout.Room _ -> Card.faces card
  -- CR 710.2: the normal half. The ALTERNATIVE half is reached only through
  -- Object.flipped, a status (CR 110.5) rather than a chosen face, which
  -- Parun.Engine.Game.resolveFaceFor reads (`flippedFace` below).
  Layout.Flip -> pure (NonEmpty.head (Card.faces card))
  -- CR 716.4. The alternative characteristics of CR 716.2 are reached only
  -- through Object.face, which CR 716.3b writes for the stack incarnation and CR
  -- 716.3a's offer writes speculatively (Cast.asProposed).
  Layout.Adventure -> pure (NonEmpty.head (Card.faces card))
  -- CR 721.4.
  Layout.Omen -> pure (NonEmpty.head (Card.faces card))
  -- CR 723.4. The alternative characteristics are reached only by the copy CR
  -- 723.3c mints, an object with a printing of its own
  -- (Parun.Engine.Prepare.mint).
  Layout.Preparation -> pure (NonEmpty.head (Card.faces card))
  -- CR 712.6a / 712.6c. The BACK face is reached only through Object.face, which
  -- CR 701.27a writes.
  Layout.Transforming -> pure (NonEmpty.head (Card.faces card))
  -- CR 712.6a. The BACK face is reached only through Object.face, which CR
  -- 712.8b's choice writes as the spell is put onto the stack and CR 712.10
  -- carries onto the permanent (enteringFace below).
  Layout.ModalDoubleFaced -> pure (NonEmpty.head (Card.faces card))
  -- CR 713.1b / 713.5a: the front face alone, away from a melded permanent.
  Layout.Meld {} -> pure (NonEmpty.head (Card.faces card))

-- CR 710.2: a FLIPPED permanent's characteristics. Nothing for a Flip card
-- printing no alternative half, which Parun.EffectLintSpec's "CR 710.1 a flip
-- card prints exactly two faces" makes unreachable.
--
-- NOT a face swap: this is the ALTERNATIVE half carrying the NORMAL half's mana
-- cost and colour indicator (CR 710.1c).
--
-- A substitution at Parun.Engine.Game.resolveFaceFor and not a CR 613 layer (CR
-- 110.5a), so every layer still runs on top of it (CR 710.1c).
--
-- A copy freezes the UNFLIPPED reading and the flipped one beside it, because
-- CR 707.2 does not copy status (Parun.Engine.Event.Copy.copiedSnapshot).
flippedFace :: Card.Card -> Maybe (Face.Face Card.Card)
flippedFace card =
  let normal = NonEmpty.head (Card.faces card)
   in case Card.layout card of
        Layout.Normal -> Nothing
        Layout.Split -> Nothing
        Layout.Room _ -> Nothing
        Layout.Flip -> case NonEmpty.tail (Card.faces card) of
          [] -> Nothing
          alternative : _ ->
            Just
              alternative
                { -- CR 710.1c, first half: the mana cost is the normal half's, and CR
                  -- 202.3 derives the mana value from it.
                  Face.manaCost = Face.manaCost normal,
                  -- CR 710.1c: the colour, which CR 202.2 derives from the cost
                  -- above, this indicator (CR 204.2) and a colour-defining ability
                  -- (CR 604.3). No printed flip card has either of the last two.
                  Face.colorIndicator = Face.colorIndicator normal,
                  Face.characteristicColors = Face.characteristicColors normal
                }
        Layout.Adventure -> Nothing
        Layout.Omen -> Nothing
        -- CR 723.2: a preparation card's alternative characteristics are a
        -- SPELL's, never a permanent's, so no status reaches them.
        Layout.Preparation -> Nothing
        Layout.Transforming -> Nothing
        Layout.ModalDoubleFaced -> Nothing
        Layout.Meld {} -> Nothing

-- CR 723.2a's PREPARE SPELL: the inset frame of a preparation card. Nothing for
-- a preparation card printed with no second face, which Parun.EffectLintSpec's
-- "CR 723.1 a preparation card prints exactly two faces" rules out.
--
-- Unmodified, where flippedFace above keeps two of the normal half's
-- characteristics (CR 723.3c).
--
-- A read of the CARD and not of an object: Game.prepareSpellOf answers for the
-- object as CR 723.2b asks.
prepareFace :: Card.Card -> Maybe (Face.Face Card.Card)
prepareFace card = case Card.layout card of
  Layout.Normal -> Nothing
  Layout.Split -> Nothing
  Layout.Room _ -> Nothing
  Layout.Flip -> Nothing
  Layout.Adventure -> Nothing
  Layout.Omen -> Nothing
  Layout.Preparation -> case NonEmpty.tail (Card.faces card) of
    [] -> Nothing
    alternative : _ -> Just alternative
  Layout.Transforming -> Nothing
  Layout.ModalDoubleFaced -> Nothing
  Layout.Meld {} -> Nothing

-- CR 716.2 / 721.2: the Adventure or Omen half. CR 716.2b and CR 721.2b make it
-- a copiable value, which Game.alternativeSpellOf reads.
alternativeSpellFace :: Card.Card -> Maybe (Face.Face Card.Card)
alternativeSpellFace card = case Card.layout card of
  Layout.Normal -> Nothing
  Layout.Split -> Nothing
  Layout.Room _ -> Nothing
  Layout.Flip -> Nothing
  Layout.Adventure -> Maybe.listToMaybe (NonEmpty.tail (Card.faces card))
  Layout.Omen -> Maybe.listToMaybe (NonEmpty.tail (Card.faces card))
  Layout.Preparation -> Nothing
  Layout.Transforming -> Nothing
  Layout.ModalDoubleFaced -> Nothing
  Layout.Meld {} -> Nothing

-- CR 709.4, one pair at a time. Left-associated over the NonEmpty, so printed
-- order decides the joined name and the concatenated mana cost. roomFace below
-- folds the same way over halves it has already emptied (CR 709.5).
foldSplit :: NonEmpty.NonEmpty (Face.Face Card.Card) -> Face.Face Card.Card
foldSplit faces = Foldable.foldl' merge2 (NonEmpty.head faces) (NonEmpty.tail faces)

merge2 :: Face.Face Card.Card -> Face.Face Card.Card -> Face.Face Card.Card
merge2 l r =
  let powerBox = definedBox l r (fmap Power.unwrap . Face.power) CharacteristicPT.power
      toughnessBox = definedBox l r (fmap Toughness.unwrap . Face.toughness) CharacteristicPT.toughness
   in l
        { -- CR 709.4a gives the card BOTH names and no joined one, and a single
          -- CardName cannot carry that: this field is a RENDERING of the two.
          -- What the object has for rules purposes is combinedNames above, which
          -- every name question goes through (Parun.Engine.Projection.hasName).
          Face.name = CardName.join (Face.name l :| [Face.name r]),
          -- CR 709.4c, read for its mana symbols.
          Face.oracleText = case (Face.oracleText l, Face.oracleText r) of
            (Just left, Just right) -> Just (left <> Text.pack "\n" <> right)
            (left, right) -> firstJust left right,
          -- CR 709.4b, colours and mana value deriving from it.
          Face.manaCost = concatCosts (Face.manaCost l) (Face.manaCost r),
          -- CR 709.4c.
          Face.typeLine = unionTypeLines (Face.typeLine l) (Face.typeLine r),
          -- CR 709.4c: a keyword is the NAME of an ability the object has (CR
          -- 702.1). The counts ADD rather than max: two halves each printing
          -- cascade give two of rule 702.85a's abilities (CR 702.85c).
          Face.keywords = Map.unionWith (+) (Face.keywords l) (Face.keywords r),
          -- CR 709.4: the colour indicator is a characteristic (CR 109.3).
          Face.colorIndicator = Set.union (Face.colorIndicator l) (Face.colorIndicator r),
          -- CR 709.4c: colour-defining abilities.
          Face.characteristicColors = Face.characteristicColors l <> Face.characteristicColors r,
          -- CR 709.4c.
          Face.staticAbilities = Face.staticAbilities l <> Face.staticAbilities r,
          Face.activatedAbilities = Face.activatedAbilities l <> Face.activatedAbilities r,
          Face.replacementEffects = Face.replacementEffects l <> Face.replacementEffects r,
          Face.triggeredAbilities = Face.triggeredAbilities l <> Face.triggeredAbilities r,
          -- Left-biased: two halves that arm a delayed ability under the same
          -- AbilityName do not both survive here, and the right half's is the one
          -- lost (#652). Reachable since fuse landed -- a fused split spell resolves
          -- off this view (CR 702.102b), where before it was combined-view-only and
          -- CR 709.3b kept every resolution on one half.
          Face.delayedAbilities = Map.union (Face.delayedAbilities l) (Face.delayedAbilities r),
          Face.lentKeywords = Face.lentKeywords l <> Face.lentKeywords r,
          -- Never merged: CR 309.2c keeps a dungeon card out of every zone but the
          -- command zone, so no card has both halves and rooms. Concatenating two
          -- would be wrong, a RoomIndex counting within one face.
          Face.rooms = Face.rooms l <> Face.rooms r,
          -- As above: at most one side carries this.
          Face.dungeonEntryQuality = Foldable.asum [Face.dungeonEntryQuality l, Face.dungeonEntryQuality r],
          Face.castingPermissions = Face.castingPermissions l <> Face.castingPermissions r,
          Face.castingRestrictions = Face.castingRestrictions l <> Face.castingRestrictions r,
          -- CR 709.4c / 702.102b: Parun.Engine.Cost.selfReductions reads the
          -- reductions off the face a proposal stamped, `fusedFace` below for a
          -- fused cast.
          Face.castingCosts = Face.castingCosts l <> Face.castingCosts r,
          -- Left-biased, with Face.spell: CR 700.2h's costs index THAT half's
          -- modes, so the right half's keys would name modes this view does not
          -- have. fusedFace refuses a half with mode costs.
          Face.modeCosts = Face.modeCosts l,
          -- Left-biased for the same reason (CR 700.2e).
          Face.modeChooser = Face.modeChooser l,
          Face.playerAbilities = Face.playerAbilities l <> Face.playerAbilities r,
          Face.blockRequirements = Face.blockRequirements l <> Face.blockRequirements r,
          Face.blockPermissions = Face.blockPermissions l <> Face.blockPermissions r,
          Face.attackRequirements = Face.attackRequirements l <> Face.attackRequirements r,
          Face.combatRestrictions = Face.combatRestrictions l <> Face.combatRestrictions r,
          Face.objectRestrictions = Face.objectRestrictions l <> Face.objectRestrictions r,
          Face.untapRestrictions = Face.untapRestrictions l <> Face.untapRestrictions r,
          Face.attachRestrictions = Face.attachRestrictions l <> Face.attachRestrictions r,
          Face.counterRestrictions = Face.counterRestrictions l <> Face.counterRestrictions r,
          Face.counterLimits = Face.counterLimits l <> Face.counterLimits r,
          Face.keywordCostRestrictions = Face.keywordCostRestrictions l <> Face.keywordCostRestrictions r,
          Face.targetRestrictions = Face.targetRestrictions l <> Face.targetRestrictions r,
          Face.rulePermissions = Face.rulePermissions l <> Face.rulePermissions r,
          Face.activationProhibitions = Face.activationProhibitions l <> Face.activationProhibitions r,
          Face.entryRestrictions = Face.entryRestrictions l <> Face.entryRestrictions r,
          Face.attackCosts = Face.attackCosts l <> Face.attackCosts r,
          Face.blockCosts = Face.blockCosts l <> Face.blockCosts r,
          Face.mulliganActions = Face.mulliganActions l <> Face.mulliganActions r,
          Face.openingHandActions = Face.openingHandActions l <> Face.openingHandActions r,
          Face.gameStartActions = Face.gameStartActions l <> Face.gameStartActions r,
          -- CR 709.4c. Listed although no printed split card grants a CR 116.2
          -- special action: a record UPDATE would keep the left half's silently.
          Face.specialActions = Face.specialActions l <> Face.specialActions r,
          -- CR 709.4c / 702.5a. Concatenated rather than left-biased: foldEnchant
          -- conjoins the instances (CR 702.5c).
          Face.enchant = Face.enchant l <> Face.enchant r,
          -- The half that prints the box. Where exactly one does, the combined
          -- view has it (CR 709.4; Parun.CardSpec's SplitBox group).
          --
          -- Where BOTH halves print one, no rule answers and the left bias is
          -- arbitrary:
          -- docs/synthetic-readings/which-half-of-a-split-card-answers-for-a-box-both-halves-have.md
          -- (Parun.CardSpec's "CR 709.4 the left half answers for a box both
          -- halves print or define").
          --
          -- The power and toughness boxes are picked by definedBox rather than
          -- firstJust: the half whose characteristic-defining ability covers a
          -- box takes that box (CR 709.4c).
          Face.power = fmap Power.MkPower (fst powerBox),
          Face.toughness = fmap Toughness.MkToughness (fst toughnessBox),
          Face.loyalty = firstJust (Face.loyalty l) (Face.loyalty r),
          Face.defense = firstJust (Face.defense l) (Face.defense r),
          Face.startingIntensity = firstJust (Face.startingIntensity l) (Face.startingIntensity r),
          -- Vacuous: CR 313.2 keeps a vanguard card in the command zone, and none
          -- is printed with two faces.
          Face.vanguard = firstJust (Face.vanguard l) (Face.vanguard r),
          -- CR 709.4c / 604.3: the combined view has BOTH halves' abilities, one
          -- per box (Parun.CardSpec's SplitBox group, on Synthetic Twinned
          -- Colossus // Synthetic Twinned Titan).
          --
          -- Two halves defining the SAME box is left-biased. No rule says
          -- otherwise: they tie in timestamp (CR 613.4a, CR 613.7a), neither
          -- depends on the other (CR 613.8a), and CR 613.7m's choice orders
          -- objects, not one object's abilities.
          -- docs/synthetic-readings/which-half-of-a-split-card-answers-for-a-box-both-halves-have.md.
          Face.characteristicPT = case (snd powerBox, snd toughnessBox) of
            (Nothing, Nothing) -> Nothing
            -- CR 208.2's star stands in where one box has no ability behind it: the
            -- seed substitutes it into that box and leaves the box as it found it,
            -- number or star (Parun.Engine.Projection.View.seedCharacteristicPT).
            (p, t) -> Just CharacteristicPT.MkCharacteristicPT {CharacteristicPT.power = Maybe.fromMaybe Quantity.Star p, CharacteristicPT.toughness = Maybe.fromMaybe Quantity.Star t},
          -- CR 709.4c / 702.102b. Concatenated rather than left-biased: CR 101.2
          -- makes each "can't" bind, so Parun.Engine.Cost.maximumX takes the least
          -- of them.
          Face.maximumX = Face.maximumX l <> Face.maximumX r,
          -- Each floor binds too, so the greater.
          Face.minimumX = max (Face.minimumX l) (Face.minimumX r),
          Face.definedX = Face.definedX l Applicative.<|> Face.definedX r,
          Face.chosenPlayer = Face.chosenPlayer l Applicative.<|> Face.chosenPlayer r,
          -- CR 709.4c / 113.6g: the combined view has "this spell can't be
          -- countered" if EITHER half prints it, and CR 702.102b hands that to a
          -- fused split spell (Parun.CardSpec's "CR 709.4 a split card's
          -- characteristics are its two halves combined").
          --
          -- Not `firstJust`: Counterable is the default a face printing nothing
          -- carries, so the first half's silence would read as an answer and
          -- drop the right half's clause.
          --
          -- Conditions join as an Any; an unconditional half (Nothing) absorbs
          -- the other.
          Face.counterability = case (Face.counterability l, Face.counterability r) of
            (Counterability.CantBeCountered a, Counterability.CantBeCountered b) -> Counterability.CantBeCountered (Condition.Any <$> sequenceA [a, b])
            (Counterability.CantBeCountered a, Counterability.Counterable) -> Counterability.CantBeCountered a
            (Counterability.Counterable, other) -> other,
          -- CR 113.6g's other half, folded the same way.
          Face.copyability = max (Face.copyability l) (Face.copyability r)
          -- Face.spell is deliberately NOT merged: it stays the left half's,
          -- and nothing casts it. One half is on the stack for every ordinary
          -- cast (CR 709.3b), and `fusedFace` below builds fuse's payload.
        }

-- CR 709.4c / 604.3: one printed power or toughness box of a split card's
-- combined view, paired with the characteristic-defining ability that defines
-- it. `box` reads that box off a half and `slot` the same box's ability out of
-- a half's pair.
--
-- A half DEFINES a box when it declares a CDA and prints CR 208.2's star there
-- (Projection.View.seedCharacteristicPT substitutes into a star and nowhere
-- else). Such a half takes the box, overriding the other half's printed number.
-- Where neither half does, the box travels with its own half's ability, left
-- first; substituting into a box that holds no star is the identity, so a half
-- declaring a CDA for a box it does not print may lose it unobservably.
definedBox ::
  Face.Face Card.Card ->
  Face.Face Card.Card ->
  (Face.Face Card.Card -> Maybe Quantity.Quantity) ->
  (CharacteristicPT.CharacteristicPT -> Quantity.Quantity) ->
  (Maybe Quantity.Quantity, Maybe Quantity.Quantity)
definedBox l r box slot =
  let leftBox = box l
      rightBox = box r
      leftAbility = fmap slot (Face.characteristicPT l)
      rightAbility = fmap slot (Face.characteristicPT r)
      defines b ability = Maybe.isJust ability && Foldable.any Star.containsStar b
   in if defines leftBox leftAbility
        then (leftBox, leftAbility)
        else
          if defines rightBox rightAbility
            then (rightBox, rightAbility)
            else
              if Maybe.isJust leftBox
                then (leftBox, leftAbility)
                else (rightBox, rightAbility)

-- CR 709.4b. Nothing is no mana cost at all, not a zero one (CR 202.1b), so two
-- Nothings stay Nothing; either half present makes the combined cost Just.
concatCosts :: Maybe ManaCost.ManaCost -> Maybe ManaCost.ManaCost -> Maybe ManaCost.ManaCost
concatCosts l r = case (l, r) of
  (Nothing, Nothing) -> Nothing
  _ -> Just (ManaCost.MkManaCost (costSymbols l <> costSymbols r))

costSymbols :: Maybe ManaCost.ManaCost -> [ManaSymbol.ManaSymbol]
costSymbols = foldMap ManaCost.unwrap

-- CR 709.4c names the card types; the supertypes and subtypes are characteristics
-- (CR 109.3) CR 709.4 itself combines.
unionTypeLines :: TypeLine.TypeLine -> TypeLine.TypeLine -> TypeLine.TypeLine
unionTypeLines l r =
  TypeLine.MkTypeLine
    { TypeLine.supertypes = Set.union (TypeLine.supertypes l) (TypeLine.supertypes r),
      TypeLine.types = Set.union (TypeLine.types l) (TypeLine.types r),
      TypeLine.subtypes = ListUtils.nubOrd (TypeLine.subtypes l <> TypeLine.subtypes r)
    }

firstJust :: Maybe a -> Maybe a -> Maybe a
firstJust l r = Foldable.asum [l, r]

-- CR 709.3a: the faces a player may propose to cast. A LIST of options and
-- never a choice: which half is cast is the player's, so each is its own legal
-- action. Never `combined`: a cast is not priced or evaluated against the pair.
castableFaces :: Card.Card -> [Face.Face Card.Card]
castableFaces card = case Card.layout card of
  Layout.Normal -> [NonEmpty.head (Card.faces card)]
  Layout.Split -> NonEmpty.toList (Card.faces card)
  -- CR 709.3. CR 709.5b's exception to CR 709.3b is about what the spell still
  -- HAS, not about what may be cast.
  Layout.Room _ -> NonEmpty.toList (Card.faces card)
  -- CR 710.1b: the alternative characteristics apply only to a flipped permanent.
  Layout.Flip -> [NonEmpty.head (Card.faces card)]
  -- CR 716.3. WHICH of them a given zone allows is Parun.Engine.Cast's to read:
  -- CR 716.3d's exile permission excludes the Adventure half.
  Layout.Adventure -> NonEmpty.toList (Card.faces card)
  -- CR 721.3. Unlike CR 716.3d's Adventure, nothing narrows the list by zone.
  Layout.Omen -> NonEmpty.toList (Card.faces card)
  -- CR 723.3. The inset half is reached only as the copy CR 723.3c mints, which
  -- has its own one-faced printing and so takes the Normal arm above.
  Layout.Preparation -> [NonEmpty.head (Card.faces card)]
  -- CR 712.8: the front face always, and the BACK face as a second option
  -- exactly when the front prints an ability allowing the card to be cast
  -- transformed or converted (CR 712.8d): CR 702.162a's or CR 702.146a's.
  --
  -- Parun.Engine.Cast.castableSpells gates each on its own (CR 712.8c), and
  -- Parun.Engine.Cost.candidateCostsFor prices the second at its rule's cost. A
  -- caster who cannot pay that cost cannot have it (`convertedFace` below; CR
  -- 118.9a, Parun.Engine.Resolve.Effect.offerCast).
  --
  -- Read off the front face's PRINTED keywords, this being a function of the
  -- card alone; a reader holding the board takes
  -- Parun.Engine.Cast.castableFacesFor (convertedFaceGiven), so a granted ability
  -- counts.
  --
  -- An effect allowing the card to be cast "transformed" does not come through
  -- this list: it names the face itself, with `backFace` below (CR 310.12b).
  Layout.Transforming -> NonEmpty.head (Card.faces card) : Maybe.maybeToList (convertedFace card)
  -- CR 712.8b / 712.8c. A LAND face is among them, and needs no arm of its own to
  -- stay uncastable: it has no mana cost (CR 202.1b), which CR 118.6 makes
  -- unpayable, so Parun.Engine.Cost.canPay drops it. PLAYING such a face (CR
  -- 712.9) is landFaces below.
  Layout.ModalDoubleFaced -> NonEmpty.toList (Card.faces card)
  -- CR 713.5a: only its front face.
  Layout.Meld {} -> [NonEmpty.head (Card.faces card)]

-- CR 702.102: the ONE face a fused split spell has, and Nothing for every card
-- that cannot be fused. Not in `castableFaces` above, because rule 702.102a
-- states a zone, the hand, that this function cannot see, so a caller that has
-- the zone offers it: Parun.Engine.Cast.castableSpells for the ordinary action,
-- and Parun.Engine.Resolve.Effect.offerCast for a permission an effect grants
-- (data/scenarios/investigate/cr-702-102a-an-offered-cast-from-a-hand-offers-the-fused-spell-beside-both-halves.json).
--
-- Built on `combined` (CR 702.102b, 702.102c, 709.4d), except the payload:
-- merge2 leaves Face.spell as the left half's, so fuseSpells below follows the
-- left half's instructions and then the right's (CR 702.102d).
--
-- The view of ANY split card, asking nothing of its keywords: the two callers
-- that offer the cast ask the CR 613 projection for fuse, so one an effect GRANTS
-- to a card in a hand is seen there (Parun.CastRestrictionSpec's "CR 702.102a a
-- fuse granted to a card in a hand offers the fused cast"). Once cast, the spell
-- is fused whatever it has on the stack, which is why
-- Parun.Engine.Game.resolveFace reads this view by NAME alone.
--
-- SPLIT alone: a Room is a split card too (CR 709.5), and no printing gives one
-- fuse.
--
-- Unprinted: fusing a card where either half prints CR 700.2h's per-mode
-- costs, or a half is modal and the card prints CR 702.42a's entwine.
-- fuseSpells' modes are PAIRS of selections, so a pair's cost is a sum of mode
-- costs, and entwine's "all modes" would pick every pair and run the right half
-- once per left mode. Parun.CardSpec's "CR 702.102 every card with fuse has a
-- fused face" keeps such a card out of the pool.
fusedFace :: Card.Card -> Maybe (Face.Face Card.Card)
fusedFace card = case Card.layout card of
  Layout.Split -> do
    let halves = Card.faces card
        whole = combined card
    spell <- fuseSpells (fmap Face.spell halves)
    Monad.guard (Foldable.all (Map.null . Face.modeCosts) halves)
    Monad.guard (Modal.modeCount spell == 1 || Foldable.null (Keyword.entwineCosts (Face.keywordSet whole)))
    pure whole {Face.spell = spell}
  _ -> Nothing

-- CR 702.102d's ordering over CR 700.2's choice: one mode of the fused spell
-- per pair of selections, left-major, each the left half's chosen modes'
-- clauses and then the right half's, under the union of their target slots. CR
-- 700.2a's "a mode that would be illegal can't be chosen" lands on the pair
-- through its slots (Parun.CastRestrictionSpec's "CR 702.102d a fused cast with
-- a modal half runs the chosen mode and then the right half").
--
-- NOTHING where two halves' slot names collide, since Map.union would silently
-- drop one half's slot and leave its effects pointing at the other half's
-- target. Parun.CardSpec's "CR 702.102 every card with fuse has a fused face"
-- holds the corpus to distinct names. An untargeted repeat merges as its clauses
-- twice.
--
-- Unprinted: a TARGETED mode chosen twice under CR 700.2d's exception. Its two
-- instances name one slot, and Parun.Engine.Modal.instanceSlot's renaming is a
-- resolution-time projection a merged mode cannot carry, so the same refusal
-- covers it and the same lint keeps it out of the pool.
fuseSpells ::
  NonEmpty.NonEmpty (Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card)) ->
  Maybe (Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card))
fuseSpells spells = do
  halves <- traverse selectionModes (NonEmpty.toList spells)
  merged <- traverse (Foldable.foldlM mergeDisjointModes emptyMode) (sequenceA halves)
  pure (Modal.Type.MkModal (Seq.fromList merged) (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory ModeListing.Bulleted Seq.empty)

-- One half's every legal answer to its own CR 700.2 instruction, each as its
-- chosen modes merged in printed order (Parun.Engine.Modal.selections), or Nothing
-- when a selection's modes collide (fuseSpells' refusal). A non-modal half is
-- the one selection of its one mode.
selectionModes ::
  Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card) ->
  Maybe [Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card)]
selectionModes modal =
  let every = Set.fromList (fmap ModeIndex.MkModeIndex (List.genericTake (Modal.modeCount modal) [0 ..]))
      modesOf chosen = fmap snd (Modal.chosenModes chosen modal)
   in traverse (Foldable.foldlM mergeDisjointModes emptyMode . modesOf) (Modal.selections every (Modal.Type.selection modal))

emptyMode :: Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card)
emptyMode = Mode.MkMode {Mode.clauses = Seq.empty, Mode.targetSlots = Map.empty}

-- CR 702.102d again: the left operand's clauses then the right's, with both
-- operands' target slots, unless the two name a slot alike (fuseSpells).
--
-- The ORDER is a regression fence: no fuse card in the pool has halves that
-- interact, so swapping the operands leaves the suite green.
mergeDisjointModes ::
  Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card) ->
  Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card) ->
  Maybe (Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card))
mergeDisjointModes l r =
  if Map.null (Map.intersection (Mode.targetSlots l) (Mode.targetSlots r))
    then
      Just
        Mode.MkMode
          { Mode.clauses = Mode.clauses l <> Mode.clauses r,
            Mode.targetSlots = Map.union (Mode.targetSlots l) (Mode.targetSlots r)
          }
    else Nothing

-- CR 712.8d: the back face of a nonmodal transforming card whose FRONT face
-- prints CR 702.162a's more than meets the eye or CR 702.146a's disturb. The
-- ZONE is not asked here: Parun.Engine.Cost.candidateCostsGiven offers disturb's
-- cost in a graveyard alone, and Parun.Engine.Cast.permitsCastFromGraveyard
-- turns rule 702.146a into the CR 601.3 permission.
--
-- The only route to this face is paying that ability's alternative cost, so
-- Parun.Engine.Cost.candidateCostsFor REPLACES the zone's candidates with it,
-- and an effect offering a cast under an alternative of its own cannot reach it
-- (CR 118.9a, Parun.Engine.Resolve.Effect.offerCast;
-- data/scenarios/investigate/cr-118-9a-a-free-offer-does-not-also-offer-the-converted-face.json).
convertedFace :: Card.Card -> Maybe (Face.Face Card.Card)
convertedFace card = convertedFaceGiven (Face.keywordSet (frontFace card)) card

-- convertedFace with the FRONT face's keywords supplied by the caller, so a
-- reader holding the board passes the ones that face HAS where the card lies
-- (Parun.Engine.Cost.frontFaceKeywords) and a granted disturb counts (CR
-- 613.1f).
convertedFaceGiven :: Set.Set Keyword.Type.Keyword -> Card.Card -> Maybe (Face.Face Card.Card)
convertedFaceGiven front card = case Card.layout card of
  Layout.Transforming
    | not (Foldable.null (Keyword.moreThanMeetsTheEyeCosts front)) || not (Foldable.null (Keyword.disturbCosts front)) ->
        backFace card
  _ -> Nothing

-- CR 305.1 / 712.9: the faces of this card a player may PLAY as a land, each
-- its own legal action, paired with the name the play carries: a face chosen
-- under CR 712.9 is named, the default view is not. See Parun.Types.Action's
-- Play.
--
-- Prohibitions and CR 305.2's allowance are Parun.Engine.Action's.
landFaces :: Card.Card -> [(Maybe CardName.CardName, Face.Face Card.Card)]
landFaces card =
  let -- CR 712.6a's default view, which every layout but the modal one plays as:
      -- no split card has a half that is a land, so nothing here can tell the
      -- combined view from a chosen half.
      byDefault = [(Nothing, combined card)]
      named face = (Just (Face.name face), face)
      offered = case Card.layout card of
        Layout.Normal -> byDefault
        Layout.Split -> byDefault
        -- No Room prints a land in its shared type line; one that did would want
        -- the arm castableFaces has.
        Layout.Room _ -> byDefault
        Layout.Flip -> byDefault
        Layout.Adventure -> byDefault
        Layout.Omen -> byDefault
        Layout.Preparation -> byDefault
        -- CR 712.9 names the MODAL kind alone, so a back face that is a land may
        -- not be chosen.
        Layout.Transforming -> byDefault
        Layout.ModalDoubleFaced -> fmap named (NonEmpty.toList (Card.faces card))
        Layout.Meld {} -> byDefault
   in filter (isLand . snd) offered

-- CR 712.11b: a double-faced card instructed onto the battlefield with an
-- instant or sorcery face up stays in its current zone. True when this card is
-- one the instruction does nothing to, by its front face (CR 712.11).
-- Parun.Engine.Event.Move.changeZoneEntering is the one door it gates; CR
-- 712.9's land play is a special action, not such an instruction.
--
-- A nonmodal double-faced card answers False because its front face is
-- `combined`, which the same door's CR 400.4a refusal already reads; its back
-- face is reached only by CR 712.11a's "transformed" wording, whose own refusal
-- reads `backFace` and `isDoubleFaced`.
staysWhenPutOntoBattlefield :: Card.Card -> Bool
staysWhenPutOntoBattlefield card = case Card.layout card of
  Layout.Normal -> False
  Layout.Split -> False
  Layout.Room _ -> False
  Layout.Flip -> False
  Layout.Adventure -> False
  Layout.Omen -> False
  Layout.Preparation -> False
  Layout.Transforming -> False
  Layout.ModalDoubleFaced -> not (isPermanent (NonEmpty.head (Card.faces card)))
  Layout.Meld {} -> False

-- CR 712.6a / 712.8: the FRONT face of a card, the first by the ordering
-- Parun.Types.Layout documents. Not `combined`, which differs for a split card
-- (CR 709.4).
frontFace :: Card.Card -> Face.Face Card.Card
frontFace = NonEmpty.head . Card.faces

-- CR 712.1 / 712.8a: the BACK face of a double-faced card, whose
-- characteristics a spell cast "transformed" has (CR 712.6b, CR 712.6e).
-- Nothing for every layout that has no back face (CR 712.11a).
backFace :: Card.Card -> Maybe (Face.Face Card.Card)
backFace card =
  let successor = case NonEmpty.tail (Card.faces card) of
        [] -> Nothing
        next : _ -> Just next
   in case Card.layout card of
        Layout.Normal -> Nothing
        Layout.Split -> Nothing
        Layout.Room _ -> Nothing
        -- CR 710.1: a flip card has a normal Magic card back.
        Layout.Flip -> Nothing
        Layout.Adventure -> Nothing
        Layout.Omen -> Nothing
        Layout.Preparation -> Nothing
        Layout.Transforming -> successor
        -- CR 712.8a and CR 712.7 cover the modal kind too, though CR 712.8b's
        -- choice (`castableFaces` above) is how its back face is ordinarily
        -- reached.
        Layout.ModalDoubleFaced -> successor
        -- CR 713.1b: the back face of a meld card determines nothing off a
        -- melded permanent, and parun stores none (Parun.Types.Layout's Meld
        -- arm). CR 712.11a's "transformed" rider reads this same answer (CR 713.1;
        -- data/scenarios/meld/cr-712-11a-a-meld-card-returned-transformed-stays-in-the-graveyard.json).
        Layout.Meld {} -> Nothing

-- CR 701.27a: which face a transform leaves up, by NAME, the form Object.face
-- stores. Takes the face the permanent shows now (Nothing being its front face,
-- CR 712.6c). Nothing wherever the rules say nothing happens instead:
--
-- - CR 701.27d / 712.7: a layout that is not a double-faced card. A Clone that
--   copied a double-faced permanent is not one, and falls out of the layout
--   being read off the object's stored card rather than off the projection.
-- - CR 701.27e: the face this would land on is an instant or sorcery
--   (data/scenarios/modal-double-faced's
--   cr-701-27e-a-creature-whose-back-face-is-an-instant-does-not-transform).
--
-- A Just is still only a candidate: CR 701.27g ignores the instruction when the
-- permanent has already turned over since the asking ability was put on the
-- stack, which Parun.Engine.Resolve.Common.alreadyTurnedFor asks.
--
-- The successor in printed order, wrapping (docs/design.md section 2.11).
turnedOver :: Maybe CardName.CardName -> Card.Card -> Maybe CardName.CardName
turnedOver mName card = case Card.layout card of
  Layout.Normal -> Nothing
  Layout.Split -> Nothing
  Layout.Room _ -> Nothing
  -- CR 701.27d. Flipping is a change of status (CR 110.5, CR 710.2), which
  -- Parun.Engine.Game.flipsOver answers for.
  Layout.Flip -> Nothing
  Layout.Adventure -> Nothing
  Layout.Omen -> Nothing
  -- CR 701.27d. Becoming prepared is a designation (CR 723.3a), which
  -- Parun.Engine.Prepare writes.
  Layout.Preparation -> Nothing
  Layout.Transforming -> nextFace mName card
  Layout.ModalDoubleFaced -> nextFace mName card
  -- CR 713.1c.
  Layout.Meld {} -> Nothing

-- turnedOver's rotation, for the two layouts CR 712.7 lets a permanent turn
-- over. A third side is the last
-- (docs/decisions/what-a-tokens-third-side-is.md).
nextFace :: Maybe CardName.CardName -> Card.Card -> Maybe CardName.CardName
nextFace mName card =
  let faces = NonEmpty.toList (Card.faces card)
      -- Nothing, and a name that resolves to no face, both mean the front face
      -- -- Game.resolveFace's own fallback, so the two agree about which face
      -- the permanent is being turned FROM.
      showing = Maybe.fromMaybe 0 (mName >>= \n -> List.findIndex ((== n) . Face.name) faces)
      after = drop (showing + 1) faces <> take (showing + 1) faces
   in case after of
        [] -> Nothing
        _ | isThreeSided card && showing + 1 == Foldable.length faces -> Nothing
        next : _ -> if isInstant next || isSorcery next then Nothing else Just (Face.name next)

-- CR 712.10: takes the face the SPELL showed on the stack (Object.face) and
-- answers the half that survives the move onto the battlefield. A double-faced
-- permanent then shows it; a Room spends it on an unlocked DESIGNATION (CR
-- 709.5d), in Parun.Engine.Event.Core.changeZoneWithCause.
--
-- Nothing for every layout neither rule names: the resolving spell becomes a
-- new object (CR 400.7), and dropping the face is what gives a split card its
-- combined characteristics and an adventurer card its normal ones (CR 709.4, CR
-- 716.4).
enteringFace :: Card.Card -> Maybe CardName.CardName -> Maybe CardName.CardName
enteringFace card shown = case Card.layout card of
  Layout.Normal -> Nothing
  Layout.Split -> Nothing
  -- CR 709.5d: spent on Object.unlockedHalves rather than on Object.face, since a
  -- Room shows both halves at once (CR 709.5c).
  Layout.Room _ -> shown
  Layout.Flip -> Nothing
  Layout.Adventure -> Nothing
  Layout.Omen -> Nothing
  Layout.Preparation -> Nothing
  -- For an ordinary cast `shown` IS the front face, which CR 712.6c would resolve
  -- Nothing to as well. The two answers part where CR 712.8a's cast puts a back
  -- face on the stack: "transformed" (data/scenarios/battle's "CR 310.12b / 118.9
  -- / 712.8a she may then cast it TRANSFORMED and FREE") and "converted"
  -- (data/scenarios/transform/cr-702-162a-712-8a-ratchet-cast-converted-costs-1-w-and-arrives-with-its-back-face-up.json).
  Layout.Transforming -> shown
  -- CR 712.8b let the caster choose either face, so dropping it would put the
  -- OTHER face's permanent onto the battlefield.
  Layout.ModalDoubleFaced -> shown
  -- CR 713.5a: only its front face on the stack. CR 701.42a's melded permanent
  -- does not come through here (CR 713.6).
  Layout.Meld {} -> Nothing

-- CR 202.3b / 712.6d: the face a MANA VALUE is read from, the front face for a
-- nonmodal double-faced permanent showing its back and the live face, as given,
-- for every other layout.
--
-- Only CR 202.3b's FIRST sentence. Its second, that a copy of that back face
-- has mana value 0, is Parun.Engine.Event.Copy.copiedAlone's.
manaCostFace :: Card.Card -> Face.Face Card.Card -> Face.Face Card.Card
manaCostFace card live = case Card.layout card of
  Layout.Normal -> live
  Layout.Split -> live
  -- For a Room permanent, roomFace's subtracted view: CR 709.5 takes a locked
  -- half's MANA COST away too.
  Layout.Room _ -> live
  -- For a flipped permanent, `flippedFace` above, already carrying the NORMAL
  -- half's mana cost (CR 710.1c).
  Layout.Flip -> live
  Layout.Adventure -> live
  Layout.Omen -> live
  Layout.Preparation -> live
  Layout.Transforming -> NonEmpty.head (Card.faces card)
  -- NOT the front face: CR 712.6d's exception is a nonmodal permanent's alone (CR
  -- 712.6e).
  Layout.ModalDoubleFaced -> live
  -- A meld CARD that is not part of a melded permanent (CR 713.1b, CR 713.5a);
  -- the melded permanent's sum (CR 202.3c, CR 713.5c) is
  -- Parun.Engine.Game.manaCostFacesOf's.
  Layout.Meld {} -> live

-- CR 709.5: does this card have a SHARED TYPE LINE? Not a question about "Room",
-- which is the SUBTYPE the printings happen to share (CR 205.3), and nothing in
-- the rule requires it.
hasSharedTypeLine :: Card.Card -> Bool
hasSharedTypeLine card = case Card.layout card of
  Layout.Normal -> False
  Layout.Split -> False
  Layout.Room _ -> True
  Layout.Flip -> False
  Layout.Adventure -> False
  Layout.Omen -> False
  Layout.Preparation -> False
  Layout.Transforming -> False
  Layout.ModalDoubleFaced -> False
  Layout.Meld {} -> False

-- CR 712.1: is this a double-faced card -- nonmodal or modal, never a meld card
-- (CR 713.1).
isDoubleFaced :: Card.Card -> Bool
isDoubleFaced card = case Card.layout card of
  Layout.Normal -> False
  Layout.Split -> False
  Layout.Room _ -> False
  Layout.Flip -> False
  Layout.Adventure -> False
  Layout.Omen -> False
  Layout.Preparation -> False
  Layout.Transforming -> True
  Layout.ModalDoubleFaced -> True
  Layout.Meld {} -> False

-- | Has an instruction given this double-faced token a third side
-- (Parun.Engine.Game.withThirdSide)?
isThreeSided :: Card.Card -> Bool
isThreeSided card = isDoubleFaced card && NonEmpty.length (Card.faces card) > 2

-- CR 731.2i / 707.8a: this card as the one face it shows, `shown` (Nothing for
-- its front), for a token copying a merged permanent it tops, since a merged
-- permanent is not a double-faced permanent, or a token's third side. A card
-- that is not double-faced is itself.
singleFacedAt :: Maybe CardName.CardName -> Card.Card -> Card.Card
singleFacedAt shown card
  | isDoubleFaced card = card {Card.layout = Layout.Normal, Card.faces = NonEmpty.singleton (Maybe.fromMaybe (frontFace card) (shown >>= (\x -> faceNamed x card)))}
  | otherwise = card

-- CR 712.13 / 713.7: can a permanent this card represents never be turned face
-- down.
refusesFaceDown :: Card.Card -> Bool
refusesFaceDown card = case Card.layout card of
  Layout.Normal -> False
  Layout.Split -> False
  Layout.Room _ -> False
  Layout.Flip -> False
  Layout.Adventure -> False
  Layout.Omen -> False
  Layout.Preparation -> False
  Layout.Transforming -> True
  Layout.ModalDoubleFaced -> True
  Layout.Meld {} -> True

-- CR 709.5: what a Room permanent's characteristics ARE, given which of its
-- halves are unlocked (CR 709.5c): CR 709.4's combined view (`combined` above)
-- with every LOCKED half's name, mana cost and rules text taken back out.
--
-- A SUBSTITUTION and not a pair of real static abilities: they are part of the
-- object's copiable values (CR 709.5), which layer 1 leaves (CR 613.2c).
-- Subtracting in layer 3 or 6 would let a timestamp or a dependency reorder it,
-- and CR 707.2 would copy a Room's whole text and leave the copy's doors
-- unsubtractable.
--
-- The type line survives a locked half (CR 709.5a). parun stores that shared
-- line on every face, and Parun.EffectLintSpec's "CR 709.5a a Room's faces agree
-- on their shared type line" keeps unionTypeLines above from merging two
-- disagreeing halves into a line neither prints.
--
-- The NAME is rebuilt rather than folded, because the rendering joins the names
-- the object HAS (CR 709.4a): joining an emptied one would leave "Roaring
-- Furnace//". With no door open it is the empty CardName faceDownFace uses for
-- CR 708.2a's "no name".
roomFace :: Set.Set RoomHalf.RoomHalf -> Card.Card -> Face.Face Card.Card
roomFace unlocked card =
  let folded = foldSplit (fmap (\(open, face) -> if open then face else subtractHalf face) (withOpenness unlocked card))
   in folded
        { Face.name = case unlockedFaces unlocked card of
            [] -> CardName.MkCardName Text.empty
            face : faces -> CardName.join (Face.name face :| fmap Face.name faces)
        }

-- CR 709.5c: the halves of this Room permanent that ARE unlocked, in printed
-- order. Parun.Engine.Room.lockedHalves is its complement.
unlockedFaces :: Set.Set RoomHalf.RoomHalf -> Card.Card -> [Face.Face Card.Card]
unlockedFaces unlocked card = fmap snd (filter fst (NonEmpty.toList (withOpenness unlocked card)))

-- CR 709.5c: each half of the card beside whether its designation is among
-- `unlocked`, in printed order. A face past the second has no position CR
-- 709.5c names, so it is never unlocked.
withOpenness :: Set.Set RoomHalf.RoomHalf -> Card.Card -> NonEmpty.NonEmpty (Bool, Face.Face Card.Card)
withOpenness unlocked card =
  NonEmpty.zipWith
    (\position face -> (maybe False (\x -> Set.member x unlocked) position, face))
    (NonEmpty.prependList (fmap Just (halfPositions card)) (NonEmpty.repeat Nothing))
    (Card.faces card)

-- CR 709.5: the positions this card's faces stand in, in printed order: the
-- first half is the left one. Which half it is in is among a lone half's
-- copiable values.
halfPositions :: Card.Card -> [RoomHalf.RoomHalf]
halfPositions card = case Card.layout card of
  Layout.Room (Just half) -> [half]
  _ -> [minBound .. maxBound]

-- CR 709.5: this card's halves beside their positions.
halvesByPosition :: Card.Card -> [(RoomHalf.RoomHalf, Face.Face Card.Card)]
halvesByPosition card = zip (halfPositions card) (NonEmpty.toList (Card.faces card))

-- CR 709.5b: this card's half of the name and nothing of the other, still in
-- its own position. Nothing for a name it has no such half for.
halfAlone :: CardName.CardName -> Card.Card -> Maybe Card.Card
halfAlone name card = do
  Monad.guard (hasSharedTypeLine card)
  (half, face) <- Foldable.find ((== name) . Face.name . snd) (halvesByPosition card)
  Just card {Card.layout = Layout.Room (Just half), Card.faces = NonEmpty.singleton face}

-- CR 709.5c: the positions of this card's halves NOT among `unlocked`.
lockedPositions :: Set.Set RoomHalf.RoomHalf -> Card.Card -> Set.Set RoomHalf.RoomHalf
lockedPositions unlocked card =
  Set.fromList
    (fmap fst (filter (\(position, _) -> not (Set.member position unlocked)) (halvesByPosition card)))

-- CR 709.5c. halfPositionOf below's inverse.
halfNameAt :: RoomHalf.RoomHalf -> Card.Card -> Maybe CardName.CardName
halfNameAt position card =
  Maybe.listToMaybe
    (fmap (\(_, face) -> Face.name face) (filter (\(at, _) -> at == position) (halvesByPosition card)))

-- CR 709.5c: how an unlock or a lock -- chosen by the half's name (CR 709.4a) --
-- becomes a designation.
halfPositionOf :: CardName.CardName -> Card.Card -> Maybe RoomHalf.RoomHalf
halfPositionOf name card =
  Maybe.listToMaybe
    (fmap fst (filter (\(_, face) -> Face.name face == name) (halvesByPosition card)))

-- CR 709.4a / 709.5: the names a Room permanent has -- one per UNLOCKED door.
-- None with both doors shut: an empty set, and never the empty name Face.name
-- has to fall back on.
roomNames :: Set.Set RoomHalf.RoomHalf -> Card.Card -> Set.Set CardName.CardName
roomNames unlocked card = Set.fromList (fmap Face.name (unlockedFaces unlocked card))

-- One LOCKED half of a Room, emptied of the name, mana cost and rules text (CR
-- 709.5).
--
-- A record update, so a field added to Parun.Types.Face keeps the printed half's
-- value with nothing red: decide it here.
--
-- Face.spell is emptied though nothing reads it: merge2 keeps the LEFT half's
-- spell unconditionally, so a locked left half would otherwise donate its text.
subtractHalf :: Face.Face Card.Card -> Face.Face Card.Card
subtractHalf face =
  face
    { Face.name = CardName.MkCardName Text.empty,
      Face.oracleText = Nothing,
      Face.manaCost = Nothing,
      Face.keywords = Map.empty,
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
      Face.castingCosts = CastingCosts.none,
      Face.modeCosts = Map.empty,
      Face.modeChooser = PlayerRelation.You,
      Face.maximumX = [],
      Face.minimumX = 0,
      Face.definedX = Nothing,
      Face.chosenPlayer = Nothing,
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

-- By name, which is what survives in a recorded answer; Card.faces is printed
-- order and carries no identity.
--
-- The FIRST match, so a hit is unique only where a card's face names are
-- pairwise distinct, which Parun.EffectLintSpec's "no two cards own one name"
-- holds. Two halves sharing a name would unlock (halfPositionOf) and fire (CR
-- 709.5h) the wrong door.
faceNamed :: CardName.CardName -> Card.Card -> Maybe (Face.Face Card.Card)
faceNamed n card = Foldable.find (\f -> Face.name f == n) (NonEmpty.toList (Card.faces card))

-- | CR 113.6: does this face's text grant an action taken before the game: at a
-- mulligan (CR 103.5b), from an opening hand (CR 103.6), or as the game is set
-- up? An ability all the same, wherever the card is later
-- (muraganda-petroglyphs-gives-buried-ogre-nothing).
actsBeforeGame :: Face.Face Card.Card -> Bool
actsBeforeGame face = Foldable.any (not . Foldable.null) [Face.mulliganActions face, Face.openingHandActions face, Face.gameStartActions face]

-- Every effect across all of a face's modes, in printed (mode, then written)
-- order, regardless of what is chosen (CR 608.2c/700.2).
--
-- Face.mulliganActions, Face.openingHandActions and Face.gameStartActions are
-- deliberately NOT included: none is part of the spell. Parun.CardSpec's
-- handActions holds them to the dataflow rule instead.
allEffects :: Face.Face Card.Card -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
allEffects face = Modal.allEffects (Face.spell face)

-- The union of every mode's target slots, plus the enchant slot, which an Aura
-- spell's target is defined by rather than by a mode (CR 303.4a).
--
-- Union is left-biased, and the CardSpec lint holds that no mode declares this
-- slot name, so the bias is never exercised.
allTargetSlots :: Face.Face Card.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
allTargetSlots face = Map.union (enchantSlotMap face) (Modal.allTargetSlots (Face.spell face))

-- CR 608.2c/700.2: the CHOSEN modes only, each with the instance naming which
-- mode and which occurrence of it, in printed order -- the Seq is kept sorted by
-- the casting path. Out-of-range indices contribute nothing. Modes rather than a
-- flat effect list: the mode is the unit CR 700.2c scopes targets to, and it
-- holds the clauses CR 603.5's "may" covers.
chosenModes :: Seq.Seq ModeIndex.ModeIndex -> Face.Face Card.Card -> [(ModeInstance.ModeInstance, Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card))]
chosenModes chosen face = Modal.chosenModes chosen (Face.spell face)

-- CR 601.2c/700.2c: the target slots of the CHOSEN modes only (union), plus
-- the card's enchant slot (CR 303.4a) if it has one.
modesTargetSlots :: Seq.Seq ModeIndex.ModeIndex -> Face.Face Card.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
modesTargetSlots chosen face = modesTargetSlotsGiven (Face.enchant face) False chosen face

-- modesTargetSlots with the enchant INSTANCES handed in rather than read off
-- the printed face: an object's projection holds them (CR 613.1f), granted ones
-- included (Modification.GainEnchant, CR 702.103b's bestow). A caller that HAS
-- an object takes this one, so that CR 601.2c's prompt and CR 608.2b's re-check
-- judge a granted enchant ability.
--
-- `mutating`: CR 702.140a's target is the spell's only if CR 601.2b's
-- announcement settled on the mutate candidate. No card carries both keywords,
-- so the union needs no order between them.
modesTargetSlotsGiven :: [TargetSlot.TargetSlot] -> Bool -> Seq.Seq ModeIndex.ModeIndex -> Face.Face Card.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
modesTargetSlotsGiven enchants mutating chosen face =
  Map.unions
    [ enchantSlotMapGiven enchants,
      mutateSlotMapGiven mutating,
      Modal.modesTargetSlots chosen (Face.spell face)
    ]

isLand :: Face.Face Card.Card -> Bool
isLand f = Set.member CardType.Land (TypeLine.types (Face.typeLine f))

isCreature :: Face.Face Card.Card -> Bool
isCreature f = Set.member CardType.Creature (TypeLine.types (Face.typeLine f))

isInstant :: Face.Face Card.Card -> Bool
isInstant f = Set.member CardType.Instant (TypeLine.types (Face.typeLine f))

isSorcery :: Face.Face Card.Card -> Bool
isSorcery f = Set.member CardType.Sorcery (TypeLine.types (Face.typeLine f))

-- | CR 110.4
isPermanentType :: CardType.CardType -> Bool
isPermanentType cardType = case cardType of
  CardType.Artifact -> True
  CardType.Battle -> True
  CardType.Conspiracy -> False
  CardType.Creature -> True
  CardType.Dungeon -> False
  CardType.Enchantment -> True
  CardType.Instant -> False
  CardType.Kindred -> False
  CardType.Land -> True
  CardType.Phenomenon -> False
  CardType.Plane -> False
  CardType.Planeswalker -> True
  CardType.Scheme -> False
  CardType.Sorcery -> False
  CardType.Vanguard -> False

-- The classification resolution dispatches on (CR 608.3).
isPermanent :: Face.Face Card.Card -> Bool
isPermanent f = Foldable.any isPermanentType (Set.toList (TypeLine.types (Face.typeLine f)))

-- CR 205.3h / 303.4, off the printed type line.
isAura :: Face.Face Card.Card -> Bool
isAura f = Foldable.elem (Subtype.Listed ListedSubtype.Aura) (TypeLine.subtypes (Face.typeLine f))

-- CR 205.3k. A subtype and not a position: "was this spell cast as an Adventure"
-- (CR 716.3d) is about the object on the stack, not the card's layout.
isAdventure :: Face.Face Card.Card -> Bool
isAdventure f = Foldable.elem (Subtype.Listed ListedSubtype.Adventure) (TypeLine.subtypes (Face.typeLine f))

-- CR 205.3k. isAdventure's reading, for CR 721.3d
-- (data/scenarios/omen/cr-721-3d-the-resolved-omen-creates-the-token-and-is-shuffled-into-its-owner-s-library.json).
isOmen :: Face.Face Card.Card -> Bool
isOmen f = Foldable.elem (Subtype.Listed ListedSubtype.Omen) (TypeLine.subtypes (Face.typeLine f))

-- CR 303.4a: the slot an Aura spell's required target is bound under. A genuine
-- target, so it lives in the ordinary target namespace rather than among
-- Parun.Engine.Binding's reserved names. The CardSpec lint holds that no mode
-- declares this name, which is what makes the merge above collision-free.
enchantSlot :: SlotName.SlotName
enchantSlot = SlotName.MkSlotName (Text.pack "enchant")

-- CR 702.140a: the slot a mutating creature spell's required target is bound
-- under, held collision-free by the same lint (Parun.CardSpec's "the lint itself
-- catches two modes declaring one slot name").
mutateSlot :: SlotName.SlotName
mutateSlot = SlotName.MkSlotName (Text.pack "mutate")

-- CR 702.140a's target slot as a one-entry map, empty unless CR 601.2b's
-- announcement settled on the mutate candidate
-- (Parun.Engine.Cast.stampMutating). One slot however many mutate abilities the
-- face prints, the rule's own rather than any instance's.
mutateSlotMapGiven :: Bool -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
mutateSlotMapGiven mutating = if mutating then Map.singleton mutateSlot Keyword.mutateTarget else Map.empty

-- CR 303.4a / 702.5a: the enchant abilities' target slot as a one-entry map. ONE
-- slot however many instances the face has (CR 702.5c, foldEnchant below). The
-- printed reading is for the gates in Parun.Engine.Cast that ask once for the
-- whole spell, before stampBestowed (entwineOffer and castProposed's mode gate);
-- CR 601.2c's castability gate asks per candidate and takes the projected
-- reading below.
enchantSlotMap :: Face.Face Card.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
enchantSlotMap = enchantSlotMapGiven . Face.enchant

-- enchantSlotMap over the instances themselves; see modesTargetSlotsGiven above.
enchantSlotMapGiven :: [TargetSlot.TargetSlot] -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
enchantSlotMapGiven enchants = case foldEnchant enchants of
  Nothing -> Map.empty
  Just slot -> Map.singleton enchantSlot slot

-- CR 702.5c: the ONE target slot every reader of an enchant ability gets, so CR
-- 601.2c's target legality (Parun.Engine.Cast), CR 303.4c's re-check
-- (Parun.Engine.Sba.fallsOff) and CR 701.3a's attach
-- (Parun.Engine.Attach.attachmentFor) cannot disagree.
--
-- A slot with no Filter contributes no conjunct rather than an empty one, which
-- keeps a lone bare "enchant creature" folding to ITSELF:
-- Sba.stillLegalEnchant's fast arm matches on exactly that shape.
--
-- The POOL is their intersection (poolMeet below; data/scenarios/aura's "CR
-- 702.5c enchant permanent then enchant creature offers no land"). A record
-- update over the first instance's slot, so its CR 115.6 requirement rides
-- along.
foldEnchant :: [TargetSlot.TargetSlot] -> Maybe TargetSlot.TargetSlot
foldEnchant slots = case slots of
  [] -> Nothing
  first : rest ->
    let allOf field = case Maybe.mapMaybe field (first : rest) of
          [] -> Nothing
          [one] -> Just one
          many -> Just (Filter.And many)
     in Just
          ( case poolMeet (fmap TargetSlot.pool (first : rest)) of
              Just meet ->
                first
                  { TargetSlot.pool = meet,
                    TargetSlot.filter = allOf TargetSlot.filter,
                    TargetSlot.asCast = allOf TargetSlot.asCast
                  }
              -- The empty disjunction, which matches nothing: no candidate for CR
              -- 601.2c to choose, so CR 303.4a leaves the spell uncastable, CR 303.4g
              -- keeps an entering one where it is and CR 704.5m bins one attached.
              -- A fence: the lint poolMeet names keeps every card off it.
              Nothing -> first {TargetSlot.filter = Just (Filter.Or [])}
          )

-- The pool among these that every other one CONTAINS, if one does: the
-- intersection CR 702.5c asks for whenever the pools are nested. Nothing when
-- no pool sits inside all the rest, and foldEnchant then admits nothing. That
-- is exact for a DISJOINT pair (CR 702.5d), and stricter than the rule for an
-- OVERLAPPING one, whose intersection Pool has no constructor for;
-- Parun.EffectLintSpec's "every card's enchant pools nest" keeps a card from
-- reaching the latter.
poolMeet :: [Pool.Pool] -> Maybe Pool.Pool
poolMeet pools = Foldable.find (\inner -> Foldable.all (poolWithin inner) pools) pools

-- CR 115: is every candidate the first pool admits also one the second admits?
-- A graveyard pool nests only under the SAME ZoneScope, and anything unlisted
-- answers False -- both stricter, never looser, than the sets themselves.
poolWithin :: Pool.Pool -> Pool.Pool -> Bool
poolWithin inner outer =
  inner == outer || case (inner, outer) of
    (Pool.Creatures, Pool.AnyTarget) -> True
    (Pool.Creatures, Pool.Permanents) -> True
    (Pool.Creatures, Pool.SpellsAndPermanents) -> True
    (Pool.Creatures, Pool.CardsInGraveyardAnd GraveyardPartner.BattlefieldCreatures _) -> True
    (Pool.Players, Pool.AnyTarget) -> True
    (Pool.Players, Pool.PlayersAndPlaneswalkers) -> True
    (Pool.PlayersAndPlaneswalkers, Pool.AnyTarget) -> True
    (Pool.Creatures, Pool.PermanentsAnd _) -> True
    (Pool.Permanents, Pool.PermanentsAnd _) -> True
    (Pool.Players, Pool.PermanentsAnd PermanentPartner.Players) -> True
    (Pool.PlayersAndPlaneswalkers, Pool.PermanentsAnd PermanentPartner.Players) -> True
    (Pool.Permanents, Pool.SpellsAndPermanents) -> True
    (Pool.Spells, Pool.SpellsAndPermanents) -> True
    (Pool.CardsInGraveyard scope, Pool.CardsInGraveyardAnd _ scope') -> scope == scope'
    _ -> False
