{-# LANGUAGE Safe #-}

-- Oracle text a card file can be checked against (#9). Parun.IngestSpec asserts
-- that each pool card 'render' answers for says what its faces' Face.oracleText
-- says, modulo Parun.Oracle.Normalise.normalise.
--
-- Rendering is compositional over the DSL, never a lookup of known cards'
-- wordings (#5477). That check sees what a card says, never what it does
-- (docs/design.md section 4).
module Parun.Oracle where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Continuous as Continuous
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Effect as Effect
import qualified Parun.Oracle.Face as Face.Oracle
import qualified Parun.Oracle.Filter as Filter.Oracle
import qualified Parun.Oracle.Keyword as Keyword
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Replacement as Replacement
import qualified Parun.Oracle.Syntax.Ability as Ability
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Chance as Chance
import qualified Parun.Oracle.Syntax.Conjuring as Conjuring
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Melding as Melding
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Section as Section
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Trigger as Syntax.Trigger
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.Specialize as Specialize
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Zone as Zone

-- | The card's rules text in its current Oracle wording, or 'Nothing' for a
-- card some part of which is not rendered yet: each face's ('renderFace'),
-- faces apart by a line holding "//".
render :: Card.Card -> Maybe Text.Text
render = fmap (Text.intercalate (Text.pack "\n//\n") . fmap (Text.intercalate (Text.pack "\n") . Foldable.concatMap (take 1) . snd) . NonEmpty.toList) . rendering

-- | The name of each face of a card this renders and its abilities, each with its
-- wordings; or 'Nothing' for a card some part of which is not rendered yet.
rendering :: Card.Card -> Maybe (NonEmpty.NonEmpty (CardName.CardName, [[Text.Text]]))
rendering card = renderingBy card (fmap described (Card.faces card))

-- | 'rendering', given how each face's abilities are worded, in the card's order.
renderingBy :: Card.Card -> NonEmpty.NonEmpty [Described] -> Maybe (NonEmpty.NonEmpty (CardName.CardName, [[Text.Text]]))
renderingBy card describing = do
  faces <- renderable card
  let each = NonEmpty.zipWith (\face -> (,) (Face.name face) . fmap wordings) faces describing
  Monad.guard (not (Foldable.any (Foldable.any Foldable.null . snd) each))
  Just each

-- | A face's rules text: the head wording of each ability, one per line.
renderFace :: Face.Face Card.Card -> Maybe Text.Text
renderFace face = fmap (Text.intercalate (Text.pack "\n")) (traverse Maybe.listToMaybe (faceAbilities face))

-- | The card's abilities, each with every wording of it Oracle uses, the
-- current first, and none for an ability not rendered yet. An ability's
-- wordings are its own, so the choices of one ability add to those of the
-- next rather than multiplying with them. Only a card 'renderable' answers
-- for is read: every ability of any other card is listed unrendered.
abilities :: Card.Card -> [[Text.Text]]
abilities card = case renderable card of
  Just faces -> Foldable.concatMap faceAbilities faces
  Nothing -> Foldable.concatMap (fmap (const []) . faceAbilities) (Card.faces card)

-- | The card's faces, each one's text its own, when they are as many as its
-- layout has: one for a normal card and a meld card (CR 713.1b), and more for
-- any other.
renderable :: Card.Card -> Maybe (NonEmpty.NonEmpty (Face.Face Card.Card))
renderable card = do
  let single = Foldable.length (Card.faces card) == 1
      alone = case Card.layout card of
        Layout.Normal -> True
        Layout.Meld _ -> True
        Layout.Split -> False
        Layout.Room half -> Maybe.isJust half
        Layout.Flip -> False
        Layout.Adventure -> False
        Layout.Omen -> False
        Layout.Preparation -> False
        Layout.Transforming -> False
        Layout.ModalDoubleFaced -> False
  Monad.guard (single == alone)
  Just (Card.faces card)

-- | What a face that attaches is to its host: "enchanted", "equipped".
attachedWord :: Face.Face Card.Card -> Maybe Text.Text
attachedWord face =
  let bestowed = Foldable.any (\k -> case k of Keyword.Type.Bestow _ -> True; _ -> False) (Map.keys (Face.keywords face))
      -- What it becomes, no Equipment as printed (Domesticated Watercourse).
      becomes = do
        Effect.Type.ModifyTarget m <- Foldable.concatMap (Foldable.concatMap (Foldable.toList . Mode.allEffects) . Modal.modes . ActivatedAbility.modal) (Face.activatedAbilities face)
        Modification.Subtype _ subtype <- [ModifyTarget.modification m]
        Monad.guard (subtype == Subtype.Listed ListedSubtype.Equipment && ModifyTarget.ref m == ObjectRef.InSlot Target.selfSlot)
        [subtype]
   in Continuous.attachedWord (Set.fromList (TypeLine.subtypes (Face.typeLine face) <> becomes)) bestowed

-- | What a face's abilities call the object it is attached to.
attachedTo :: Face.Face Card.Card -> [Text.Text]
attachedTo face = do
  word <- Maybe.maybeToList (attachedWord face)
  slot' <-
    Face.enchant face <> (Monad.guard (Foldable.null (Face.enchant face)) *> [TargetSlot.required Pool.Creatures Nothing])
  let context = contextOf (CardName.unwrap (Face.name face)) []
      unheld = TargetSlot.filter slot' >>= conjoined . filter (not . Noun.isHeld) . Noun.conjuncts
      conjoined fs = Monad.guard (not (Foldable.null fs)) *> Just (Noun.conjunction fs)
  -- Free: a later reference leaves out what the enchant ability asks of
  -- the creature's controller (Aquitect's Defenses).
  (one, _) <- Target.described context slot' <> Target.described context slot' {TargetSlot.filter = unheld} <> Target.described context slot' {TargetSlot.filter = Nothing}
  -- Free: a later reference may be "that creature" (Unstable Mutation).
  [word <> Text.pack " " <> one, Text.pack "that " <> one]

-- | What casting a face costs besides its mana cost (CR 118.8).
additionalCosts :: Face.Face Card.Card -> [Syntax.Cost.Additional]
additionalCosts face =
  (Monad.guard (not (Foldable.null (CastingCosts.additionalCosts (Face.castingCosts face)))) *> [Syntax.Cost.Paid (CastingCosts.additionalCosts (Face.castingCosts face))])
    <> fmap Syntax.Cost.OneOf (CastingCosts.additionalCostChoices (Face.castingCosts face))
    <> fmap Syntax.Cost.Optional (CastingCosts.optionalCosts (Face.castingCosts face))

-- | The scope a face's abilities are rendered in.
scopeOf :: Face.Face Card.Card -> Scope.Scope
scopeOf face =
  let stamped = Foldable.fold (Face.oracleText face)
      -- With its reminders, and without.
      reminding = Text.toLower stamped
      lowered = Text.toLower printed
      -- What becomes an Aura, as a Licid does, has a host its type line does not
      -- tell of, and "enchanted land" is one of a land type.
      named = filter (\w -> Text.isInfixOf w reminding) (fmap Text.pack ["enchanted creature", "enchanted land", "enchanted permanent", "enchanted artifact", "enchanted artifact creature", "enchanted enchantment", "enchanted planeswalker", "fortified land"])
      printedAbove = case List.break (Text.isPrefixOf (Text.pack "backup ")) (Text.lines lowered) of
        (lines', _ : _) -> Set.fromList (Foldable.concatMap (Foldable.concat . take 1 . Ability.keywords . Text.strip) lines')
        _ -> Set.empty
      offered =
        Set.fromList $ do
          line <- fmap Text.strip (Text.lines lowered)
          Monad.guard (Foldable.any (\w -> Text.isPrefixOf (Text.pack w) line) ["kicker ", "multikicker ", "teamwork "])
          Foldable.concat (take 1 (Ability.keywords line))
      -- What is after each "named ", "Partner with " or "were the card ", and
      -- after the "or" of two names or the "and" or comma of those of several
      -- things.
      naming = do
        after <- foldMap (\w -> drop 1 (Text.splitOn (Text.pack w) printed)) ["named ", "Partner with ", "as though they were the card "]
        ListUtils.nubOrd (after : foldMap (\w -> drop 1 (Text.splitOn (Text.pack w) after)) (" or " : (Monad.guard (tells ["s named "]) *> [" and "]) <> (Monad.guard (tells ["cards named "]) *> [", ", ", and "])))
      printed = Text.Extra.withoutReminders stamped
      opening = Text.pack "as an additional cost"
      -- What the text says is paid besides the mana cost.
      paid = do
        Monad.guard (Text.isInfixOf opening reminding)
        passage <- filter (Text.isPrefixOf opening) (passages face)
        a <- take 1 (Ability.parse Scope.empty passage)
        Ability.Additional (Syntax.Cost.Paid cs) <- Foldable.fold (Ability.spread a)
        cs
      optional = do
        Monad.guard (Text.isInfixOf (opening <> Text.pack " to cast ") reminding)
        passage <- filter (Text.isPrefixOf opening) (passages face)
        Ability.Additional a <- take 1 (Ability.parse Scope.empty passage)
        foldMap (Foldable.concatMap Syntax.Cost.binding . Cost.Type.components) (Syntax.Cost.waivable a)
      -- What the text says it may be cast for instead, of mana alone.
      substitutes = do
        Monad.guard (tells ["} cost was paid"])
        passage <- filter (Text.isInfixOf (Text.pack "} rather than pay ~'s mana cost")) (passages face)
        Ability.Alternative a <- take 1 (Ability.parse Scope.empty passage)
        Monad.guard (Foldable.null (Cost.Type.components (AlternativeCost.cost a))) *> Foldable.toList (Cost.Type.mana (AlternativeCost.cost a))
      -- What the text says is chosen as it enters.
      chosen = do
        let ways = ["enters, choose ", "enters, secretly choose a number "]
        Monad.guard (tells ways)
        passage <- filter (\t -> Text.isPrefixOf (Text.pack "as ") t && Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) ways) (passages face)
        Ability.Entering r <- take 1 (Ability.parse Scope.empty passage)
        [Static.choices r]
      -- What a chapter says is chosen, for the chapters after it.
      recited = Monad.guard (Foldable.any (Text.isSuffixOf (Text.pack " \8212 choose a card name.")) (Text.lines lowered)) *> [Set.singleton Scope.CardName]
      -- What its cards exiled face down are to you.
      tells :: [String] -> Bool
      tells = Foldable.any (\w -> Text.isInfixOf (Text.pack w) lowered)
      veil
        | not (tells ["face down"]) = Scope.Bare
        -- A drafted card was looked at first
        -- (docs/decisions/whether-a-drafter-may-look-at-the-card-they-exile-face-down.md).
        | tells ["look at", "draft a card from "] = Scope.Bare
        | otherwise = Scope.Unseen
      announced = Syntax.Cost.announcing paid || Foldable.any (Foldable.elem ManaSymbol.Variable . ManaCost.unwrap) (Face.manaCost face)
      -- A conspiracy's name was chosen before the game (CR 702.106a).
      agenda = Monad.guard (tells ["hidden agenda"] && Foldable.elem (Text.pack "hidden agenda") (passages face)) *> [Set.singleton Scope.CardName]
      costed = Syntax.Cost.numbered_ paid Scope.empty
   in costed
        { Scope.title = CardName.unwrap (Face.name face),
          Scope.choices = Set.unions (chosen <> recited <> agenda),
          Scope.melded = Maybe.listToMaybe (Melding.results face),
          Scope.spellbook = Conjuring.spellbooks face,
          Scope.forms = foldMap (\k -> case k of Keyword.Type.Specialize spec -> Specialize.forms spec; _ -> Map.empty) (Map.keys (Face.keywords face)),
          Scope.above = printedAbove,
          Scope.offers = offered,
          Scope.overloaded = Foldable.any (Text.isPrefixOf (Text.pack "overload ") . Text.strip) (Text.lines lowered),
          Scope.extra = Maybe.listToMaybe optional,
          Scope.substitute = Maybe.listToMaybe substitutes,
          Scope.cited = naming,
          Scope.yielded = Scope.yielded costed <> (Monad.guard (Foldable.any (Text.isPrefixOf (Text.pack "emerge ") . Text.strip) (Text.lines lowered)) *> [(Text.pack "the sacrificed creature", Target.emergedSlot)]),
          Scope.victim = Syntax.Cost.victims paid,
          Scope.announced = announced,
          Scope.tokened = tells ["created with"],
          Scope.veil = veil,
          -- An X in a cycling cost is that of what cycling triggers too, and one in a
          -- morph or disguise cost that of what turning it up does (CR 702.37f, CR
          -- 702.168e).
          Scope.known = if announced || Foldable.any (\w -> Text.isInfixOf (Text.pack w) reminding) ["cycling {x}", "morph {x}", "disguise {x}"] then Scope.Announced else Scope.Unknown,
          Scope.host = ListUtils.nubOrd (fmap Text.toLower (attachedTo face) <> named),
          Scope.kinds = Set.map Filter.HasCardType (TypeLine.types (Face.typeLine face)) <> Set.fromList (fmap Filter.HasSubtype (TypeLine.subtypes (Face.typeLine face)))
        }

-- | A face's stamped text as the passages 'Ability.parse' reads, one per
-- ability. An instant's or sorcery's paragraphs are one spell ability (CR
-- 113.3a) but for those that say otherwise. A heading that is a keyword's name
-- stays, since the rest of the paragraph alone would misread it, and the
-- paragraphs a level or a station symbol qualifies are one passage with it (CR
-- 711.2, CR 717.2, CR 722.2).
passages :: Face.Face Card.Card -> [Text.Text]
passages face = passagesBy (Normalise.selfReferences (Face.typeLine face)) face

-- | Each passage with its readings. A name that is also a word of the text --
-- "Exile target creature", on Exile -- is taken for that word where the text
-- reads no other way (CR 201.5).
readings :: Face.Face Card.Card -> [(Text.Text, [Ability.Ability])]
readings face = readingsIn (scopeOf face) face

-- | 'readings', given the face's 'scopeOf'.
readingsIn :: Scope.Scope -> Face.Face Card.Card -> [(Text.Text, [Ability.Ability])]
readingsIn scope = fmap fst . stoppingIn scope

-- | 'readings', each with what is left of the passage where it stops if it has
-- none, given what the text melds a pair into and the names in the card's
-- spellbook, where the face does not hold them.
stopping :: Maybe Card.Card -> [CardName.CardName] -> Face.Face Card.Card -> [((Text.Text, [Ability.Ability]), Text.Text)]
stopping melded spellbook face =
  let own = scopeOf face
   in stoppingIn own {Scope.melded = Monad.mplus (Scope.melded own) melded, Scope.spellbook = if Foldable.null (Scope.spellbook own) then spellbook else Scope.spellbook own} face

-- | 'stopping', in the scope given.
stoppingIn :: Scope.Scope -> Face.Face Card.Card -> [((Text.Text, [Ability.Ability]), Text.Text)]
stoppingIn scope face =
  let reading passage = let (found, rest) = Ability.stopping scope passage in ((passage, found), rest)
      others = fmap (\by -> passagesBy by face) [Normalise.fullReferences, \_ t -> Normalise.nounReferences t]
      settle (passage, candidates) = Maybe.fromMaybe (reading passage) (Foldable.find (not . Foldable.null . snd . fst) (fmap reading (ListUtils.nubOrd (passage : candidates))))
      aligned = filter ((== Foldable.length printed) . Foldable.length) others
      printed = passages face
      -- Looked at only for a passage not read as it is.
      nth i = Maybe.mapMaybe (Maybe.listToMaybe . drop i) aligned
      -- What the box beside a station symbol makes of it, which no text says.
      boxed = Ability.boxedBy (Section.boxOf (Foldable.fold (Face.oracleText face)) (Face.staticAbilities face))
   in fmap (Bifunctor.first (fmap (fmap boxed)) . settle) (zip printed (fmap nth [0 ..]))

-- | How the wordings of what a text is read as stand to the text, the nearest
-- first, modulo 'Normalise.normalise' and the headings 'passages' drops.
data Fidelity
  = -- | The first wording is the text.
    Preferred
  | -- | Another wording is.
    Admitted
  | -- | None is, though one may be read the same again.
    Reworded
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | How a passage's reading is worded in the face it is of, given its 'scopeOf'.
fidelity :: Scope.Scope -> Face.Face Card.Card -> Text.Text -> Ability.Ability -> Fidelity
fidelity scope face passage said =
  let -- The box beside a station symbol is not in its text.
      reading = Ability.boxedBy (const Nothing) said
      pieces = Normalise.normalise (Face.typeLine face) (Face.name face)
      -- Most are found among the few wordings whose every clause is there.
      asked = scope {Scope.wanted = Just passage}
      saying s = fmap ((== pieces passage) . pieces) (Ability.wordings id s reading)
   in if Foldable.or (take 1 (saying scope))
        then Preferred
        else if Foldable.any Foldable.or [saying asked {Scope.aimed = Just passage}, saying asked] then Admitted else Reworded

-- | The furthest 'fidelity' among a card's passages, or 'Nothing' for a card some
-- part of whose text is not read, given the 'readings' of each face.
standing :: Card.Card -> [(Face.Face Card.Card, [(Text.Text, [Ability.Ability])])] -> Maybe Fidelity
standing card =
  let worst (face, said) = let scope = scopeOf face in fmap (uncurry (fidelity scope face)) said
   in fmap (Foldable.foldl' max Preferred . Foldable.concatMap worst) . readInFull card

-- | The passages of each face of a card read in full, each with its reading, or
-- 'Nothing' for a card some part of whose text is not read, given the 'readings'
-- of each face.
readInFull :: Card.Card -> [(Face.Face Card.Card, [(Text.Text, [Ability.Ability])])] -> Maybe [(Face.Face Card.Card, [(Text.Text, Ability.Ability)])]
readInFull card faces = do
  Monad.void (renderable card)
  Monad.guard (Foldable.all (\(face, _) -> Maybe.isJust (Face.oracleText face)) faces)
  traverse (traverse (traverse (traverse Maybe.listToMaybe))) faces

-- | 'passages', given how a card's name becomes "~".
passagesBy :: (CardName.CardName -> Text.Text -> Text.Text) -> Face.Face Card.Card -> [Text.Text]
passagesBy named face =
  let -- An Attraction's "Prize" is part of its visit ability (CR 702.159b).
      labels = Set.fromList (fmap Text.pack ["boast", "exhaust", "forecast", "maxspeed", "powerup", "prize", "solved", "tosolve", "visit"] <> fmap Text.Extra.headingKey Normalise.anchors)
      clean = named (Face.name face) . Text.toLower . Text.Extra.withoutReminders . Normalise.withoutHeadingsBut labels
      paragraphs = bulleted (filter (not . Text.null) (fmap Text.strip (Text.lines (foldMap clean (Face.oracleText face)))))
      -- A mode is part of the ability it is a mode of (CR 700.2).
      bulleted ts = case ts of
        -- So is a line of a table of results (CR 706.3a).
        -- Nothing is said between "tiered" and its modes (CR 702.183a).
        t : rest@(_ : _) | t == Text.pack "tiered" -> t : bulleted rest
        t : next : rest | (Text.isPrefixOf (Text.pack "\8226") next && not (anchored next)) || Chance.tabled t next -> bulleted ((t <> Text.pack " " <> next) : rest)
        t : rest -> t : bulleted rest
        [] -> []
      -- An ability a word chosen as the source entered names (CR 614.12c).
      anchored t = Foldable.any (\w -> Text.isPrefixOf (Text.pack "\8226 " <> Text.toLower w <> Text.pack " \8212 ") t) Normalise.anchors
      -- "~ enters tapped. As it enters, choose a color." is two abilities.
      -- So are "You may exert ~ as it attacks. When you do, ..." (CR 701.43d).
      separately t = Foldable.concatMap (uncurry (parted t)) [("you may exert ~ ", ". when you do, "), ("as ~ enters, choose ", ". ~ enters with "), ("~ enters ", ". as it enters, choose ")]
      parted t opener next = do
        Monad.guard (Text.isPrefixOf (Text.pack opener) t)
        let (before, after) = Text.Extra.breakOn (Text.pack next) t
        Monad.guard (not (Text.null after))
        [before <> Text.pack ".", Text.drop 2 after]
      cut t = case separately t of
        [] -> [t]
        ts -> ts
      apart t =
        not (Foldable.null (Ability.keywords t))
          || Foldable.any (\opener -> Text.isPrefixOf (Text.pack opener) t) ["a deck can have ", "as an additional cost", "cast ~", "~ c", "you may cast ~", "splice", "starting intensity ", "treat ~", "affinity", "flashback", "forecast", "suspend", "when you cast ~", "x can't be 0.", "{"]
          -- "Whenever ... this turn" is a delayed trigger, the spell's own.
          || (Text.isPrefixOf (Text.pack "when") t && not (Foldable.any (\time -> Text.isInfixOf (Text.pack time) t) ["this turn", "this combat"]))
          || Text.isInfixOf (Text.pack "rather than pay ~'s mana cost") t
          -- "During your turn, ~ costs {3} less to cast."
          || (Foldable.any (\opener -> Text.isPrefixOf (Text.pack opener) t) ["during ", "if "] && Text.isInfixOf (Text.pack ", ~ costs {") t)
          || (Text.isPrefixOf (Text.pack "if ") t && Text.isInfixOf (Text.pack ", you may cast ~ ") t)
      -- What is done "if you do" ends with its paragraph (Witch's Mark), and so does
      -- a mode (Bind to Secrecy).
      joined ts = case ts of
        t : rest@(_ : _) -> t <> Text.pack (if Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) [". if you do, ", "\8226 "] then "\n" else " ") <> joined rest
        _ -> Text.unwords ts
      spells = not (Set.disjoint (Set.fromList [CardType.Instant, CardType.Sorcery]) (TypeLine.types (Face.typeLine face)))
      (others, spell) = List.partition apart paragraphs
   in if spells then others <> filter (not . Text.null) [joined spell] else Foldable.concatMap cut (Section.sections paragraphs)

-- | Whether the text says what the card's face of that name says: each of
-- the face's abilities takes one of its wordings' pieces from the text's,
-- modulo 'Normalise.normalise' and the text's flavor words
-- ('Normalise.withoutFlavorWords'), and none is left over. A card some part of
-- which is not rendered yet says nothing; nor does a name no face has.
says :: Card.Card -> CardName.CardName -> Text.Text -> Bool
says card name text = Foldable.any (Foldable.any (\(face, (called, each)) -> called == name && wordedAs face text each) . NonEmpty.zip (Card.faces card)) (rendering card)

-- | 'says' of one face's abilities, each with its wordings.
wordedAs :: Face.Face Card.Card -> Text.Text -> [[Text.Text]] -> Bool
wordedAs face text = Foldable.any Foldable.null . leftovers face text

-- | The text's pieces left over once each ability has taken the pieces of one
-- of its wordings, one list per way they can. The face keeps no printed
-- order, so abilities pair with the text as a multiset, as
-- 'Normalise.normalise' sorts lines; a spell's wording is treated as one
-- unit across paragraphs, so it takes pieces from several lines.
leftovers :: Face.Face Card.Card -> Text.Text -> [[Text.Text]] -> [[Text.Text]]
leftovers face text =
  let pieced = Normalise.normalise (Face.typeLine face) (Face.name face)
      taken pieces = Maybe.mapMaybe (without pieces . pieced)
   in Foldable.foldlM taken (pieced (Normalise.withoutFlavorWords text))

-- | The first sorted list less the second, or 'Nothing' when the second is
-- not a sub-multiset of the first.
without :: (Ord a) => [a] -> [a] -> Maybe [a]
without whole part = case (whole, part) of
  (_, []) -> Just whole
  ([], _ : _) -> Nothing
  (w : ws, p : ps) -> case compare w p of
    LT -> fmap (w :) (without ws part)
    EQ -> without ws ps
    GT -> Nothing

-- | A face's abilities, each with its wordings ('described').
faceAbilities :: Face.Face Card.Card -> [[Text.Text]]
faceAbilities = fmap wordings . described

-- | One of a face's abilities as 'described' reads it.
data Described = MkDescribed
  { kind :: Kind,
    -- | The card data it is read from, shown: what 'blockers' reads
    -- constructor names off. A keyword is shown with the face's other
    -- keywords, and a combat restriction with its other restrictions, since
    -- Oracle text joins them.
    node :: String,
    -- | Every wording Oracle uses, the current first; none when it is not
    -- rendered yet.
    wordings :: [Text.Text]
  }
  deriving (Eq, Show)

-- | Which part of a face an ability is read from.
data Kind
  = Keyword
  | Enchant
  | DefiningPowerToughness
  | DefiningColors
  | Static
  | Replacement
  | CombatRestriction
  | PlayerRule
  | Spell
  | CastingRestriction
  | Activated
  | Triggered
  | -- | A symbol and the abilities it qualifies.
    Section
  | DeckLimit
  | -- | A face field nothing here reads.
    Unread
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | A face's abilities, each with its wordings. A face with no rules text has
-- none. Whatever else the face holds is one more ability, never rendered: the
-- face with the fields rendered here cleared must be 'Face.Oracle.bare', so a
-- field nothing here renders keeps the card unrendered rather than silently
-- left out.
described :: Face.Face Card.Card -> [Described]
described face = describedBy (readings face) face

-- | 'described', given the face's 'readings'.
describedBy :: [(Text.Text, [Ability.Ability])] -> Face.Face Card.Card -> [Described]
describedBy heard named =
  let -- As the text has them, a delayed ability being part of what creates it.
      inlined = Reflexive.inlinedFace named
      -- The sections the grammar reads in the face's own text and the face holds,
      -- each worded as one ability, and the face without them.
      (face, sectioned) =
        Foldable.foldl'
          (\(f, found) (passage, x) -> maybe (f, found) (\left -> (left, MkDescribed Section (show x) (sectional passage x <> passed x) : found)) (Ability.spread x >>= Maybe.listToMaybe . Maybe.mapMaybe (Foldable.foldlM lacking f) . calledBy f))
          (inlined, [])
          (do (passage, meanings) <- heard; x <- take 1 meanings; Monad.guard (several x); pure (passage, x))
      several x = case x of
        Ability.Section _ _ -> True
        Ability.Joined _ -> True
        _ -> False
      -- The face's own names for its abilities, which no text says.
      calledBy f as = as : fmap (\name -> fmap (Ability.renamed (const name)) as) (Maybe.mapMaybe ActivatedAbility.name (Face.activatedAbilities f))
      -- The section's own passage comes second, as 'also' puts another's, and an
      -- ability word may stand after its symbol (The Weatherseed Treaty).
      sectional passage x =
        let ws = headed (wording x)
            dash = Text.pack " \8212 "
            within w = do
              let (symbol, after) = Text.breakOn dash w
              Monad.guard (not (Text.null after))
              heading <- foldMap (Normalise.abilityWords . Text.drop (Text.length dash) . snd . Text.breakOn dash) (Text.lines (Foldable.fold (Face.oracleText named)))
              [symbol <> dash <> heading <> Text.drop (Text.length dash) after]
         in ListUtils.nubOrd (foldMap (\(first, more) -> [first, bulleted passage] <> within first <> within (bulleted passage) <> more) (List.uncons ws))
      self = CardName.unwrap (Face.name face)
      host = attachedTo face
      context = (contextOf self host) {Target.types = Set.toList (TypeLine.types (Face.typeLine face))}
      -- A printed loyalty (CR 306.5a), defense (CR 310.4a) or vanguard modifier
      -- (CR 313.6, CR 313.7) is no Oracle text, as power is not.
      rest = face {Face.banned = False, Face.loyalty = Nothing, Face.defense = Nothing, Face.canBeYourCommander = False, Face.deckRules = Set.empty, Face.startingIntensity = Nothing, Face.minimumX = 0, Face.openingHandActions = [], Face.vanguard = Nothing, Face.keywords = Map.empty, Face.spell = Face.defaultSpell, Face.modeCosts = if priced then Map.empty else Face.modeCosts face, Face.modeChooser = PlayerRelation.You, Face.activatedAbilities = [], Face.triggeredAbilities = [], Face.staticAbilities = [], Face.replacementEffects = [], Face.combatRestrictions = [], Face.attackCosts = [], Face.blockCosts = [], Face.attachRestrictions = [], Face.counterRestrictions = [], Face.keywordCostRestrictions = [], Face.attackRequirements = [], Face.blockRequirements = [], Face.blockPermissions = [], Face.rulePermissions = [], Face.untapRestrictions = [], Face.activationProhibitions = [], Face.targetRestrictions = [], Face.objectRestrictions = [], Face.counterability = Counterability.Counterable, Face.playerAbilities = [], Face.enchant = [], Face.characteristicPT = Nothing, Face.characteristicColors = Nothing, Face.deckLimit = Nothing, Face.countsAsNamedFor = Set.empty, Face.countsAsCreatures = Nothing, Face.castingRestrictions = [], Face.castingPermissions = [], Face.delayedAbilities = Map.differenceWith (\a b -> if a == b then Nothing else Just a) (Face.delayedAbilities face) (foldMap Casting.penalties (Face.castingPermissions face)), Face.castingCosts = (Face.castingCosts face) {CastingCosts.costReductions = [], CastingCosts.alternativeCosts = [], CastingCosts.additionalCosts = [], CastingCosts.additionalCostChoices = [], CastingCosts.optionalCosts = []}}
      unread = rest /= Face.Oracle.bare (Face.name face) (Face.oracleText face) (Face.manaCost face) (Face.colorIndicator face) (Face.typeLine face) (Face.power face) (Face.toughness face) Map.empty
      -- Free for fathomless descent on a spell: printed (Terror Tide).
      spell = Monad.guard (Face.spell face /= Face.defaultSpell && Foldable.null awakened) *> [if priced then worded (Ability.spelling face) else if bounded then headed (worded (limited (Face.spell face))) else spellText]
      -- "... . X can't be 0.", one passage.
      bounded = Foldable.any (Foldable.any (\a -> case a of Ability.Joined [Ability.Spell _, Ability.Least _] -> True; _ -> False) . snd) heard
      limited m = Ability.Joined [Ability.Spell m, Ability.Least (Face.minimumX face)]
      priced = case Ability.spelling face of
        Ability.Priced _ _ -> True
        Ability.Conceded _ -> True
        _ -> False
      -- Awaken adds to what the spell does, so the two are worded as one (CR
      -- 702.113a).
      awakened = do
        k@(Keyword.Type.Awaken _) <- Map.keys (Face.keywords face)
        let words_ = Foldable.concatMap broken (worded (Ability.Joined [Ability.Keywords [k], Ability.Spell (Face.spell face)]))
        Monad.guard (not (Foldable.null words_)) *> [(k, words_)]
      -- What 'Parun.Oracle.Syntax' says, which adds to the wordings written
      -- here until it says them all, of a face it reads: how it words another's
      -- abilities is no claim about that face's text.
      -- The face's own passage comes second, so that no one looks through them
      -- all for it.
      also old new x =
        let written = headed (new x)
            every = old x <> written
            stamped w = Foldable.any (\(passage, _) -> Text.isSuffixOf (bulleted passage) w) heard
         in ListUtils.nubOrd (take 1 every <> filter stamped (take 8 written) <> every)
      headed ws = do
        w <- ws
        heading <- Text.empty : headings
        [heading <> w]
      legible = not (Foldable.any (Foldable.null . snd) heard)
      known a = legible || Foldable.any (Foldable.elem a . snd) heard
      worded a = Monad.guard (known a) *> offering a (wording a)
      offering a = foldMap (\(first, more) -> first : passed a <> more) . List.uncons
      -- The face's own passage read as that first, any other reading meaning the
      -- same (Parun.OracleReadingSpec).
      passed a = do
        (passage, meanings) <- heard
        Monad.guard (take 1 meanings == [a]) *> [rowed (bulleted passage)]
      -- A table's lines, which a passage has as one, each on its own again.
      rowed t =
        let row (before, line) = Text.pack (if Text.isPrefixOf (Text.pack "| ") line then "\n" else " ") <> before
         in case Text.splitOn (Text.pack " ") t of
              first : others | Text.isInfixOf (Text.pack " | ") t -> Text.concat (first : zipWith (curry row) others (fmap (<> Text.pack " ") (drop 1 others) <> [Text.empty]))
              _ -> t
      bulleted = Text.replace (Text.pack " \8226 ") (Text.pack "\n\8226 ") . Text.replace (Text.pack " + {") (Text.pack "\n+ {")
      -- The slot a cost counts goes by card data's own name, not the one read.
      costing r = Monad.guard (Maybe.isJust (Pricing.counted r) || known (Ability.Costing r)) *> offering (Ability.Costing r) (Ability.render (Text.pack "this spell") (scopeOf face) (Ability.Costing r))
      -- A rule in no sentence read: only a face with no text has it said alone.
      rows :: (Show a) => Kind -> (Face.Face Card.Card -> [a]) -> (a -> RuleAbilities.RuleAbilities) -> [Described]
      rows k held rule = each k (\r -> Monad.guard (Foldable.null heard) *> wording (Ability.Static mempty {Static.rules = rule r})) (held bared)
      -- What the grammar reads in the face's own text.
      said x = Monad.guard (Foldable.any (Foldable.elem (Ability.Static x) . snd) heard) *> offering (Ability.Static x) (stating x)
      -- Free: "an additional", which says nothing more (Strange Augmentation).
      stating x = do
        w <- wording (Ability.Static x)
        [w, firstOccurrence (Text.pack " gets ") (Text.pack " gets an additional ") w]
      scope = scopeOf face
      wording a = fmap (ranged . bulleted) ((if Foldable.null heard then id else Ability.nearest (Text.unlines (fmap fst heard))) (\s -> Ability.render self s a) scope)
      -- A table whose ranges are printed with hyphens (Mathise, Surge Channeler).
      ranged = if Foldable.any (Foldable.any (\l -> Chance.tabled (Text.pack "roll ") l && Text.isInfixOf (Text.pack "-") (fst (Text.breakOn (Text.pack " | ") l))) . Text.lines) (Face.oracleText face) then Chance.hyphenated else id
      -- An ability word means nothing (CR 207.2c), so what it heads is the
      -- stamped text's to say.
      headings = foldMap Normalise.abilityWords (Face.oracleText face)
      spellText = also (const phrased) (Foldable.concatMap broken . worded . Ability.Spell) (Face.spell face)
      -- Free: a spell's next sentence may open a paragraph (CR 113.3a), and so
      -- may a later one where the text has three (Code of Constraint).
      broken t = once t <> (Monad.guard (Foldable.length (Text.lines (Foldable.fold (Face.oracleText face))) > 2) *> foldMap once (drop 1 (once t)))
      once t =
        t : do
          stop@(_ :| more) <- ['.' :| " ", '.' :| "\" "]
          (before, after) <- Text.Extra.breakOnAll stop t
          heading <- Text.empty : headings
          pure (before <> Text.pack ('.' : List.dropWhileEnd (== ' ') more <> "\n") <> heading <> Text.drop (Foldable.length stop) after)
      phrased = do
        stated <- Effect.modal context {Target.breaks = [Text.pack " ", Text.pack "\n"]} (Face.spell face)
        heading <- Text.empty : Trigger.effectWord stated
        pure (heading <> stated)
      attached = attachedWord face
      -- What the numbers printed as stars are, said at once or each by itself.
      starred pt =
        let star measure q = case measure of
              Just Quantity.Star -> Just q
              -- "1+*" is one more than the star (An-Havva Constable).
              Just (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n Quantity.Star))) -> Just (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n q)))
              -- "*+1" is the same (Consuming Blob).
              Just (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus Quantity.Star n))) -> Just (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n q)))
              _ -> Nothing
            p = star (fmap Power.unwrap (Face.power face)) (CharacteristicPT.power pt)
            t = star (fmap Toughness.unwrap (Face.toughness face)) (CharacteristicPT.toughness pt)
            apart = do
              Monad.guard (Maybe.isJust p && Maybe.isJust t)
              one <- worded (Ability.Defining p Nothing)
              fmap ((one <> Text.pack "\n") <>) (worded (Ability.Defining Nothing t))
         in worded (Ability.Defining p t) <> apart
      -- The sentences laying down a rule, or more than one ability, that the
      -- grammar reads in the face's own text and the face holds, each said whole,
      -- and the face without them.
      (bared, sentences) =
        Foldable.foldl'
          (\(f, found) x -> maybe (f, found) (\left -> (left, (x, headed (offering (Ability.Static x) (stating x))) : found)) (Static.without x f))
          (face, [])
          (do (_, meanings) <- heard; Ability.Static x <- take 1 meanings; Monad.guard (Static.rules x /= mempty || Foldable.length (Static.changes x) > 1); pure x)
      (statics, combat, joint) = Continuous.evasive context attached (Face.enchant face) (Face.staticAbilities bared) (Face.combatRestrictions bared)
      entering = also (Replacement.replacement context) (\r -> worded (Ability.Entering r) <> worded (Ability.Replacing [r]))
      -- The first two printed in one paragraph: "This land enters tapped. As it enters,
      -- choose a color."
      entries = case Face.replacementEffects face of
        a : b : more | joints@(_ : _) <- ListUtils.nubOrd (together a b <> together b a <> worded (Ability.Replacing [a, b]) <> worded (Ability.Replacing [b, a])) -> grouped Replacement [a, b] [joints] <> each Replacement entering more
        rs -> each Replacement entering rs
      together a b = do
        first <- entering a
        second <- entering b
        let asIt = maybe second (Text.pack "As it enters, choose " <>) (Text.stripPrefix (Text.pack ("As " <> Text.unpack self <> " enters, choose ")) second)
            whole = first <> Text.pack " " <> asIt
            plainly = Normalise.selfReferences (Face.typeLine face) (Face.name face) . Text.toLower
        Monad.guard (Text.isInfixOf (plainly whole) (plainly (Text.Extra.withoutReminders (Foldable.fold (Face.oracleText face)))))
        pure whole
      each k word = fmap (\x -> MkDescribed k (show x) (word x))
      grouped k xs = fmap (MkDescribed k (show xs))
      -- Free: five conditional landwalks, one per basic land type, printed as
      -- the domain word's one sentence (CR 702.14a, Magnigoth Treefolk).
      domainWalk basic s = do
        t <- Continuous.static context attached (Face.enchant face) s
        let lower = Text.toLower t
        Monad.guard (Text.isInfixOf (Text.pack " control a") lower && Text.isInfixOf (Text.pack (basic <> ",")) lower && Text.isSuffixOf (Text.pack (basic <> "walk.")) lower)
        pure t
      domainWalks = do
        basic <- ["plains", "island", "swamp", "mountain", "forest"]
        s <- take 1 (filter (not . Foldable.null . domainWalk basic) statics)
        pure (basic, s)
      domain = Monad.guard (Foldable.length domainWalks == 5) *> fmap snd domainWalks
      -- Free: five creature keywords, one for each color a creature you control
      -- may be, printed as one sentence (Scion of Draco).
      hued c s = do
        t <- Continuous.static context attached (Face.enchant face) s
        granted <- Maybe.maybeToList (Text.stripPrefix (Prose.capitalise (Filter.Oracle.color c <> Text.pack " creatures you control have")) t)
        pure (Text.strip (Text.dropEnd 1 granted) <> Text.pack " if it's " <> Filter.Oracle.color c)
      hues = Monad.guard (Foldable.null domain) *> Maybe.mapMaybe (\c -> Maybe.listToMaybe (statics >>= \s -> fmap ((,) s) (hued c s))) Color.five
      coloring = if Foldable.length hues == 5 then fmap fst hues else []
      coloringSentence = Prose.sentence (Text.pack "each creature you control has " <> Prose.listing "and" (fmap snd hues))
      domainSentence = Text.pack "Domain \8212 For each basic land type among lands you control, " <> Target.self context <> Text.pack " has landwalk of that type."
      -- "You may sacrifice any number of creatures. ~ costs {2} less to cast for
      -- each creature sacrificed this way", one paragraph (CR 601.2b, 601.2f).
      counting = do
        c@(Syntax.Cost.Paid [paid]) <- additionalCosts face
        r <- CastingCosts.costReductions (Face.castingCosts face)
        Monad.guard (Foldable.elem (CostReduction.perEach r) (fmap snd (Scope.tallies (Syntax.Cost.numbered_ [paid] (Syntax.Cost.removals [paid] Scope.empty)))))
        [(c, r)]
      -- An option to exert the source and what doing so triggers, one paragraph
      -- (CR 701.43d), its name dropped by 'Reflexive.inlinedFace'.
      exert = Keyword.Type.Exert Exert.plain
      (linked, triggers) = case List.partition ((== Syntax.Trigger.exerted) . TriggeredAbility.condition) (Face.triggeredAbilities face) of
        (ts, others) | Map.lookup exert (Face.keywords face) == Just (List.genericLength ts) -> (ts, others)
        _ -> ([], Face.triggeredAbilities face)
      keywords = Map.withoutKeys (Face.keywords face) (Set.fromList (exert : fmap fst awakened))
      -- Those only the grammar words: "bushido X, where X is ...".
      beyond = Foldable.concatMap (\(k, n) -> List.genericReplicate n k) (Map.toAscList (Map.withoutKeys keywords (Map.keysSet spelled)))
      -- A keyword the text says in a sentence about the source (Fruitcake
      -- Elemental's "is indestructible") is worded as the grammar words it.
      asserted k = Foldable.any (\(passage, meanings) -> take 1 meanings == [Ability.Keywords [k]] && Text.isPrefixOf (Text.pack "~ is ") passage) heard
      spelled = Map.filterWithKey (\k _ -> not (asserted k) && (not (Foldable.all Foldable.null (Keyword.abilities self (Map.singleton k 1))) || Foldable.null (worded (Ability.Keywords [k])))) keywords
      -- The option alone, where nothing says "when you do" of it.
      unlinked = Monad.guard (Foldable.null linked && Map.member exert (Face.keywords face)) *> [exert]
      exerting t = do
        option <- worded (Ability.Keywords [exert])
        Monad.guard (Text.isPrefixOf (Text.pack "You may ") option)
        fmap ((option <> Text.pack " ") <>) (worded (Ability.Triggered t))
      -- Free: a name of two words or more before " the ", by those alone: "Tor
      -- Wauki" for Tor Wauki the Younger (CR 201.5c).
      briefly d = case Text.breakOn (Text.pack " the ") self of
        (short, title)
          | not (Text.null title),
            Foldable.length (Text.words short) > 1 ->
              d {wordings = ListUtils.nubOrd (wordings d >>= \w -> [w, Text.replace self short w])}
        _ -> d
   in fmap briefly $
        grouped Keyword spelled (Keyword.abilities self spelled)
          <> each Keyword (worded . Ability.Keywords . pure) beyond
          <> each Keyword (filter (Text.isPrefixOf (Text.pack "You may ")) . worded . Ability.Keywords . pure) unlinked
          <> each Enchant (worded . Ability.Enchant) (Face.enchant face)
          <> each DefiningPowerToughness (also (headed . Continuous.defining context (Face.power face) (Face.toughness face)) starred) (Maybe.maybeToList (Face.characteristicPT face))
          <> each DefiningColors (colorDefining self) (Maybe.maybeToList (Face.characteristicColors face))
          <> fmap (\(x, words_) -> MkDescribed Static (show x) words_) (reverse sentences)
          <> grouped Static (filter (\y -> Foldable.notElem y statics) (Face.staticAbilities bared), filter (\y -> Foldable.notElem y combat) (Face.combatRestrictions bared)) joint
          <> each Static (also (Continuous.static context attached (Face.enchant face)) (\s -> said mempty {Static.changes = [s]})) (filter (\y -> Foldable.notElem y (domain <> coloring)) statics)
          <> grouped Static domain (Monad.guard (not (Foldable.null domain)) *> [[domainSentence]])
          <> grouped Static coloring (Monad.guard (not (Foldable.null coloring)) *> [[coloringSentence]])
          <> each Static (headed . worded . (\(c, r) -> Ability.Joined [Ability.Additional c, Ability.Costing r])) counting
          <> each Static (headed . costing) (filter (\r -> Foldable.notElem r (fmap snd counting)) (CastingCosts.costReductions (Face.castingCosts face)))
          <> entries
          <> grouped CombatRestriction combat (Continuous.combatRestrictions context attached (Face.enchant face) combat)
          <> rows CombatRestriction Face.attackCosts (\c -> mempty {RuleAbilities.attackCosts = [c]})
          <> rows CombatRestriction Face.blockCosts (\c -> mempty {RuleAbilities.blockCosts = [c]})
          <> rows CombatRestriction Face.attackRequirements (\r -> mempty {RuleAbilities.attackRequirements = [r]})
          <> rows CombatRestriction Face.blockRequirements (\r -> mempty {RuleAbilities.blockRequirements = [r]})
          <> rows CombatRestriction Face.blockPermissions (\r -> mempty {RuleAbilities.blockPermissions = [r]})
          <> rows CombatRestriction Face.rulePermissions (\r -> mempty {RuleAbilities.rulePermissions = [r]})
          <> each PlayerRule (also (Continuous.playerRule context) (worded . Ability.Rule)) (Face.playerAbilities face)
          <> rows Static Face.untapRestrictions (\u -> mempty {RuleAbilities.untapRestrictions = [u]})
          <> rows Static Face.activationProhibitions (\p -> mempty {RuleAbilities.activationProhibitions = [p]})
          <> rows Static Face.objectRestrictions (\r -> mempty {RuleAbilities.objectRestrictions = [r]})
          <> rows Static Face.attachRestrictions (\r -> mempty {RuleAbilities.attachRestrictions = [r]})
          <> rows Static Face.counterRestrictions (\r -> mempty {RuleAbilities.counterRestrictions = [r]})
          <> rows Static Face.keywordCostRestrictions (\r -> mempty {RuleAbilities.keywordCostRestrictions = [r]})
          <> rows Static (NonEmpty.groupAllWith (\r -> (TargetRestriction.affected r, TargetRestriction.aimers r)) . Face.targetRestrictions) (\rs -> mempty {RuleAbilities.targetRestrictions = Foldable.toList rs})
          <> each Static (worded . Ability.Uncounterable) (case Face.counterability face of Counterability.CantBeCountered c -> [c]; Counterability.Counterable -> [])
          <> fmap (\c -> MkDescribed Static (show c) (worded (Ability.Additional c))) (filter (\c -> Foldable.notElem c (fmap fst counting)) (additionalCosts face))
          <> grouped Spell (Face.spell face) (spell <> fmap snd awakened)
          <> each Activated (also (activated context context) (worded . Ability.Activated)) (Face.activatedAbilities face)
          <> each CastingRestriction (headed . worded . Ability.Restricted) (filter (not . Foldable.null) [Face.castingRestrictions face])
          <> each Static (headed . worded . Ability.Alternative) (CastingCosts.alternativeCosts (Face.castingCosts face))
          <> each Static (headed . worded . Ability.Permitted) (Face.castingPermissions face)
          <> each Triggered (also (triggered context (Set.member CardType.Creature (TypeLine.types (Face.typeLine face)))) (worded . Ability.Triggered)) triggers
          <> each Triggered exerting linked
          <> reverse sectioned
          <> each Static (const (wording Ability.Commanding)) (filter id [Face.canBeYourCommander face])
          <> each Static (headed . worded . Ability.Building) (filter (not . Foldable.null) [Face.deckRules face])
          <> each Static (worded . Ability.Intense) (Maybe.maybeToList (Face.startingIntensity face))
          <> each Static (worded . Ability.Least) (filter (\n -> n > 0 && not bounded) [Face.minimumX face])
          <> each Static (worded . Ability.Opening) (Face.openingHandActions face)
          <> each DeckLimit (worded . Ability.Limited) (Maybe.maybeToList (Face.deckLimit face))
          <> each DeckLimit (const (wording Ability.Banned)) (filter id [Face.banned face])
          <> each Static countsAsNamed (Set.toList (Face.countsAsNamedFor face))
          <> each Static (countsAs self) (Maybe.maybeToList (Face.countsAsCreatures face))
          <> (Monad.guard unread *> [MkDescribed Unread (show rest) []])

-- | The face without an ability a section comes to, where it has it.
lacking :: Face.Face Card.Card -> Ability.Ability -> Maybe (Face.Face Card.Card)
lacking f a =
  let less :: (Eq b) => b -> [b] -> Maybe [b]
      less x xs = Monad.guard (Foldable.elem x xs) *> Just (List.delete x xs)
      -- One keyword heads each of several abilities (Loot, the Pathfinder).
      shared k = Foldable.length (filter ((== Just k) . ActivatedAbility.keyword) (Face.activatedAbilities f)) > 1
   in case a of
        Ability.Keywords ks -> Monad.guard (Foldable.all (\k -> Map.member k (Face.keywords f)) ks) *> Just f {Face.keywords = Foldable.foldl' (\held k -> if shared k then held else Map.update (\n -> if n > 1 then Just (n - 1) else Nothing) k held) (Face.keywords f) ks}
        Ability.Activated x -> fmap (\xs -> f {Face.activatedAbilities = xs}) (less x (Face.activatedAbilities f))
        Ability.Triggered x -> fmap (\xs -> f {Face.triggeredAbilities = xs}) (less x (Face.triggeredAbilities f))
        Ability.Static x -> Static.without x f
        Ability.Entering x -> fmap (\xs -> f {Face.replacementEffects = xs}) (less x (Face.replacementEffects f))
        Ability.Costing x -> fmap (\xs -> f {Face.castingCosts = (Face.castingCosts f) {CastingCosts.costReductions = xs}}) (less x (CastingCosts.costReductions (Face.castingCosts f)))
        Ability.Rule x -> fmap (\xs -> f {Face.playerAbilities = xs}) (less x (Face.playerAbilities f))
        Ability.Permitted x -> fmap (\xs -> f {Face.castingPermissions = xs}) (less x (Face.castingPermissions f))
        Ability.Restricted xs -> fmap (\ys -> f {Face.castingRestrictions = ys}) (Foldable.foldlM (flip less) (Face.castingRestrictions f) xs)
        _ -> Nothing

-- | For each constructor that only abilities with no wording hold (read off
-- their 'node's, so two types' same-named constructors count as one), how
-- many of those abilities hold no other such constructor, then how many hold
-- it: what wording it would unblock alone, and at most. `parun oracle` ranks
-- them. An 'Unread' ability is left out: its node is the whole face.
blockers :: [Described] -> Map.Map String (Int, Int)
blockers pool =
  let (unworded, worded) = List.partition (Foldable.null . wordings) (filter ((/= Unread) . kind) pool)
      seen = foldMap (constructors . node) worded
      held = fmap (\a -> Set.difference (constructors (node a)) seen) unworded
   in Map.fromListWith
        (\(a, b) (c, d) -> (a + c, b + d))
        ( do
            names <- held
            name <- Set.toList names
            pure (name, (if Set.size names == 1 then 1 else 0, 1))
        )

-- | The constructor names in a value 'show' wrote, its string literals
-- skipped.
constructors :: String -> Set.Set String
constructors shown =
  let identifier c = Char.isAlphaNum c || c == '_' || c == '\''
      literal s = case s of
        [] -> []
        '\\' : _ : rest -> literal rest
        '"' : rest -> rest
        _ : rest -> literal rest
   in case shown of
        [] -> Set.empty
        '"' : rest -> constructors (literal rest)
        c : _
          | Char.isUpper c -> let (name, rest) = span identifier shown in Set.insert name (constructors rest)
          | identifier c -> constructors (dropWhile identifier shown)
        _ : rest -> constructors rest

-- | CR 604.3 / 105.2: the line by which a card named `self` defines its
-- colours: "is all colors" (Transguild Courier), or CR 607.2p's linked pair
-- choosing it before the game (The Prismatic Piper), then whether that leaves
-- its colour identity alone (Fallaji Wayfarer). Any other set is not spelled
-- out here.
colorDefining :: Text.Text -> CharacteristicColors.CharacteristicColors -> [Text.Text]
colorDefining self defined = case (Set.toList (CharacteristicColors.colors defined), CharacteristicColors.chosen defined) of
  ([], True) -> [Text.pack "If " <> self <> Text.pack " is your commander, choose a color before the game begins. " <> self <> Text.pack " is the chosen color."]
  (colors, False) | Set.fromList colors == Set.fromList Color.five -> [self <> Text.pack " is all colors." <> (if CharacteristicColors.outsideIdentity defined then Text.pack " This ability doesn't affect its color identity." else Text.empty)]
  _ -> []

-- | CR 113.6b: the line by which a graveyard card counts as named `n` for
-- effects of spells named `n` (Diligent Farmhand).
countsAsNamed :: CardName.CardName -> [Text.Text]
countsAsNamed n =
  let named = CardName.unwrap n
   in [Text.pack "If this card is in a graveyard, effects from spells named " <> named <> Text.pack " count it as a card named " <> named <> Text.pack "."]

-- | CR 113.3d: the line by which a creature is `n` of them to what counts them
-- (Five Kids in a Trenchcoat).
countsAs :: Text.Text -> Natural.Natural -> [Text.Text]
countsAs self n =
  [self <> Text.pack " counts as " <> Prose.cardinal (toInteger n) <> Text.pack " creatures for spells and effects that count the number of creatures you control."]

-- | What an ability of the card named `self` renders in, `host` being what an
-- aura's or equipment's ability calls the object it is attached to.
contextOf :: Text.Text -> [Text.Text] -> Target.Context
contextOf self host = Target.MkContext self Map.empty (Keyword.keywordWord self) [Text.pack " "] Map.empty [] [] [] [] [] host self [] grantedText

-- | An ability a permanent grants, as the quoted words give it: its own
-- effect names the object granted it "this creature", where a cost names the
-- granting permanent (CR 113.3d). A static, replacement or other granted
-- ability is not spelled out here.
grantedText :: Target.Context -> GrantedAbility.GrantedAbility Card.Card -> [Text.Text]
grantedText context a =
  let isDamage c = case c of
        TriggerCondition.DealsDamage _ -> True
        _ -> False
      isUnattach c = case c of
        CostComponent.Unattach _ -> True
        _ -> False
      this = context {Target.self = Text.pack "this creature", Target.earlier = [], Target.pumped = [], Target.flips = [], Target.made = [], Target.bound = Map.empty, Target.owned = []}
   in case a of
        -- Only the grants whose words are checked against a card are spelled
        -- out: a creature's damage, and the cost of unattaching the granter.
        GrantedAbility.Triggered t | isDamage (TriggeredAbility.condition t) -> filter (Text.isPrefixOf (Text.pack "Whenever this creature deals damage,")) (triggered this True t)
        GrantedAbility.Activated ab | Foldable.any isUnattach (Cost.Type.components (ActivatedAbility.cost ab)) -> activated context this ab
        _ -> []

-- | A triggered ability: "[When/Whenever/At] [trigger event], [effect]" (CR
-- 603.1), the effect calling the source "it" once the event has named it
-- (Fire Imp), and with an intervening "if" clause between them (CR 603.4).
-- A limit, a name, a trigger from another zone, or a condition checked on
-- trigger only ("This ability triggers only if") is not spelled out here.
triggered :: Target.Context -> Bool -> TriggeredAbility.TriggeredAbility Card.Card Continuous.Ability -> [Text.Text]
triggered context creature t
  | Maybe.isNothing (TriggeredAbility.name t),
    TriggeredAbility.limit t == TriggerLimit.Unlimited,
    TriggeredAbility.checked t == InterveningCheck.OnTriggerAndResolution,
    Set.null (TriggeredAbility.functionsFrom t) = ListUtils.nubOrd $ do
      e <- Trigger.event context creature (TriggeredAbility.condition t)
      -- Free once the event has named the source: "it" (Fire Imp) or the
      -- source's own name (Crimson Roc's "this creature").
      named <- if Trigger.named e then [Text.pack "it", Target.self context] else [Target.self context]
      let after = context {Target.self = named, Target.bound = Trigger.bound e, Target.owned = Trigger.owned e}
      (word, gate) <- case TriggeredAbility.intervening t of
        Nothing -> [(Text.empty, Text.empty)]
        Just c -> do
          -- CR 601.2h: the mana spent to cast the source, once the event has
          -- named it.
          condition <- Trigger.condition after c <> (Monad.guard (Trigger.named e) *> Trigger.spent c)
          word <- Trigger.abilityWord condition
          -- CR 603.4: "whenever a land enters during your turn" (Foe-liage) is
          -- the intervening "if it's your turn" worded on the event.
          (word, Text.pack ", if " <> condition) : ((word, Text.pack " during your turn") <$ Monad.guard (condition == Text.pack "it's your turn"))
      -- Free: an intervening "if" may name the source (Mana Vault's "if this
      -- artifact is tapped, it deals 1 damage"), and the event what it is
      -- attached to (Apathy's "untap that creature").
      referring <-
        after
          : (after {Target.self = Text.pack "it"} <$ Monad.guard (not (Trigger.named e) && Text.isPrefixOf (Text.pack ", if " <> Target.self after <> Text.pack " ") gate))
            <> do
              h <- Target.host context
              Monad.guard (Text.isInfixOf (h <> Text.pack "'s ") (Trigger.opening e))
              noun <- Maybe.maybeToList (Text.stripPrefix (Text.pack "enchanted ") h)
              pure after {Target.bound = Map.insert Target.hostSlot (Text.pack "that " <> noun) (Target.bound after)}
      stated <- Effect.modal referring (TriggeredAbility.modal t)
      -- Free: a triggered ability's opening draw leaves out its "you" or keeps
      -- it (Insight), and a draw step's draws "an additional card" (Howling
      -- Mine) or "two additional cards" (Font of Mythos).
      kept <-
        stated : (Monad.guard (Text.isPrefixOf (Text.pack "Draw ") stated) *> [Text.pack "You " <> Prose.decapitalise stated])
      effect <-
        kept
          : ( Monad.guard (Trigger.drawStep (TriggeredAbility.condition t))
                *> [ firstOccurrence (Text.pack " a card") (Text.pack " an additional card") kept,
                     firstOccurrence (Text.pack " two cards") (Text.pack " two additional cards") kept
                   ]
            )
      let named' = Text.isPrefixOf (Target.self after) effect && Target.self after /= Text.pack "it"
      -- An ability word heads an ability whose effect ends in its condition
      -- (Old-Growth Educator's Infusion), as it heads an intervening "if".
      worded <- if Text.null gate then trailingWord effect else [word]
      heading <-
        worded : do
          Monad.guard (Text.null worded)
          Trigger.openingWord (Trigger.opening e) <> Trigger.effectWord effect
      [heading <> Trigger.opening e <> gate <> (if Text.null effect then Text.pack "," else Text.pack ", " <> (if named' then effect else Prose.decapitalise effect))]
  | otherwise = []

-- | The text with the first occurrence of the needle replaced: a draw step's
-- first draw is the additional one (Starke's "you may draw an additional card.
-- If you do, put a card from your hand ...").
firstOccurrence :: Text.Text -> Text.Text -> Text.Text -> Text.Text
firstOccurrence needle with text = case Text.Extra.breakOn needle text of
  (before, after) | not (Text.null after) -> before <> with <> Text.drop (Text.length needle) after
  _ -> text

-- | The ability words that may head a triggered ability whose effect ends in
-- "if [condition]." or "unless [condition]." (Shoreline Looter's threshold),
-- none among them when it does not.
trailingWord :: Text.Text -> [Text.Text]
trailingWord effect =
  let conditions =
        do
          joint <- [Text.pack " if ", Text.pack " unless "]
          let (before, condition) = Text.Extra.breakOnEnd joint effect
          Monad.guard (not (Text.null before))
          Just c <- [Text.stripSuffix (Text.pack ".") condition]
          pure c
   in case conditions of
        [] -> [Text.empty]
        _ -> Foldable.concatMap Trigger.abilityWord conditions

-- | An activated ability: "[Cost]: [Effect.]" (CR 602.1a), and after it the
-- restrictions on activating it (CR 602.5), "Activate only as a sorcery." An
-- ability whose cost names its source calls it "it" after that (Mogg Mob,
-- Triskelion), or by its name again (Inferno Fist's "This Aura deals"). Only an
-- ability its controller activates renders yet: a condition, a named or
-- keyword ability, a bound on X, or a keyword chosen in the cost is not
-- spelled out here ('keywordChosen').
activated :: Target.Context -> Target.Context -> ActivatedAbility.ActivatedAbility Card.Card Continuous.Ability -> [Text.Text]
activated context effects a
  | not (keywordChosen (ActivatedAbility.modal a)),
    Foldable.null (ActivatedAbility.maximumX a),
    Maybe.isNothing (ActivatedAbility.definedX a),
    ActivatedAbility.activator a == Activator.Related PlayerRelation.You,
    Maybe.isNothing (ActivatedAbility.condition a),
    Maybe.isNothing (ActivatedAbility.name a),
    Maybe.isNothing (ActivatedAbility.keyword a) = do
      printed <- Cost.cost (Target.self context) (Target.keyword context) (ActivatedAbility.cost a)
      let components = Cost.Type.components (ActivatedAbility.cost a)
      -- CR 602.2b: each choice printed inside the cost follows the rest of it,
      -- "{3}, {T}, Sacrifice an artifact or discard a nonland card" (Bullseye,
      -- Death Dealer). A cost of nothing else prints no {0} before it.
      choices <- traverse (fmap (Prose.capitalise . fst) . Cost.paymentChoice (Target.self context) (Target.keyword context) . CostChoice.unwrap) (ActivatedAbility.costChoices a)
      let shared = do
            Monad.guard (Foldable.null choices || not (Foldable.null components) || maybe False (not . Foldable.null . ManaCost.unwrap) (Cost.Type.mana (ActivatedAbility.cost a)))
            [printed]
          -- CR 602.2b: a choice between costs of mana alone beside a shared cost
          -- of components alone says the shared cost with each option, "{3}, {T}
          -- or {U}, {T}" (Crystal Shard).
          manaOnly c = Foldable.null (Cost.Type.components c) && maybe False (not . Foldable.null . ManaCost.unwrap) (Cost.Type.mana c)
          sharedOnly = not (Foldable.null components) && maybe True (Foldable.null . ManaCost.unwrap) (Cost.Type.mana (ActivatedAbility.cost a))
      alternatives <- case ActivatedAbility.costChoices a of
        [choice]
          | sharedOnly,
            [one, other] <- NonEmpty.toList (CostChoice.unwrap choice),
            manaOnly one,
            manaOnly other -> do
              parts <- traverse (Cost.cost (Target.self context) (Target.keyword context)) [one, other]
              [Text.intercalate (Text.pack " or ") (fmap (<> Text.pack ", " <> printed) parts)]
        _ -> [Text.intercalate (Text.pack ", ") (shared <> choices)]
      let cost = alternatives
      after <- if Foldable.any Cost.namesSelf components then [effects {Target.self = Text.pack "it"}, effects] else [effects]
      effect <- Effect.modal after (ActivatedAbility.modal a)
      rider <- case ActivatedAbility.restrictions a of
        [] -> [Text.empty]
        -- CR 602.5b counted past once is its own sentence (Vampire Bats).
        [ActivationRestriction.TimesEachTurn n] | n > 1 -> [Text.pack " Activate no more than " <> times n <> Text.pack " each turn."]
        rs -> do
          clauses <- traverse restriction rs
          [Text.pack " Activate only " <> restrictions (zip rs clauses) <> Text.pack "."]
      -- Cohort (CR 207.2c) heads the one cost "{T}, Tap an untapped Ally you
      -- control"; it is the current wording, the bare cost its other.
      let cohort = printed == Text.pack "{T}, Tap an untapped Ally you control"
      -- Free: an ability word (CR 207.2c), renew on a sorcery-speed ability
      -- exiling its card from a graveyard (Rot-Curse Rakshasa).
      word <-
        (if cohort then [Text.pack "Cohort \8212 ", Text.empty] else [Text.empty])
          <> (Monad.guard (Foldable.elem (CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Graveyard CostDestination.Exile)) components && Foldable.elem ActivationRestriction.SorcerySpeed (ActivatedAbility.restrictions a)) *> [Text.pack "Renew \8212 "])
      [word <> cost <> Text.pack ": " <> withRider rider effect]
  | otherwise = []

-- | An effect and the rider after it, which a modal ability prints on its
-- header rather than after its last mode: "Choose one. Activate only as a
-- sorcery." (Moxite Refinery).
withRider :: Text.Text -> Text.Text -> Text.Text
withRider rider effect =
  let (header, modes) = Text.breakOn (Text.pack "\n\8226") effect
   in case Text.stripSuffix (Text.pack " \8212") header of
        Just choose
          | not (Text.null rider),
            not (Text.null modes) ->
              choose <> Text.pack "." <> rider <> modes
        _ -> effect <> rider

-- | Whether every one of two or more modes targets a creature having a
-- keyword: Phyrexian Splicer's cost choice of a keyword its targets read,
-- written as one mode per keyword (CR 601.2b, 602.2b), which "Choose one"
-- would misprint.
keywordChosen :: Modal.Modal Card.Card Continuous.Ability -> Bool
keywordChosen m =
  let readsKeyword slot = case TargetSlot.filter slot of
        Just (Filter.HasKeyword _) -> True
        _ -> False
      modes = Foldable.toList (Modal.modes m)
   in Foldable.length modes > 1 && Foldable.all (Foldable.any readsKeyword . Map.elems . Mode.targetSlots) modes

-- | The clauses of "Activate only ...", joined by "and only", except that a
-- time before attackers are declared follows the turn it is in after a comma:
-- "during your turn, before attackers are declared" (Zhuge Jin, Wu
-- Strategist).
restrictions :: [(ActivationRestriction.ActivationRestriction, Text.Text)] -> Text.Text
restrictions rs = case rs of
  (r@(ActivationRestriction.DuringTurn _), during) : (ActivationRestriction.BeforeStep (Phase.Combat CombatStep.DeclareAttackers), before) : rest ->
    restrictions ((r, during <> Text.pack ", " <> before) : rest)
  [(_, only)] -> only
  (_, first) : rest -> first <> Text.pack " and only " <> restrictions rest
  [] -> Text.empty

-- | How many times: "once", "twice", "three times".
times :: Natural.Natural -> Text.Text
times n = case n of
  1 -> Text.pack "once"
  2 -> Text.pack "twice"
  _ -> Prose.cardinal (toInteger n) <> Text.pack " times"

-- | One clause of "Activate only ..." (CR 602.5): "as a sorcery" (CR 307.5),
-- "as an instant" (CR 602.5e), "once each turn" (CR 602.5b), "during your
-- turn" (CR 102.1), "during your upkeep", "before attackers are declared"
-- (CR 506.8a). Any other is not spelled out here.
restriction :: ActivationRestriction.ActivationRestriction -> [Text.Text]
restriction r = case r of
  ActivationRestriction.SorcerySpeed -> [Text.pack "as a sorcery"]
  ActivationRestriction.InstantSpeed -> [Text.pack "as an instant"]
  ActivationRestriction.TimesEachTurn 1 -> [Text.pack "once each turn"]
  ActivationRestriction.TimesEver 1 -> [Text.pack "once"]
  ActivationRestriction.DuringTurn (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) -> [Text.pack "during your turn"]
  ActivationRestriction.DuringTurn (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent)) -> [Text.pack "during an opponent's turn"]
  ActivationRestriction.BeforeStep (Phase.Combat CombatStep.DeclareAttackers) -> [Text.pack "before attackers are declared"]
  ActivationRestriction.DuringPhase (DuringPhase.MkDuringPhase (PhaseSelector.Step phase) scope) ->
    fmap (Text.pack . ("during " <>)) (Trigger.step (StepBegins.MkStepBegins phase Nothing scope))
      -- Free: "during any upkeep step" (Tolaria).
      <> (Monad.guard ((phase == Phase.Beginning BeginningStep.Upkeep) && (scope == TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))) *> [Text.pack "during any upkeep step"])
      -- Free: "during an opponent's upkeep" (Trade Caravan).
      <> (Monad.guard ((phase == Phase.Beginning BeginningStep.Upkeep) && (scope == TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent))) *> [Text.pack "during an opponent's upkeep"])
  _ -> []
