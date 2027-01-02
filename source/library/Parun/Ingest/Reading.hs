{-# LANGUAGE Safe #-}

-- Cards read from their Oracle text alone (#14021): each passage by
-- Parun.Oracle.Syntax, and every other field as MTGJSON prints it. A card with a
-- passage not read, or read two ways, is none.
module Parun.Ingest.Reading where

import Control.Applicative ((<|>))
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Semigroup as Semigroup
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Ingest as Ingest
import qualified Parun.Ingest.Meaning as Meaning
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Oracle.Syntax.Ability as Ability
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Section as Section
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Trigger as Trigger
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.Face as Face
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TypeLine as TypeLine

type Face = Face.Face Card.Card

-- | A face with its power and toughness as printed.
type Printed = (Face, Maybe Text.Text, Maybe Text.Text)

-- | The card whose layout and faces 'Ingest.printedFaces' gives, or why it is not
-- read, every passage not read being a reason; given the permanent a meld card's
-- pair makes, which only the text that melds them needs read.
card :: Maybe Printed -> (Layout.Layout, [Printed]) -> Either (NonEmpty Text.Text) Card.Card
card = cardFrom []

-- | 'card', given the names in its spellbook, which no text says.
cardFrom :: [CardName.CardName] -> Maybe Printed -> (Layout.Layout, [Printed]) -> Either (NonEmpty Text.Text) Card.Card
cardFrom spellbook pair (layout, printed) = do
  let turned = layout == Layout.Transforming
      melds (f, _, _) = Foldable.any (Text.isInfixOf (Text.pack "meld them into")) (Face.oracleText f)
      -- Card data gives it no text of its own.
      combined f = Card.MkCard {Card.synthetic = False, Card.unCard = False, Card.variant = Nothing, Card.layout = Layout.Normal, Card.faces = NonEmpty.singleton f {Face.oracleText = Nothing}}
  melded <- traverse (fmap combined . face spellbook Nothing False) (Monad.mfilter (const (Foldable.any melds printed)) pair)
  faces <- every (zipWith (face spellbook melded) (False : repeat turned) printed)
  let whole = fmap (\each -> Card.MkCard {Card.synthetic = False, Card.unCard = False, Card.variant = Nothing, Card.layout = layout, Card.faces = each}) (NonEmpty.nonEmpty faces)
  case whole of
    Just read_ | Maybe.isJust (Oracle.renderable read_) -> Right read_
    _ -> refuse "faces: not as many as its layout has"

-- | One reason alone.
refuse :: String -> Either (NonEmpty Text.Text) a
refuse = Left . NonEmpty.singleton . Text.pack

-- | All of them, or every reason one of them is none.
every :: [Either (NonEmpty Text.Text) a] -> Either (NonEmpty Text.Text) [a]
every xs = case Either.partitionEithers xs of
  ([], as) -> Right as
  (reasons : more, _) -> Left (Semigroup.sconcat (reasons :| more))

-- | One face, its power and toughness as printed; and whether it is the back of a
-- nonmodal double-faced card, a planeswalker there printing no loyalty where its
-- permanent keeps the counters it had (Garruk, the Veil-Cursed). Given what its
-- spellbook holds and its text melds a pair into.
face :: [CardName.CardName] -> Maybe Card.Card -> Bool -> Printed -> Either (NonEmpty Text.Text) Face
face spellbook melded turned (printed, power, toughness) = do
  let types = TypeLine.types (Face.typeLine printed)
      loyal = Maybe.isJust (Face.loyalty printed)
      numbered = [Set.member CardType.Planeswalker types == loyal || (turned && not loyal), Set.member CardType.Battle types == Maybe.isJust (Face.defense printed)]
  Monad.unless (Foldable.and numbered) (refuse "type: loyalty or defense")
  plain <- every (fmap (Bifunctor.first NonEmpty.singleton . one) (Oracle.stopping melded spellbook printed))
  measured <- Bifunctor.first NonEmpty.singleton (traverse number power)
  resisting <- Bifunctor.first NonEmpty.singleton (traverse number toughness)
  -- A station card's box is beside a symbol, so is not its own (CR 722.2c).
  let at = Section.creatureAt (Foldable.fold (Face.oracleText printed))
      beside symbol = case symbol of
        Section.Station n _ | at == Just n -> (,) <$> measured <*> resisting
        _ -> Nothing
      stationed = fmap (Ability.boxedBy beside) plain
      apart = Set.notMember CardType.Creature types && stationed /= plain
      (abilities, p, t) = if apart then (stationed, Nothing, Nothing) else (plain, measured, resisting)
  whole <- Bifunctor.first NonEmpty.singleton $ Foldable.foldlM add printed {Face.power = fmap Power.MkPower p, Face.toughness = fmap Toughness.MkToughness t} abilities
  -- "Each target beyond the first" counts the spell's only targets.
  let chosen = foldMap (Map.keys . Mode.targetSlots) (Modal.modes (Face.spell whole))
      beyond = Maybe.mapMaybe Pricing.counted (CastingCosts.costReductions (Face.castingCosts whole))
  Monad.unless (Foldable.all (\slot -> chosen == [slot]) beyond) (refuse "text: a cost for targets the spell does not choose")
  -- A star is what an ability says it is, and nothing else is (CR 208.2a, CR
  -- 208.2b).
  let isStarred = maybe False (Foldable.elem Quantity.Star . SharedAmount.within)
      starred = (isStarred p, isStarred t)
      shapes r = case PrintedReplacement.effect r of
        ReplacementEffect.EntryR e | EntryRewrite.ChoiceOf _ <- EntryR.rewrite e -> True
        _ -> False
      defined = Foldable.foldr (\a (x, y) -> case a of Ability.Defining q r -> (x || Maybe.isJust q, y || Maybe.isJust r); Ability.Entering r | shapes r -> (True, True); _ -> (x, y)) (False, False) abilities
  Monad.unless (starred == defined) (refuse "power/toughness: a star no ability defines, or a number one does")
  Right whole

-- | 'Oracle.rendering', with 'described'.
rendering :: Card.Card -> Maybe (NonEmpty (CardName.CardName, [[Text.Text]]))
rendering c = renderingOf c (fmap Oracle.readings (Card.faces c))

-- | 'rendering', given each face's 'Oracle.readings', in the card's order.
renderingOf :: Card.Card -> NonEmpty [(Text.Text, [Ability.Ability])] -> Maybe (NonEmpty (CardName.CardName, [[Text.Text]]))
renderingOf c = Oracle.renderingBy c . NonEmpty.zipWith (flip describedBy) (Card.faces c)

-- | A face's abilities, each with its wordings: as the text writes them,
-- unless more have one as the data does.
described :: Face -> [Oracle.Described]
described f = describedBy (Oracle.readings f) f

-- | 'described', given the face's 'Oracle.readings'.
describedBy :: [(Text.Text, [Ability.Ability])] -> Face -> [Oracle.Described]
describedBy heard f =
  let own = Oracle.describedBy heard f
      as = asRead heard f
      read_ = Oracle.describedBy heard as
      -- Asked first: finding that the data's way has no wording can mean trying
      -- every one its parts have.
      whole = Foldable.null (blanks read_)
      blanks = filter (Foldable.null . Oracle.wordings)
   in if as /= Reflexive.inlinedFace f && (whole || Foldable.length (blanks read_) <= Foldable.length (blanks own)) then read_ else own

-- | A face with each ability its text says written as the text is read, the data
-- having other ways to write the same ('Meaning.said', 'Scope.lax'):
-- Parun.OracleReadingSpec holds the data to the text by the same two.
asRead :: [(Text.Text, [Ability.Ability])] -> Face -> Face
asRead passages named =
  let -- As 'Oracle.readings' gives an ability a payload holds.
      f = Reflexive.inlinedFace named
      -- A section says each ability it comes to.
      comes a = Maybe.fromMaybe [a] (Ability.spread a)
      heard = fmap (Foldable.concatMap comes . take 1 . snd) passages
      written = Meaning.said
      lax = (Oracle.scopeOf f) {Scope.lax = True}
      loosely = do
        (passage, a : _) <- passages
        b <- Ability.parse lax passage
        Monad.guard (Foldable.length (comes b) == Foldable.length (comes a))
        zipWith (\y x -> (written y, x)) (comes b) (comes a)
      strictly = fmap (\a -> (written a, a)) (Foldable.concat heard)
      -- The first that says the same: what is written the same does, so what it
      -- says is asked only against those before it.
      meaning a = case List.break ((== a) . snd) strictly of
        (before, (_, x) : _) -> Just (maybe x snd (Foldable.find ((== written a) . fst) before))
        (others, []) -> fmap snd (Foldable.find ((== written a) . fst) (others <> loosely))
      as :: (a -> Ability.Ability) -> (Ability.Ability -> Maybe a) -> a -> a
      as make match a = Maybe.fromMaybe a (meaning (make a) >>= match)
      keywords = Map.fromList (Foldable.concatMap (\a -> case a of Ability.Keywords ks -> fmap (\k -> (Meaning.keyword k, k)) ks; _ -> []) (Foldable.concat heard))
      -- A sentence may say part of one static ability or more than one, so they
      -- are taken all together or not at all.
      statics = Foldable.fold (Maybe.mapMaybe (\a -> case a of Ability.Static x -> Just x; _ -> Nothing) (Foldable.concat heard))
      held = Static.MkStatics {Static.changes = Face.staticAbilities f, Static.rules = Face.ruleAbilities f}
      parts = List.sort . Meaning.partsOf
      settled g = if statics /= held && parts statics == parts held then Face.withRuleAbilities (Static.rules statics) g {Face.staticAbilities = Static.changes statics} else g
      costs = Face.castingCosts f
      defining q = Foldable.asum (fmap meaning [Ability.Defining (Just q) Nothing, Ability.Defining Nothing (Just q), Ability.Defining (Just q) (Just q)])
      amount q = case defining q of
        Just (Ability.Defining p t) -> Maybe.fromMaybe q (p <|> t)
        _ -> q
   in settled
        f
          { Face.keywords = Map.mapKeysWith (+) (\k -> Map.findWithDefault k (Meaning.keyword k) keywords) (Face.keywords f),
            Face.enchant = fmap (as Ability.Enchant (\a -> case a of Ability.Enchant x -> Just x; _ -> Nothing)) (Face.enchant f),
            Face.spell = if Face.spell f == Face.defaultSpell then Face.spell f else as (\x -> Ability.spelling f {Face.spell = x}) (\a -> case a of Ability.Spell x -> Just x; Ability.Priced _ x -> Just x; Ability.Conceded x -> Just x; _ -> Nothing) (Face.spell f),
            Face.activatedAbilities = fmap (as Ability.Activated (\a -> case a of Ability.Activated x -> Just x; _ -> Nothing)) (Face.activatedAbilities f),
            Face.triggeredAbilities = fmap (as Ability.Triggered (\a -> case a of Ability.Triggered x -> Just x; _ -> Nothing)) (Face.triggeredAbilities f),
            Face.replacementEffects = fmap (as Ability.Entering (\a -> case a of Ability.Entering x -> Just x; _ -> Nothing)) (Face.replacementEffects f),
            Face.playerAbilities = fmap (as Ability.Rule (\a -> case a of Ability.Rule x -> Just x; _ -> Nothing)) (Face.playerAbilities f),
            Face.openingHandActions = fmap (as Ability.Opening (\a -> case a of Ability.Opening x -> Just x; _ -> Nothing)) (Face.openingHandActions f),
            Face.counterability = case Face.counterability f of
              Counterability.CantBeCountered c -> Counterability.CantBeCountered (as Ability.Uncounterable (\a -> case a of Ability.Uncounterable x -> Just x; _ -> Nothing) c)
              Counterability.Counterable -> Counterability.Counterable,
            Face.characteristicPT = fmap (\pt -> CharacteristicPT.MkCharacteristicPT (amount (CharacteristicPT.power pt)) (amount (CharacteristicPT.toughness pt))) (Face.characteristicPT f),
            Face.castingCosts =
              costs
                { CastingCosts.additionalCosts = if Foldable.null (CastingCosts.additionalCosts costs) then [] else as (Ability.Additional . Cost.Paid) (\a -> case a of Ability.Additional (Cost.Paid x) -> Just x; _ -> Nothing) (CastingCosts.additionalCosts costs),
                  CastingCosts.additionalCostChoices = fmap (as (Ability.Additional . Cost.OneOf) (\a -> case a of Ability.Additional (Cost.OneOf x) -> Just x; _ -> Nothing)) (CastingCosts.additionalCostChoices costs),
                  CastingCosts.optionalCosts = fmap (as (Ability.Additional . Cost.Optional) (\a -> case a of Ability.Additional (Cost.Optional x) -> Just x; _ -> Nothing)) (CastingCosts.optionalCosts costs),
                  CastingCosts.costReductions = fmap (as Ability.Costing (\a -> case a of Ability.Costing x -> Just x; _ -> Nothing)) (CastingCosts.costReductions costs)
                }
          }

-- | A printed power or toughness: a star, or a number, which may be below zero
-- (Char-Rumbler).
number :: Text.Text -> Either Text.Text Quantity.Quantity
number t = case Text.stripPrefix (Text.pack "-") t of
  Just below -> do
    n <- Ingest.literal below
    case n of
      Quantity.Literal k | k > 0 -> Right (Quantity.Literal (negate k))
      _ -> Ingest.literal t
  Nothing -> case Text.stripSuffix (Text.pack "*") t of
    Just rest | Text.null rest -> Right Quantity.Star
    -- "1+*" (An-Havva Constable).
    Just rest | Just base <- Text.stripSuffix (Text.pack "+") rest -> fmap (\n -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n Quantity.Star))) (Ingest.literal base)
    -- "*+1" (Chimney Goyf), the same sum.
    _ -> case Text.stripPrefix (Text.pack "*+") t of
      Just base -> fmap (\n -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n Quantity.Star))) (Ingest.literal base)
      Nothing -> Ingest.literal t

