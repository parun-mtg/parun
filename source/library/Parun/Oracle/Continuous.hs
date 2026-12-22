{-# LANGUAGE Safe #-}

-- Continuous effects (CR 611) as Oracle text words them: what a modification
-- does to the objects it affects ("gets +3/+3", "gains flying"), for how long,
-- and the static abilities that generate them (CR 604).
module Parun.Oracle.Continuous where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Filter
import qualified Parun.Oracle.Keyword as Keyword.Oracle
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Times as Times
import qualified Parun.Types.Toughness as Toughness

-- | The abilities a card's effects grant (CR 113.3), which a change is read
-- into where it grants a rule ("can't be blocked").
type Ability = GrantedAbility.GrantedAbility Card.Card

-- | Who the effect comes from, which picks the verb a keyword takes: an
-- effect a spell or ability creates "gains" it (CR 611.2), a static ability's
-- object "has" it (CR 604.1).
data Origin
  = Created
  | Static
  deriving (Eq, Show)

-- | Modifications to the same objects as one verb phrase agreeing with them,
-- and the words that follow the duration: "gets +2/+2 and gains flying", a
-- run of keywords gained or lost joined ("gain flying and first strike").
-- Several targets "each get" a change to power and toughness (Hearts on
-- Fire), so the change is to each of them. Only power and toughness and
-- keywords are spelled out here.
modifications :: Origin -> Filter.Number -> Bool -> Target.Context -> [Modification.Modification Ability] -> [(Text.Text, Text.Text)]
modifications origin number each context ms =
  let verb one many = Text.pack $ case number of
        Filter.Singular -> one
        Filter.Plural -> many
      -- CR 702.11b: hexproof's own text, which Vines of Vastwood prints in
      -- place of the keyword, plural for Veilstone Amulet's "creatures"; a
      -- static ability's object has it written out too (Shielding Plax).
      part group = base group <> hexproofText group
      hexproofText group = case group of
        [Modification.GainKeyword (Keyword.Hexproof Nothing)] -> [(verb "can't be the target of" "can't be the targets of" <> Text.pack " spells or abilities your opponents control", MkTrailing Text.empty Text.empty)]
        _ -> []
      base group = case group of
        [Modification.ModifyPowerToughness pt] -> do
          (change, trailing) <- powerToughness context (ModifyPowerToughness.power pt) (ModifyPowerToughness.toughness pt)
          [(verb "gets " (if each then "each get " else "get ") <> change, trailing)]
        -- CR 105.3, 613.1e: one colour replacing the object's own (Dwarven
        -- Song's "become red").
        [Modification.Colors ColorScope.AsCharacteristic ChangeMode.Replace colors]
          | origin == Created,
            [c] <- Set.toList colors ->
              [(verb "becomes " "become " <> Filter.color c, MkTrailing Text.empty Text.empty)]
        [Modification.GainAbility a] | Just blockers <- unblockable a -> do
          by <- blockedBy context blockers
          [(Text.pack "can't be blocked", MkTrailing by Text.empty)]
        -- A landwalk over more than a land type is printed as its meaning (CR
        -- 702.14c): "can't be blocked as long as defending player controls an
        -- artifact land" (Tanglewalker).
        [Modification.GainKeyword (Keyword.Landwalk f)]
          | origin == Static,
            f == Filter.Type.And [Filter.Type.HasCardType CardType.Artifact, Filter.Type.HasCardType CardType.Land] -> do
              p <- Filter.phrase f (Target.keyword context)
              one <- Filter.describe Filter.Singular Target.permanent p
              [(Text.pack "can't be blocked", MkTrailing (Text.pack " as long as defending player controls " <> Prose.article one <> Text.pack " " <> one) Text.empty)]
        -- A keyword and an ability granted with it, quoted, read as one list
        -- (Surestrike Trident's "has first strike and \"{T}, Unattach ...\"").
        _ : _
          | Foldable.any (Maybe.isJust . abilityOf) group,
            Foldable.all (\m -> Maybe.isJust (abilityOf m) || fmap fst (keywordOf m) == Just True) group -> do
              items <- traverse (\m -> maybe (foldMap (either granted Keyword.Oracle.family . snd) (keywordOf m)) (fmap (\w -> Text.pack "\"" <> w <> Text.pack "\"") . Target.granted context context) (abilityOf m)) group
              let change = case origin of
                    Created -> verb "gains " "gain "
                    Static -> verb "has " "have "
              [(change <> Prose.listing "and" (protectionsJoined items), MkTrailing Text.empty Text.empty)]
        m : _ | Just (gained, _) <- keywordOf m -> do
          keywords <- fmap protectionsJoined (traverse (foldMap (either granted Keyword.Oracle.family . snd) . keywordOf) group)
          let change = case (gained, origin) of
                (False, _) -> verb "loses " "lose "
                (True, Created) -> verb "gains " "gain "
                (True, Static) -> verb "has " "have "
          [(change <> Prose.listing "and" keywords, MkTrailing Text.empty Text.empty)]
        -- CR 113.11: a static ability's objects "can't have or gain" the
        -- keyword (Archetype of Courage), a created effect's "can't have" it
        -- (Arcane Lighthouse).
        m : _ | Just _ <- barredOf m -> do
          keywords <- traverse (foldMap designated . barredOf) group
          let cant = case origin of
                Created -> " and can't have "
                Static -> " and can't have or gain "
          [(verb "loses " "lose " <> Prose.listing "and" keywords <> Text.pack cant <> Prose.listing "or" keywords, MkTrailing Text.empty Text.empty)]
        _ -> []
      designated d = case d of
        KeywordDesignator.OfKeyword k -> granted k
        KeywordDesignator.OfFamily f -> Keyword.Oracle.family f
        _ -> []
      -- A granted "bands with other" or cumulative upkeep is quoted, as Oracle
      -- text prints it (Cathedral of Serra, Mana Chains).
      granted k =
        let quoted = fmap (\w -> Text.pack "\"" <> w <> Text.pack "\"") (Target.keyword context k)
         in case k of
              Keyword.BandsWithOther _ -> quoted
              Keyword.CumulativeUpkeep _ -> quoted
              _ -> Target.keyword context k
   in do
        parts <- traverse part (List.groupBy (\a b -> (Maybe.isJust (keywordOf a) && fmap fst (keywordOf a) == fmap fst (keywordOf b)) || (Maybe.isJust (barredOf a) && Maybe.isJust (barredOf b)) || grantedTogether a b) ms)
        case parts of
          -- Free: each of several targets "each gain"s a keyword alone
          -- (Phalanx Formation).
          [(change, MkTrailing following ends)] ->
            (change, following <> ends)
              : ( do
                    Monad.guard (each && number == Filter.Plural && Text.isPrefixOf (Text.pack "gain ") change)
                    [(Text.pack "each " <> change, following <> ends)]
                )
          _ ->
            [ ( Prose.listing
                  "and"
                  ( do
                      (change, MkTrailing following _) <- parts
                      pure (change <> following)
                  ),
                Text.concat
                  ( do
                      (_, MkTrailing _ ends) <- parts
                      pure ends
                  )
              )
            ]

-- | Protections granted together on one phrase, last, as Oracle text prints
-- them: "and protection from black and from red" (Akroma's Memorial).
protectionsJoined :: [Text.Text] -> [Text.Text]
protectionsJoined ws =
  let prefix = Text.pack "protection "
      (protections, others) = List.partition (Text.isPrefixOf (prefix <> Text.pack "from ")) ws
   in case protections of
        _ : _ : _ -> others <> [prefix <> Prose.listing "and" (fmap (Text.drop (Text.length prefix)) protections)]
        _ -> ws

-- | What follows a change past its duration: what it is "for each", which
-- stands beside the change when another change follows it ("gets +2/+2 for
-- each Aura attached to it and has vigilance"), and the clause defining an X,
-- which ends the sentence. Oracle text puts both after the duration: "gets
-- +1/+1 until end of turn for each land you control" (Naya).
data Trailing = MkTrailing Text.Text Text.Text
  deriving (Eq, Show)

-- | A change to power and toughness, "+3/+3", and the clause defining an X it
-- uses. A change that counts reads "+1/+1 for each card in your hand" or
-- "+X/+X, where X is the number of cards in your hand" (CR 107.3), and one
-- that subtracts it "-0/-X" (Monoist Circuit-Feeder), or counts the
-- creatures blocking it, "+2/+2 for each creature blocking it" (Gang of
-- Elk). Free: "for
-- each" (Empyrial Armor) or "where X is" (Inner Calm, Outer Strength). A
-- measure reads "where X is" only floored (CR 107.1b, Rush of Blood); bare,
-- it is doubling (CR 701.10b-c), which no change here reads as.
powerToughness :: Target.Context -> Quantity.Quantity -> Quantity.Quantity -> [(Text.Text, Trailing)]
powerToughness context power toughness =
  let -- How much one counted object changes it by, and the count, if any.
      unit q = case q of
        Quantity.Literal n -> Just (n, Nothing)
        Quantity.Count _ -> Just (1, Just q)
        Quantity.BlockersBeyond 0 -> Just (1, Just q)
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal f) c)) | counts c -> Just (f, Just c)
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot s (Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal f) c@(Quantity.BlockersBeyond 0))))) -> Just (f, Just (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot s c)))
        Quantity.Arithmetic (Arithmetic.Negate inner) -> fmap (Bifunctor.first negate) (unit inner)
        _ -> Nothing
      counts c = case c of
        Quantity.Count _ -> True
        Quantity.BlockersBeyond 0 -> True
        _ -> False
   in let plain = do
            p <- signed toughness power
            t <- signed power toughness
            [(p <> Text.pack "/" <> t, MkTrailing Text.empty Text.empty)]
          perEach = do
            (pn, pc) <- Maybe.maybeToList (unit power)
            (tn, tc) <- Maybe.maybeToList (unit toughness)
            counted <- case Maybe.catMaybes [pc, tc] of
              c : cs | Foldable.all (== c) cs -> [c]
              _ -> []
            -- A literal side counts nothing, so only a zero one stands beside a
            -- count: "+X/+1" is not "+1/+1 for each" (Cranial Ram).
            Monad.guard (Foldable.all (\(n, c) -> n == 0 || Maybe.isJust c) [(pn, pc), (tn, tc)])
            a <- Target.amounts context counted
            e <- do
              Target.ForEach 1 e <- [Target.reading a]
              pure e
            Monad.guard (Foldable.null (Target.names a))
            -- Opposite signs read "+X/-X, where X is" (Warped Physique), not "+1/-1 for each".
            Monad.guard (pn == 0 || tn == 0 || signum pn == signum tn)
            p <- signed (Quantity.Literal tn) (Quantity.Literal pn)
            t <- signed (Quantity.Literal pn) (Quantity.Literal tn)
            [(p <> Text.pack "/" <> t, MkTrailing (Text.pack " for each " <> e) Text.empty)]
          variable = do
            (v, measured) <- case filter (/= Quantity.Literal 0) [power, toughness] of
              v@(Quantity.Count _) : vs | Foldable.all (== v) vs -> [(v, v)]
              v@(Quantity.Arithmetic (Arithmetic.NonNegative m)) : vs | Foldable.all (== v) vs -> [(v, m)]
              v@(Quantity.Arithmetic (Arithmetic.Negate m@(Quantity.Count _))) : vs | Foldable.all (== v) vs -> [(v, m)]
              _ -> []
            a <- Target.amounts context measured
            e <- do
              Target.EqualTo e <- [Target.reading a]
              pure e
            Monad.guard (Foldable.null (Target.names a))
            let sign = if v == Quantity.Arithmetic (Arithmetic.Negate measured) then "-" else "+"
                x q = Text.pack (sign <> if q == v then "X" else "0")
            [(x power <> Text.pack "/" <> x toughness, MkTrailing Text.empty (Text.pack ", where X is " <> e))]
       in if Foldable.null plain then perEach <> variable else plain

