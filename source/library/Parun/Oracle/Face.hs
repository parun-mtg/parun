{-# LANGUAGE Safe #-}

-- Faces as Oracle text describes them where a card holds one, a token's
-- (CR 111.4), and the face that holds nothing a renderer has not read.
module Parun.Oracle.Face where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Filter as Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine

-- | A token's characteristics as the instruction creating it describes them,
-- in both numbers: ("1/1 white Spirit creature token with flying", "1/1 white
-- Spirit creature tokens with flying"). Its subtypes stand in the order its
-- name gives them, since a token's name is its subtypes plus "Token" (CR
-- 111.4). A token with abilities other than keywords, a supertype, or a power or toughness that is not a number is not spelled out
-- here.
token :: (Keyword.Keyword -> [Text.Text]) -> Card.Card -> [(Text.Text, Text.Text)]
token = tokenSized $ \size -> case size of
  (Quantity.Literal p, Quantity.Literal t) | p >= 0, t >= 0 -> Just (Text.pack (show p <> "/" <> show t))
  _ -> Nothing

-- | 'token', given how its power and toughness are said.
tokenSized :: ((Quantity.Quantity, Quantity.Quantity) -> Maybe Text.Text) -> (Keyword.Keyword -> [Text.Text]) -> Card.Card -> [(Text.Text, Text.Text)]
tokenSized sized named card = case Card.faces card of
  face :| []
    | Card.layout card == Layout.Normal,
      Just p <- fmap Power.unwrap (Face.power face),
      Just t <- fmap Toughness.unwrap (Face.toughness face),
      Just size <- sized (p, t),
      Foldable.all (== 1) (Face.keywords face),
      Set.null (TypeLine.supertypes (Face.typeLine face)),
      face == bare (Face.name face) Nothing Nothing (Face.colorIndicator face) (Face.typeLine face) (Face.power face) (Face.toughness face) (Face.keywords face) -> do
        let line = Face.typeLine face
        names <- traverse Filter.subtype (TypeLine.subtypes line)
        -- A name of its own, "token with flying named Wirefly" (Wirefly Hive),
        -- leaves its subtypes in any order.
        (subtypes, called) <- case Text.stripSuffix (Text.pack " Token") (CardName.unwrap (Face.name face)) of
          Just prefix | List.sort (Text.words prefix) == List.sort names -> [(Text.words prefix, Text.empty)]
          Just _ -> []
          Nothing -> fmap (\ordered -> (ordered, Text.pack " named " <> CardName.unwrap (Face.name face))) (if Foldable.length names <= 2 then List.permutations names else [names])
        -- In any order: the face keeps none, and Oracle lists Hornet Queen's
        -- tokens' "flying and deathtouch" where the key order is the reverse.
        keywords <- traverse named (Map.keys (Face.keywords face)) >>= List.permutations
        -- A keyword naming its own cards would be read as the token's name.
        Monad.guard (Text.null called || not (Foldable.any (Text.isInfixOf (Text.pack " named ")) keywords))
        colors <- case Set.toList (Face.colorIndicator face) of
          [] -> [[Text.pack "colorless"]]
          cs -> fmap (\ordered -> [Prose.listing "and" (fmap Filter.color ordered)]) (Maybe.maybeToList (Filter.colorOrder cs))
        -- In any order too: Oracle writes Verdant Kraken's "land creature
        -- token" where the set's order is the reverse.
        types <- List.permutations (fmap (Filter.cardType Filter.Singular) (Set.toList (TypeLine.types line)))
        let front = Text.unwords ([size] <> colors <> subtypes <> types)
            with = if Foldable.null keywords then Text.empty else Text.pack " with " <> Prose.listing "and" keywords
            -- Oracle's other order for a token of three or more colours (Godsire's "8/8 Beast
            -- creature token that's red, green, and white"), the colours after the
            -- noun: written for a token with no keyword only.
            back = Text.unwords ([size] <> subtypes <> types)
            thatIs =
              if Foldable.null keywords && Set.size (Face.colorIndicator face) >= 3
                then fmap (\hue -> (back <> Text.pack " token that's " <> hue, back <> Text.pack " tokens that are " <> hue)) (filter (/= Text.pack "colorless") colors)
                else []
            -- The name before the keywords too: "token named Zeppelin with flying
            -- and crew 3" (Lita, Mechanical Engineer).
            tails =
              with <> called : do
                Monad.guard (not (Text.null called || Text.null with))
                pure (called <> with)
        fmap (\end -> (front <> Text.pack " token" <> end, front <> Text.pack " tokens" <> end)) tails <> thatIs
  _ -> []

-- | A face with the given Oracle text, characteristics and keywords and nothing
-- else. Every field is spelled out, so a field added to 'Face.Face' fails to
-- compile here rather than being silently ignored by 'Parun.Oracle.faceAbilities'.
bare ::
  CardName.CardName ->
  Maybe Text.Text ->
  Maybe ManaCost.ManaCost ->
  Set.Set Color.Color ->
  TypeLine.TypeLine ->
  Maybe Power.Power ->
  Maybe Toughness.Toughness ->
  Map.Map Keyword.Keyword Natural.Natural ->
  Face.Face Card.Card
bare n t c i l p x k =
  Face.MkFace
    { Face.name = n,
      Face.oracleText = t,
      Face.manaCost = c,
      Face.typeLine = l,
      Face.power = p,
      Face.toughness = x,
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
      Face.keywords = k,
      Face.colorIndicator = i,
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
      Face.keywordCostRestrictions = [],
      Face.targetRestrictions = [],
      Face.rulePermissions = [],
      Face.attachRestrictions = [],
      Face.entryRestrictions = [],
      Face.counterRestrictions = [],
      Face.activationProhibitions = [],
      Face.attackCosts = [],
      Face.blockCosts = [],
      Face.counterLimits = [],
      Face.mulliganActions = [],
      Face.openingHandActions = [],
      Face.gameStartActions = [],
      Face.specialActions = []
    }
