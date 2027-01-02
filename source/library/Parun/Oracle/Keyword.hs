{-# LANGUAGE Safe #-}

-- Keyword abilities (CR 702) as Oracle text prints them.
module Parun.Oracle.Keyword where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.Augment as Augment
import qualified Parun.Types.Backup as Backup
import qualified Parun.Types.BeamMeUp as BeamMeUp
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Casualty as Casualty
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Craft as Craft
import qualified Parun.Types.Crew as Crew
import qualified Parun.Types.Cycling as Cycling
import qualified Parun.Types.Devour as Devour
import qualified Parun.Types.DevourCount as DevourCount
import qualified Parun.Types.Echo as Echo
import qualified Parun.Types.Emerge as Emerge
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.EquipTarget as EquipTarget
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.ExileMaterials as ExileMaterials
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.Impending as Impending
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordCount as KeywordCount
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LevelUp as LevelUp
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Morph as Morph
import qualified Parun.Types.MorphVariant as MorphVariant
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.Ninjutsu as Ninjutsu
import qualified Parun.Types.NinjutsuVariant as NinjutsuVariant
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PaidCopies as PaidCopies
import qualified Parun.Types.PartnerText as PartnerText
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PrintedFact as PrintedFact
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Prototype as Prototype
import qualified Parun.Types.Reinforce as Reinforce
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.Specialize as Specialize
import qualified Parun.Types.SpecializeCondition as SpecializeCondition
import qualified Parun.Types.Splice as Splice
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Suspend as Suspend
import qualified Parun.Types.SuspendCounters as SuspendCounters
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Ward as Ward
import qualified Parun.Types.Zone as Zone

-- | A face's keywords, each instance with its wordings (a keyword printed
-- twice is two instances, CR 113.2c), except that protections share one line
-- and so one entry. Entries come out in no particular order: the face keeps
-- no printed order to follow, and Parun.Oracle matches them as a multiset.
abilities :: Text.Text -> Map.Map Keyword.Keyword Natural.Natural -> [[Text.Text]]
abilities self keywords =
  let instances = Foldable.concatMap (\(k, n) -> List.genericReplicate n k) (Map.toAscList keywords)
      (protections, unprotected) = List.partition isProtection instances
      -- CR 105.2.
      hues = fmap (Keyword.Hexproof . Just . Filter.Type.HasColor) Color.five
      (hexproofs, others) = if Foldable.all (\k -> Foldable.elem k unprotected) hues then (hues, unprotected List.\\ hues) else ([], unprotected)
      -- Two kicker abilities on one line (CR 702.33b), in either order.
      isKicker k = case k of
        Keyword.Kicker _ -> True
        _ -> False
      (kickers, unkicked) = case List.partition isKicker others of
        (ks@[_, _], rest) | joined@(_ : _) <- Foldable.concatMap together (List.permutations ks) -> ([joined], rest)
        _ -> ([], others)
      together ks = case fmap (printed self) ks of
        [as, bs] -> do
          a <- as
          b <- bs
          cost <- foldMap pure (Text.stripPrefix (Text.pack "Kicker ") b)
          [a <> Text.pack " and/or " <> cost]
        _ -> []
   in fmap (printed self) unkicked <> kickers <> (Monad.guard (not (Foldable.null hexproofs)) *> [[Text.pack "Hexproof from each color"]]) <> (Monad.guard (not (Foldable.null protections)) *> [protectionLine self protections])

-- | Whether the keyword is a protection (CR 702.16).
isProtection :: Keyword.Keyword -> Bool
isProtection k = case k of
  Keyword.Protection _ -> True
  _ -> False

