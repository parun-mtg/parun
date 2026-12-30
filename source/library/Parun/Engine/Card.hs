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
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine

-- CR 708.2: a face-down object's characteristics are the ones listed by
-- whatever allowed it to be face down. The list is the argument; CR 708.2a's
-- 2/2 with nothing else is FaceDownCharacteristics.defaultValue, which serves
-- CR 702.37a's morph cast too.
--
-- A SUBSTITUTION and not a continuous effect: the listed characteristics are
-- the object's COPIABLE VALUES (CR 708.2), so this replaces the printed face at
-- Parun.Engine.Game.faceOf (layer 1b, CR 613.2b) and layers 2-7 run on top of
-- it.
--
-- A function of the LIST and never of the card underneath, so nothing here can
-- leak the card's identity: the argument comes from Object.facing, which
-- records what allowed the object to be face down rather than what it was.
--
-- "No characteristics other than those listed" reaches past the fields rule
-- 708.2a names, to colour, supertypes, abilities, casting permissions and
-- additional or alternative costs. Every field below is written out rather than
-- inherited, so a field added to Parun.Types.Face has to be decided here rather
-- than defaulting to the card's.
--
-- The listed ABILITIES each join the Face list that holds their kind: Magar of
-- the Magic Strings' 3/3 has a triggered ability and a static one whose effect
-- is a replacement effect (CR 113.3d, 614.1a), which Face keeps in
-- replacementEffects. A listed KEYWORD is an ordinary Face.keywords entry at
-- one instance (CR 702.168b's disguise lists ward {2}).
--
-- The one other field that is not empty is `spell`: a face-down creature spell
-- still has to RESOLVE (CR 608.3), and Face.defaultSpell is exactly "one mode,
-- no effects, no targets".
--
-- The empty name is CR 708.2a's "no name", the value
-- Parun.Engine.Projection.View.baseCharacteristics gives an object with no card
-- behind it. It matches no printed card, so a prohibition that names one
-- (Parun.Engine.PlayerEffect.prohibitsCasting) misses a face-down spell, as CR
-- 708.4 asks.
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
          Face.oracleText = Nothing,
          Face.manaCost = Nothing,
          Face.typeLine = FaceDownCharacteristics.typeLine listed,
          Face.power = FaceDownCharacteristics.power listed,
          Face.toughness = FaceDownCharacteristics.toughness listed,
          Face.loyalty = Nothing,
          Face.defense = Nothing,
          Face.startingIntensity = Nothing,
          Face.vanguard = Nothing,
          Face.canBeYourCommander = False,
          Face.claimsStartingPlayer = False,
          Face.additionalHand = Nothing,
          Face.startingHandSize = Nothing,
          Face.anteOnly = False,
          Face.circlesTwo = False,
          Face.deckLimit = Nothing,
          Face.deckRules = Set.empty,
          Face.pregameExile = Nothing,
          Face.draftAbilities = [],
          Face.countsAsNamedFor = Set.empty,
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

-- The face a card shows where nothing has singled out one half for itself,
-- which the layout decides: the two halves COMBINED for a split card (CR
-- 709.4), the FRONT face for a double-faced card (CR 712.6a), the NORMAL
-- characteristics for an adventurer card (CR 716.4).
--
-- Not the answer for a Room PERMANENT, whose locked halves are subtracted (CR
-- 709.5, `roomFace` below); Parun.Engine.Game.resolveFaceFor chooses between
-- the two.
--
-- Total, which is what Card.faces being NonEmpty buys: a Maybe would spread to
-- every characteristic read. The layout case analysis is combinedFaces, so that
-- this view and its names (CR 709.4a, combinedNames) cannot disagree about
-- which halves contribute.
combined :: Card.Card -> Face.Face Card.Card
combined = foldSplit . combinedFaces

-- CR 709.4a: the names CR 709.4's combined view has, one per contributing half.
-- Plural for a split card and for a Room off the battlefield, singular for
-- everything else -- and never the "//"-joined string Face.name carries, which
-- is a rendering of the two and not a name the object has.
combinedNames :: Card.Card -> Set.Set CardName.CardName
combinedNames = Set.fromList . fmap Face.name . NonEmpty.toList . combinedFaces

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
        Layout.Room -> []
        -- CR 710.2 / 716.4 / 721.4 / 723.4: the inset or flipped half is no
        -- characteristic of the card where the reference holds it.
        Layout.Flip -> []
        Layout.Adventure -> []
        Layout.Omen -> []
        Layout.Preparation -> []
        -- The combined back face is the melded card's own printing, not a face of
        -- either meld card (CR 713.1a).
        Layout.Meld {} -> []

-- Which halves `combined` folds -- the layout's own answer to "what does a card
-- show where nothing has singled out one half for itself".
combinedFaces :: Card.Card -> NonEmpty.NonEmpty (Face.Face Card.Card)
combinedFaces card = case Card.layout card of
  Layout.Normal -> pure (NonEmpty.head (Card.faces card))
  -- CR 709.4: "In every zone except the stack, the characteristics of a split
  -- card are those of its two halves combined." Written over the whole
  -- NonEmpty rather than over a pair because docs/design.md §2.11 is a
  -- standing rule against baking arity into the card model: every
  -- tournament-legal split card has exactly two faces, but a fold over N costs
  -- nothing to write and so also covers Who // What // When // Where // Why, a
  -- five-part split card from a silver-border Un-set, entirely outside the CR.
  Layout.Split -> Card.faces card
  -- CR 709.4 again: a Room is a split card (CR 709.5), and off the battlefield
  -- it has no unlocked designations (CR 709.5c), so no half is locked and
  -- nothing is taken back out. See roomFace below.
  Layout.Room -> Card.faces card
  -- CR 710.2: "in every zone other than the battlefield, and also on the
  -- battlefield before the permanent flips, a flip card has only the normal
  -- characteristics of the card." So the normal half, which is Adventure's
  -- expression over yet another claim -- and the ALTERNATIVE half is reached
  -- only through Object.flipped, which is a status (CR 110.5) rather than a
  -- chosen face, so `flippedFace` below is where it is read and
  -- Parun.Engine.Game.resolveFaceFor is what chooses between the two.
  Layout.Flip -> pure (NonEmpty.head (Card.faces card))
  -- CR 716.4: the normal characteristics alone. The alternative ones of CR
  -- 716.2 are reached only through Object.face, which CR 716.3b writes for the
  -- stack incarnation and CR 716.3a's offer writes speculatively
  -- (Cast.asProposed).
  Layout.Adventure -> pure (NonEmpty.head (Card.faces card))
  -- CR 721.4, which is CR 716.4's sentence over the other inset-frame layout:
  -- "In every zone except the stack, and while on the stack not as an Omen, an
  -- omen card has only its normal characteristics." So the same expression the
  -- Adventure arm above takes, for the same reason.
  Layout.Omen -> pure (NonEmpty.head (Card.faces card))
  -- CR 723.4: only the normal characteristics, in every zone. The alternative
  -- ones are reached only by the copy CR 723.3c mints, an object with a
  -- printing of its own (Parun.Engine.Prepare.mint).
  Layout.Preparation -> pure (NonEmpty.head (Card.faces card))
  -- CR 712.6a / 712.6c: the front face, which is the first
  -- (Parun.Types.Layout.Transforming). The BACK face is reached only through
  -- Object.face, which CR 701.27a writes.
  Layout.Transforming -> pure (NonEmpty.head (Card.faces card))
  -- CR 712.6a covers the modal kind too: one card offering two casts
  -- (castableFaces below) while showing one face's characteristics. The BACK
  -- face is reached only through Object.face, which CR 712.8b's choice writes
  -- as the spell is put onto the stack and CR 712.10 carries onto the permanent
  -- (enteringFace below).
  Layout.ModalDoubleFaced -> pure (NonEmpty.head (Card.faces card))
  -- CR 713.1b: a meld card away from a melded permanent shows the one Magic card
  -- face it prints, because its half of the oversized face "fails to determine
  -- its characteristics" there. Not Transforming's expression over a different
  -- claim but the SAME claim Normal makes, and the arm exists because the layout
  -- is a different classification (CR 701.42b / 713.1c) rather than because the
  -- answer differs.
  Layout.Meld {} -> pure (NonEmpty.head (Card.faces card))

-- CR 710.2: a FLIPPED permanent's characteristics. Nothing for every layout but
-- Flip (CR 710.1), and for a Flip card printing no alternative half, which
-- Parun.EffectLintSpec's "CR 710.1 a flip card prints exactly two faces" makes
-- unreachable.
--
-- NOT a face swap: this is the ALTERNATIVE half carrying the NORMAL half's mana
-- cost and colour indicator (CR 710.1c), from which CR 202.2's colour and CR
-- 202.3's mana value fall out.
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
        Layout.Room -> Nothing
        Layout.Flip -> case NonEmpty.tail (Card.faces card) of
          [] -> Nothing
          alternative : _ ->
            Just
              alternative
                { -- CR 710.1c, first half: the mana cost is the normal half's, and CR
                  -- 202.3 derives the mana value from it wherever it is read.
                  Face.manaCost = Face.manaCost normal,
                  -- CR 710.1c, second half: the colour does not change either, and CR
                  -- 202.2 with CR 204.2 makes it exactly the mana cost above plus this
                  -- indicator, or what a colour-defining ability says (CR 604.3). No
                  -- printed flip card has either; taking the normal half's is what
                  -- makes the rule true rather than the pool.
                  Face.colorIndicator = Face.colorIndicator normal,
                  Face.characteristicColors = Face.characteristicColors normal
                }
        Layout.Adventure -> Nothing
        Layout.Omen -> Nothing
        -- CR 710.1's flip frame and CR 723.1's inset frame are different printings
        -- of different rules: a preparation card's alternative characteristics are
        -- a SPELL's (CR 723.2), never a permanent's, so no status of the permanent
        -- reaches them.
        Layout.Preparation -> Nothing
        Layout.Transforming -> Nothing
        Layout.ModalDoubleFaced -> Nothing
        Layout.Meld {} -> Nothing

-- CR 723.2a's PREPARE SPELL: the inset frame of a preparation card. Nothing for
-- every other layout, and for a preparation card printed with no second face,
-- which Parun.EffectLintSpec's two-face lint rules out.
--
-- Unmodified, where flippedFace above keeps two of the normal half's
-- characteristics: the copy has only the prepare spell's (CR 723.3c).
--
-- A read of the CARD and not of an object: Game.prepareSpellOf answers for the
-- object as CR 723.2b asks.
prepareFace :: Card.Card -> Maybe (Face.Face Card.Card)
prepareFace card = case Card.layout card of
  Layout.Normal -> Nothing
  Layout.Split -> Nothing
  Layout.Room -> Nothing
  Layout.Flip -> Nothing
  Layout.Adventure -> Nothing
  Layout.Omen -> Nothing
  Layout.Preparation -> case NonEmpty.tail (Card.faces card) of
    [] -> Nothing
    alternative : _ -> Just alternative
  Layout.Transforming -> Nothing
  Layout.ModalDoubleFaced -> Nothing
  Layout.Meld {} -> Nothing

-- CR 716.2 / 721.2: the Adventure or Omen half -- the alternative
-- characteristics "the object may have while it's a spell" -- and Nothing for
-- every other layout. prepareFace's shape, one rule over: CR 716.2b and CR
-- 721.2b make it a copiable value, which Game.alternativeSpellOf reads.
alternativeSpellFace :: Card.Card -> Maybe (Face.Face Card.Card)
alternativeSpellFace card = case Card.layout card of
  Layout.Normal -> Nothing
  Layout.Split -> Nothing
  Layout.Room -> Nothing
  Layout.Flip -> Nothing
  Layout.Adventure -> Maybe.listToMaybe (NonEmpty.tail (Card.faces card))
  Layout.Omen -> Maybe.listToMaybe (NonEmpty.tail (Card.faces card))
  Layout.Preparation -> Nothing
  Layout.Transforming -> Nothing
  Layout.ModalDoubleFaced -> Nothing
  Layout.Meld {} -> Nothing

-- CR 709.4, one pair at a time. Left-associated over the NonEmpty, so printed
-- order decides the joined name and the concatenated mana cost.
--
-- Also the engine of CR 709.5's subtraction: roomFace below folds the SAME way
-- over halves it has already emptied, so a Room's open doors combine exactly as a
-- split card's two halves do and the locked ones contribute nothing.
foldSplit :: NonEmpty.NonEmpty (Face.Face Card.Card) -> Face.Face Card.Card
foldSplit faces = Foldable.foldl' merge2 (NonEmpty.head faces) (NonEmpty.tail faces)

merge2 :: Face.Face Card.Card -> Face.Face Card.Card -> Face.Face Card.Card
merge2 l r =
  let powerBox = definedBox l r (fmap Power.unwrap . Face.power) CharacteristicPT.power
      toughnessBox = definedBox l r (fmap Toughness.unwrap . Face.toughness) CharacteristicPT.toughness
   in l
        { -- CR 709.4a gives the card BOTH names and no joined one, and a single
          -- CardName cannot carry that: this field is a RENDERING of the two, in
          -- the form data/comprehensive-rules.txt's own Examples write,
          -- unspaced -- "Fire//Ice" (lines 3890, 5765) and "Assault//Battery"
          -- (line 5764). What the object has for rules purposes is
          -- combinedNames above, which every name question goes through
          -- (Parun.Engine.Projection.hasName).
          Face.name = CardName.join (Face.name l :| [Face.name r]),
          -- CR 709.4b: "the combined mana costs of its two halves", from which
          -- colours and mana value fall out with no further arm.
          Face.manaCost = concatCosts (Face.manaCost l) (Face.manaCost r),
          -- CR 709.4c: "each card type specified on either of its halves" -- see
          -- unionTypeLines for where the other two sets of the type line come from.
          Face.typeLine = unionTypeLines (Face.typeLine l) (Face.typeLine r),
          -- CR 709.4c again: a keyword is the NAME of an ability the object has (CR
          -- 702.1), so "each ability in the text box of each half" is what unions
          -- these. The counts ADD rather than max: two halves each printing
          -- cascade give the combined object two of rule 702.85a's abilities, and
          -- CR 702.85c makes each trigger.
          Face.keywords = Map.unionWith (+) (Face.keywords l) (Face.keywords r),
          -- CR 709.4: the colour indicator is a characteristic (CR 109.3), and no
          -- subrule narrows it the way 709.4b narrows the mana cost.
          Face.colorIndicator = Set.union (Face.colorIndicator l) (Face.colorIndicator r),
          -- CR 709.4c: each half's colour-defining ability, its colours joined.
          Face.characteristicColors = Face.characteristicColors l <> Face.characteristicColors r,
          -- CR 709.4c: "each ability in the text box of each half".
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
          -- Unreachable rather than merged: CR 709.4's combined view is a Room's, and
          -- CR 309.2c keeps a dungeon card out of every zone but the command zone, so
          -- no card has both halves and rooms. Concatenating would be wrong if one ever
          -- did -- a RoomIndex counts within one face, so the right half's arrows would
          -- point into the left half's rooms -- but with one side always empty this
          -- picks whichever side has them.
          Face.rooms = Face.rooms l <> Face.rooms r,
          -- Unreachable for the same reason and settled the same way: a dungeon card
          -- has no halves, so at most one side carries this. The LEFT half wins where
          -- both somehow do, which is what a record update would have done silently.
          Face.dungeonEntryQuality = Foldable.asum [Face.dungeonEntryQuality l, Face.dungeonEntryQuality r],
          Face.castingPermissions = Face.castingPermissions l <> Face.castingPermissions r,
          Face.castingRestrictions = Face.castingRestrictions l <> Face.castingRestrictions r,
          -- CR 709.4c / 702.102b: a cost line a half prints is an ability in that
          -- half's text box, so the combined view and a fused split spell both
          -- have each half's. Parun.Engine.Cost.selfReductions reads the
          -- reductions off the face a proposal stamped, which for a fused cast is
          -- `fusedFace` below.
          Face.castingCosts = Face.castingCosts l <> Face.castingCosts r,
          -- Left-biased, with Face.spell, which merge2 also leaves as the left
          -- half's: CR 700.2h's costs index THAT half's modes, so the right
          -- half's keys would name modes this view does not have. Never a fused
          -- spell's: fusedFace refuses a half with mode costs.
          Face.modeCosts = Face.modeCosts l,
          -- Left-biased with Face.spell, for modeCosts' reason: CR 700.2e's
          -- chooser chooses THAT half's modes.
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
          -- CR 709.4c: "each ability in the text box of each half", so a permission
          -- printed on either half survives into the combined view. No printed split
          -- card grants a CR 116.2 special action; the line is here for the reason
          -- its neighbours are -- a record UPDATE would otherwise keep the left
          -- half's silently.
          Face.specialActions = Face.specialActions l <> Face.specialActions r,
          -- CR 709.4c again, and CR 702.5a: an enchant ability IS an ability in a
          -- half's text box, so both halves' survive here -- and CR 702.5c says what
          -- a combined view carrying two of them means, which is
          -- foldEnchant's conjunction. Concatenated rather than
          -- left-biased for that reason, unlike the printed boxes below.
          Face.enchant = Face.enchant l <> Face.enchant r,
          -- The half that prints the box. Where exactly one does, the combined
          -- view has it (CR 709.4), which Parun.CardSpec's SplitBox group
          -- proves over synthetic cards carrying each box on the RIGHT half
          -- alone.
          --
          -- Where BOTH halves print one, no rule answers and the left bias is
          -- arbitrary:
          -- docs/synthetic-readings/which-half-of-a-split-card-answers-for-a-box-both-halves-have.md.
          -- Parun.CardSpec's "CR 709.4 the left half answers for a box both
          -- halves print or define" proves it for toughness, and its siblings
          -- there for loyalty, defense and starting intensity.
          --
          -- The power and toughness boxes are picked by definedBox rather than
          -- firstJust: the half whose characteristic-defining ability covers a
          -- box takes that box (CR 709.4c).
          Face.power = fmap Power.MkPower (fst powerBox),
          Face.toughness = fmap Toughness.MkToughness (fst toughnessBox),
          Face.loyalty = firstJust (Face.loyalty l) (Face.loyalty r),
          Face.defense = firstJust (Face.defense l) (Face.defense r),
          Face.startingIntensity = firstJust (Face.startingIntensity l) (Face.startingIntensity r),
          -- The same left bias, and vacuous today: CR 313.2 keeps a vanguard card in
          -- the command zone, so no vanguard has ever been printed with two faces
          -- for this to combine.
          Face.vanguard = firstJust (Face.vanguard l) (Face.vanguard r),
          -- CR 709.4c reaches this one: a characteristic-defining ability is an
          -- ability in the text box (CR 604.3), so the combined view has BOTH
          -- halves', one per box. Parun.CardSpec's SplitBox group proves
          -- disjoint boxes (*/2 // 2/*) on Synthetic Twinned Colossus //
          -- Synthetic Twinned Titan.
          --
          -- Two halves defining the SAME box is left-biased. No rule says
          -- otherwise: they tie in timestamp (CR 613.4a, CR 613.7a), neither
          -- depends on the other (CR 613.8a), and CR 613.7m's choice orders
          -- objects, not one object's abilities.
          -- docs/synthetic-readings/which-half-of-a-split-card-answers-for-a-box-both-halves-have.md.
          -- Parun.CardSpec's "CR 709.4 the left half answers for a box both
          -- halves print or define" proves it for power.
          Face.characteristicPT = case (snd powerBox, snd toughnessBox) of
            (Nothing, Nothing) -> Nothing
            -- CR 208.2's star stands in where one box has no ability behind it: the
            -- seed substitutes it into that box and leaves the box as it found it,
            -- number or star (Parun.Engine.Projection.View.seedCharacteristicPT).
            (p, t) -> Just CharacteristicPT.MkCharacteristicPT {CharacteristicPT.power = Maybe.fromMaybe Quantity.Star p, CharacteristicPT.toughness = Maybe.fromMaybe Quantity.Star t},
          -- CR 709.4c: a sentence bounding X is an ability in a half's text box, so
          -- the combined view has BOTH halves', and CR 702.102b hands the pair to a
          -- fused split spell. Concatenated rather than left-biased for that reason,
          -- unlike the printed boxes above: CR 101.2 makes each "can't" bind, so
          -- Parun.Engine.Cost.maximumX takes the least of them, which is the ceiling a
          -- fused cast is priced against. Reachable since fuse landed,
          -- CastingCosts.costReductions' reason.
          Face.maximumX = Face.maximumX l <> Face.maximumX r,
          -- The floor's side of the same sentence: each binds, so the greater.
          Face.minimumX = max (Face.minimumX l) (Face.minimumX r),
          Face.definedX = Face.definedX l Applicative.<|> Face.definedX r,
          Face.chosenPlayer = Face.chosenPlayer l Applicative.<|> Face.chosenPlayer r,
          -- CR 709.4c: "this spell can't be countered" is an ability in a
          -- half's text box (CR 113.6g), so the combined view has it if EITHER
          -- half prints it, and CR 702.102b hands that to a fused split spell.
          --
          -- Not `firstJust`: Counterable is the default a face printing nothing
          -- carries, so the first half's silence would read as an answer and
          -- drop the right half's clause.
          --
          -- No printing pairs fuse with the clause (Scryfall `keyword:fuse
          -- o:"can't be countered"`, 2026-09-01); Parun.CardSpec's "CR 709.4 a
          -- split card's characteristics are its two halves combined" proves
          -- the fold.
          --
          -- Conditions join as an Any; an unconditional half (Nothing) absorbs
          -- the other.
          Face.counterability = case (Face.counterability l, Face.counterability r) of
            (Counterability.CantBeCountered a, Counterability.CantBeCountered b) -> Counterability.CantBeCountered (Condition.Any <$> sequenceA [a, b])
            (Counterability.CantBeCountered a, Counterability.Counterable) -> Counterability.CantBeCountered a
            (Counterability.Counterable, other) -> other,
          -- CR 113.6g's other half, a per-half clause folded the same way: either
          -- half saying it can't be copied says it for the whole. No fuse printing
          -- carries it either.
          Face.copyability = max (Face.copyability l) (Face.copyability r)
          -- Face.spell is deliberately NOT merged: it stays the left half's,
          -- and nothing casts it. One half is on the stack for every ordinary
          -- cast (CR 709.3b), and CR 702.102's fuse builds its payload in
          -- `fusedFace` below.
        }

-- CR 709.4c / 604.3: one printed power or toughness box of a split card's
-- combined view, paired with the characteristic-defining ability that defines
-- it. `box` reads that box off a half and `slot` the same box's ability out of
-- a half's pair.
--
-- A half DEFINES a box when it declares a CDA and prints CR 208.2's star there
-- (Projection.seedCharacteristicPT substitutes into a star and nowhere else).
-- Such a half takes the box, overriding the other half's printed number (CR
-- 604.3). Where neither half does, the box travels with its own half's ability,
-- left first; substituting into a box that holds no star is the identity, so a
-- half declaring a CDA for a box it does not print may lose it unobservably.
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

-- CR 202.1b: "Some objects have no mana cost. This normally includes all land
-- cards." So Nothing is no mana cost at all, not a zero one, and two Nothings
-- stay Nothing. Either half present making the combined cost Just is this
-- function's own design choice, not something the rule states -- the symbol
-- lists are concatenated left to right, which is what CR 709.4b's "combined
-- mana costs" means for a pair of Maybes.
concatCosts :: Maybe ManaCost.ManaCost -> Maybe ManaCost.ManaCost -> Maybe ManaCost.ManaCost
concatCosts l r = case (l, r) of
  (Nothing, Nothing) -> Nothing
  _ -> Just (ManaCost.MkManaCost (costSymbols l <> costSymbols r))

-- concatCosts' shared halves: the symbol list of a printed cost, or none for a
-- face with no mana cost at all.
costSymbols :: Maybe ManaCost.ManaCost -> [ManaSymbol.ManaSymbol]
costSymbols = foldMap ManaCost.unwrap

-- CR 709.4c names the card types: "A split card has each card type specified on
-- either of its halves". The supertypes and subtypes come from CR 709.4 itself
-- -- "the characteristics of a split card are those of its two halves combined"
-- -- since a supertype or subtype is a characteristic (CR 109.3) and 709.4c does
-- not narrow the type line to its middle set.
unionTypeLines :: TypeLine.TypeLine -> TypeLine.TypeLine -> TypeLine.TypeLine
unionTypeLines l r =
  TypeLine.MkTypeLine
    { TypeLine.supertypes = Set.union (TypeLine.supertypes l) (TypeLine.supertypes r),
      TypeLine.types = Set.union (TypeLine.types l) (TypeLine.types r),
      TypeLine.subtypes = ListUtils.nubOrd (TypeLine.subtypes l <> TypeLine.subtypes r)
    }

-- Maybe's Alternative instance, read left to right: the left half's value if
-- it has one, the right half's (Just or Nothing) otherwise.
firstJust :: Maybe a -> Maybe a -> Maybe a
firstJust l r = Foldable.asum [l, r]

-- CR 709.3a: the faces a player may propose to cast. A LIST of options and
-- never a choice: which half is cast is the player's, so each is its own legal
-- action.
--
-- `combined` is deliberately not among them: CR 709.3a puts only the CHOSEN
-- half on the stack, so a cast is never priced or evaluated against the pair.
castableFaces :: Card.Card -> [Face.Face Card.Card]
castableFaces card = case Card.layout card of
  Layout.Normal -> [NonEmpty.head (Card.faces card)]
  Layout.Split -> NonEmpty.toList (Card.faces card)
  -- CR 709.3 reaches a Room unchanged. CR 709.5b's exception to CR 709.3b is
  -- about what the spell still HAS, not about what may be cast.
  Layout.Room -> NonEmpty.toList (Card.faces card)
  -- CR 710.1b puts the alternative characteristics out of reach of a cast
  -- entirely: they are used "only if the permanent is on the battlefield and only
  -- if the permanent is flipped", and a card being cast is neither. So a flip
  -- card offers its normal half and nothing else -- Normal's expression, where
  -- Adventure below offers both halves because CR 716.3 gives the caster a
  -- choice and CR 710 gives none.
  Layout.Flip -> [NonEmpty.head (Card.faces card)]
  -- CR 716.3: "As a player plays an adventurer card, the player chooses whether
  -- they play the card normally or as an Adventure." Both, for Split's reason:
  -- the choice is the player's, and offering each half as its own legal action
  -- is how the engine avoids making it. WHICH of them a given zone allows is not
  -- this function's question -- CR 716.3d's exile permission excludes the
  -- Adventure half, and Parun.Engine.Cast is where that is read.
  Layout.Adventure -> NonEmpty.toList (Card.faces card)
  -- CR 721.3: the caster chooses, and each offer is evaluated on its own
  -- characteristics alone (CR 721.3a).
  --
  -- Unlike CR 716.3d's Adventure, nothing narrows the list by zone: CR 721.3d
  -- shuffles a resolved Omen into its owner's library rather than exiling it
  -- (Parun.Engine.Resolve.finishSpell).
  Layout.Omen -> NonEmpty.toList (Card.faces card)
  -- CR 723.3: no cast using the alternative characteristics. The inset half is
  -- reached only as the copy CR 723.3c mints, which has its own one-faced
  -- printing and so comes back through the Normal arm above.
  Layout.Preparation -> [NonEmpty.head (Card.faces card)]
  -- CR 712.8: the front face always, and the BACK face as a second option
  -- exactly when the front prints an ability allowing the card to be cast
  -- transformed or converted (CR 712.8d): CR 702.162a's more than meets the
  -- eye, or CR 702.146a's disturb.
  --
  -- Parun.Engine.Cast.castableSpells gates each on its own (CR 712.8c),
  -- Parun.Engine.Cost.candidateCostsFor prices the second at its rule's cost,
  -- and `enteringFace` below carries the chosen face onto the battlefield (CR
  -- 712.10). A reader who cannot pay that cost cannot have it (`convertedFace`
  -- below; CR 118.9a, Parun.Engine.Resolve.Effect.offerCast).
  --
  -- Read off the front face's PRINTED keywords, this being a function of the
  -- card alone; every cast road reads Parun.Engine.Cast.castableFacesFor, which
  -- answers from the keywords that face HAS where the card lies
  -- (convertedFaceGiven), so a granted ability counts.
  --
  -- An effect allowing the card to be cast "transformed" does not come through
  -- this list: it names the face itself, with `backFace` below (CR 310.12b).
  Layout.Transforming -> NonEmpty.head (Card.faces card) : Maybe.maybeToList (convertedFace card)
  -- CR 712.8b: the caster chooses the face, and each offer is evaluated on its
  -- own (CR 712.8c).
  --
  -- A LAND face is among them, and needs no arm of its own to stay uncastable:
  -- it has no mana cost (CR 202.1b), which CR 118.6 makes unpayable, so
  -- Parun.Engine.Cost.canPay drops it. PLAYING such a face (CR 712.9) is
  -- landFaces below.
  Layout.ModalDoubleFaced -> NonEmpty.toList (Card.faces card)
  -- CR 713.5a, which is this layout's own sentence and needs no reading from the
  -- two above: "While a meld card is outside the game or in a zone other than the
  -- battlefield, it has only the characteristics of its front face." So there is one face to offer, and no
  -- back face a cast could reach -- CR 712.8a's "transformed" cast and CR
  -- 713.1c's refusal to transform both land on `backFace` and `turnedOver`
  -- below, and both answer Nothing for this layout.
  Layout.Meld {} -> [NonEmpty.head (Card.faces card)]

-- CR 702.102: the ONE face a fused split spell has, and Nothing for every card
-- that cannot be fused. Not in `castableFaces` above, because rule 702.102a
-- states a zone, the hand, that this function cannot see, so a caller that has
-- the zone offers it: Parun.Engine.Cast.castableSpells for the ordinary action,
-- and Parun.Engine.Resolve.Effect.offerCast for a permission an effect grants
-- (the scenario
-- data/scenarios/investigate/cr-702-102a-an-offered-cast-from-a-hand-offers-the-fused-spell-beside-both-halves.json).
--
-- Built on `combined` (CR 702.102b, 709.4d), so the name, the type line, the
-- keywords and rule 702.102c's mana cost arrive already right.
--
-- What `combined` does NOT carry is the payload: merge2 leaves Face.spell as
-- the left half's because CR 709.3b puts one half on the stack. fuseSpells
-- below follows the left half's instructions and then the right's (CR
-- 702.102d).
--
-- The view of ANY split card, asking nothing of its keywords: whether the card has
-- fuse is a question about where it lies (rule 702.102a's hand), asked through the
-- CR 613 projection by the two callers that offer the cast, so a fuse an effect
-- GRANTS to a card in a hand is seen there (Parun.CastRestrictionSpec's "CR
-- 702.102a a fuse granted to a card in a hand offers the fused cast"). Once cast,
-- the spell is fused whatever it has on the stack, which is why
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
-- through its slots. Parun.CastRestrictionSpec's "CR 702.102d a fused cast with
-- a modal half runs the chosen mode and then the right half" proves a modal
-- half.
--
-- NOTHING where two halves' slot names collide, since Map.union would silently
-- drop one half's slot and leave its effects pointing at the other half's
-- target. Parun.CardSpec's fuse lint holds every corpus card to distinct names.
-- An untargeted repeat merges as its clauses twice.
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
  pure (Modal.Type.MkModal (Seq.fromList merged) (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory Seq.empty)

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

-- The mode with nothing in it, mergeDisjointModes' identity.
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

-- The back face of a nonmodal transforming card whose FRONT face prints an
-- ability that allows it to be cast "transformed" or "converted" (CR 712.8d):
-- CR 702.162a's more than meets the eye or CR 702.146a's disturb. Nothing for
-- every other card. The ZONE is not asked here:
-- Parun.Engine.Cost.candidateCostsGiven offers disturb's cost in a graveyard
-- alone, and Parun.Engine.Cast.permitsCastFromGraveyard turns rule 702.146a
-- into the CR 601.3 permission.
--
-- The only route to this face is paying that ability's alternative cost, so
-- Parun.Engine.Cost.candidateCostsFor REPLACES the zone's candidates with it,
-- and an effect offering a cast under an alternative of its own cannot reach it
-- (CR 118.9a, Parun.Engine.Resolve.Effect.offerCast):
-- data/scenarios/investigate/cr-118-9a-a-free-offer-does-not-also-offer-the-converted-face.json
-- is the proof.
convertedFace :: Card.Card -> Maybe (Face.Face Card.Card)
convertedFace card = convertedFaceGiven (Face.keywordSet (frontFace card)) card

-- convertedFace with the FRONT face's keywords supplied by the caller, which is
-- how a reader holding the board asks it of the keywords that face HAS where the
-- card lies (Parun.Engine.Cost.frontFaceKeywords) rather than the printed ones,
-- so a disturb an effect grants counts (CR 613.1f).
convertedFaceGiven :: Set.Set Keyword.Type.Keyword -> Card.Card -> Maybe (Face.Face Card.Card)
convertedFaceGiven front card = case Card.layout card of
  Layout.Transforming
    | not (Foldable.null (Keyword.moreThanMeetsTheEyeCosts front)) || not (Foldable.null (Keyword.disturbCosts front)) ->
        backFace card
  _ -> Nothing

-- CR 305.1 / 712.9: the faces of this card a player may PLAY as a land, each
-- its own legal action, paired with the name the play carries: a chosen face is
-- named, for CR 712.9's "with that face up", while the default view is not a
-- chosen face, nor for CR 709.4's split card any single face's name. See
-- Parun.Types.Action's Play.
--
-- Filtered to lands here, so the caller does not ask again. Prohibitions and CR
-- 305.2's allowance are Parun.Engine.Action's.
landFaces :: Card.Card -> [(Maybe CardName.CardName, Face.Face Card.Card)]
landFaces card =
  let -- CR 712.6a's default view, which every layout but the modal one plays as:
      -- a card with one face plays as that face, and CR 709.4's split card has no
      -- printing whose halves are lands, so nothing here can tell the combined
      -- view from a chosen half.
      byDefault = [(Nothing, combined card)]
      named face = (Just (Face.name face), face)
      offered = case Card.layout card of
        Layout.Normal -> byDefault
        Layout.Split -> byDefault
        -- CR 709.5 names a Room among the split cards that are "permanent
        -- cards", and every printing's shared type line reads
        -- "Enchantment - Room", so the filter below drops the pair whichever
        -- view is offered. That last clause is a fact about the pool and not
        -- something the rule requires (see hasSharedTypeLine below); a Room with
        -- a land in its type line would want the arm castableFaces has.
        Layout.Room -> byDefault
        -- CR 710.2 leaves a flip card in a hand showing only its normal
        -- characteristics, so the default view is what a player would play as a
        -- land. No flip card prints a land face (Scryfall: layout:flip t:land is
        -- empty), so the filter below drops the pair either way.
        Layout.Flip -> byDefault
        Layout.Adventure -> byDefault
        -- CR 721.4 leaves an omen card in a hand showing only its normal
        -- characteristics, exactly as CR 716.4 does an adventurer card, so the
        -- default view is what a player would play as a land. No omen card prints
        -- a land face -- CR 721.2's inset frame holds a spell -- so the filter
        -- below drops the pair either way.
        Layout.Omen -> byDefault
        -- CR 723.4 leaves a preparation card in a hand showing only its normal
        -- characteristics, as CR 716.4 and CR 721.4 do their layouts, so the default
        -- view is what a player would play as a land. No preparation card prints a
        -- land face -- CR 723.2's inset frame holds a spell -- so the filter below
        -- drops the pair either way.
        Layout.Preparation -> byDefault
        -- CR 712.6a again, and CR 712.9 names the MODAL kind alone: a nonmodal
        -- double-faced card in a hand is only its front face, so a back face that
        -- is a land is not something its controller may elect to play. Westvale
        -- Abbey // Ormendahl, Profane Prince is the shape that makes the arm say
        -- something -- a land front over a creature back, played as the front
        -- face like any other land.
        Layout.Transforming -> byDefault
        Layout.ModalDoubleFaced -> fmap named (NonEmpty.toList (Card.faces card))
        -- CR 712.9 names the MODAL kind alone, and a meld card is not it (CR
        -- 713.1 does not count it double-faced at all). The default view is the one
        -- face anyway, so Hanweir Battlements is played as the land it prints
        -- exactly as Radiant Fountain is.
        Layout.Meld {} -> byDefault
   in filter (isLand . snd) offered

-- CR 712.11b: a double-faced card instructed onto the battlefield with an
-- instant or sorcery face up stays in its current zone. True when this card is
-- one the instruction does nothing to, by its front face (CR 712.11).
-- Parun.Engine.Event.Move.changeZoneEntering is the one door it gates; CR
-- 712.9's land play is a special action, not such an instruction.
--
-- False for every other layout. A nonmodal double-faced card's front face is
-- `combined`, which the same door's CR 400.4a refusal already reads; its back
-- face is reached only by CR 712.11a's "transformed" wording, whose own refusal
-- reads `backFace` and `isDoubleFaced`.
staysWhenPutOntoBattlefield :: Card.Card -> Bool
staysWhenPutOntoBattlefield card = case Card.layout card of
  Layout.Normal -> False
  Layout.Split -> False
  Layout.Room -> False
  Layout.Flip -> False
  Layout.Adventure -> False
  Layout.Omen -> False
  Layout.Preparation -> False
  Layout.Transforming -> False
  Layout.ModalDoubleFaced -> not (isPermanent (NonEmpty.head (Card.faces card)))
  -- CR 712.11b is written about a double-faced card, which a meld card is not
  -- (CR 713.1). Every meld card in the pool prints a permanent face, so the
  -- rule would have nothing to turn away here even if it did reach.
  Layout.Meld {} -> False

-- CR 712.6a / 712.8: the FRONT face of a card, the first by the ordering
-- Parun.Types.Layout's Transforming and ModalDoubleFaced document. Not
-- `combined`: a split card's combined view (CR 709.4) and its first half
-- differ.
frontFace :: Card.Card -> Face.Face Card.Card
frontFace = NonEmpty.head . Card.faces

-- CR 712.1 / 712.8a: the BACK face of a double-faced card, whose
-- characteristics a spell cast "transformed" has (CR 712.6b, CR 712.6e).
-- Nothing for every layout that has no back face (CR 712.11a), so an offer to
-- cast such a card transformed offers nothing.
--
-- The successor of the front face, as `turnedOver` answers for a permanent
-- already showing one.
backFace :: Card.Card -> Maybe (Face.Face Card.Card)
backFace card =
  let successor = case NonEmpty.tail (Card.faces card) of
        [] -> Nothing
        next : _ -> Just next
   in case Card.layout card of
        Layout.Normal -> Nothing
        Layout.Split -> Nothing
        -- A Room's halves are not faces of a double-faced card: CR 712.1 lists
        -- the kinds and a shared type line is not among them, so CR 712.11a's
        -- "a card that isn't a double-faced card ... stays in its current zone"
        -- is the answer, and Nothing is how this function says it.
        Layout.Room -> Nothing
        -- CR 710.1's last sentence is what keeps a flip card off this list:
        -- "the back of a flip card is the normal Magic card back", so it is not
        -- one of CR 712.1's double-faced cards and has no back face at all. Its
        -- second set of characteristics is printed upside down on the SAME face
        -- (CR 710.1b), and `flippedFace` above is where that one is read.
        Layout.Flip -> Nothing
        Layout.Adventure -> Nothing
        Layout.Omen -> Nothing
        -- CR 723.1's two-part frame is printed on one side, so CR 712.1 does not
        -- count a preparation card among the double-faced cards and CR 712.11a's
        -- "a card that isn't a double-faced card ... stays in its current zone" is
        -- the answer, as it is for a Room and a flip card above.
        Layout.Preparation -> Nothing
        Layout.Transforming -> successor
        -- CR 712.8a and CR 712.7 cover the modal kind too.
        --
        -- NOT how a modal double-faced card's back face is ordinarily reached:
        -- CR 712.8b makes that the caster's choice (`castableFaces` above).
        --
        -- No printing reaches this arm. CR 310.12b's defeated Siege is never
        -- modal, and every card with CR 702.162a's keyword is a nonmodal
        -- transforming card (Scryfall `keyword:"More Than Meets the Eye"`,
        -- 2026-08-28).
        Layout.ModalDoubleFaced -> successor
        -- CR 713.1b: the back face of a meld card determines nothing off a
        -- melded permanent, and parun stores none (Parun.Types.Layout's Meld
        -- arm).
        --
        -- CR 712.11a's "transformed" rider reads this same answer: a meld card
        -- is not a double-faced card (CR 713.1), so it stays in its current
        -- zone.
        -- data/scenarios/meld/cr-712-11a-a-meld-card-returned-transformed-stays-in-the-graveyard.json
        -- is the proof.
        Layout.Meld {} -> Nothing

-- CR 701.27a: which face a transform leaves up, by NAME, the form Object.face
-- stores. Takes the face the permanent shows now (Nothing being its front face,
-- CR 712.6c). Nothing wherever the rules say nothing happens instead:
--
-- - CR 701.27d / 712.7: a layout that is not a double-faced card, either kind
--   of which can transform. A Clone that copied a double-faced permanent is not
--   one, and falls out of the layout being read off the object's stored card
--   rather than off the projection.
-- - CR 701.27e: the face this would land on is an instant or sorcery.
--   data/scenarios/modal-double-faced's
--   cr-701-27e-a-creature-whose-back-face-is-an-instant-does-not-transform
--   proves it.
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
  -- CR 701.27d / 712.7: a Room is not represented by a double-faced token or a
  -- double-faced card, so an instruction to transform one does nothing. Its two
  -- halves are both on the front, which is what a shared type line means.
  Layout.Room -> Nothing
  -- CR 701.27d / 712.7 again, and CR 710.1's normal Magic card back is why a
  -- flip card is not represented by a double-faced card: an instruction to
  -- transform one does nothing. Flipping is a different act entirely -- a change
  -- of status (CR 110.5, CR 710.2) rather than a turn -- and
  -- Parun.Engine.Game.flipsOver is what answers for it.
  Layout.Flip -> Nothing
  Layout.Adventure -> Nothing
  Layout.Omen -> Nothing
  -- CR 701.27d / 712.7 again: a preparation card is not represented by a
  -- double-faced card, so an instruction to transform one does nothing.
  -- Becoming prepared is not a turn either -- CR 723.3a makes it a
  -- designation, which Parun.Engine.Prepare writes.
  Layout.Preparation -> Nothing
  Layout.Transforming -> nextFace mName card
  Layout.ModalDoubleFaced -> nextFace mName card
  -- CR 713.1c: "Meld cards cannot be transformed or converted. Any instructions
  -- to do so are ignored." CR 712.7 says it again from the permanent's side,
  -- since a meld card is not a double-faced card (CR 713.1). Its back face is
  -- half of the combined face (CR 713.1b), not a face to turn over onto.
  Layout.Meld {} -> Nothing

-- turnedOver's rotation, for the two layouts CR 712.7 lets a permanent turn
-- over. Shared rather than written twice because the two differ about which
-- face is live and about which faces may be cast, and about this not at all:
-- "its other face" is one sentence (CR 701.27a) and reads the same whichever
-- kind of double-faced card is turning.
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
        next : _ -> if isInstant next || isSorcery next then Nothing else Just (Face.name next)

-- CR 712.10: takes the face the SPELL showed on the stack (Object.face) and
-- answers the half that survives the move onto the battlefield. A double-faced
-- permanent then shows it; a Room spends it on an unlocked DESIGNATION (CR
-- 709.5d), hasSharedTypeLine telling the two apart in
-- Parun.Engine.Event.Core.changeZoneWithCause.
--
-- Nothing for every layout neither rule names: the resolving spell becomes a
-- new object (CR 400.7), and dropping the face is what gives a split card its
-- combined characteristics and an adventurer card its normal ones (CR 709.4, CR
-- 716.4).
enteringFace :: Card.Card -> Maybe CardName.CardName -> Maybe CardName.CardName
enteringFace card shown = case Card.layout card of
  Layout.Normal -> Nothing
  Layout.Split -> Nothing
  -- CR 709.5d: the half the spell showed has to survive the move.
  -- Parun.Engine.Event.Core.changeZoneWithCause spends it on
  -- Object.unlockedHalves rather than on Object.face, gated by
  -- hasSharedTypeLine below, since a Room shows both halves at once (CR
  -- 709.5c).
  Layout.Room -> shown
  -- CR 710.2 gives a flip card only its normal characteristics wherever it is
  -- not a flipped permanent, and only the normal half was ever castable
  -- (castableFaces above), so there is no half for this move to carry. CR
  -- 110.5b is the rest of it: the permanent enters unflipped.
  Layout.Flip -> Nothing
  Layout.Adventure -> Nothing
  -- CR 721.4's "in every zone except the stack" is CR 716.4's claim again, and an
  -- Omen never becomes a permanent at all -- CR 721.3d shuffles it into its
  -- owner's library as it resolves -- so no chosen face survives the move.
  Layout.Omen -> Nothing
  -- CR 723.4 gives a preparation card only its normal characteristics in every
  -- zone, and only the normal half was ever castable (castableFaces above), so
  -- there is no half for this move to carry.
  Layout.Preparation -> Nothing
  -- CR 712.8 casts one with its front face up, so for an ordinary cast `shown`
  -- IS the front face and CR 712.6c would resolve Nothing to that same face.
  -- The two answers part where CR 712.8a's cast does put a back face on the
  -- stack. Both of that rule's wordings reach it: "transformed", which CR
  -- 310.12b's defeated Siege reaches (data/scenarios/battle's "CR 310.12b /
  -- 118.9 / 712.8a she may then cast it TRANSFORMED and FREE" is the proof),
  -- and "converted", which CR 702.162a's more than meets the eye reaches
  -- (data/scenarios/transform/cr-702-162a-712-8a-ratchet-cast-converted-costs-1-w-and-arrives-with-its-back-face-up.json
  -- is the proof).
  Layout.Transforming -> shown
  -- The arm CR 712.10 is written for in this pool: CR 712.8b let the caster
  -- choose either face, so the face that was up on the stack is genuinely a
  -- choice and dropping it would put the OTHER face's permanent onto the
  -- battlefield.
  Layout.ModalDoubleFaced -> shown
  -- A meld card is not double-faced (CR 713.1) and has only its front face on
  -- the stack (CR 713.5a), so there is no chosen face to carry. CR 701.42a's
  -- melded permanent does not come through here: it arrives as one object (CR
  -- 713.6).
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
  -- The live face, which for a Room permanent is roomFace's subtracted view: CR
  -- 709.5 takes a locked half's MANA COST away along with its name and rules
  -- text, so the mana value of a Room with one door open is that door's alone.
  -- CR 712.6d's exception is written about a nonmodal double-faced permanent and
  -- reaches nothing here.
  Layout.Room -> live
  -- The live face, which for a flipped permanent is `flippedFace` above --
  -- already carrying the NORMAL half's mana cost, which is CR 710.1c's "a flip
  -- card's color and mana cost don't change if the permanent is flipped". So
  -- this arm needs no exception of CR 712.6d's shape: the swap kept the cost
  -- rather than replacing it, and mana value falls out of it (CR 202.3).
  Layout.Flip -> live
  Layout.Adventure -> live
  Layout.Omen -> live
  Layout.Preparation -> live
  Layout.Transforming -> NonEmpty.head (Card.faces card)
  -- The live face, and NOT the front one: CR 712.6d's mana-value exception is
  -- written about a nonmodal double-faced permanent alone, and CR 712.6e states
  -- the modal rule with no exception at all -- "While a modal double-faced spell
  -- is on the stack or a modal double-faced permanent is on the battlefield, it
  -- has only the characteristics of the face that's up." Mana cost is a
  -- characteristic (CR 109.3) and mana value derives from it (CR 202.3), so the
  -- face that's up is where it is read from.
  Layout.ModalDoubleFaced -> live
  -- The live face, there being one. What reaches this arm is a meld CARD that
  -- is not part of a melded permanent (CR 713.1b, CR 713.5a); the melded
  -- permanent's sum (CR 202.3c, CR 713.5c) is
  -- Parun.Engine.Game.manaCostFacesOf's.
  Layout.Meld {} -> live

-- CR 709.5: does this card have a SHARED TYPE LINE, as a Room does? The two
-- static abilities that subtract a locked half (roomFace below), the
-- designations and the unlock cost all hang off it.
--
-- Not `isRoom`: "Room" is the SUBTYPE the printings happen to share (CR 205.3),
-- and nothing in the rule requires it.
hasSharedTypeLine :: Card.Card -> Bool
hasSharedTypeLine card = case Card.layout card of
  Layout.Normal -> False
  Layout.Split -> False
  Layout.Room -> True
  -- CR 710.1's two-part frame is not CR 709.5's shared type line: each half of a
  -- flip card prints a type line of its own (CR 710.1a / 710.1b), and the
  -- alternative one applies instead of the normal one rather than alongside it.
  Layout.Flip -> False
  Layout.Adventure -> False
  Layout.Omen -> False
  -- CR 723.1's inset frame is not CR 709.5's shared type line, for the reason
  -- CR 716.1's and CR 721.1's are not: the inset half prints a type line of its
  -- own, and CR 723.4 keeps it out of every zone's reading of the card.
  Layout.Preparation -> False
  Layout.Transforming -> False
  Layout.ModalDoubleFaced -> False
  -- CR 709.5's shared type line belongs to a split card, and a meld card's two
  -- sides are two sides (CR 713.1), not two halves of one printed line.
  Layout.Meld {} -> False

-- CR 712.1: is this a double-faced card -- nonmodal or modal. A meld card is not
-- one (CR 713.1). A layout read; CR 712.11a, 712.13 and 731.2j are its readers,
-- and Parun.Engine.Game.isDoubleFacedCard's Filter.IsDoubleFaced.
isDoubleFaced :: Card.Card -> Bool
isDoubleFaced card = case Card.layout card of
  Layout.Normal -> False
  Layout.Split -> False
  Layout.Room -> False
  Layout.Flip -> False
  Layout.Adventure -> False
  Layout.Omen -> False
  Layout.Preparation -> False
  Layout.Transforming -> True
  Layout.ModalDoubleFaced -> True
  Layout.Meld {} -> False

-- CR 731.2i / 707.8a: this card as the one face it shows, `shown` (Nothing for
-- its front), for a token copying a merged permanent it tops, since a merged
-- permanent is not a double-faced permanent. A card that is not double-faced is
-- itself.
singleFacedAt :: Maybe CardName.CardName -> Card.Card -> Card.Card
singleFacedAt shown card
  | isDoubleFaced card = card {Card.layout = Layout.Normal, Card.faces = NonEmpty.singleton (Maybe.fromMaybe (frontFace card) (shown >>= (\x -> faceNamed x card)))}
  | otherwise = card

-- CR 712.13 / 713.7: can a permanent this card represents never be turned face
-- down -- a double-faced card, or a meld card, which CR 713.7 names apart now
-- that CR 713.1 does not count it double-faced.
refusesFaceDown :: Card.Card -> Bool
refusesFaceDown card = case Card.layout card of
  Layout.Normal -> False
  Layout.Split -> False
  Layout.Room -> False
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
-- unsubtractable. faceDownFace above is substituted at the same seam
-- (Parun.Engine.Game.faceOf).
--
-- The type line survives a locked half: CR 709.5 subtracts the name, the mana
-- cost and the rules text, and nothing else, so a Room with both doors locked
-- is still an Enchantment Room (CR 709.5a).
--
-- parun stores that shared line on every face rather than once, so what holds the
-- copies to being copies is a corpus lint -- Parun.EffectLintSpec's "CR 709.5a a Room's
-- faces agree on their shared type line". Without it unionTypeLines above would
-- merge two disagreeing halves into a line neither prints.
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

-- CR 709.5c: the halves of this Room permanent that ARE unlocked -- the halves
-- roomFace above keeps whole, in printed order. Parun.Engine.Room.lockedHalves is
-- its complement, and asks the object rather than a designation set because its
-- caller needs the object anyway.
unlockedFaces :: Set.Set RoomHalf.RoomHalf -> Card.Card -> [Face.Face Card.Card]
unlockedFaces unlocked card = fmap snd (filter fst (NonEmpty.toList (withOpenness unlocked card)))

-- CR 709.5c: each half of the card beside whether its designation is among
-- `unlocked`, in printed order -- the first half is the left one. A face past
-- the second has no position CR 709.5c names, so it is never unlocked.
withOpenness :: Set.Set RoomHalf.RoomHalf -> Card.Card -> NonEmpty.NonEmpty (Bool, Face.Face Card.Card)
withOpenness unlocked card =
  NonEmpty.zipWith
    (\position face -> (maybe False (\x -> Set.member x unlocked) position, face))
    (NonEmpty.prependList (fmap Just [minBound .. maxBound]) (NonEmpty.repeat Nothing))
    (Card.faces card)

-- CR 709.5c: the positions of this card's halves NOT among `unlocked` -- the
-- locked ones, withOpenness above's other answer read by position.
lockedPositions :: Set.Set RoomHalf.RoomHalf -> Card.Card -> Set.Set RoomHalf.RoomHalf
lockedPositions unlocked card =
  Set.fromList
    (fmap fst (filter (\(position, _) -> not (Set.member position unlocked)) (zip [minBound .. maxBound] (NonEmpty.toList (Card.faces card)))))

-- CR 709.5c: the name of the half at `position` on this card, halfPositionOf
-- below's inverse. Nothing for a card with no face there.
halfNameAt :: RoomHalf.RoomHalf -> Card.Card -> Maybe CardName.CardName
halfNameAt position card =
  Maybe.listToMaybe
    (fmap (\(_, face) -> Face.name face) (filter (\(at, _) -> at == position) (zip [minBound .. maxBound] (NonEmpty.toList (Card.faces card)))))

-- CR 709.5c: the position of the half named `name` on this card, which is how
-- an unlock or a lock -- chosen by the half's name (CR 709.4a) -- becomes a
-- designation. Nothing for a name that is no half the card positions.
halfPositionOf :: CardName.CardName -> Card.Card -> Maybe RoomHalf.RoomHalf
halfPositionOf name card =
  Maybe.listToMaybe
    (fmap fst (filter (\(_, face) -> Face.name face == name) (zip [minBound .. maxBound] (NonEmpty.toList (Card.faces card)))))

-- CR 709.4a / 709.5: the names a Room permanent has -- one per UNLOCKED door,
-- since the shared type line's static abilities take a locked half's name away.
-- None with both doors shut, which is CR 708.2a's "no name" read off a different
-- rule: an empty set, and never the empty name Face.name has to fall back on.
roomNames :: Set.Set RoomHalf.RoomHalf -> Card.Card -> Set.Set CardName.CardName
roomNames unlocked card = Set.fromList (fmap Face.name (unlockedFaces unlocked card))

-- roomFace's per-half half: one LOCKED half of a Room, emptied of the name,
-- mana cost and rules text (CR 709.5).
--
-- Written out field by field, so that a field added to Parun.Types.Face has to
-- be DECIDED here rather than defaulting to the printed half's.
--
-- Face.spell is emptied though nothing reads it: merge2 keeps the LEFT half's
-- spell unconditionally, so a locked left half would otherwise donate its text.
-- Face.counterability is that half's rules text too (CR 113.6g).
subtractHalf :: Face.Face Card.Card -> Face.Face Card.Card
subtractHalf face =
  face
    { Face.name = CardName.MkCardName Text.empty,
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

-- The face of this card with the given name, if it has one. A name is what
-- survives in a recorded answer; Card.faces is printed order and carries no
-- identity.
--
-- The FIRST match, so a hit is unique only where a card's face names are
-- pairwise distinct, which the corpus lint in Parun.EffectLintSpec holds. Two
-- halves sharing a name would unlock (halfPositionOf) and fire (CR 709.5h) the
-- wrong door.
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

-- The union of every mode's target slots, plus the enchant slot. CR 303.4a: an
-- Aura spell's target is defined by its enchant ability rather than by a mode,
-- and merging here is what puts that slot in front of Cast's prompt and
-- Resolve's CR 608.2b re-validation without either learning what an Aura is.
--
-- Union is left-biased, and the CardSpec lint holds that no mode declares this
-- slot name, so the bias is never exercised.
allTargetSlots :: Face.Face Card.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
allTargetSlots face = Map.union (enchantSlotMap face) (Modal.allTargetSlots (Face.spell face))

-- CR 608.2c/700.2: the CHOSEN modes only, each with the instance naming which
-- mode and which occurrence of it, in printed order -- the Seq is kept sorted by
-- the casting path. Out-of-range indices contribute nothing (total via
-- Seq.lookup). Modes rather than a flat effect list, for the reason
-- Modal.chosenModes gives: the mode is the unit CR 700.2c scopes targets to,
-- and it holds the clauses CR 603.5's "may" covers.
chosenModes :: Seq.Seq ModeIndex.ModeIndex -> Face.Face Card.Card -> [(ModeInstance.ModeInstance, Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card))]
chosenModes chosen face = Modal.chosenModes chosen (Face.spell face)

-- CR 601.2c/700.2c: the target slots of the CHOSEN modes only (union), plus
-- the card's enchant slot (CR 303.4a) if it has one. Only these slots are
-- prompted at cast and re-validated at CR 608.2b.
modesTargetSlots :: Seq.Seq ModeIndex.ModeIndex -> Face.Face Card.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
modesTargetSlots chosen face = modesTargetSlotsGiven (Face.enchant face) False chosen face

-- modesTargetSlots with the enchant INSTANCES handed in rather than read off
-- the printed face: an object's projection holds them (CR 613.1f), granted ones
-- included (Modification.GainEnchant, CR 702.103b's bestow). A caller that HAS
-- an object takes this one, so that CR 601.2c's prompt and CR 608.2b's re-check
-- judge a granted enchant ability.
--
-- The MUTATING flag rides beside them: CR 702.140a's target is the spell's only
-- if CR 601.2b's announcement settled on the mutate candidate. No card carries
-- both keywords, so the union needs no order between them.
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

-- CR 304.1: an instant is castable whenever its controller has priority. The
-- timing classification, shaped like isPermanent.
isInstant :: Face.Face Card.Card -> Bool
isInstant f = Set.member CardType.Instant (TypeLine.types (Face.typeLine f))

-- CR 307.1: a sorcery is cast only in a main phase of its controller's own
-- turn. The other half of the timing classification isInstant is.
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

-- The classification resolution dispatches on (CR 608.3). This is the whole
-- reason the engine never needs to know WHICH card is resolving.
isPermanent :: Face.Face Card.Card -> Bool
isPermanent f = Foldable.any isPermanentType (Set.toList (TypeLine.types (Face.typeLine f)))

-- CR 205.3h / 303.4: is this face an Aura? A SUBTYPE read off the printed type
-- line, the same kind of closed-half classification isPermanent is -- NOT a
-- case on the card's identity. Parun.Engine.Stack dispatches on it, which is the
-- one place an Aura differs from any other enchantment by a rule.
isAura :: Face.Face Card.Card -> Bool
isAura f = Foldable.elem Subtype.Aura (TypeLine.subtypes (Face.typeLine f))

-- CR 205.3k: is this face the ADVENTURE half of an adventurer card? A subtype
-- and not a position: "was this spell cast as an Adventure" (CR 716.3d) is
-- about the object on the stack, not the card's layout.
isAdventure :: Face.Face Card.Card -> Bool
isAdventure f = Foldable.elem Subtype.Adventure (TypeLine.subtypes (Face.typeLine f))

-- CR 205.3k: is this face the OMEN half of an omen card? isAdventure's reading
-- one rule section over, and for the same reason -- CR 721.3b puts one named face
-- on the stack, and CR 721.3d asks of the face already chosen whether the spell
-- resolving is an Omen. Parun.Engine.Resolve.finishSpell is the one reader, and
-- data/scenarios/omen/cr-721-3d-the-resolved-omen-creates-the-token-and-is-shuffled-into-its-owner-s-library.json
-- is what proves it.
isOmen :: Face.Face Card.Card -> Bool
isOmen f = Foldable.elem Subtype.Omen (TypeLine.subtypes (Face.typeLine f))

-- CR 303.4a: the slot an Aura spell's required target is bound under. A genuine
-- target, so it lives in the ordinary target namespace rather than among
-- Parun.Engine.Binding's reserved names. The CardSpec lint holds that no mode
-- declares this name, which is what makes the merge above collision-free.
enchantSlot :: SlotName.SlotName
enchantSlot = SlotName.MkSlotName (Text.pack "enchant")

-- CR 702.140a: the slot a mutating creature spell's required target is bound
-- under, enchantSlot's shape above and for its reasons -- a genuine target in
-- the ordinary namespace, held collision-free by the same CardSpec lint that no
-- mode declares this name. Parun.CardSpec's "the lint itself catches two modes
-- declaring one slot name" is where that lint is held to it, on a spell mode
-- misauthored onto this very name.
mutateSlot :: SlotName.SlotName
mutateSlot = SlotName.MkSlotName (Text.pack "mutate")

-- CR 702.140a's target slot as a one-entry map, empty unless CR 601.2b's
-- announcement settled on the mutate candidate
-- (Parun.Engine.Cast.stampMutating, read here as Object.mutating). One slot
-- however many mutate abilities the face prints, the rule's own
-- (Parun.Engine.Keyword.mutateTarget) rather than any instance's.
mutateSlotMapGiven :: Bool -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
mutateSlotMapGiven mutating = if mutating then Map.singleton mutateSlot Keyword.mutateTarget else Map.empty

-- CR 303.4a / 702.5a: the enchant abilities' target slot as a one-entry map,
-- empty for every non-Aura. ONE slot however many instances the face has (CR
-- 702.5c, foldEnchant below). The printed reading is for the gates in
-- Parun.Engine.Cast that ask once for the whole spell, before stampBestowed
-- (entwineOffer and castProposed's mode gate); CR 601.2c's castability gate
-- asks per candidate and takes the projected reading below.
enchantSlotMap :: Face.Face Card.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
enchantSlotMap = enchantSlotMapGiven . Face.enchant

-- enchantSlotMap over the instances themselves, so a PROJECTED list reaches the
-- same fold a printed one does; see modesTargetSlotsGiven above.
enchantSlotMapGiven :: [TargetSlot.TargetSlot] -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
enchantSlotMapGiven enchants = case foldEnchant enchants of
  Nothing -> Map.empty
  Just slot -> Map.singleton enchantSlot slot

-- CR 702.5c: the ONE target slot every reader of an enchant ability gets, so CR
-- 601.2c's target legality (Parun.Engine.Cast), CR 303.4c's re-check
-- (Parun.Engine.Sba.fallsOff) and CR 701.3a's attach
-- (Parun.Engine.Attach.attachmentFor) cannot disagree. Nothing for a face with
-- no enchant ability.
--
-- The conjunction is Filter.And. A slot with no Filter contributes no conjunct
-- rather than an empty one, which keeps a lone bare "enchant creature" folding
-- to ITSELF: Sba.stillLegalEnchant's fast arm matches on exactly that shape.
--
-- The POOL is their intersection (poolMeet below). A record update over the
-- first instance's slot, so its CR 115.6 requirement rides along.
-- data/scenarios/aura's "CR 702.5c enchant permanent then enchant creature
-- offers no land" proves the pool is not the first instance's.
--
-- Over the instances rather than a face, so that PRINTED and GRANTED ones
-- (Modification.GainEnchant, CR 702.103b's bestow) conjoin alike.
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
              -- A fence rather than a proven arm: the lint poolMeet names keeps
              -- every card off it, so no test observes it.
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
-- Read off each pool's own note. A graveyard pool nests only under the SAME
-- ZoneScope, a wider scope's subset being left unanswered, and anything unlisted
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