-- | The blockers a granted rule says the object can't be blocked by (CR
-- 509.1b), when that rule is all the ability is.
unblockable :: Ability -> Maybe (Filter.Type.Filter Keyword.Keyword)
unblockable a = case a of
  GrantedAbility.Rules rules
    | [CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy (Affected.Matching Filter.Type.IsSource) blockers PairwiseFrame.Counterpart Nothing Nothing Nothing)] <- RuleAbilities.combatRestrictions rules,
      rules == mempty {RuleAbilities.combatRestrictions = RuleAbilities.combatRestrictions rules} ->
        Just blockers
  _ -> Nothing

-- | The creatures something can't be blocked by, after "can't be blocked":
-- none for any creature, " by Walls", " by creatures with horsemanship", and
-- for all but those of a description " except by Walls".
blockedBy :: Target.Context -> Filter.Type.Filter Keyword.Keyword -> [Text.Text]
blockedBy context f =
  let isSubtype g = case g of
        Filter.Type.HasSubtype _ -> True
        _ -> False
      -- A creature type names them alone, "by Walls", the first of
      -- 'Target.creature''s forms.
      creatures g = do
        p <- Filter.phrase g (Target.keyword context) >>= take 1 . Target.creature
        Filter.describe Filter.Plural Target.permanent p
   in case f of
        Filter.Type.And [] -> [Text.empty]
        -- Free: "except by Walls" (Invisibility) or "by non-Wall creatures"
        -- (Flow of Maggots).
        Filter.Type.Not g -> fmap (Text.pack " except by " <>) (creatures g) <> fmap (Text.pack " by " <>) (creatures f)
        -- "by Knights or Walls" (Rampart Smasher): each creature type names its own
        -- creatures. Alternatives of other kinds read "black and/or red creatures"
        -- (Sacred Knight), left to 'creatures'.
        Filter.Type.Or gs@(_ : _ : _) | Foldable.all isSubtype gs -> fmap (\parts -> Text.pack " by " <> Prose.listing "or" parts) (traverse creatures gs)
        _ -> fmap (Text.pack " by " <>) (creatures f)