-- | Protections all on one line, as Oracle text prints more than one:
-- "Protection from black and from red" (Paladin en-Vec), "Protection from
-- white, from blue, and from black", colours in mana-cost order.
protectionLine :: Text.Text -> [Keyword.Keyword] -> [Text.Text]
protectionLine self protections = case protections of
  [one] -> printed self one
  _ | List.sort protections == List.sort fromEachColor -> [Text.pack "Protection from each color"]
  _ -> do
    let from k = case k of
          Keyword.Protection p | Maybe.isNothing (Protection.spares p) -> fmap (Text.pack "from " <>) (quality self (Protection.quality p))
          _ -> []
    let colorOf k = case k of
          Keyword.Protection p | Filter.Type.HasColor c <- Protection.quality p, Maybe.isNothing (Protection.spares p) -> Just c
          _ -> Nothing
        -- Oracle orders colours as a mana cost does: "from red and from
        -- white" (Phyrexian Crusader).
        orders = case traverse colorOf protections >>= Filter.colorOrder of
          Just cs | Foldable.length cs == Foldable.length protections -> [fmap (Keyword.Protection . (\c -> Protection.MkProtection (Filter.Type.HasColor c) Nothing)) cs]
          -- Oracle prints no other order a rule fixes (Kitsune Riftwalker's
          -- "from Spirits and from Arcane" against the face's sorted keywords),
          -- so every order of a short list is a wording.
          _ | Foldable.length protections <= 3 -> List.permutations protections
          _ -> [protections]
    ordered <- orders
    qs <- traverse from ordered
    [Text.pack "Protection " <> Prose.listing "and" qs]

-- | How Oracle text prints a keyword, given what the card calls itself; none
-- for one this does not spell yet. A landwalk over a subtype is "[type]walk"
-- (CR 702.14a). No wildcard arm: a new keyword fails to compile here until it
-- is given its printed form or answers none.
printed :: Text.Text -> Keyword.Keyword -> [Text.Text]
printed self keyword = case keyword of
  Keyword.Deathtouch -> [Text.pack "Deathtouch"]
  Keyword.Defender -> [Text.pack "Defender"]
  Keyword.DoubleStrike -> [Text.pack "Double strike"]
  -- An X its text defines (Equip.definedX) is spelled by the granting
  -- clause's "where X is", which this does not render.
  Keyword.Equip e -> case (Equip.quality e, Equip.target e, Equip.definedX e) of
    -- CR 702.6c, CR 702.6e.
    (Just f, EquipTarget.Creature, Nothing) | plainly e -> do
      host <- equippable self f
      Cost.keyworded self (keywordWord self) (Text.pack "Equip " <> host) (Equip.cost e)
    (Nothing, EquipTarget.Planeswalker, Nothing) | plainly e -> Cost.keyworded self (keywordWord self) (Text.pack "Equip planeswalker") (Equip.cost e)
    (Nothing, EquipTarget.CreatureOrPlaneswalker, Nothing) | plainly e -> Cost.keyworded self (keywordWord self) (Text.pack "Equip creature or planeswalker") (Equip.cost e)
    (Nothing, EquipTarget.Creature, Nothing) -> do
      text <- case Equip.costChoices e of
        [] -> Cost.keyworded self (keywordWord self) (Text.pack "Equip") (Equip.cost e)
        -- CR 602.2b: each choice follows the rest of the cost, the whole a
        -- sentence after the dash, "Equip--Pay {3} or discard a card."
        -- (Bloodthorn Flail). A cost of nothing else prints no {0} before it.
        options -> do
          before <- Cost.cost self (keywordWord self) (Equip.cost e)
          choices <- traverse (fmap fst . Cost.paymentChoice self (keywordWord self)) options
          let shared = Monad.guard (not (Foldable.null (Cost.Type.components (Equip.cost e))) || maybe False (not . Foldable.null . ManaCost.unwrap) (Cost.Type.mana (Equip.cost e))) *> [before]
          let mana = Foldable.all (Foldable.all (Foldable.null . Cost.Type.components)) options
          -- Mana alone has no dash: "Equip {2} or {B}".
          (Text.pack "Equip\8212" <> Prose.sentence (Text.intercalate (Text.pack ", ") (shared <> choices)))
            : (Monad.guard (mana && Foldable.null shared) *> fmap (\text -> Text.pack "Equip " <> Text.replace (Text.pack "pay ") Text.empty text) choices)
      -- CR 602.5b: its own sentence, after "Equip {0}" (Leather Armor) or the
      -- cost's (Shredder's Armor).
      rider <- case Equip.timesEachTurn e of
        Nothing -> [Text.empty]
        Just 1 -> [Text.pack (if Foldable.null (Cost.Type.components (Equip.cost e)) && Foldable.null (Equip.costChoices e) then ". " else " ") <> Text.pack "Activate only once each turn."]
        Just _ -> []
      [text <> rider]
    _ -> []
  Keyword.FirstStrike -> [Text.pack "First strike"]
  Keyword.LastStrike -> [Text.pack "Last strike"]
  Keyword.TripleStrike -> [Text.pack "Triple strike"]
  Keyword.AlphaStrike -> [Text.pack "Alpha strike"]
  Keyword.Flash -> [Text.pack "Flash"]
  Keyword.Flying -> [Text.pack "Flying"]
  Keyword.Haste -> [Text.pack "Haste"]
  Keyword.Hexproof Nothing -> [Text.pack "Hexproof"]
  -- CR 113.3's two kinds that go on the stack (Volatile Stormdrake).
  Keyword.Hexproof (Just Filter.Type.IsAbility) -> [Text.pack "Hexproof from activated and triggered abilities"]
  Keyword.Hexproof (Just f) -> fmap (Text.pack "Hexproof from " <>) (quality self f)
  Keyword.Indestructible -> [Text.pack "Indestructible"]
  Keyword.Intimidate -> [Text.pack "Intimidate"]
  Keyword.Landwalk f -> landwalk self f
  Keyword.Lifelink -> [Text.pack "Lifelink"]
  Keyword.Tantrum -> [Text.pack "Tantrum"]
  Keyword.Deworded -> [Text.pack "Deworded"]
  Keyword.Nimble -> [Text.pack "Nimble"]
  Keyword.Thoughtweft -> [Text.pack "Thoughtweft"]
  Keyword.CommanderEnchantment -> [Text.pack "Commander enchantment"]
  Keyword.LivingMetal -> [Text.pack "Living metal"]
  Keyword.MoreThanMeetsTheEye c -> Cost.keyworded self (keywordWord self) (Text.pack "More Than Meets the Eye") c
  Keyword.Protection p -> case Protection.spares p of
    Nothing -> fmap (Text.pack "Protection from " <>) (quality self (Protection.quality p))
    Just _ -> []
  Keyword.Reach -> [Text.pack "Reach"]
  Keyword.Shroud -> [Text.pack "Shroud"]
  Keyword.Trample -> [Text.pack "Trample"]
  Keyword.TrampleOverPlaneswalkers -> [Text.pack "Trample over planeswalkers"]
  Keyword.Vigilance -> [Text.pack "Vigilance"]
  Keyword.Ward w -> case (Ward.perEach w, Ward.cost w) of
    (Nothing, costs) -> choosing self (Text.pack "Ward") costs
    (Just _, _) -> []
  Keyword.Aggressive -> [Text.pack "Aggressive"]
  Keyword.Banding -> [Text.pack "Banding"]
  Keyword.BandsWithOther f -> fmap (Text.pack "Bands with other " <>) (Filter.phrase f (keywordWord self) >>= Filter.describe Filter.Plural (Filter.MkNoun (Text.pack "creature") (Just (Text.pack "creatures"))))
  Keyword.Rampage n -> [numbered "Rampage" n]
  Keyword.CumulativeUpkeep Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Hybrid h]), Cost.Type.components = []} ->
    [Text.pack "Cumulative upkeep " <> Cost.symbol (ManaSymbol.OfType (Hybrid.left h)) <> Text.pack " or " <> Cost.symbol (ManaSymbol.OfType (Hybrid.right h))]
  Keyword.CumulativeUpkeep c -> Cost.keyworded self (keywordWord self) (Text.pack "Cumulative upkeep") c
  Keyword.Flanking -> [Text.pack "Flanking"]
  Keyword.Phasing -> [Text.pack "Phasing"]
  Keyword.Buyback c -> Cost.keyworded self (keywordWord self) (Text.pack "Buyback") c
  Keyword.Shadow -> [Text.pack "Shadow"]
  Keyword.Cycling c -> case Cycling.searchFor c of
    Nothing -> Cost.keyworded self (keywordWord self) (Text.pack "Cycling") (Cycling.cost c)
    -- CR 702.29e: "Plainscycling", "Basic landcycling".
    Just f -> do
      sought <- singular self f
      Cost.keyworded self (keywordWord self) (Prose.capitalise sought <> Text.pack "cycling") (Cycling.cost c)
  Keyword.Echo e -> case Echo.definedX e of
    Nothing -> Cost.keyworded self (keywordWord self) (Text.pack "Echo") (Echo.cost e)
    Just _ -> []
  Keyword.Horsemanship -> [Text.pack "Horsemanship"]
  Keyword.Fading n -> [numbered "Fading" n]
  Keyword.Kicker c -> Cost.keyworded self (keywordWord self) (Text.pack "Kicker") c
  Keyword.Multikicker c -> Cost.keyworded self (keywordWord self) (Text.pack "Multikicker") c
  Keyword.StickerKicker {} -> []
  Keyword.Flashback c -> Cost.keyworded self (keywordWord self) (Text.pack "Flashback") c
  Keyword.Flashforward c -> Cost.keyworded self (keywordWord self) (Text.pack "Flashforward") c
  Keyword.Fear -> [Text.pack "Fear"]
  Keyword.Morph m -> case Morph.variant m of
    MorphVariant.Plain -> Cost.keyworded self (keywordWord self) (Text.pack "Morph") (Morph.cost m)
    MorphVariant.Mega -> Cost.keyworded self (keywordWord self) (Text.pack "Megamorph") (Morph.cost m)
    MorphVariant.Nega -> Cost.keyworded self (keywordWord self) (Text.pack "Negamorph") (Morph.cost m)
    MorphVariant.Spell -> Cost.keyworded self (keywordWord self) (Text.pack "Spellmorph") (Morph.cost m)
  Keyword.Amplify n -> [numbered "Amplify" n]
  Keyword.Provoke -> [Text.pack "Provoke"]
  Keyword.Storm -> [Text.pack "Storm"]
  Keyword.Affinity f -> fmap (Text.pack "Affinity for " <>) (quality self f)
  Keyword.Entwine c -> Cost.keyworded self (keywordWord self) (Text.pack "Entwine") c
  Keyword.Modular n -> case n of
    Just m -> [numbered "Modular" m]
    Nothing -> []
  Keyword.Sunburst -> [Text.pack "Sunburst"]
  Keyword.Bushido n -> counted "Bushido" n
  Keyword.Soulshift n -> counted "Soulshift" n
  Keyword.Splice sp -> do
    onto <- singular self (Splice.onto sp)
    Cost.keyworded self (keywordWord self) (Text.pack "Splice onto " <> onto) (Splice.cost sp)
  Keyword.Offering f -> fmap (\t -> Prose.capitalise t <> Text.pack " offering") (singular self f)
  Keyword.Ninjutsu n ->
    let name = case Ninjutsu.variant n of
          NinjutsuVariant.Plain -> "Ninjutsu"
          NinjutsuVariant.Commander -> "Commander ninjutsu"
          NinjutsuVariant.FixedCommander -> "Fixed commander ninjutsu"
          NinjutsuVariant.Library -> "Library ninjutsu"
     in Cost.keyworded self (keywordWord self) (Text.pack name) (Ninjutsu.cost n)
  Keyword.Epic -> [Text.pack "Epic"]
  Keyword.Paradigm -> [Text.pack "Paradigm"]
  Keyword.Convoke TapState.Tapped -> [Text.pack "Convoke"]
  Keyword.Convoke TapState.Untapped -> [Text.pack "Untap Convoke"]
  Keyword.Dredge n -> [numbered "Dredge" n]
  Keyword.Bloodthirst n -> case n of
    Just m -> [numbered "Bloodthirst" m]
    Nothing -> []
  Keyword.Haunt -> [Text.pack "Haunt"]
  Keyword.Replicate c -> Cost.keyworded self (keywordWord self) (Text.pack "Replicate") c
  Keyword.Graft n -> [numbered "Graft" n]
  Keyword.Recover c -> Cost.keyworded self (keywordWord self) (Text.pack "Recover") c
  Keyword.Ripple n -> [numbered "Ripple" n]
  Keyword.SplitSecond -> [Text.pack "Split second"]
  Keyword.Suspend (Just sp) -> do
    text <- Cost.cost self (keywordWord self) (Suspend.cost sp)
    Monad.guard (not (Suspend.fromCommandZone sp))
    case Suspend.counters sp of
      SuspendCounters.Literal n -> [numbered "Suspend" n <> Text.pack "\8212" <> text]
      SuspendCounters.Variable 0 -> [Text.pack "Suspend X\8212" <> text]
      -- Its own sentence, Benalish Commander's "X can't be 0."
      SuspendCounters.Variable 1 -> [Text.pack "Suspend X\8212" <> text <> Text.pack ". X can't be 0."]
      SuspendCounters.Variable _ -> []
  Keyword.Suspend Nothing -> []
  Keyword.Vanishing Nothing -> [Text.pack "Vanishing"]
  Keyword.Vanishing (Just n) -> [numbered "Vanishing" n]
  Keyword.Absorb n -> [numbered "Absorb" n]
  Keyword.AuraSwap c -> Cost.keyworded self (keywordWord self) (Text.pack "Aura swap") c
  Keyword.Delve -> [Text.pack "Delve"]
  Keyword.Fortify c -> Cost.keyworded self (keywordWord self) (Text.pack "Fortify") c
  Keyword.Frenzy n -> [numbered "Frenzy" n]
  Keyword.Gravestorm -> [Text.pack "Gravestorm"]
  Keyword.Poisonous n -> [numbered "Poisonous" n]
  Keyword.Champion f -> fmap (\t -> Text.unwords [Text.pack "Champion", Prose.article t, t]) (singular self f)
  Keyword.Changeling -> [Text.pack "Changeling"]
  Keyword.Evoke c -> Cost.keyworded self (keywordWord self) (Text.pack "Evoke") c
  Keyword.Hideaway n -> [numbered "Hideaway" n]
  Keyword.Prowl c -> Cost.keyworded self (keywordWord self) (Text.pack "Prowl") c
  Keyword.Reinforce r -> do
    text <- Cost.cost self (keywordWord self) (Reinforce.cost r)
    [maybe (Text.pack "Reinforce X") (numbered "Reinforce") (Reinforce.amount r) <> Text.pack "\8212" <> text]
  Keyword.Conspire -> [Text.pack "Conspire"]
  Keyword.Persist -> [Text.pack "Persist"]
  Keyword.Wither -> [Text.pack "Wither"]
  Keyword.Devour d -> case (Devour.quality d, Devour.count d) of
    (Nothing, DevourCount.Fixed n) -> [numbered "Devour" n]
    (Just f, DevourCount.Fixed n) -> do
      word <- singular self f
      [Text.pack "Devour " <> word <> Text.pack (" " <> show n)]
    (_, DevourCount.Devoured) -> []
  Keyword.Exalted -> [Text.pack "Exalted"]
  Keyword.Unearth c -> Cost.keyworded self (keywordWord self) (Text.pack "Unearth") c
  Keyword.Fossilize c -> Cost.keyworded self (keywordWord self) (Text.pack "Fossilize") c
  Keyword.Cascade -> [Text.pack "Cascade"]
  Keyword.Annihilator n -> counted "Annihilator" n
  Keyword.LevelUp x -> Cost.keyworded self (keywordWord self) (Text.pack (if LevelUp.splitSecond x then "Split second level up" else "Level up")) (LevelUp.cost x)
  Keyword.Infect -> [Text.pack "Infect"]
  Keyword.Squirrellink -> [Text.pack "Squirrellink"]
  Keyword.Proliferatelink -> [Text.pack "Proliferatelink"]
  Keyword.Onionfect -> [Text.pack "Onionfect"]
  Keyword.BattleCry -> [Text.pack "Battle cry"]
  Keyword.LivingWeapon -> [Text.pack "Living weapon"]
  Keyword.Undying -> [Text.pack "Undying"]
  Keyword.Miracle m -> case m of
    KeywordCost.Stated c -> Cost.keyworded self (keywordWord self) (Text.pack "Miracle") c
    KeywordCost.ManaCostReducedBy _ -> []
  Keyword.Soulbond -> [Text.pack "Soulbond"]
  Keyword.Battlebond -> [Text.pack "Battlebond"]
  Keyword.Overload c -> Cost.keyworded self (keywordWord self) (Text.pack "Overload") c
  Keyword.Unleash -> [Text.pack "Unleash"]
  Keyword.Cipher -> [Text.pack "Cipher"]
  Keyword.Evolve -> [Text.pack "Evolve"]
  Keyword.Extort -> [Text.pack "Extort"]
  Keyword.Fuse -> [Text.pack "Fuse"]
  Keyword.Tribute n -> [numbered "Tribute" n]
  Keyword.Dethrone -> [Text.pack "Dethrone"]
  Keyword.HiddenAgenda -> [Text.pack "Hidden agenda"]
  Keyword.DoubleAgenda -> [Text.pack "Double agenda"]
  Keyword.Outlast c -> Cost.keyworded self (keywordWord self) (Text.pack "Outlast") c
  Keyword.Prowess -> [Text.pack "Prowess"]
  Keyword.Dash c -> Cost.keyworded self (keywordWord self) (Text.pack "Dash") c
  Keyword.Exploit -> [Text.pack "Exploit"]
  Keyword.Menace -> [Text.pack "Menace"]
  Keyword.Renown n -> [numbered "Renown" n]
  Keyword.Awaken {} -> []
  Keyword.Devoid -> [Text.pack "Devoid"]
  Keyword.Ingest -> [Text.pack "Ingest"]
  Keyword.Myriad -> [Text.pack "Myriad"]
  Keyword.Surge c -> Cost.keyworded self (keywordWord self) (Text.pack "Surge") c
  Keyword.Skulk -> [Text.pack "Skulk"]
  Keyword.SpaceSculptor -> [Text.pack "Space sculptor"]
  Keyword.Emerge e -> do
    name <- maybe [Text.pack "Emerge"] (fmap (Text.pack "Emerge from " <>) . singular self) (Emerge.quality e)
    Cost.keyworded self (keywordWord self) name (Emerge.cost e)
  Keyword.Escalate c -> Cost.keyworded self (keywordWord self) (Text.pack "Escalate") c
  Keyword.Melee -> [Text.pack "Melee"]
  Keyword.Crew c -> case Crew.timesEachTurn c of
    Nothing -> [numbered "Crew" (Crew.power c)]
    -- CR 602.5b: its own sentence, Luxurious Locomotive's "Crew 1. Activate
    -- only once each turn."
    Just 1 -> [numbered "Crew" (Crew.power c) <> Text.pack ". Activate only once each turn."]
    Just _ -> []
  Keyword.Fabricate n -> [numbered "Fabricate" n]
  Keyword.Partner -> [Text.pack "Partner"]
  Keyword.PartnerText PartnerText.ReadyToRun -> [Text.pack "Ready to run"]
  Keyword.PartnerText t -> [Text.pack "Partner\8212" <> partnerText t]
  Keyword.PartnerWith name -> [Text.pack "Partner with " <> CardName.unwrap name]
  Keyword.ChooseABackground -> [Text.pack "Choose a Background"]
  Keyword.DoctorsCompanion -> [Text.pack "Doctor's companion"]
  Keyword.Undaunted -> [Text.pack "Undaunted"]
  Keyword.Improvise -> [Text.pack "Improvise"]
  Keyword.Aftermath -> [Text.pack "Aftermath"]
  Keyword.Embalm c -> Cost.keyworded self (keywordWord self) (Text.pack "Embalm") c
  -- Ninja's timing is a sentence of its own, above the keyword's line.
  Keyword.Augment a -> if Augment.instantSpeed a then [] else Cost.keyworded self (keywordWord self) (Text.pack "Augment") (Augment.cost a)
  Keyword.Motivate c -> Cost.keyworded self (keywordWord self) (Text.pack "Motivate") c
  Keyword.Ransom c -> Cost.keyworded self (keywordWord self) (Text.pack "Ransom") c
  Keyword.Eternalize c -> Cost.keyworded self (keywordWord self) (Text.pack "Eternalize") c
  Keyword.Afflict n -> [numbered "Afflict" n]
  Keyword.Ascend -> [Text.pack "Ascend"]
  Keyword.Assist -> [Text.pack "Assist"]
  Keyword.JumpStart -> [Text.pack "Jump-start"]
  Keyword.Mentor -> [Text.pack "Mentor"]
  Keyword.Afterlife n -> [numbered "Afterlife" n]
  Keyword.Riot -> [Text.pack "Riot"]
  Keyword.Spectacle c -> Cost.keyworded self (keywordWord self) (Text.pack "Spectacle") c
  -- CR 601.2a moves the escaping card to the stack before CR 601.2h pays the
  -- cost, so the cards it exiles are "other cards" whatever the filter says.
  Keyword.Escape c -> Cost.keyworded self (keywordWord self) (Text.pack "Escape") c {Cost.Type.components = fmap otherCards (Cost.Type.components c)}
  Keyword.Companion {} -> []
  Keyword.Foretell f -> case f of
    KeywordCost.Stated c -> Cost.keyworded self (keywordWord self) (Text.pack "Foretell") c
    KeywordCost.ManaCostReducedBy _ -> []
  Keyword.Demonstrate -> [Text.pack "Demonstrate"]
  Keyword.Daybound -> [Text.pack "Daybound"]
  Keyword.Nightbound -> [Text.pack "Nightbound"]
  Keyword.Decayed -> [Text.pack "Decayed"]
  Keyword.Cleave c -> Cost.keyworded self (keywordWord self) (Text.pack "Cleave") c
  Keyword.Training -> [Text.pack "Training"]
  Keyword.Compleated -> [Text.pack "Compleated"]
  Keyword.Reconfigure costs -> choosing self (Text.pack "Reconfigure") costs
  Keyword.Blitz c -> Cost.keyworded self (keywordWord self) (Text.pack "Blitz") c
  Keyword.Casualty c -> do
    -- CR 707.9b: the copy's exceptions, its own sentence after the keyword (Ob
    -- Nixilis, the Adversary).
    rider <- case (Set.toList (Casualty.copyLoses c), Casualty.copyLoyalty c) of
      ([], Nothing) -> [[]]
      ([], Just loyalty) -> [[startingLoyalty loyalty]]
      ([Supertype.Listed ListedSupertype.Legendary], Nothing) -> [[Text.pack "isn't legendary"]]
      ([Supertype.Listed ListedSupertype.Legendary], Just loyalty) -> [[Text.pack "isn't legendary", startingLoyalty loyalty]]
      _ -> []
    let amount = maybe (Text.pack "Casualty X") (numbered "Casualty") (Casualty.amount c)
    [if Foldable.null rider then amount else amount <> Text.pack ". The copy " <> Text.intercalate (Text.pack " and ") rider <> Text.pack "."]
  Keyword.ReadAhead -> [Text.pack "Read ahead"]
  Keyword.BedtimeStory -> [Text.pack "Bedtime story"]
  Keyword.FlipAhead -> [Text.pack "Flip ahead"]
  Keyword.Ravenous -> [Text.pack "Ravenous"]
  -- Tokens that aren't legendary are a sentence of the grant's, not worded here.
  Keyword.Squad c -> Cost.keyworded self (keywordWord self) (Text.pack "Squad") (PaidCopies.cost c)
  -- CR 719.1: the inset frame's mana cost, power and toughness.
  Keyword.Prototype p -> [Text.unwords [Text.pack "Prototype", Cost.manaCost (Prototype.cost p), Text.pack "\8212", Text.pack (show (Prototype.power p) <> "/" <> show (Prototype.toughness p))]]
  Keyword.ForMirrodin -> [Text.pack "For Mirrodin!"]
  Keyword.Toxic n -> [numbered "Toxic" n]
  Keyword.Backup b -> Monad.guard (Backup.kind b == CounterKind.PlusOnePlusOne) *> [numbered "Backup" (Backup.count b)]
  Keyword.Bargain -> [Text.pack "Bargain"]
  -- CR 702.167a.
  Keyword.Craft c -> do
    materials <- crafted self (Craft.materials c)
    Cost.keyworded self (keywordWord self) (Text.pack "Craft with " <> materials) (Craft.cost c)
  Keyword.Disguise c -> Cost.keyworded self (keywordWord self) (Text.pack "Disguise") c
  Keyword.Plot c -> Cost.keyworded self (keywordWord self) (Text.pack "Plot") c
  Keyword.ReverseMiracle c -> Cost.keyworded self (keywordWord self) (Text.pack "Reverse miracle") c
  Keyword.Scrycast c -> Cost.keyworded self (keywordWord self) (Text.pack "Scrycast") c
  Keyword.Saddle n -> [numbered "Saddle" n]
  Keyword.Spree -> [Text.pack "Spree"]
  Keyword.Offspring c -> Cost.keyworded self (keywordWord self) (Text.pack "Offspring") (PaidCopies.cost c)
  Keyword.Gift g -> [Text.pack "Gift " <> gift g]
  Keyword.Freerunning c -> Cost.keyworded self (keywordWord self) (Text.pack "Freerunning") c
  Keyword.Impending i -> do
    text <- Cost.cost self (keywordWord self) (Impending.cost i)
    [numbered "Impending" (Impending.counters i) <> Text.pack "\8212" <> text]
  Keyword.Exhaust -> [Text.pack "Exhaust"]
  Keyword.Spark -> [Text.pack "Spark"]
  Keyword.SuperHaste -> [Text.pack "Super haste"]
  Keyword.Boast -> [Text.pack "Boast"]
  Keyword.PowerUp -> [Text.pack "Power-up"]
  Keyword.ClassLevel {} -> []
  Keyword.Forecast -> [Text.pack "Forecast"]
  Keyword.StartYourEngines -> [Text.pack "Start your engines!"]
  Keyword.JobSelect -> [Text.pack "Job select"]
  Keyword.Tiered -> [Text.pack "Tiered"]
  Keyword.Exert (Exert.MkExert Nothing Nothing) -> [Text.pack "Exert"]
  Keyword.Exert _ -> []
  Keyword.Enlist -> [Text.pack "Enlist"]
  Keyword.Bestow c -> Cost.keyworded self (keywordWord self) (Text.pack "Bestow") c
  Keyword.Station -> [Text.pack "Station"]
  Keyword.Mutate c -> Cost.keyworded self (keywordWord self) (Text.pack "Mutate") c
  Keyword.UmbraArmor -> [Text.pack "Umbra armor"]
  Keyword.Retrace -> [Text.pack "Retrace"]
  Keyword.Mayhem Nothing -> [Text.pack "Mayhem"]
  Keyword.Mayhem (Just c) -> Cost.keyworded self (keywordWord self) (Text.pack "Mayhem") c
  Keyword.Madness m -> case m of
    KeywordCost.Stated c -> Cost.keyworded self (keywordWord self) (Text.pack "Madness") c
    KeywordCost.ManaCostReducedBy _ -> []
  Keyword.Rebound -> [Text.pack "Rebound"]
  Keyword.Bank -> [Text.pack "Bank"]
  Keyword.Scavenge c -> Cost.keyworded self (keywordWord self) (Text.pack "Scavenge") c
  Keyword.Encore c -> Cost.keyworded self (keywordWord self) (Text.pack "Encore") c
  Keyword.Teamwork n -> [numbered "Teamwork" n]
  Keyword.WebSlinging c -> Cost.keyworded self (keywordWord self) (Text.pack "Web-slinging") c
  Keyword.Sneak c -> Cost.keyworded self (keywordWord self) (Text.pack "Sneak") c
  Keyword.Increment -> [Text.pack "Increment"]
  Keyword.Storied -> [Text.pack "Storied"]
  Keyword.Mobilize c -> counted "Mobilize" c
  Keyword.Firebending c -> counted "Firebending" c
  Keyword.Transmute c -> Cost.keyworded self (keywordWord self) (Text.pack "Transmute") c
  Keyword.Ustujnin c -> Cost.keyworded self (keywordWord self) (Text.pack "Ustujnin") c
  Keyword.Transfigure c -> Cost.keyworded self (keywordWord self) (Text.pack "Transfigure") c
  -- CR 602.5b, CR 113.6b: what is printed after it, a sentence of its own.
  Keyword.Specialize s -> do
    text <- Cost.keyworded self (keywordWord self) (Text.pack "Specialize") (Specialize.cost s)
    rider <- case (Specialize.condition s, Specialize.fromGraveyard s) of
      (Nothing, False) -> [Text.empty]
      (Nothing, True) -> [Text.pack ". You may also activate this ability if " <> self <> Text.pack " is in your graveyard."]
      (Just (SpecializeCondition.LifeAtMost n), False) -> [Text.pack ". Activate only if a player has " <> Text.pack (show n) <> Text.pack " or less life."]
      (Just (SpecializeCondition.LandsAtLeast n), False) -> [Text.pack ". Activate only if you control " <> Prose.cardinal (toInteger n) <> Text.pack " or more lands."]
      (Just _, True) -> []
    [text <> rider]
  Keyword.Warp c -> Cost.keyworded self (keywordWord self) (Text.pack "Warp") c
  Keyword.Disturb c -> Cost.keyworded self (keywordWord self) (Text.pack "Disturb") c
  Keyword.Harmonize c -> Cost.keyworded self (keywordWord self) (Text.pack "Harmonize") c
  -- An unreturnable is only ever granted (Scotty, Miracle Worker), never printed.
  Keyword.BeamMeUp (BeamMeUp.MkBeamMeUp c Nothing) -> Cost.keyworded self (keywordWord self) (Text.pack "Beam me up") c
  Keyword.BeamMeUp _ -> []