-- | What the star of a printed number is, given what the whole number is.
star :: Quantity.Quantity -> Quantity.Quantity -> Maybe Quantity.Quantity
star printed whole = case (printed, whole) of
  (Quantity.Star, _) -> Just whole
  (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n Quantity.Star)), Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus m rest))) -> Monad.guard (n == m) *> Just rest
  _ -> Nothing

-- | What a passage says, if it says one thing. One not read is given with ">>>"
-- where it stops, @rest@ being what is left of it there.
one :: ((Text.Text, [Ability.Ability]), Text.Text) -> Either Text.Text Ability.Ability
one ((passage, readings), rest) = case ListUtils.nubOrdOn Meaning.said readings of
  [a] -> Right a
  [] -> Left (Text.pack "not read: " <> Text.dropEnd (Text.length rest) passage <> Text.pack ">>>" <> rest)
  _ -> Left (Text.pack "read two ways: " <> passage)

-- | The face with one more ability.
add :: Face -> Ability.Ability -> Either Text.Text Face
add f ability =
  let types = TypeLine.types (Face.typeLine f)
      spell = not (Set.disjoint (Set.fromList [CardType.Instant, CardType.Sorcery]) types)
      forgets m = Modal.memory m == ModeMemory.NoMemory
      misplaced = Left (Text.pack "text: an ability a card of its types does not have")
      -- A static ability functions on the battlefield, where these never are
      -- (CR 113.6).
      lasting g = if spell then misplaced else Right g
      -- One keyword heads each of several abilities (Loot, the Pathfinder).
      heads k = Foldable.any ((== Just k) . ActivatedAbility.keyword) (Face.activatedAbilities f)
      -- The face names the reflexive abilities a payload holds (CR 603.12).
      arming m with = let (outer, named) = Reflexive.outlined (Face.delayedAbilities f) m in Right (with f {Face.delayedAbilities = named} outer)
   in case ability of
        Ability.Keywords ks -> Right f {Face.keywords = Map.unionWith (+) (Face.keywords f) (Map.fromListWith (+) (fmap (\k -> (k, 1)) (filter (not . heads) ks)))}
        Ability.Enchant slot -> Right f {Face.enchant = Face.enchant f <> [slot]}
        -- Nothing remembers the modes of a spell or a mana ability.
        Ability.Spell m
          | spell && forgets m && Face.spell f == Face.defaultSpell -> arming m (\g x -> g {Face.spell = x})
          | otherwise -> misplaced
        Ability.Priced costs m
          | spell && Face.spell f == Face.defaultSpell -> arming m (\g x -> g {Face.spell = x, Face.modeCosts = Map.fromList (zip (fmap ModeIndex.MkModeIndex [0 ..]) costs)})
          | otherwise -> misplaced
        Ability.Conceded m
          | spell && Face.spell f == Face.defaultSpell -> arming m (\g x -> g {Face.spell = x, Face.modeChooser = PlayerRelation.Opponent})
          | otherwise -> misplaced
        Ability.Activated a
          | ManaAbility.isManaAbility a && not (forgets (ActivatedAbility.modal a)) -> misplaced
          -- Two abilities of one name would share what changes the cost of either.
          | ActivatedAbility.name a == Just Ability.itself && Foldable.any ((== ActivatedAbility.name a) . ActivatedAbility.name) (Face.activatedAbilities f) -> misplaced
          | otherwise -> arming (ActivatedAbility.modal a) (\g x -> g {Face.activatedAbilities = Face.activatedAbilities g <> [a {ActivatedAbility.modal = x}]})
        Ability.Triggered t
          -- "When you do" is linked to the exert printed before it (CR 607.2h).
          | TriggeredAbility.condition t == Trigger.exerted ->
              let plain = Keyword.Exert Exert.plain
                  taken = Set.fromList (Maybe.mapMaybe (\k -> case k of Keyword.Exert e -> Exert.linked e; _ -> Nothing) (Map.keys (Face.keywords f)))
                  name = Reflexive.fresh taken
                  linking = Map.insert (Keyword.Exert Exert.plain {Exert.linked = Just name}) 1 (Map.update (\n -> if n > 1 then Just (n - 1) else Nothing) plain (Face.keywords f))
               in if Map.member plain (Face.keywords f)
                    then arming (TriggeredAbility.modal t) (\g x -> g {Face.keywords = linking, Face.triggeredAbilities = Face.triggeredAbilities g <> [t {TriggeredAbility.modal = x, TriggeredAbility.condition = Reflexive.relinked (const name) (TriggeredAbility.condition t)}]})
                    else misplaced
          | otherwise -> arming (TriggeredAbility.modal t) (\g x -> g {Face.triggeredAbilities = Face.triggeredAbilities g <> [t {TriggeredAbility.modal = x}]})
        Ability.Static s -> lasting (Face.withRuleAbilities (Face.ruleAbilities f <> Static.rules s) f {Face.staticAbilities = Face.staticAbilities f <> Static.changes s})
        Ability.Entering r -> lasting f {Face.replacementEffects = Face.replacementEffects f <> [r]}
        Ability.Replacing rs -> lasting f {Face.replacementEffects = Face.replacementEffects f <> rs}
        Ability.Rule r -> lasting f {Face.playerAbilities = Face.playerAbilities f <> [r]}
        -- A spell on the stack has it (CR 113.6g).
        Ability.Uncounterable c -> Right f {Face.counterability = Counterability.CantBeCountered c}
        Ability.Additional (Cost.Paid cs) -> Right f {Face.castingCosts = (Face.castingCosts f) {CastingCosts.additionalCosts = CastingCosts.additionalCosts (Face.castingCosts f) <> cs}}
        Ability.Additional (Cost.OneOf c) -> Right f {Face.castingCosts = (Face.castingCosts f) {CastingCosts.additionalCostChoices = CastingCosts.additionalCostChoices (Face.castingCosts f) <> [c]}}
        Ability.Additional (Cost.Optional c) -> Right f {Face.castingCosts = (Face.castingCosts f) {CastingCosts.optionalCosts = CastingCosts.optionalCosts (Face.castingCosts f) <> [c]}}
        -- It functions on the stack, whatever the spell is (CR 113.6d).
        Ability.Costing r -> Right f {Face.castingCosts = (Face.castingCosts f) {CastingCosts.costReductions = CastingCosts.costReductions (Face.castingCosts f) <> [r]}}
        Ability.Alternative c -> Right f {Face.castingCosts = (Face.castingCosts f) {CastingCosts.alternativeCosts = CastingCosts.alternativeCosts (Face.castingCosts f) <> [c]}}
        Ability.Restricted rs -> Right f {Face.castingRestrictions = Face.castingRestrictions f <> rs}
        -- The face holds the delayed ability a permission names.
        Ability.Permitted p -> Right f {Face.castingPermissions = Face.castingPermissions f <> [p], Face.delayedAbilities = Map.union (Casting.penalties p) (Face.delayedAbilities f)}
        Ability.Commanding -> Right f {Face.canBeYourCommander = True}
        Ability.Building rs -> Right f {Face.deckRules = Set.union rs (Face.deckRules f)}
        Ability.Banned -> Right f {Face.banned = True}
        Ability.Limited n -> Right f {Face.deckLimit = Just n}
        Ability.Intense n -> Right f {Face.startingIntensity = Just n}
        Ability.Least n -> Right f {Face.minimumX = n}
        Ability.Opening h -> arming (Reflexive.taking (HandAction.effects h)) (\g x -> g {Face.openingHandActions = Face.openingHandActions g <> [h {HandAction.effects = Reflexive.instructions x}]})
        Ability.Joined _ -> maybe misplaced (Foldable.foldlM add f) (Ability.spread ability)
        Ability.Section _ _ -> maybe misplaced (Foldable.foldlM add f) (Ability.spread ability)
        Ability.Defining p t -> do
          -- One ability defining one box is written into both, as
          -- Parun.Codec.Face writes it; the number printed in the other wins.
          let starring printed whole = Monad.join (star <$> printed <*> whole)
              misstated = Left (Text.pack "power/toughness: not what an ability says it is")
              power = starring (fmap Power.unwrap (Face.power f)) p
              toughness = starring (fmap Toughness.unwrap (Face.toughness f)) t
          Monad.when (Maybe.isJust p && Maybe.isNothing power || Maybe.isJust t && Maybe.isNothing toughness) misstated
          stated <- maybe misplaced Right (Monad.mplus power toughness)
          let held = Maybe.fromMaybe (CharacteristicPT.MkCharacteristicPT stated stated) (Face.characteristicPT f)
          Right f {Face.characteristicPT = Just held {CharacteristicPT.power = Maybe.fromMaybe (CharacteristicPT.power held) power, CharacteristicPT.toughness = Maybe.fromMaybe (CharacteristicPT.toughness held) toughness}}