-- | The ability the modification grants, when it is not the rule that makes
-- its object unblockable.
abilityOf :: Modification.Modification Ability -> Maybe Ability
abilityOf m = case m of
  Modification.GainAbility a | Maybe.isNothing (unblockable a) -> Just a
  _ -> Nothing

-- | Whether two modifications grant what one list holds: a keyword and an
-- ability, or two abilities.
grantedTogether :: Modification.Modification Ability -> Modification.Modification Ability -> Bool
grantedTogether a b =
  let gains m = Maybe.isJust (abilityOf m) || fmap fst (keywordOf m) == Just True
   in gains a && gains b && (Maybe.isJust (abilityOf a) || Maybe.isJust (abilityOf b))

-- | The keyword the modification grants, or with False the one it takes away,
-- or every keyword of a family it takes away (CR 613.1f).
keywordOf :: Modification.Modification ability -> Maybe (Bool, Either Keyword.Keyword KeywordFamily.KeywordFamily)
keywordOf m = case m of
  Modification.GainKeyword k -> Just (True, Left k)
  Modification.LoseKeyword k -> Just (False, Left k)
  Modification.LoseKeywordFamily f -> Just (False, Right f)
  _ -> Nothing

-- | The keyword the modification says its object can't have (CR 113.11).
barredOf :: Modification.Modification ability -> Maybe (KeywordDesignator.KeywordDesignator Keyword.Keyword)
barredOf m = case m of
  Modification.CantHaveKeyword d -> Just d
  _ -> Nothing

-- | A change to power or toughness with its sign: "+3", "-2", "+X", and a
-- zero signed as the other change is, "+2/+0" and "-2/-0" (Saltfield
-- Recluse). The first argument is the other change.
signed :: Quantity.Quantity -> Quantity.Quantity -> [Text.Text]
signed other q = case q of
  Quantity.Literal n
    | n > 0 -> [Text.pack ("+" <> show n)]
    | n < 0 -> [Text.pack (show n)]
    | Quantity.Literal m <- other, m < 0 -> [Text.pack "-0"]
    | otherwise -> [Text.pack "+0"]
  Quantity.InSlot s | s == Target.xSlot -> [Text.pack "+X"]
  _ -> []