-- | A keyword family as Oracle text names every keyword of it, in lower case
-- ("loses hexproof"), landwalk's as its abilities (Hammerheim, CR 702.14a),
-- for a family whose name is one word; a longer one is not spelled out here
-- yet.
family :: KeywordFamily.KeywordFamily -> [Text.Text]
family f = case f of
  KeywordFamily.Landwalk -> [Text.pack "all landwalk abilities"]
  KeywordFamily.BandsWithOther -> [Text.pack "all \"bands with other\" abilities"]
  _ ->
    let name = Text.pack (show f)
     in (Monad.guard (Text.length (Text.filter Char.isUpper name) == 1) *> [Text.toLower name])

-- | A keyword counting a printed number: "Mobilize 3".
counted :: String -> KeywordCount.KeywordCount keyword -> [Text.Text]
counted name c = case c of
  KeywordCount.Fixed n -> [numbered name n]
  _ -> []

-- | A keyword and its number: "Rampage 2".
numbered :: String -> Natural.Natural -> Text.Text
numbered name n = Text.pack (name <> " " <> show n)

-- | CR 306.5a's loyalty as a copy exception states it: "has starting loyalty X".
startingLoyalty :: Loyalty.Loyalty -> Text.Text
startingLoyalty loyalty =
  Text.pack "has starting loyalty " <> case loyalty of
    Loyalty.Literal n -> Text.pack (show n)
    Loyalty.Variable -> Text.pack "X"
    Loyalty.Star -> Text.pack "*"

-- | What a gift is (CR 702.174d-i).
gift :: Gift.Gift -> Text.Text
gift g = case g of
  Gift.Card -> Text.pack "a card"
  Gift.Food -> Text.pack "a Food"
  Gift.TappedFish s -> Text.pack "a tapped " <> Subtype.subtypeWord s
  Gift.Octopus s -> let word = Subtype.subtypeWord s in Text.unwords [Prose.article word, word]
  Gift.Treasure -> Text.pack "a Treasure"
  Gift.ExtraTurn -> Text.pack "an extra turn"
  Gift.Conjured name -> let word = CardName.unwrap name in Text.unwords [Prose.article word, word]

-- | The words after "partner" (CR 702.124i).
partnerText :: PartnerText.PartnerText -> Text.Text
partnerText t = Text.pack $ case t of
  PartnerText.CharacterSelect -> "Character select"
  PartnerText.FatherAndSon -> "Father & son"
  PartnerText.FriendsForever -> "Friends forever"
  PartnerText.Survivors -> "Survivors"
  PartnerText.KingAndQueen -> "King and Queen"
  PartnerText.ReadyToRun -> "Ready to run"

-- | A keyword and its cost, or the choice of costs printed in its place:
-- "Ward--Discard a card or pay {2}." (Titania, Rugged Rumbler).
choosing :: Text.Text -> Text.Text -> NonEmpty.NonEmpty (Cost.Type.Cost Keyword.Keyword) -> [Text.Text]
choosing self name costs = case costs of
  only :| [] -> Cost.keyworded self (keywordWord self) name only
  _ -> fmap (\(second, _) -> name <> Text.pack "\8212" <> Prose.sentence second) (Cost.paymentChoice self (keywordWord self) costs)