-- | How long a created effect lasts, or nothing for one that lasts until the
-- end of the game, which states no duration (CR 611.2a, Riding the Dilu
-- Horse). Only "until end of turn" is spelled out here.
duration :: Duration.Duration -> [Maybe Text.Text]
duration d = case d of
  Duration.UntilEndOfTurn -> [Just (Text.pack "until end of turn")]
  Duration.Indefinite -> [Nothing]
  _ -> []

-- | A static ability whose effect is one of the above on the objects it
-- affects (CR 604.1): "Creatures you control get +1/+1.", "Enchanted creature
-- gets +2/+2 and has trample.", and one applying only while a condition holds
-- (CR 611.3a): "As long as you control a Forest, this creature gets +1/+2."
-- A zone it functions from, a lingering duration or a name is not spelled out
-- here.
static :: Target.Context -> Maybe Text.Text -> [TargetSlot.TargetSlot] -> StaticAbility.StaticAbility Ability -> [Text.Text]
static context attached enchants a =
  let -- Free: the attached creature's own supertype or colour as the condition,
      -- which then calls it "it" (Hero's Heirloom's "As long as equipped
      -- creature is legendary, it has trample and haste."), or its subtype
      -- (Hope Against Hope's "As long as enchanted creature is a Human, it has
      -- first strike.").
      hostIs = do
        word <- Maybe.maybeToList attached
        qualities <- case StaticAbility.affected a of
          Affected.Matching (Filter.Type.And fs)
            | Foldable.elem hosted fs,
              [Filter.Type.HasCardType creature] <- filter (\f -> f /= hosted && Maybe.isNothing (quality f)) fs,
              Filter.cardType Filter.Singular creature == Text.pack "creature" ->
                [Maybe.mapMaybe quality fs]
          _ -> []
        Monad.guard (not (Foldable.null qualities))
        (verb, defined) <- modifications Static Filter.Singular False context {Target.self = Text.pack "it"} (Foldable.toList (StaticAbility.modifications a))
        -- Free: "an additional" where the grant adds to the Equipment's own
        -- bonus (True-Faith Censer's "As long as equipped creature is a Human,
        -- it gets an additional +1/+0.").
        change <- verb : fmap (\rest -> Text.pack "gets an additional " <> rest) (Maybe.maybeToList (Text.stripPrefix (Text.pack "gets ") verb))
        -- Free: "it" for the host where an earlier sentence of the Equipment named
        -- it (Tenza, Godo's Maul's "As long as it's legendary, it gets an
        -- additional +2/+2.").
        fmap
          (\opening -> Prose.sentence (opening <> Text.pack ", it " <> change <> defined))
          [Text.pack "as long as " <> word <> Text.pack " creature is " <> Prose.listing "and" qualities, Text.pack "as long as it's " <> Prose.listing "and" qualities]
      -- Free: a noncreature type that is a creature, read from the conjunction
      -- of its type and "creature" (Earth Surge's "Each land gets +2/+2 as long
      -- as it's a creature.").
      animated = do
        Affected.Matching (Filter.Type.And [Filter.Type.HasCardType kind, Filter.Type.HasCardType creature]) <- [StaticAbility.affected a]
        Monad.guard (creature == CardType.Creature && kind /= CardType.Creature && Maybe.isNothing attached)
        (verb, defined) <- modifications Static Filter.Singular False context (Foldable.toList (StaticAbility.modifications a))
        [Prose.sentence (Text.pack "each " <> Filter.cardType Filter.Singular kind <> Text.pack " " <> verb <> defined <> Text.pack " as long as it's a creature")]
      -- Free: the source's own equipped status as the condition (Auriok
      -- Glaivemaster's "As long as this creature is equipped, it gets +1/+1
      -- and has first strike."), which then calls it "it".
      selfEquipped = do
        Affected.Matching (Filter.Type.And [Filter.Type.IsSource, Filter.Type.HasAttached (Filter.Type.HasSubtype Subtype.Equipment)]) <- [StaticAbility.affected a]
        Monad.guard (Maybe.isNothing attached)
        (verb, defined) <- modifications Static Filter.Singular False context (Foldable.toList (StaticAbility.modifications a))
        [Prose.sentence (Text.pack "as long as " <> Target.self context <> Text.pack " is equipped, it " <> verb <> defined)]
      hosted = Filter.Type.HasAttached Filter.Type.IsSource
      quality f = case f of
        Filter.Type.HasSupertype s -> Just (Filter.supertype s)
        Filter.Type.HasColor c -> Just (Filter.color c)
        Filter.Type.HasSubtype s -> let word = Subtype.subtypeWord s in Just ((if Foldable.elem (Text.take 1 word) (fmap Text.pack ["A", "E", "I", "O", "U"]) then Text.pack "an " else Text.pack "a ") <> word)
        -- Free: alternative qualities (Bladed Bracers' "As long as equipped
        -- creature is a Human or an Angel, it has vigilance.").
        Filter.Type.Or fs@(_ : _ : _) -> fmap (Prose.listing "or") (traverse quality fs)
        _ -> Nothing
   in if Set.null (StaticAbility.functionsFrom a) && Maybe.isNothing (StaticAbility.lingers a) && Maybe.isNothing (StaticAbility.name a)
        then
          let body = bodyWith (Text.pack " ")
              bodyWith between context' = do
                subject <- affected context' attached enchants (StaticAbility.affected a)
                (verb, defined) <- modifications Static (Target.number subject) False context' (Foldable.toList (StaticAbility.modifications a))
                [Target.wording subject <> between <> verb <> defined]
           in case StaticAbility.condition a of
                -- Free: an ability word the effect earns (Song of Stupefaction's
                -- fathomless descent).
                Nothing ->
                  ( do
                      stated <- fmap Prose.sentence (body context)
                      stated : fmap (\word -> word <> stated) (Trigger.effectWord stated)
                  )
                    <> hostIs
                    <> animated
                    <> selfEquipped
                Just c -> do
                  words' <- Trigger.condition context c
                  word <- Trigger.abilityWord words'
                  -- A condition on the source's own status names it first, and
                  -- what follows calls it "it": "As long as this creature is
                  -- attacking, it gets +2/+0", "This creature gets +2/+0 as long
                  -- as it's attacking".
                  let itself = Trigger.aboutSource c
                      it = context {Target.self = Text.pack "it"}
                  stated <- body (if itself then it else context)
                  full <- body context
                  -- Free: "also" after the subject where the condition closes
                  -- the sentence, a later tier of the same grant saying so
                  -- (Jetmir, Nexus of Revels).
                  let alsos = bodyWith (Text.pack " also ") context
                  -- Free for hellbent and an ability word: "an additional" where the
                  -- tier adds to another static ability's pump (Taste for Mayhem,
                  -- Divine Sacrament's threshold).
                  let additionals = do
                        Monad.guard (words' == Text.pack "you have no cards in hand" || not (Text.null word))
                        subject <- affected context attached enchants (StaticAbility.affected a)
                        (verb, defined) <- modifications Static (Target.number subject) False context (Foldable.toList (StaticAbility.modifications a))
                        (leadWord, rest) <- Maybe.mapMaybe (\w -> fmap ((,) w) (Text.stripPrefix (Text.pack w <> Text.pack " ") verb)) ["gets", "get"]
                        [Target.wording subject <> Text.pack " " <> Text.pack leadWord <> Text.pack " an additional " <> rest <> defined]
                  -- Free: the source's own status closing a sentence about other
                  -- objects keeps its name, "Creatures you control have vigilance
                  -- as long as this creature is enchanted" (Gate Hound).
                  let sourceSubject = StaticAbility.affected a == Affected.Matching Filter.Type.IsSource
                  after <-
                    if itself
                      then fmap (\w -> maybe w (Text.pack "it's " <>) (Text.stripPrefix (Text.pack "it is ") w)) (Trigger.condition it c) <> (Monad.guard (not sourceSubject) *> [words'])
                      else [words']
                  let opened = if Text.isPrefixOf (Target.self context) stated then stated else Prose.decapitalise stated
                  -- Free: the condition opens the sentence (Excavating Anurid) or
                  -- closes it (Kird Ape), and your turn opens it "During your
                  -- turn" (Blood Burglar) or "As long as it's your turn" (Faithful
                  -- Pikemaster).
                  let openings =
                        [Text.pack "As long as " <> words' <> Text.pack ", "] <> (Monad.guard (words' == Text.pack "it's your turn") *> [Text.pack "During your turn, "])
                  -- Free: one conditional grant among several joined into a
                  -- sentence on commas, none repeating the subject: "This creature
                  -- gets +0/+2 as long as you control a Plains, has flying as long
                  -- as you control an Island, and has trample as long as you
                  -- control a Forest" (Tek).
                  let joined = do
                        Monad.guard (sourceSubject && Text.null word)
                        rest <- Maybe.maybeToList (Text.stripPrefix (Target.self context <> Text.pack " ") full)
                        piece <- [rest, Text.pack "and " <> rest]
                        let clause = word <> piece <> Text.pack " as long as " <> after
                        [clause, clause <> Text.pack "."]
                      leading = do
                        Monad.guard (sourceSubject && Text.null word)
                        [full <> Text.pack " as long as " <> after]
                  fmap (\opening -> word <> opening <> opened <> Text.pack ".") openings <> fmap (\closed -> word <> Prose.sentence (closed <> Text.pack " as long as " <> after)) (full : alsos <> additionals) <> leading <> joined
        else []

-- | A face's static abilities and combat restrictions, an unconditional
-- change to power and toughness and a "can't be blocked" or "can't block" of
-- the objects it affects read as one ability: "Enchanted creature gets +1/+1
-- and can't be blocked except by creatures with flying." (Treetop Bracers),
-- "Enchanted creature gets -1/-1 and can't block." (Crippling Blight), "can't
-- attack" alike (Cagemail). The rest, and the wordings of the one read together. One granting keywords puts
-- them after the restriction (Whispersilk Cloak) or before it (Cloak of Invisibility).
evasive :: Target.Context -> Maybe Text.Text -> [TargetSlot.TargetSlot] -> [StaticAbility.StaticAbility Ability] -> [CombatRestriction.CombatRestriction] -> ([StaticAbility.StaticAbility Ability], [CombatRestriction.CombatRestriction], [[Text.Text]])
evasive context attached enchants statics rs =
  let alternatives = static context attached enchants
      -- Free: "it" for the host once the Equipment's own bonus has named it.
      itForm = Text.isPrefixOf (Text.pack "As long as it's")
      hosting s = case StaticAbility.affected s of
        Affected.Matching (Filter.Type.And fs) -> Foldable.elem (Filter.Type.HasAttached Filter.Type.IsSource) fs
        _ -> False
      tiers = filter (Foldable.any itForm . alternatives) statics
      bases = filter (\s -> hosting s && Maybe.isNothing (StaticAbility.condition s) && not (Foldable.any itForm (alternatives s)) && not (Foldable.null (alternatives s))) statics
      -- An Equipment's bonus and the tiers conditional on its host, which read
      -- as one paragraph (Tenza, Godo's Maul's "Equipped creature gets +1/+1.
      -- As long as it's legendary, it gets an additional +2/+2.") or as one
      -- line each (Hero's Heirloom).
      tiered = case (Maybe.isJust attached, bases, tiers) of
        (True, [base], _ : _) ->
          let group = base : tiers
              paragraph = do
                b <- alternatives base
                ts <- traverse (filter itForm . alternatives) tiers
                pure (Text.unwords (b : ts))
              lines' = do
                b <- alternatives base
                ts <- traverse alternatives tiers
                pure (Text.intercalate (Text.pack "\n") (b : ts))
           in (filter (\s -> Foldable.notElem s group) statics, [paragraph <> lines'])
        _ -> (statics, [])
   in case evasive' context attached enchants (fst tiered) rs of
        (statics', rs', joints) -> (statics', rs', snd tiered <> joints)

evasive' :: Target.Context -> Maybe Text.Text -> [TargetSlot.TargetSlot] -> [StaticAbility.StaticAbility Ability] -> [CombatRestriction.CombatRestriction] -> ([StaticAbility.StaticAbility Ability], [CombatRestriction.CombatRestriction], [[Text.Text]])
evasive' context attached enchants statics rs =
  let restricts r = case r of
        CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy a b PairwiseFrame.Counterpart Nothing Nothing Nothing) -> [(a, fmap (Text.pack "can't be blocked" <>) (blockedBy context b))]
        CombatRestriction.CantBlock (AffectedUnless.MkAffectedUnless a Nothing Nothing Nothing) -> [(a, [Text.pack "can't block"])]
        CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless a Nothing Nothing Nothing) -> [(a, [Text.pack "can't attack"])]
        _ -> []
      together s a restrictions = do
        Monad.guard (s == s {StaticAbility.condition = Nothing, StaticAbility.functionsFrom = Set.empty, StaticAbility.lingers = Nothing, StaticAbility.name = Nothing})
        subject <- affected context attached enchants (StaticAbility.affected s)
        other <- ruled context attached enchants a
        Monad.guard (Target.wording subject == Target.wording other)
        (verb, defined) <- modifications Static (Target.number subject) False context (Foldable.toList (StaticAbility.modifications s))
        Monad.guard (Text.null defined)
        restriction <- restrictions
        let before = Prose.sentence (Target.wording subject <> Text.pack " " <> verb <> Text.pack " and " <> restriction)
            after = Prose.sentence (Target.wording subject <> Text.pack " " <> restriction <> Text.pack " and " <> verb)
        if Foldable.any (Maybe.isJust . keywordOf) (StaticAbility.modifications s) then [after, before] else [before]
   in case ( do
               s <- statics
               r <- rs
               (a, restrictions) <- restricts r
               let ws = together s a restrictions
               Monad.guard (not (Foldable.null ws))
               pure (s, r, ws)
           ) of
        (s, r, ws) : _ -> (List.delete s statics, List.delete r rs, [ws])
        [] -> (statics, rs, [])

-- | A characteristic-defining ability (CR 604.3) giving the power or
-- toughness the face prints as a star (CR 208.2): "Nightmare's power and
-- toughness are each equal to the number of Swamps you control." A toughness
-- printed as one more than the star is "that number plus 1" (Souls of the
-- Lost); any other pair of different numbers is not spelled out here.
defining :: Target.Context -> Maybe Power.Power -> Maybe Toughness.Toughness -> CharacteristicPT.CharacteristicPT -> [Text.Text]
defining context power toughness pt = do
  let printed = [("power", fmap Power.unwrap power, CharacteristicPT.power pt), ("toughness", fmap Toughness.unwrap toughness, CharacteristicPT.toughness pt)]
      defined = filter (\(_, n, _) -> case n of Just (Quantity.Literal _) -> False; _ -> Maybe.isJust n) printed
      plus' a b = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus a b))
      oneMore n = Foldable.elem n [plus' (Quantity.Literal 1) Quantity.Star, plus' Quantity.Star (Quantity.Literal 1)]
  (subject, q, more) <- case defined of
    [(word, Just Quantity.Star, q)] -> [(Text.pack (word <> " is"), q, Text.empty)]
    [(_, Just Quantity.Star, p), (_, Just Quantity.Star, q)] | p == q -> [(Text.pack "power and toughness are each", q, Text.empty)]
    [(_, Just Quantity.Star, p), (_, Just n, q)] | p == q, oneMore n -> [(Text.pack "power is", q, Text.pack " and its toughness is equal to that number plus 1")]
    _ -> []
  a <- Target.amounts context q
  e <- do
    Target.EqualTo e <- [Target.reading a]
    pure e
  Monad.guard (Foldable.null (Target.names a))
  -- Free: a count over several card types reads "and/or" (Shambling Suit's
  -- "artifacts and/or enchantments you control").
  let sentence = Prose.sentence (Target.possessive (Target.self context) <> Text.pack " " <> subject <> Text.pack " equal to " <> e <> more)
  let alternative = Text.Extra.replace ('a' :| "rtifacts and enchantments") (Text.pack "artifacts and/or enchantments") sentence
  sentence : (Monad.guard (alternative /= sentence) *> [alternative])

-- | Static abilities restricting how permanents attack and block (CR
-- 508.1c, CR 509.1b): "This creature can't block.", "Creatures can't
-- attack.", "This creature can't be blocked by Walls.", one ability each,
-- except that a permanent's "can't attack" and "can't block" are one ability,
-- "can't attack or block" (Pacifism), as are its "can't block" and "can't be
-- blocked" (Tormented Soul). A
-- restriction with an "unless" or a name, or any other restriction, is not
-- spelled out here.
combatRestrictions :: Target.Context -> Maybe Text.Text -> [TargetSlot.TargetSlot] -> [CombatRestriction.CombatRestriction] -> [[Text.Text]]
combatRestrictions context attached enchants rs =
  let one r = case r of
        CombatRestriction.CantAttack a -> restricted a (Text.pack "can't attack")
        CombatRestriction.CantBlock a -> restricted a (Text.pack "can't block")
        CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy affected' blockers PairwiseFrame.Counterpart Nothing Nothing Nothing) -> do
          subject <- ruled context attached enchants affected'
          by <- blockedBy context blockers
          [Prose.sentence (Target.wording subject <> Text.pack " can't be blocked" <> by)]
        _ -> []
      restricted a verb = case a of
        AffectedUnless.MkAffectedUnless affected' Nothing Nothing Nothing -> do
          subject <- ruled context attached enchants affected'
          -- Free: one colour of the subject read as a condition (Hobble's
          -- "Enchanted creature can't block if it's black.").
          let coloured = case affected' of
                Affected.Matching (Filter.Type.And fs) | [c] <- Maybe.mapMaybe (\f -> case f of Filter.Type.HasColor c' -> Just c'; _ -> Nothing) fs -> [(c, Affected.Matching (Filter.Type.And (filter (/= Filter.Type.HasColor c) fs)))]
                _ -> []
          let conditioned = do
                (c, rest) <- coloured
                plain <- ruled context attached enchants rest
                [Prose.sentence (Target.wording plain <> Text.pack " " <> verb <> Text.pack " if it's " <> Filter.color c)]
          Prose.sentence (Target.wording subject <> Text.pack " " <> verb) : conditioned
        _ -> []
   in case rs of
        [] -> []
        CombatRestriction.CantAttack a : CombatRestriction.CantBlock b : rest
          | a == b -> restricted a (Text.pack "can't attack or block") : combatRestrictions context attached enchants rest
        CombatRestriction.CantBlock a@(AffectedUnless.MkAffectedUnless affected' Nothing Nothing Nothing) : CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy affected'' (Filter.Type.And []) PairwiseFrame.Counterpart Nothing Nothing Nothing) : rest
          | affected' == affected'' -> restricted a (Text.pack "can't block and can't be blocked") : combatRestrictions context attached enchants rest
        r : rest -> one r : combatRestrictions context attached enchants rest

-- | A static ability's rule for players (CR 604.1) making spells of a
-- description cost more mana to cast (CR 601.2f): "Red spells cost {2} more
-- to cast.", "Creature spells your opponents cast cost {1} more to cast.",
-- "Black spells you cast cost {B} more to cast." Spells of one kind or
-- another, any other rule, or one with a condition or a name is not spelled
-- out here.
playerRule :: Target.Context -> PlayerStaticAbility.PlayerStaticAbility -> [Text.Text]
playerRule context a =
  let conjuncts g = case g of
        Filter.Type.And gs -> gs
        _ -> [g]
      disjoined g = case g of
        Filter.Type.Or _ -> True
        _ -> False
      -- Spells of either of two colors, each said apart: "Red creature spells
      -- and green creature spells" (High Seas).
      split gs = case List.partition disjoined gs of
        ([Filter.Type.Or colors], rest) | Foldable.all (\g -> case g of Filter.Type.HasColor _ -> True; _ -> False) colors -> fmap (\c -> Filter.Type.And (c : rest)) (Foldable.toList colors)
        _ -> [Filter.Type.And gs]
   in case a of
        PlayerStaticAbility.MkPlayerStaticAbility (PlayerScope.Related relation) Nothing zones Nothing (PlayerEffect.ModifyCost (CostModifier.MkCostModifier CostSubject.Spells f Nothing Nothing Nothing CountedAgainst.ChangeSource Nothing (CostChange.Increase k)))
          | Set.null zones,
            not (Foldable.null (ManaCost.unwrap k)),
            not (Foldable.any disjoined (Foldable.concatMap conjuncts (split (conjuncts f)))) -> do
              casters <- case relation of
                PlayerRelation.AnyPlayer -> [Text.empty]
                PlayerRelation.Opponent -> [Text.pack " your opponents cast"]
                PlayerRelation.You -> [Text.pack " you cast"]
                _ -> []
              let spell = Filter.noun (Text.pack "spell") (Just (Text.pack "spells"))
              many <- fmap (Prose.listing "and") . Traversable.for (split (conjuncts f)) $ \g -> do
                p <- Filter.phrase g (Target.keyword context)
                Filter.describe Filter.Plural Target.permanent (Filter.merge p spell)
              [Prose.sentence (many <> casters <> Text.pack " cost " <> Cost.manaCost k <> Text.pack " more to cast")]
        _ -> []

-- | The permanents a rule restricts, as its sentence's subject: as a static
-- ability's, except that permanents described by their noun alone read
-- without "all": "Creatures can't block." (Bedlam).
ruled :: Target.Context -> Maybe Text.Text -> [TargetSlot.TargetSlot] -> Affected.Affected -> [Target.Reference]
ruled context attached enchants a = do
  let bare subject = maybe subject (\rest -> subject {Target.wording = rest}) (Text.stripPrefix (Text.pack "all ") (Target.wording subject))
      -- Free: creatures of either of two colors, each named by its own
      -- color: "White creatures and blue creatures can't block." (Magistrate's
      -- Veto), beside the "and/or" the filter's own description reads.
      split = case a of
        Affected.Matching (Filter.Type.And [t@(Filter.Type.HasCardType _), Filter.Type.Or colors@(_ : _ : _)])
          | Foldable.all isColor colors -> do
              parts <- traverse (\c -> affected context attached enchants (Affected.Matching (Filter.Type.And [t, c]))) colors
              case parts of
                first : _ -> [bare first {Target.wording = Prose.listing "and" (fmap (Target.wording . bare) parts), Target.mentions = Foldable.concatMap Target.mentions parts}]
                [] -> []
        _ -> []
      isColor c = case c of
        Filter.Type.HasColor _ -> True
        _ -> False
  subject <- affected context attached enchants a
  bare subject : split

-- | The objects a static ability affects, as its sentence's subject. The
-- object its source is attached to is named by the given word: "enchanted"
-- (CR 303.4b, CR 303.4m) or "equipped" (CR 301.5a).
affected :: Target.Context -> Maybe Text.Text -> [TargetSlot.TargetSlot] -> Affected.Affected -> [Target.Reference]
affected context attached enchants a =
  let attachedToSource = Filter.Type.HasAttached Filter.Type.IsSource
      conjuncts g = case g of
        Filter.Type.And gs -> gs
        _ -> [g]
   in case a of
        Affected.Attached
          | Just word <- attached,
            [slot] <- enchants -> do
              -- Free: the enchant ability's filter left out, as
              -- Parun.Oracle.faceAbilities's host leaves it (Silken Strength's
              -- "enchanted permanent").
              (one, _) <- Target.described context slot <> Target.described context slot {TargetSlot.filter = Nothing}
              [Target.MkReference (word <> Text.pack " " <> one) [] Filter.Singular []]
        -- What an Equipment is attached to is a creature (CR 301.5).
        Affected.Attached
          | Just word <- attached,
            Foldable.null enchants,
            word == Text.pack "equipped" ->
              [Target.MkReference (word <> Text.pack " creature") [] Filter.Singular []]
        Affected.Matching Filter.Type.IsSource -> [Target.MkReference (Target.self context) [] Filter.Singular []]
        Affected.Matching f
          | Foldable.elem attachedToSource (conjuncts f) -> do
              word <- Maybe.maybeToList attached
              -- Described by nothing else, the object is a creature when that is
              -- all the source attaches to: an Aura enchanting creatures
              -- (Invisibility), or an Equipment (CR 301.5). Otherwise it is a
              -- permanent (Teferi's Curse).
              wording <- case (filter (/= attachedToSource) (conjuncts f), fmap TargetSlot.pool enchants) of
                ([], [Pool.Creatures]) -> [word <> Text.pack " creature"]
                ([], []) -> [word <> Text.pack " creature"]
                -- An Aura that may enchant a noncreature permanent affects its
                -- host only while that is a creature, by a static ability or a
                -- restriction alike (Gift of Wrath, Clawing Torment), or so named
                -- outright (Mists of Littjara's "enchanted creature").
                ([Filter.Type.HasCardType CardType.Creature], [Pool.Permanents]) ->
                  [Text.pack "as long as " <> word <> Text.pack " permanent is a creature, it", word <> Text.pack " creature"]
                (rest, _) -> do
                  p <- Filter.phrase (Filter.Type.And rest) (Target.keyword context)
                  one <- Filter.describe Filter.Singular Target.permanent p
                  [word <> Text.pack " " <> one]
              [Target.MkReference wording [] Filter.Singular []]
          -- Free, as Parun.Oracle.Effect.modified reads them: the objects together
          -- or, where they read together, each of them (Coppercoat Vanguard's "Each
          -- other Human you control gets").
          | otherwise ->
              let together = Target.object context Target.Affected (ObjectRef.EachMatching f)
                  each = fmap (\r -> r {Target.number = Filter.Singular}) (Target.object context Target.Each (ObjectRef.EachMatching f))
               in if Foldable.null together then [] else together <> each
        _ -> []

-- | What the object a permanent is attached to is called: "enchanted" for an
-- Aura's, or a creature's with bestow, which is attached as an Aura (CR
-- 702.103b), and "equipped" for an Equipment's.
attachedWord :: Set.Set Subtype.Subtype -> Bool -> Maybe Text.Text
attachedWord subtypes bestowed
  | Set.member Subtype.Aura subtypes || bestowed = Just (Text.pack "enchanted")
  | Set.member Subtype.Equipment subtypes = Just (Text.pack "equipped")
  | otherwise = Nothing

-- | An Aura's enchant ability (CR 702.5a): "Enchant creature". One enchanting
-- a card in a graveyard is not spelled out here.
enchant :: Target.Context -> TargetSlot.TargetSlot -> [Text.Text]
enchant context slot = do
  Monad.guard (case TargetSlot.pool slot of Pool.CardsInGraveyard _ -> False; _ -> True)
  (one, _) <- Target.described context slot
  [Text.pack "Enchant " <> one]