-- | Whether an equip ability has a cost and nothing more.
plainly :: Equip.Equip Keyword.Keyword -> Bool
plainly e = Foldable.null (Equip.costChoices e) && Maybe.isNothing (Equip.timesEachTurn e)

-- | What an equip ability is confined to (CR 702.6c): "Knight", "legendary
-- creature", "commander".
equippable :: Text.Text -> Filter.Type.Filter Keyword.Keyword -> [Text.Text]
equippable self f = case f of
  Filter.Type.IsCommander -> [Text.pack "commander"]
  Filter.Type.HasSubtype _ -> singular self f
  -- "Shaman, Warlock, or Wizard" (Robe of the Archmagi).
  Filter.Type.Or fs | Foldable.all (\g -> case g of Filter.Type.HasSubtype _ -> True; _ -> False) fs -> singular self f
  _ -> singular self (Filter.Type.And [f, Filter.Type.HasCardType CardType.Creature])

-- | One object of a description, with no noun of the context's own: "Goblin",
-- "basic land", "instant or sorcery".
singular :: Text.Text -> Filter.Type.Filter Keyword.Keyword -> [Text.Text]
singular self f = filter (not . Text.null) (Filter.phrase f (keywordWord self) >>= Filter.describe Filter.Singular (Filter.MkNoun Text.empty Nothing))

-- | What a keyword is "from" or "for": a colour as its name ("protection from
-- red"), anything else as the plural it describes ("affinity for artifacts").
quality :: Text.Text -> Filter.Type.Filter Keyword.Keyword -> [Text.Text]
quality self f =
  let general = Filter.phrase f (keywordWord self) >>= Filter.describe Filter.Plural (Filter.MkNoun Text.empty Nothing)
   in case f of
        Filter.Type.HasColor c -> [Filter.color c]
        Filter.Type.Measures (Measures.MkMeasures Measure.ColorCount Comparison.AtLeast (Operand.Literal 2)) -> [Text.pack "multicolored"]
        Filter.Type.Measures (Measures.MkMeasures Measure.ColorCount Comparison.Exactly (Operand.Literal 1)) -> [Text.pack "monocolored"]
        -- "Mana value 3 or greater" (Mistmeadow Skulk).
        Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtLeast (Operand.Literal n)) -> [Text.pack ("mana value " <> show n <> " or greater")]
        Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.Literal n)) -> [Text.pack ("mana value " <> show n <> " or less")]
        -- CR 607.2d.
        Filter.Type.HasChosenColor Nothing -> [Text.pack "the chosen color"]
        Filter.Type.HasChosenCardType ChoiceOrdinal.First -> [Text.pack "the chosen card type"]
        Filter.Type.OfChosenPlayer -> [Text.pack "the chosen player"]
        Filter.Type.HasChosenName NameChooser.AnyChooser -> [Text.pack "the chosen card name"]
        -- Fascist Art Director's, once granted.
        Filter.Type.Printed (PrintedFact.ByArtist artist) -> [artist]
        -- CR 702.16i, CR 702.16k.
        Filter.Type.OfRelatedPlayer PlayerRelation.Opponent -> [Text.pack "each of your opponents"]
        Filter.Type.Shares Trait.Color Anchor.Evaluated -> [Text.pack "each of its colors"]
        _ | f == amongYours -> [Text.pack "each color among permanents you control"]
        -- CR 702.16j.
        Filter.Type.And [] -> [Text.pack "everything"]
        -- CR 700.6: Banish to Another Universe.
        Filter.Type.Or fs | Filter.historic fs -> [Text.pack "historic permanents"]
        -- CR 109.2b: Devoted Caretaker's "from instant spells and from sorcery
        -- spells".
        Filter.Type.And [Filter.Type.IsInZone Zone.Stack, Filter.Type.HasCardType t] | Foldable.elem t [CardType.Instant, CardType.Sorcery] -> [Text.toLower (Filter.cardTypeWord t) <> Text.pack " spells"]
        _ -> general

-- | Of a color some permanent you control is.
amongYours :: Filter.Type.Filter Keyword.Keyword
amongYours = Filter.Type.Shares Trait.Color (Anchor.AnyObject GroupQuantifier.AnyMember AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))

-- | Protection from each color (CR 702.16h).
fromEachColor :: [Keyword.Keyword]
fromEachColor = fmap (\c -> Keyword.Protection (Protection.MkProtection (Filter.Type.Unwritten (Filter.Type.HasColor c)) Nothing)) Color.five

-- | What a craft ability exiles (CR 702.167a): "artifact", "two creatures", "one
-- or more". One of each of several, or cards sharing something, is not spelled
-- out here.
crafted :: Text.Text -> ExileMaterials.ExileMaterials Keyword.Keyword -> [Text.Text]
crafted self m =
  let n = toInteger (ExileMaterials.count m)
      f = ExileMaterials.whichObjects m
      number = Prose.cardinal n <> (if ExileMaterials.orMore m then Text.pack " or more" else Text.empty)
      plain = Foldable.null (ExileMaterials.oneEach m) && Maybe.isNothing (ExileMaterials.sharing m)
   in Monad.guard plain
        *> case (n, ExileMaterials.orMore m, f) of
          (1, False, _) -> singular self f
          (_, _, Filter.Type.And []) -> [number]
          _ -> fmap (\t -> Text.unwords [number, t]) (quality self f)

-- | A keyword as a filter names it: "with flying".
keywordWord :: Text.Text -> Keyword.Keyword -> [Text.Text]
keywordWord self k = fmap Text.toLower (printed self k)

-- | A landwalk's quality as the word before "walk": "swamp" for a Swamp,
-- "snow swamp" for a snow Swamp, "nonbasic land" for a nonbasic land, and
-- "artifact land" for an artifact land (CR 702.14a, CR 702.14c).
landwalk :: Text.Text -> Filter.Type.Filter Keyword.Keyword -> [Text.Text]
landwalk self walked = case walked of
  Filter.Type.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First) -> [Text.pack "Landwalk of the chosen type"]
  f -> do
    p <- Filter.phrase f (keywordWord self)
    adjectives <- Filter.adjectiveText Filter.Singular (Filter.adjectives p)
    -- Old Fogey's "snow-covered plainswalk", its only wording in Oracle text.
    before <- adjectives : fmap (Text.pack "snow-covered" :) (Maybe.maybeToList (List.stripPrefix [Text.pack "snow"] adjectives))
    word <- case (Filter.nouns p, Filter.qualifiers p, f) of
      ([], [], _) -> [Text.pack "landwalk"]
      ([n], [], Filter.Type.HasCardType _) -> [Text.toLower (Filter.singular n) <> Text.pack " landwalk"]
      ([n], [], _) -> [Text.toLower (Filter.singular n) <> Text.pack "walk"]
      _ -> []
    [Prose.capitalise (Text.unwords (before <> [word]))]

-- | Every keyword 'printed' answers for with no payload: the words an
-- ingested card's text may name alone.
standalone :: [Keyword.Keyword]
standalone =
  [ Keyword.Deathtouch,
    Keyword.Defender,
    Keyword.DoubleStrike,
    Keyword.FirstStrike,
    Keyword.LastStrike,
    Keyword.TripleStrike,
    Keyword.AlphaStrike,
    Keyword.Flash,
    Keyword.Flying,
    Keyword.Haste,
    Keyword.Hexproof Nothing,
    Keyword.Indestructible,
    Keyword.Intimidate,
    Keyword.Lifelink,
    Keyword.Tantrum,
    Keyword.Deworded,
    Keyword.Nimble,
    Keyword.Thoughtweft,
    Keyword.CommanderEnchantment,
    Keyword.LivingMetal,
    Keyword.Reach,
    Keyword.Shroud,
    Keyword.Trample,
    Keyword.TrampleOverPlaneswalkers,
    Keyword.Vigilance,
    Keyword.Aggressive,
    Keyword.Banding,
    Keyword.Flanking,
    Keyword.Phasing,
    Keyword.Shadow,
    Keyword.Horsemanship,
    Keyword.Fear,
    Keyword.Provoke,
    Keyword.Storm,
    Keyword.Sunburst,
    Keyword.Epic,
    Keyword.Paradigm,
    Keyword.Convoke TapState.Tapped,
    Keyword.Haunt,
    Keyword.SplitSecond,
    Keyword.Vanishing Nothing,
    Keyword.Delve,
    Keyword.Gravestorm,
    Keyword.Changeling,
    Keyword.Conspire,
    Keyword.Persist,
    Keyword.Wither,
    Keyword.Exalted,
    Keyword.Cascade,
    Keyword.Infect,
    Keyword.Squirrellink,
    Keyword.Proliferatelink,
    Keyword.Onionfect,
    Keyword.BattleCry,
    Keyword.LivingWeapon,
    Keyword.Undying,
    Keyword.Soulbond,
    Keyword.Battlebond,
    Keyword.Unleash,
    Keyword.Cipher,
    Keyword.Evolve,
    Keyword.Extort,
    Keyword.Fuse,
    Keyword.Dethrone,
    Keyword.HiddenAgenda,
    Keyword.DoubleAgenda,
    Keyword.Prowess,
    Keyword.Exploit,
    Keyword.Menace,
    Keyword.Devoid,
    Keyword.Ingest,
    Keyword.Myriad,
    Keyword.Skulk,
    Keyword.Melee,
    Keyword.Partner,
    Keyword.ChooseABackground,
    Keyword.DoctorsCompanion,
    Keyword.Undaunted,
    Keyword.Improvise,
    Keyword.Aftermath,
    Keyword.Ascend,
    Keyword.Assist,
    Keyword.JumpStart,
    Keyword.Mentor,
    Keyword.Riot,
    Keyword.Demonstrate,
    Keyword.Daybound,
    Keyword.Nightbound,
    Keyword.Decayed,
    Keyword.Training,
    Keyword.Compleated,
    Keyword.ReadAhead,
    Keyword.BedtimeStory,
    Keyword.FlipAhead,
    Keyword.Ravenous,
    Keyword.ForMirrodin,
    Keyword.Bargain,
    Keyword.SpaceSculptor,
    Keyword.Spree,
    Keyword.Exhaust,
    Keyword.Spark,
    Keyword.SuperHaste,
    Keyword.Boast,
    Keyword.PowerUp,
    Keyword.Forecast,
    Keyword.StartYourEngines,
    Keyword.JobSelect,
    Keyword.Tiered,
    Keyword.Enlist,
    Keyword.Station,
    Keyword.UmbraArmor,
    Keyword.Retrace,
    Keyword.Rebound,
    Keyword.Bank,
    Keyword.Increment,
    Keyword.Storied,
    Keyword.Mayhem Nothing
  ]

-- | The landwalks 'printed' answers for that an ingested card's text may
-- name: one per basic land type (CR 702.14a, CR 305.6), and Lord of Atlanta's
-- "townwalk". Apart from
-- 'standalone', which holds the keywords the codec writes as a bare tag.
landwalks :: [Keyword.Keyword]
landwalks = fmap (Keyword.Landwalk . Filter.Type.HasSubtype) [Subtype.Listed ListedSubtype.Plains, Subtype.Listed ListedSubtype.Island, Subtype.Listed ListedSubtype.Swamp, Subtype.Listed ListedSubtype.Mountain, Subtype.Listed ListedSubtype.Forest, Subtype.Listed ListedSubtype.Town]

-- | The keywords 'printed' answers for whose payload is one of a few words.
worded :: [Keyword.Keyword]
worded =
  Keyword.Hexproof (Just Filter.Type.IsAbility)
    : Keyword.Convoke TapState.Untapped
    : fmap Keyword.PartnerText [minBound .. maxBound]
      <> fmap Keyword.Gift [Gift.Card, Gift.Food, Gift.TappedFish (Subtype.Listed ListedSubtype.Fish), Gift.Octopus (Subtype.Listed ListedSubtype.Octopus), Gift.Treasure, Gift.ExtraTurn, Gift.Conjured (CardName.MkCardName (Text.pack "Rhystic Study"))]

-- | What a typecycling ability may search for (CR 702.29e).
typecyclings :: [Filter.Type.Filter Keyword.Keyword]
typecyclings =
  let land = Filter.Type.HasCardType CardType.Land
   in fmap Filter.Type.HasSubtype Subtype.everyWorded <> [land, Filter.Type.And [land, Filter.Type.HasSupertype (Supertype.Listed ListedSupertype.Basic)], Filter.Type.And [Filter.Type.HasCardType CardType.Artifact, land]]

-- | The keywords 'printed' answers for with a number alone, each as the
-- function from it: "Crew 3". Backup is not among them: which keywords it
-- grants depends on the printed order of the lines (CR 702.165a), which
-- Oracle text normalised does not keep.
numberedKeywords :: [Natural.Natural -> Keyword.Keyword]
numberedKeywords =
  [ Keyword.Rampage,
    Keyword.Fading,
    Keyword.Amplify,
    Keyword.Modular . Just,
    Keyword.Bushido . KeywordCount.Fixed,
    Keyword.Soulshift . KeywordCount.Fixed,
    Keyword.Dredge,
    Keyword.Bloodthirst . Just,
    Keyword.Graft,
    Keyword.Ripple,
    Keyword.Vanishing . Just,
    Keyword.Absorb,
    Keyword.Frenzy,
    Keyword.Poisonous,
    Keyword.Hideaway,
    \n -> Keyword.Devour Devour.MkDevour {Devour.quality = Nothing, Devour.count = DevourCount.Fixed n},
    Keyword.Annihilator . KeywordCount.Fixed,
    Keyword.Tribute,
    Keyword.Renown,
    \n -> Keyword.Crew Crew.MkCrew {Crew.power = n, Crew.timesEachTurn = Nothing},
    Keyword.Fabricate,
    Keyword.Afflict,
    Keyword.Afterlife,
    \n -> Keyword.Casualty Casualty.MkCasualty {Casualty.amount = Just n, Casualty.copyLoses = Set.empty, Casualty.copyLoyalty = Nothing},
    Keyword.Toxic,
    Keyword.Saddle,
    Keyword.Mobilize . KeywordCount.Fixed,
    Keyword.Firebending . KeywordCount.Fixed,
    Keyword.Teamwork
  ]

-- | The keywords 'printed' answers for with a cost alone, each as the function
-- from it: "Cycling {2}" (CR 702.29a).
costedKeywords :: [Cost.Type.Cost Keyword.Keyword -> Keyword.Keyword]
costedKeywords =
  [ \c -> Keyword.Equip Equip.MkEquip {Equip.cost = c, Equip.costChoices = [], Equip.definedX = Nothing, Equip.quality = Nothing, Equip.target = EquipTarget.Creature, Equip.timesEachTurn = Nothing},
    \c -> Keyword.Equip Equip.MkEquip {Equip.cost = c, Equip.costChoices = [], Equip.definedX = Nothing, Equip.quality = Nothing, Equip.target = EquipTarget.Planeswalker, Equip.timesEachTurn = Nothing},
    \c -> Keyword.Equip Equip.MkEquip {Equip.cost = c, Equip.costChoices = [], Equip.definedX = Nothing, Equip.quality = Nothing, Equip.target = EquipTarget.CreatureOrPlaneswalker, Equip.timesEachTurn = Nothing},
    \c -> Keyword.Ninjutsu Ninjutsu.MkNinjutsu {Ninjutsu.cost = c, Ninjutsu.variant = NinjutsuVariant.Plain},
    \c -> Keyword.Ninjutsu Ninjutsu.MkNinjutsu {Ninjutsu.cost = c, Ninjutsu.variant = NinjutsuVariant.Commander},
    \c -> Keyword.Ninjutsu Ninjutsu.MkNinjutsu {Ninjutsu.cost = c, Ninjutsu.variant = NinjutsuVariant.FixedCommander},
    \c -> Keyword.Ninjutsu Ninjutsu.MkNinjutsu {Ninjutsu.cost = c, Ninjutsu.variant = NinjutsuVariant.Library},
    \c -> Keyword.Emerge Emerge.MkEmerge {Emerge.cost = c, Emerge.quality = Nothing},
    Keyword.MoreThanMeetsTheEye,
    \c -> Keyword.Ward Ward.MkWard {Ward.cost = NonEmpty.singleton c, Ward.perEach = Nothing},
    Keyword.CumulativeUpkeep,
    Keyword.Buyback,
    \c -> Keyword.Cycling Cycling.MkCycling {Cycling.cost = c, Cycling.searchFor = Nothing},
    \c -> Keyword.Echo Echo.MkEcho {Echo.cost = c, Echo.definedX = Nothing},
    Keyword.Kicker,
    Keyword.Multikicker,
    Keyword.Flashback,
    Keyword.Flashforward,
    \c -> Keyword.Morph Morph.MkMorph {Morph.cost = c, Morph.variant = MorphVariant.Plain},
    \c -> Keyword.Morph Morph.MkMorph {Morph.cost = c, Morph.variant = MorphVariant.Mega},
    \c -> Keyword.Morph Morph.MkMorph {Morph.cost = c, Morph.variant = MorphVariant.Nega},
    \c -> Keyword.Morph Morph.MkMorph {Morph.cost = c, Morph.variant = MorphVariant.Spell},
    Keyword.Entwine,
    Keyword.Replicate,
    Keyword.Recover,
    Keyword.AuraSwap,
    Keyword.Fortify,
    Keyword.Evoke,
    Keyword.Prowl,
    Keyword.Unearth,
    Keyword.Fossilize,
    \c -> Keyword.LevelUp LevelUp.MkLevelUp {LevelUp.cost = c, LevelUp.splitSecond = False},
    \c -> Keyword.LevelUp LevelUp.MkLevelUp {LevelUp.cost = c, LevelUp.splitSecond = True},
    Keyword.Miracle . KeywordCost.Stated,
    Keyword.Overload,
    Keyword.Outlast,
    Keyword.Dash,
    Keyword.Surge,
    Keyword.Escalate,
    Keyword.Embalm,
    \c -> Keyword.Augment Augment.MkAugment {Augment.cost = c, Augment.instantSpeed = False},
    Keyword.Motivate,
    Keyword.Ransom,
    Keyword.Eternalize,
    Keyword.Spectacle,
    Keyword.Escape,
    Keyword.Foretell . KeywordCost.Stated,
    Keyword.Cleave,
    Keyword.Reconfigure . NonEmpty.singleton,
    Keyword.Blitz,
    \c -> Keyword.Squad (PaidCopies.MkPaidCopies c False),
    Keyword.Disguise,
    Keyword.Plot,
    Keyword.ReverseMiracle,
    Keyword.Scrycast,
    \c -> Keyword.Offspring (PaidCopies.MkPaidCopies c False),
    Keyword.Freerunning,
    Keyword.Bestow,
    Keyword.Mutate,
    Keyword.Mayhem . Just,
    Keyword.Madness . KeywordCost.Stated,
    Keyword.Scavenge,
    Keyword.Encore,
    Keyword.WebSlinging,
    Keyword.Sneak,
    Keyword.Transmute,
    Keyword.Transfigure,
    Keyword.Ustujnin,
    Keyword.Warp,
    Keyword.Disturb,
    Keyword.Harmonize,
    \c -> Keyword.BeamMeUp (BeamMeUp.MkBeamMeUp c Nothing)
  ]

-- | The keywords 'printed' answers for with a number and a cost, each as the
-- function from them: "Reinforce 1\8212{1}{W}" (CR 702.77a), "Suspend
-- 4\8212{G}" (CR 702.62a). Nothing is an N printed X ("Reinforce X\8212{X}{W}{W}"),
-- answered by the keywords 'printed' renders that way.
numberedCostedKeywords :: [Maybe Natural.Natural -> Cost.Type.Cost Keyword.Keyword -> Maybe Keyword.Keyword]
numberedCostedKeywords =
  [ \n c -> Just (Keyword.Reinforce Reinforce.MkReinforce {Reinforce.amount = n, Reinforce.cost = c}),
    \n c -> fmap (\m -> Keyword.Suspend (Just Suspend.MkSuspend {Suspend.counters = SuspendCounters.Literal m, Suspend.cost = c, Suspend.fromCommandZone = False})) n,
    \n c -> fmap (\m -> Keyword.Impending Impending.MkImpending {Impending.counters = m, Impending.cost = c}) n
  ]

-- | A component exiling cards from a graveyard as one exiling other cards
-- than the source.
otherCards :: CostComponent.CostComponent k -> CostComponent.CostComponent k
otherCards c = case c of
  CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard n f end scope sharing) ->
    CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard n (Filter.Type.And [Filter.Type.Not Filter.Type.IsSource, f]) end scope sharing)
  _ -> c
