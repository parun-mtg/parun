{-# LANGUAGE Safe #-}

-- What an instruction is about: the source, target slots (CR 115), everything
-- of a description, and players.
module Parun.Oracle.Syntax.Reference where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Engaged as Engaged
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Past as Past
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AttachedToBound as AttachedToBound
import qualified Parun.Types.AttackedBy as AttackedBy
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DivisionBound as DivisionBound
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GraveyardPartner as GraveyardPartner
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSelection as TargetSelection
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Together as Together
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Grammar = Grammar.Grammar Scope.Scope

-- | The word standing for the card's name, "this creature" and the like: what
-- 'Parun.Oracle.Normalise.selfReferences' leaves.
self :: String
self = "~"

-- | The word standing, in a quoted ability, for the name of the object granting
-- it, where 'self' is the object holding it.
granter :: String
granter = "^"

-- | The object granting a quoted ability, by name (CR 201.5a).
granting :: Grammar SlotName.SlotName
granting =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.starting [granter],
      Grammar.parse = \s t -> do
        slot <- foldMap pure (Scope.granter s)
        Grammar.parse (Grammar.exactly granter slot) s t,
      Grammar.render = \s slot -> Monad.guard (Scope.granter s == Just slot) *> [(Text.pack granter, s)]
    }

-- | What an object of such a description is, as far as an ability of its own
-- cares.
bearing :: [Noun.Conjunct] -> Scope.Scope -> Scope.Scope
bearing fs s =
  let kind f = case f of
        Filter.HasCardType _ -> [f]
        Filter.HasSubtype subtype
          | Maybe.isJust (Subtype.creatureTypeWord subtype) -> [Filter.HasCardType CardType.Creature]
          | subtype == Subtype.Listed ListedSubtype.Equipment -> [f, Filter.HasCardType CardType.Artifact]
          | subtype == Subtype.Listed ListedSubtype.Aura -> [f, Filter.HasCardType CardType.Enchantment]
          | Foldable.elem subtype [Subtype.Listed ListedSubtype.Plains, Subtype.Listed ListedSubtype.Island, Subtype.Listed ListedSubtype.Swamp, Subtype.Listed ListedSubtype.Mountain, Subtype.Listed ListedSubtype.Forest] -> [Filter.HasCardType CardType.Land]
        Filter.And gs -> foldMap kind gs
        Filter.Or (g : gs) | Foldable.all ((== kind g) . kind) gs -> kind g
        _ -> []
      kinds = if Foldable.elem Filter.IsSource fs then Scope.kinds s else Set.fromList (foldMap kind fs)
   in s {Scope.bearer = kinds}

-- | A slot's words, after which "it" names that slot.
naming :: Oracle.Filter.Number -> Grammar SlotName.SlotName -> Grammar SlotName.SlotName
naming number = noting (\slot s -> s {Scope.antecedent = [slot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = number == Oracle.Filter.Plural})

-- | A reading only for a lax scope: another way card data writes what the words
-- mean, which is not what they are read as.
laxly :: Grammar a -> Grammar a
laxly g = g {Grammar.parse = \s t -> Monad.guard (Scope.lax s) *> Grammar.parse g s t}

-- | Readings of the first grammar and, unless the scope is lax, of the second
-- only where the first has none.
preferring :: Grammar a -> Grammar a -> Grammar a
preferring first second =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.anyOf [Grammar.opens first, Grammar.opens second],
      Grammar.parse = \s t ->
        (if Scope.lax s then (<>) else Attempt.orElse) (Grammar.parse first s t) (Grammar.parse second s t),
      Grammar.render = \s a -> Grammar.render first s a <> Grammar.render second s a
    }

-- | Words after which no pronoun names anything.
forgetting :: Grammar a -> Grammar a
forgetting g =
  let forget s = s {Scope.antecedent = [], Scope.called = [], Scope.gathered = Nothing}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, forget after, rest)) (Grammar.parse g s t),
          Grammar.render = \s a -> fmap (fmap forget) (Grammar.render g s a)
        }

-- | Words in which "it" is the object given, and stays what it was after them.
-- "That creature" is still the one named before where the source is given.
speakingOf :: SlotName.SlotName -> Grammar a -> Grammar a
speakingOf slot g =
  let entered s = s {Scope.antecedent = [slot], Scope.befallen = earlier s, Scope.plural = False}
      earlier s = case filter (/= Target.selfSlot) (Scope.antecedent s) of
        named@(_ : _) | slot == Target.selfSlot, not (Scope.plural s) -> named
        _ -> Scope.befallen s
      left s after = after {Scope.antecedent = Scope.antecedent s, Scope.befallen = Scope.befallen s, Scope.plural = Scope.plural s}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, left s after, rest)) (Grammar.parse g (entered s) t),
          Grammar.render = \s a -> fmap (fmap (left s)) (Grammar.render g (entered s) a)
        }

-- | Words in which nothing but the source has been named, so that "another" and
-- "it" are of the source, as "it" is after them where they are what named it.
sourceAlone :: Grammar a -> Grammar a
sourceAlone g =
  let entered s = s {Scope.antecedent = filter (== Target.selfSlot) (Scope.antecedent s)}
      left s after = if Scope.antecedent after == Scope.antecedent (entered s) then after {Scope.antecedent = Scope.antecedent s} else after
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, left s after, rest)) (Grammar.parse g (entered s) t),
          Grammar.render = \s a -> fmap (fmap (left s)) (Grammar.render g (entered s) a)
        }

-- | Words read in a scope changed as given.
supposing :: (Scope.Scope -> Scope.Scope) -> Grammar a -> Grammar a
supposing change g = Grammar.MkGrammar {Grammar.opens = Grammar.opens g, Grammar.parse = Grammar.parse g . change, Grammar.render = Grammar.render g . change}

-- | Words written only where the text wanted has them, if one is. Of what holds a
-- quotation only the words outside it are looked for, a quoted ability calling its
-- holder otherwise.
wanting :: Grammar a -> Grammar a
wanting = heeding sought

-- | The texts whose words alone are looked for, if any are.
sought :: Scope.Scope -> [Text.Text]
sought s = Maybe.catMaybes [Scope.wanted s, Scope.aimed s]

-- | 'wanting', of the text sought alone.
seeking :: Grammar a -> Grammar a
seeking = heeding (Foldable.toList . Scope.aimed)

-- | Words written only where each of the texts given has them.
heeding :: (Scope.Scope -> [Text.Text]) -> Grammar a -> Grammar a
heeding texts g = g {Grammar.render = \s a -> filter (textHas texts s . fst) (Grammar.render g s a)}

-- | Whether each of the texts given has these words.
textHas :: (Scope.Scope -> [Text.Text]) -> Scope.Scope -> Text.Text -> Bool
textHas texts s t =
  let outside pieces = case pieces of
        before : _ : rest -> before : outside rest
        _ -> pieces
      -- What closes a quotation may move inside it.
      loose = Text.dropWhile (\c -> Foldable.elem c (".," :: String))
   in Foldable.all (\text -> Foldable.all (\piece -> Text.isInfixOf (loose piece) text) (outside (Text.splitOn (Text.pack "\"") ((if Scope.quoted s then unnamed else id) (Text.toLower t))))) (texts s)

-- | Text in lower case with what a quotation inside another calls its holder, "this
-- token", as the text read has it, "~".
unnamed :: Text.Text -> Text.Text
unnamed t = Foldable.foldl' (\text noun -> Text.replace (Text.pack ("this " <> noun)) (Text.pack self) text) t ["token", "emblem", "creature", "planeswalker", "land", "artifact", "enchantment", "permanent"]

-- | Words after which the scope is changed as given.
noting :: (a -> Scope.Scope -> Scope.Scope) -> Grammar a -> Grammar a
noting named g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.opens g,
      Grammar.parse = \s t -> fmap (\(slot, after, rest) -> (slot, named slot after, rest)) (Grammar.parse g s t),
      Grammar.render = \s slot -> fmap (fmap (named slot)) (Grammar.render g s slot)
    }

-- | Instructions whose one amount, if it is no plain number, "that much" and
-- "that many" then are.
stating :: (a -> [Effect.Effect card ability]) -> Grammar a -> Grammar a
stating get = noting (\a s -> maybe s (\q -> s {Scope.much = Just q}) (SharedAmount.stated (get a)))

-- | The source by name.
source :: Grammar SlotName.SlotName
source = noting (\slot s -> bearing [Filter.IsSource] s {Scope.antecedent = [slot], Scope.gathered = Nothing, Scope.plural = False}) (Grammar.choice [Grammar.exactly self Target.selfSlot, granting])

-- | "It", or another word for the object named last (CR 608.2c).
pronoun :: String -> Grammar SlotName.SlotName
pronoun = anaphor Oracle.Filter.Singular

-- | The source by name or as "it", in the grammars given: an activated ability
-- says its name again first, and any other "it".
again :: Grammar a -> Grammar a -> Grammar a
again name it =
  (Grammar.choice [name, it])
    { Grammar.render = \s a -> Foldable.concatMap (\g -> Grammar.render g s a) (if Scope.modes s then [name, it] else [it, name])
    }

-- | "That creature", or "that" and what the object was described as: the object
-- named last, or the one the event befell where that is the source. "Any target"
-- need be no creature (CR 115.4).
that :: Grammar SlotName.SlotName
that =
  let calls s noun = Foldable.elem (Text.pack noun) (Scope.called s)
      creature = Text.pack "creature"
      last_ s = Foldable.find (/= Target.selfSlot) (Scope.antecedent s) >>= \slot -> Map.lookup slot (Scope.slots s)
      nouns s
        | Foldable.any (calls s) ["spell", "card", "object"] || fmap TargetSlot.pool (last_ s) == Just Pool.AnyTarget = Scope.called s
        -- "Target land deals 3 damage to that creature" is not to the land.
        | calls s "permanent" = Scope.called s <> (Monad.guard (Foldable.length (Scope.called s) == 1) *> [creature])
        | otherwise = creature : Scope.called s
      -- "Whenever a creature you control enters, attach target Equipment you
      -- control to that creature": the Equipment is none.
      -- "Choose target attacking creature. Reveal the top card of your library. ~
      -- deals damage equal to that card's mana value to that creature": the
      -- card is none either, nor is a spell or ability that targets.
      unlike s = (Foldable.any (calls s) ["card", "object"] || not (Foldable.null (Scope.bearer s) || Foldable.elem (Filter.HasCardType CardType.Creature) (Scope.bearer s))) && not (Foldable.null (earlier s)) && Scope.antecedent s /= earlier s
      earlier s = case Scope.creature s of
        Just slot -> [slot]
        Nothing -> if calls s "card" then [] else Scope.befallen s
      event =
        let g = supposing (\s -> s {Scope.antecedent = earlier s, Scope.plural = False}) (pronoun "that creature")
            again_ s after = after {Scope.antecedent = Scope.antecedent s, Scope.plural = Scope.plural s}
         in Grammar.MkGrammar
              { Grammar.opens = Grammar.opens g,
                Grammar.parse = \s t -> Monad.guard (unlike s) *> fmap (\(slot, after, rest) -> (slot, again_ s after, rest)) (Grammar.parse g s t),
                Grammar.render = \s slot -> Monad.guard (unlike s) *> fmap (fmap (again_ s)) (Grammar.render g s slot)
              }
   in Grammar.choice [thatCalled nouns, event, asWorded]

-- | "The creature you control", of two targets chosen together, or whatever else
-- goes by words of its own.
asWorded :: Grammar SlotName.SlotName
asWorded =
  let named s = Grammar.choice (Foldable.concatMap (\(ws, slot) -> fmap (\w -> Grammar.exactly (Text.unpack w) slot) ws) (Scope.worded s))
      -- What "it" or "that creature" already is goes by no longer words but where
      -- a text wants them.
      unsaid s slot = Maybe.isJust (Scope.wanted s) || Foldable.null (Scope.antecedent s) || not (Scope.antecedent s == [slot] || Scope.creature s == Just slot)
      -- "That spell or ability's controller gains control of that creature".
      kindOf slot s = if slot == Trigger.targetingObject then [Text.pack "object"] else Scope.called s
      -- "Tap target creature. If that land is an Island, that creature doesn't
      -- untap": the land is no creature, so the target is still the one.
      chosen_ slot s
        -- "That Archer deals that much damage to that creature's controller": the
        -- creature is still the one dealt damage.
        | slot == Trigger.combatDamager = reading slot s
        | slot == Target.becameSlot, Just target <- Scope.creature s, Foldable.elem target (Scope.antecedent s) = reading slot s
        | otherwise = s {Scope.antecedent = [slot], Scope.called = kindOf slot s, Scope.plural = False, Scope.unread = Set.delete slot (Scope.unread s)}
   in noting chosen_ Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the ", "that ", "its"], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Monad.guard (unsaid s slot) *> Grammar.render (named s) s slot}

-- | "That creature or planeswalker", or "that permanent", as the target was
-- described.
thatTitled :: Grammar SlotName.SlotName
thatTitled = thatCalled (\s -> foldMap (\slot -> foldMap (\title -> [title, Text.pack "permanent"]) (Map.lookup slot (Scope.titles s))) (Scope.antecedent s))

-- | The words a target of either of two card types is called by.
titled :: TargetSlot.TargetSlot -> Maybe Text.Text
titled slot = do
  Filter.Or fs <- Foldable.find (\f -> case f of Filter.Or _ -> True; _ -> False) (foldMap Noun.conjuncts (TargetSlot.filter slot))
  types <- traverse (\f -> case f of Filter.HasCardType t -> Just (Oracle.Filter.cardType Oracle.Filter.Singular t); _ -> Nothing) fs
  Monad.guard (Foldable.length types == 2)
  Just (Text.intercalate (Text.pack " or ") types)

-- | "The creature an opponent controls", "the permanent you don't control", of a
-- target described by its controller.
heldBy :: TargetSlot.TargetSlot -> [Text.Text]
heldBy slot =
  let noun = if TargetSlot.pool slot == Pool.Creatures then "the creature " else "the permanent "
      controlled = Filter.HeldBy Holder.Controller . ControllerRelation.Related
      whose f
        | f == controlled PlayerRelation.You = [Text.pack (noun <> "you control")]
        | f == controlled PlayerRelation.Opponent = [Text.pack (noun <> "an opponent controls")]
        | f == Filter.Not (controlled PlayerRelation.You) = [Text.pack (noun <> "you don't control")]
        | otherwise = []
   in Monad.guard (Foldable.elem (TargetSlot.pool slot) [Pool.Creatures, Pool.Permanents]) *> foldMap whose (foldMap Noun.conjuncts (TargetSlot.filter slot))

-- | "The targeted creature", the last one targeted.
theTargeted :: Grammar SlotName.SlotName
theTargeted =
  let named s = Grammar.choice (foldMap (\slot -> [Grammar.exactly "the targeted creature" slot]) (Scope.creature s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the targeted creature"], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}

-- | "That spell".
thatSpell :: Grammar SlotName.SlotName
thatSpell =
  let g = thatCalled (const [Text.pack "spell"])
      -- A card named since is none, so that it is the spell named before.
      carded s = Foldable.elem (Text.pack "card") (Scope.called s) && Foldable.notElem (Text.pack "spell") (Scope.called s) && Foldable.any (cast s) (Scope.befallen s)
      cast s slot = slot == Trigger.castSpell || Foldable.elem slot (Scope.spells s)
      within s = if carded s then s {Scope.antecedent = filter (cast s) (Scope.befallen s), Scope.plural = False} else s
      left s after = if carded s then after {Scope.antecedent = Scope.antecedent s, Scope.plural = Scope.plural s} else after
   in g
        { Grammar.parse = \s t -> fmap (\(slot, after, rest) -> (slot, left s after, rest)) (Grammar.parse g (within s) t),
          Grammar.render = \s slot -> fmap (fmap (left s)) (Grammar.render g (within s) slot)
        }

thatCalled :: (Scope.Scope -> [Text.Text]) -> Grammar SlotName.SlotName
thatCalled nouns =
  let -- The scope in which the object is the one named last.
      turned s = case filter (/= Target.selfSlot) (Scope.antecedent s) of
        [] -> s {Scope.antecedent = Scope.befallen s, Scope.plural = False}
        slots -> s {Scope.antecedent = slots}
      -- Where nothing was "it", what the event befell is by now.
      kept s after = if Foldable.null (Scope.antecedent s) then after else after {Scope.antecedent = Scope.antecedent s, Scope.plural = Scope.plural s}
      -- "The token" is one named already.
      named s = Foldable.concatMap (\noun -> fmap (\article -> pronoun (article <> Text.unpack noun)) ("that " : (Monad.guard (Foldable.elem noun [Text.pack "token", Text.pack "duplicate"]) *> ["the "]))) (ListUtils.nubOrd (nouns s))
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["that ", "the "],
          Grammar.parse = \s t -> foldMap (\g -> fmap (\(slot, after, rest) -> (slot, kept s after, rest)) (Grammar.parse g (turned s) t)) (named s),
          Grammar.render = \s slot -> Foldable.concatMap (\g -> fmap (fmap (kept s)) (Grammar.render g (turned s) slot)) (named s)
        }

-- | "Them", or another word for the objects named last.
pronouns :: String -> Grammar SlotName.SlotName
pronouns = anaphor Oracle.Filter.Plural

anaphor :: Oracle.Filter.Number -> String -> Grammar SlotName.SlotName
anaphor number literal =
  let -- Said of a card, though it is a permanent by now.
      carded = Foldable.elem literal ["its", "that card", "those cards"]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting [literal],
          Grammar.parse = \s t -> do
            Monad.guard (Scope.plural s == (number == Oracle.Filter.Plural) && (number == Oracle.Filter.Singular || Maybe.isNothing (Scope.gathered s)))
            -- The object it became, before the one it was.
            slot <- Attempt.each (if Scope.lax s then Scope.antecedent s else take 1 (Scope.antecedent s))
            -- What is counted of a card put onto the battlefield is of the card it was,
            -- by Sister Hospitaller's ruling.
            Monad.guard (literal /= "its" || Scope.arrived s /= Just slot)
            Monad.guard (carded || Scope.risen s /= Just slot)
            ((), after, rest) <- Grammar.parse (Grammar.word literal) s t
            pure (slot, reading slot after, rest),
          Grammar.render = \s slot -> Monad.guard (Foldable.elem slot (Scope.antecedent s) && (literal /= "its" || Scope.arrived s /= Just slot) && (carded || Scope.risen s /= Just slot) && Scope.plural s == (number == Oracle.Filter.Plural) && (number == Oracle.Filter.Singular || Maybe.isNothing (Scope.gathered s))) *> [(Text.pack literal, reading slot s)]
        }

-- | A slot's object has been spoken of.
reading :: SlotName.SlotName -> Scope.Scope -> Scope.Scope
reading slot s = s {Scope.unread = Set.delete slot (Scope.unread s)}

-- | "Each of those Vampires", several objects by what they were described as.
eachOfThose :: Grammar SlotName.SlotName
eachOfThose =
  let named s = Grammar.choice (fmap (\w -> pronouns ("each of those " <> Text.unpack w <> "s")) (filter (/= Text.pack "creature") (Scope.called s)))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["each of those "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}

-- | "Those tokens", where tokens were named last.
thoseTokens :: Grammar SlotName.SlotName
thoseTokens = Grammar.admitting (\s _ -> Foldable.elem (Text.pack "token") (Scope.called s)) (Grammar.choice [pronouns "those tokens", pronouns "the tokens"])

-- | A card's name after "named", the source's own among them.
cardName :: Grammar CardName.CardName
cardName =
  let own =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting [self],
            Grammar.parse = \s t -> fmap (\((), after, rest) -> (CardName.MkCardName (Scope.title s), after, rest)) (Grammar.parse (Grammar.word self) s t),
            Grammar.render = \s n -> Monad.guard (CardName.unwrap n == Scope.title s) *> [(Text.pack self, s)]
          }
   in Grammar.choice [own, Noun.title]

-- | Words announcing a target slot (CR 601.2c). Each slot is announced once, and
-- takes the next name the scope supplies.
announced :: Grammar TargetSlot.TargetSlot -> Grammar SlotName.SlotName
announced g =
  let -- "That player" after "target creature an opponent controls".
      opponents = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      held name slot = (\s -> s {Scope.creature = if TargetSlot.pool slot == Pool.Creatures then Just name else Scope.creature s, Scope.spells = (Monad.guard (TargetSlot.pool slot == Pool.Spells) *> [name]) <> Scope.spells s, Scope.titles = maybe (Scope.titles s) (\t -> Map.insert name t (Scope.titles s)) (titled slot), Scope.worded = foldMap (\w -> [([w], name)]) (heldBy slot) <> Scope.worded s}) . bearing ((Monad.guard (TargetSlot.pool slot == Pool.Creatures) *> [Filter.HasCardType CardType.Creature]) <> foldMap Noun.conjuncts (TargetSlot.filter slot))
      struck name slot s = if TargetSlot.pool slot == Pool.PlayersAndPlaneswalkers || TargetSlot.filter slot == Just opponentOrPlaneswalker then Just name else Scope.struck s
      holding name slot = Monad.guard (Foldable.elem opponents (foldMap Noun.conjuncts (TargetSlot.filter slot))) *> Just (PlayerRef.HolderOfBound Holder.Controller Hop.Itself name)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            let number = Maybe.fromMaybe (Quantity.InSlot Target.xSlot) (Monad.mplus (Scope.defined s) (Scope.variable s))
            (described, inner, rest) <- Grammar.parse g s {Scope.limit = Just (Just number)} t
            let after = inner {Scope.limit = Scope.limit s}
                slot = (if limited described then described {TargetSlot.amount = Monad.join (Scope.limit inner)} else described) {TargetSlot.perPlayer = Scope.apiece s}
            -- Targets "of the color of your choice" are chosen before anything
            -- resolves (CR 601.2c).
            Monad.guard (Scope.demanded after == Scope.demanded s)
            (name, names) <- foldMap pure (List.uncons (Scope.supply after))
            pure (name, held name slot after {Scope.slots = Map.insert name slot (Scope.slots after), Scope.supply = names, Scope.targeted = Scope.targeted after <> [name], Scope.whom = holding name slot, Scope.struck = struck name slot after}, rest),
          Grammar.render = \s name -> do
            slot <- foldMap pure (Map.lookup name (Scope.slots s))
            Monad.guard (TargetSlot.perPlayer slot == Scope.apiece s)
            let described = (if limited slot then slot {TargetSlot.amount = Nothing} else slot) {TargetSlot.perPlayer = Nothing}
            fmap (fmap (\after -> held name slot after {Scope.limit = Scope.limit s, Scope.targeted = Scope.targeted after <> [name], Scope.whom = holding name slot, Scope.struck = struck name slot after})) (Grammar.render g s {Scope.slots = Map.delete name (Scope.slots s), Scope.limit = Just (TargetSlot.amount slot)} described)
        }

-- | "Two target permanents that share a card type": a target each, neither of
-- them chosen before the other (CR 601.2c).
kindredPair :: Grammar (SlotName.SlotName, SlotName.SlotName)
kindredPair = kindredOf [pooled Pool.Creatures [Filter.HasCardType CardType.Creature], pooled Pool.Permanents []] (Noun.phrase Noun.Permanent Oracle.Filter.Plural) ""

-- | "Two target creature cards that share a creature type from your graveyard".
kindredCards :: Grammar ObjectRef.ObjectRef
kindredCards =
  Grammar.embed
    (\(a, b) -> ObjectRef.AllOf (ObjectRef.InSlot a :| [ObjectRef.InSlot b]))
    (\r -> case r of ObjectRef.AllOf (ObjectRef.InSlot a :| [ObjectRef.InSlot b]) -> Just (a, b); _ -> Nothing)
    (kindredOf [pooled (Pool.CardsInGraveyard (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You))) []] (Noun.phrase Noun.Card Oracle.Filter.Plural) " from your graveyard")

-- | "Two other target creatures controlled by different players", each in a slot
-- of its own, whose controller is not the other's (CR 601.2c).
strangers :: Grammar (SlotName.SlotName, SlotName.SlotName)
strangers =
  let phrase = Noun.phrase Noun.Permanent Oracle.Filter.Plural
      place = " controlled by different players"
      unlike = Filter.ControllerRelatesToBound PlayerRelation.AnotherPlayer Hop.Itself
      told b fs = Monad.guard (Foldable.elem (unlike b) fs) *> Just ((), List.delete (unlike b) fs)
      described = Grammar.partial (\fs -> Just (fs, ())) (Just . fst) (Grammar.closed (Grammar.choice [Grammar.before "two target " phrase, Grammar.before "two other target " (other phrase)]) place)
   in pairOf [pooled Pool.Creatures [Filter.HasCardType CardType.Creature], pooled Pool.Permanents []] described (\() a b -> ([unlike b], [unlike a])) told

-- | "Two target creatures controlled by the same player", or "opponent", the
-- second held to the first's controller (CR 601.2c).
compatriots :: Grammar (SlotName.SlotName, SlotName.SlotName)
compatriots =
  let phrase = Noun.phrase Noun.Permanent Oracle.Filter.Plural
      opposed = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      alike a = [Filter.Not (Filter.IsBound a), Filter.ControllerRelatesToBound PlayerRelation.You Hop.Itself a]
      described =
        Grammar.partial
          (\(fs, more) -> Just (fs <> more, ()))
          (\(fs, ()) -> Just (filter (/= opposed) fs, filter (== opposed) fs))
          (Grammar.both (Grammar.before "two target " phrase) (Grammar.before " controlled by the same " (Grammar.spelled [(Text.pack "player", []), (Text.pack "opponent", [opposed])])))
   in noting (\pair s -> s {Scope.fellows = Just pair}) (pairOf [pooled Pool.Creatures [Filter.HasCardType CardType.Creature]] described (\() a _ -> ([], alike a)) (\_ fs -> Just ((), fs)))

-- | Such targets, given what pools they may be of, what they are and the words
-- saying where.
kindredOf :: [Pooling] -> Grammar [Noun.Conjunct] -> String -> Grammar (SlotName.SlotName, SlotName.SlotName)
kindredOf poolings phrase place =
  let described = Grammar.after (Grammar.both (Grammar.before "two target " phrase) (Grammar.before " that share " (Grammar.spelled (fmap (Bifunctor.first Text.pack) Noun.traits)))) place
      bound = Anchor.Bound Nothing
      told b fs = do
        trait <- Maybe.listToMaybe (Maybe.mapMaybe (\f -> case f of Filter.Shares trait anchor | anchor == bound b -> Just trait; _ -> Nothing) fs)
        Just (trait, List.delete (Filter.Shares trait (bound b)) fs)
   in pairOf poolings described (\trait a b -> ([Filter.Shares trait (bound b)], [Filter.Shares trait (bound a), Filter.Not (Filter.IsBound a)])) told

-- | Two targets, each in a slot of its own, given what pools they may be of, the
-- words for them and for what is between them, what that asks of each, and how it
-- is told from what the first asks of the second.
pairOf :: [Pooling] -> Grammar ([Noun.Conjunct], t) -> (t -> SlotName.SlotName -> SlotName.SlotName -> ([Noun.Conjunct], [Noun.Conjunct])) -> (SlotName.SlotName -> [Noun.Conjunct] -> Maybe (t, [Noun.Conjunct])) -> Grammar (SlotName.SlotName, SlotName.SlotName)
pairOf poolings described asked tell =
  let slotted (fs, t) (a, b) = do
        (make, _) <- poolings
        (pool, one) <- foldMap pure (make fs)
        let slot more = TargetSlot.required pool (fmap (Noun.conjunction . NonEmpty.toList) (NonEmpty.nonEmpty (foldMap Noun.conjuncts one <> more)))
        [Bifunctor.bimap slot slot (asked t a b)]
      told slot b = do
        (t, fs) <- tell b (foldMap Noun.conjuncts (TargetSlot.filter slot))
        spelt <- Maybe.listToMaybe (Maybe.mapMaybe (\(_, match) -> match (TargetSlot.pool slot, if Foldable.null fs then Nothing else Just (Noun.conjunction fs))) poolings)
        Just (spelt, t)
      heard (a, b) s = s {Scope.targeted = Scope.targeted s <> [a, b], Scope.antecedent = [], Scope.called = [], Scope.gathered = Nothing}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["two "],
          Grammar.parse = \s t -> do
            (words_, after, rest) <- Grammar.parse described s t
            (a, b, names) <- case Scope.supply after of
              a : b : names -> pure (a, b, names)
              _ -> Attempt.each []
            (one, two) <- Attempt.each (take 1 (slotted words_ (a, b)))
            pure ((a, b), heard (a, b) after {Scope.slots = Map.insert b two (Map.insert a one (Scope.slots after)), Scope.supply = names}, rest),
          Grammar.render = \s (a, b) -> do
            one <- foldMap pure (Map.lookup a (Scope.slots s))
            two <- foldMap pure (Map.lookup b (Scope.slots s))
            words_ <- foldMap pure (told one b)
            Monad.guard (Foldable.elem (one, two) (slotted words_ (a, b)))
            fmap (fmap (heard (a, b))) (Grammar.render described s {Scope.slots = Map.withoutKeys (Scope.slots s) (Set.fromList [a, b])} words_)
        }

-- | Whether a slot's description compares something with the number it holds.
limited :: TargetSlot.TargetSlot -> Bool
limited slot =
  let asks f = case f of
        Filter.Measures m -> Measures.operand m == Operand.EnclosingAmount
        _ -> False
   in Foldable.any (Foldable.any asks . Noun.conjuncts) (TargetSlot.filter slot)

-- | A target slot of the pool and filter given, with how many it takes before the
-- word "target": "target", "up to two target".
counted :: Oracle.Filter.Number -> Grammar (Pool.Pool, Maybe Noun.Conjunct) -> Grammar (Pool.Pool, Maybe Noun.Conjunct) -> Grammar TargetSlot.TargetSlot
counted number plain others = countedSlot number (single plain) (single others)

-- | A target slot of a pool and filter, taking one.
single :: Grammar (Pool.Pool, Maybe Noun.Conjunct) -> Grammar TargetSlot.TargetSlot
single = Grammar.embed (uncurry TargetSlot.required) (\t -> Just (TargetSlot.pool t, TargetSlot.filter t))

-- | 'counted', for slots saying more than a pool and filter.
countedSlot :: Oracle.Filter.Number -> Grammar TargetSlot.TargetSlot -> Grammar TargetSlot.TargetSlot -> Grammar TargetSlot.TargetSlot
countedSlot number plain others =
  let slot (count, t) = t {TargetSlot.count = count}
      match t = Just (TargetSlot.count t, t {TargetSlot.count = SlotCount.Printed TargetCount.one})
      printed = Grammar.embed SlotCount.Printed (\c -> case c of SlotCount.Printed count -> Just count; _ -> Nothing)
      -- The X announced, or a number worked out as the targets are chosen (CR
      -- 601.2c).
      announcedX = Quantity.InSlot Target.xSlot
      worked = Grammar.choice [Number.thatMuch "that many", Grammar.admitting (\s q -> Scope.known s == Scope.Announced || q /= announcedX) Number.x]
      variable =
        Grammar.embed
          (\q -> if q == announcedX then SlotCount.AnnouncedX else SlotCount.Computed (HowMany.Exactly q))
          (\c -> case c of SlotCount.AnnouncedX -> Just announcedX; SlotCount.Computed (HowMany.Exactly q) -> Just q; _ -> Nothing)
          worked
      upToVariable =
        Grammar.embed
          (\q -> if q == announcedX then SlotCount.UpToAnnouncedX else SlotCount.Computed (HowMany.UpTo (Just q)))
          (\c -> case c of SlotCount.UpToAnnouncedX -> Just announcedX; SlotCount.Computed (HowMany.UpTo q) -> q; _ -> Nothing)
          (Grammar.before "up to " worked)
      several =
        Grammar.embed
          (\n -> TargetCount.MkTargetCount {TargetCount.least = Integer.toNaturalSaturating n, TargetCount.most = Just (Integer.toNaturalSaturating n)})
          (fmap toInteger . TargetCount.most)
          Number.several
      -- "One or two", "one, two, or three".
      ranging = Grammar.spelled (fmap (\n -> (Prose.listing "or" (fmap Prose.cardinal [1 .. n]), TargetCount.MkTargetCount {TargetCount.least = 1, TargetCount.most = Just (Integer.toNaturalSaturating n)})) [2 .. 5])
      upTo = Grammar.before "up to " (Grammar.embed (TargetCount.upTo . Integer.toNaturalSaturating) (fmap toInteger . TargetCount.most) Number.several)
      described counts = Grammar.choice [Grammar.both (Grammar.after counts " target ") plain, Grammar.both (Grammar.after counts " other target ") others]
   in Grammar.embed slot match $ case number of
        Oracle.Filter.Singular ->
          Grammar.choice
            [ Grammar.both (printed (Grammar.exactly "another target " TargetCount.one)) others,
              Grammar.both (printed (Grammar.exactly "target " TargetCount.one)) plain,
              described (printed (Grammar.exactly "up to one" (TargetCount.upTo 1)))
            ]
        Oracle.Filter.Plural ->
          Grammar.choice
            [ described (printed several),
              described (printed upTo),
              described (printed ranging),
              described (printed (Grammar.exactly "any number of" TargetCount.anyNumber)),
              described (printed (Grammar.exactly "one or more" TargetCount.MkTargetCount {TargetCount.least = 1, TargetCount.most = Nothing})),
              described variable,
              described upToVariable
            ]

-- | A way to say a pool and filter in a description's conjuncts, both ways.
type Pooling = ([Noun.Conjunct] -> Maybe (Pool.Pool, Maybe Noun.Conjunct), (Pool.Pool, Maybe Noun.Conjunct) -> Maybe [Noun.Conjunct])

-- | A pool and filter from a description's conjuncts, and back: a creature's own
-- noun picks the pool, whose filter leaves it out. The pool's cards write either
-- a creature or a permanent that is one, and both read the same.
pooled :: Pool.Pool -> [Noun.Conjunct] -> Pooling
pooled pool implied =
  let make fs = do
        Monad.guard (Foldable.all (\f -> Foldable.elem f fs) implied)
        let rest = Foldable.foldl' (flip List.delete) fs implied
        -- A permanent that is a creature is a creature.
        Monad.guard (pool /= Pool.Permanents || Foldable.notElem (Filter.HasCardType CardType.Creature) rest)
        Just (pool, if Foldable.null rest then Nothing else Just (Noun.conjunction rest))
      match (p, f) = Monad.guard (p == pool) *> Just (implied <> foldMap Noun.conjuncts f)
   in (make, match)

-- | The slot card data has the source's host deal damage as.
hostDealer :: SlotName.SlotName
hostDealer = SlotName.MkSlotName (Text.pack "enchanted")

-- | The conjuncts with "other" among them, whose word a determiner says: other
-- than the target named last, or than the source or what became of it.
other :: Grammar [Noun.Conjunct] -> Grammar [Noun.Conjunct]
other = otherwise_ False

-- | 'other', of a card in a graveyard or not: a permanent is none of those, but
-- the card one became as it died is.
otherwise_ :: Bool -> Grammar [Noun.Conjunct] -> Grammar [Noun.Conjunct]
otherwise_ buried g =
  let others s =
        let -- No permanent is one of a library's cards.
            bound = filter (\slot -> Foldable.notElem slot [Target.selfSlot, Trigger.castSpell] && Just slot /= fmap Scope.cards (Scope.pile s)) (Scope.antecedent s)
            -- What the source has become is another object (CR 400.7).
            unmoved = Foldable.notElem Target.selfSlot (Scope.antecedent s) || Foldable.null bound
            -- An Aura's "other creatures" are other than the one it enchants.
            itself = Monad.guard (Scope.permanent s && Set.notMember (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)) (Scope.kinds s) && unmoved && Foldable.all (\slot -> Foldable.elem slot [Target.becameSlot, Trigger.attackingCreature]) bound) *> [Filter.IsSource]
         in (fmap (Filter.Not . unlike) bound, fmap Filter.Not itself)
      -- That slot is filled only as the damage is dealt, after targets are chosen.
      unlike slot = if slot == hostDealer then Filter.HasAttached Filter.IsSource else Filter.IsBound slot
      -- Where the event's object and the source are both to be told from, the
      -- word is of the one the description could be of: "whenever a Mountain
      -- enters, if you control five other Mountains".
      chosen s fs = case others s of
        -- "Destroy target artifact. Up to one other target creature ...": card
        -- data may tell the creature from the source all the same.
        (bound@(_ : _), []) | Scope.lax s && Scope.permanent s -> bound <> [Filter.Not Filter.IsSource]
        (bound@(_ : _), _ : _) | buried && not (Scope.lax s) -> bound
        (bound@(_ : _), itself@(_ : _))
          | not (Scope.lax s) -> if Foldable.any (\f -> Foldable.elem f (Scope.kindred s)) fs then bound else itself
        (bound, itself) -> bound <> itself
      -- "Then exile all other Nightmare tokens you control".
      sound s fs f = f /= Filter.Not Filter.IsSource || not (Scope.minted s && Foldable.elem Filter.IsToken fs)
      heard f s = case f of
        Filter.Not (Filter.IsBound slot) | Foldable.elem (Text.pack "token") (Scope.called s) -> reading slot s
        _ -> s
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (fs, after, rest) <- Grammar.parse g s t
            isOther <- Attempt.each (filter (sound s fs) (chosen s fs))
            pure (isOther : fs, heard isOther after, rest),
          Grammar.render = \s fs -> do
            isOther <- filter (\f -> Foldable.elem f fs && sound s fs f) (uncurry (<>) (others s))
            fmap (fmap (heard isOther)) (Grammar.render g s (List.delete isOther fs))
        }

-- | The conjuncts with "third" among them: other than both targets before.
third :: Grammar [Noun.Conjunct] -> Grammar [Noun.Conjunct]
third = besidesTargets 2

-- | 'third' and its like, given how many targets were announced before.
besidesTargets :: Int -> Grammar [Noun.Conjunct] -> Grammar [Noun.Conjunct]
besidesTargets n g =
  let both s = Monad.guard (Foldable.length (Scope.targeted s) == n) *> [fmap (Filter.Not . Filter.IsBound) (Scope.targeted s)]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            two <- Attempt.each (both s)
            (fs, after, rest) <- Grammar.parse g s t
            pure (two <> fs, after, rest),
          Grammar.render = \s fs -> do
            two <- both s
            Monad.guard (Foldable.all (\f -> Foldable.elem f fs) two)
            Grammar.render g s (filter (\f -> Foldable.notElem f two) fs)
        }

-- | A target permanent.
targetPermanent :: Oracle.Filter.Number -> Grammar SlotName.SlotName
targetPermanent number =
  let creature = [Filter.HasCardType CardType.Creature]
      described = targeting creature
      phrase = Noun.phrase Noun.Permanent number
      whole = counted number (described phrase) (described (other phrase))
      ordinal literal rest = Grammar.embed (uncurry TargetSlot.required) (\t -> Just (TargetSlot.pool t, TargetSlot.filter t)) (Grammar.before literal (described rest))
      final = Grammar.choice [ordinal "a third target " (third phrase), Scope.rarely (ordinal "a second target " (besidesTargets 1 phrase))]
      -- "That land" or "that permanent", after "target land".
      typed f = case f of
        Filter.HasCardType t -> Just t
        _ -> Nothing
      nouns s = case Maybe.mapMaybe typed (Set.toList (Scope.bearer s)) of
        ts | Foldable.elem CardType.Creature ts -> []
        ts -> fmap (Oracle.Filter.cardType Oracle.Filter.Singular) ts <> [Text.pack "permanent"]
      -- "Any number of target creatures controlled by different players" (CR
      -- 601.2c). Two and no fewer are 'strangers'.
      differing = Just (Together.Differing DifferentIn.Controllers)
      pair t = case TargetSlot.count t of
        SlotCount.Printed count -> TargetCount.least count == 2 && TargetCount.most count == Just 2
        _ -> False
      parted = partedIn differing (not . pair)
      -- "Two target creatures that share no creature types" (CR 205.3m).
      unlike = partedIn (Just (Together.Differing DifferentIn.CreatureTypes)) pair " that share no creature types"
      partedIn how suits words_ =
        Grammar.partial
          (\t -> Monad.guard (suits t) *> Just t {TargetSlot.together = how})
          (\t -> Monad.guard (TargetSlot.together t == how && suits t) *> Just t {TargetSlot.together = Nothing})
          (Grammar.closed whole words_)
   in noting (\_ s -> if number == Oracle.Filter.Singular then s {Scope.called = nouns s} else s) $
        naming number (announced (if number == Oracle.Filter.Singular then Grammar.choice [whole, final] else Grammar.choice [parted " controlled by different players", Scope.rarely (parted " with different controllers"), unlike, whole]))

-- | The land "earthbend N" targets (CR 701.66a), which no words name for "that
-- creature" to mean.
earthbent :: Grammar SlotName.SlotName
earthbent =
  let land = Filter.And [Filter.HasCardType CardType.Land, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]
   in announced $ Grammar.exactly "" (TargetSlot.required Pool.Permanents (Just land))

-- | How many creatures "support N" targets, other ones where a permanent says it
-- (CR 701.41a).
supported :: Grammar SlotName.SlotName
supported =
  let slot isOther n = (TargetSlot.required Pool.Creatures (Monad.guard isOther *> Just (Filter.Not Filter.IsSource))) {TargetSlot.count = SlotCount.Printed (TargetCount.upTo (Integer.toNaturalSaturating n))}
      match t = case TargetSlot.count t of
        SlotCount.Printed count -> fmap toInteger (TargetCount.most count)
        _ -> Nothing
      said isOther = Grammar.admitting (\s _ -> Scope.permanent s == isOther) (Grammar.embed (slot isOther) match Grammar.digits)
   in naming Oracle.Filter.Plural (announced (Grammar.choice (fmap said [True, False])))

-- | The pool and filter of a description of permanents. A creature type alone,
-- "target Goblin", names permanents (CR 109.2), a noncreature kindred among them.
targeting :: [Noun.Conjunct] -> Grammar [Noun.Conjunct] -> Grammar (Pool.Pool, Maybe Noun.Conjunct)
targeting creature = Grammar.partials [pooled Pool.Creatures creature, pooled Pool.Permanents []]

-- | What an Aura enchants (CR 702.5a), a target slot without "target".
enchantable :: Grammar TargetSlot.TargetSlot
enchantable =
  let creature = [Filter.HasCardType CardType.Creature]
      g = Noun.phrase Noun.Permanent Oracle.Filter.Singular
   in Grammar.embed
        (uncurry TargetSlot.required)
        (\t -> Just (TargetSlot.pool t, TargetSlot.filter t))
        ( Grammar.choice
            [ targeting creature g,
              Grammar.exactly "player" (Pool.Players, Nothing),
              Grammar.exactly "opponent" (Pool.Players, Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent)))
            ]
        )

-- | It has one target.
singly :: Noun.Conjunct
singly = Filter.Measures (Measures.MkMeasures Measure.TargetCount Comparison.Exactly (Operand.Literal 1))

-- | Whether it says what a spell or ability targets.
isAim :: Noun.Conjunct -> Bool
isAim f = case f of
  Filter.TargetsPlayer _ -> True
  Filter.TargetsSource -> True
  Filter.TargetsMatching _ -> True
  Filter.TargetsOnlyOne _ -> True
  Filter.Or fs -> Foldable.any isAim fs
  _ -> f == singly

-- | A target spell (CR 115.1a).
targetSpell :: Grammar SlotName.SlotName
targetSpell = targetSpellThat (Grammar.exactly " that targets you" (Filter.TargetsPlayer PlayerRelation.You))

-- | A target spell, said to target such things.
targetSpellThat :: Grammar Noun.Conjunct -> Grammar SlotName.SlotName
targetSpellThat aims =
  let -- A spell is controlled in these words where it is a target (CR 109.4).
      phrase = Grammar.choice [spellHeld, aimed]
      aimed = Grammar.partial (\(fs, f) -> Just (fs <> [f])) (\fs -> case List.partition isAim fs of ([f], rest) -> Just (rest, f); _ -> Nothing) (Grammar.both plain aims)
      plain = Noun.phrase Noun.Spell Oracle.Filter.Singular
      described = Grammar.partials [pooled Pool.Spells []]
   in noting (\_ s -> s {Scope.called = [Text.pack "spell"]}) . naming Oracle.Filter.Singular . announced $ counted Oracle.Filter.Singular (described phrase) (described (other phrase))

-- | "Creature spell", "spell you don't control" (CR 109.4).
spellHeld :: Grammar [Noun.Conjunct]
spellHeld =
  let plain = Noun.phrase Noun.Spell Oracle.Filter.Singular
      yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      held (words_, f) = Grammar.partial (Just . (<> [f])) (\fs -> Monad.guard (Foldable.elem f fs) *> Just (List.delete f fs)) (Grammar.after plain words_)
      holders = [(" you control", yours), (" you don't control", Filter.Not yours), (" an opponent controls", Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent))]
      -- "Target instant spell you control with mana value 2 or less".
      qualified (words_, f) =
        Grammar.partial
          (\(fs, qs) -> Monad.guard (not (Foldable.null qs)) *> Just (fs <> [f] <> qs))
          (\fs -> Monad.guard (Foldable.elem f fs) *> (let (qs, ns) = List.partition Noun.isQualifier (List.delete f fs) in Monad.guard (not (Foldable.null qs)) *> Just (ns, qs)))
          (Grammar.both (Grammar.after plain words_) (Noun.qualifiers Noun.Spell Oracle.Filter.Singular))
   in Grammar.choice (plain : fmap held holders <> fmap qualified holders)

-- | "Target spell or permanent", "target spell or permanent with mana value 1 or
-- greater".
targetSpellOrPermanent :: Grammar SlotName.SlotName
targetSpellOrPermanent =
  let described = Grammar.partial (\fs -> Just (Pool.SpellsAndPermanents, if Foldable.null fs then Nothing else Just (Noun.conjunction fs))) (\(pool, f) -> Monad.guard (pool == Pool.SpellsAndPermanents) *> Just (foldMap Noun.conjuncts f)) (Noun.qualifiers Noun.Spell Oracle.Filter.Singular)
      -- No spell is a land.
      nonland = TargetSlot.required Pool.SpellsAndPermanents (Just (Filter.Not (Filter.HasCardType CardType.Land)))
   in naming Oracle.Filter.Singular . announced $
        Grammar.choice
          [ Grammar.before "target spell or permanent" (single described),
            Grammar.exactly "target spell or nonland permanent" nonland,
            Grammar.exactly "up to one target spell or nonland permanent" nonland {TargetSlot.count = SlotCount.Printed (TargetCount.upTo 1)}
          ]

-- | "Up to one other target creature or spell".
targetCreatureOrSpell :: Grammar SlotName.SlotName
targetCreatureOrSpell =
  let either_ = Filter.Or [Filter.HasCardType CardType.Creature, Filter.IsInZone Zone.Stack]
      described :: Grammar Noun.Conjunct
      described = Grammar.choice [Grammar.exactly "target creature or spell" either_, Grammar.exactly "other target creature or spell" (Filter.And [Filter.Not Filter.IsSource, either_])]
      slot f = (TargetSlot.required Pool.SpellsAndPermanents (Just f)) {TargetSlot.count = SlotCount.Printed (TargetCount.upTo 1)}
   in naming Oracle.Filter.Singular (announced (Grammar.embed slot TargetSlot.filter (Grammar.before "up to one " described)))

-- | A target card in the graveyards of players so related to you.
targetCard :: PlayerRelation.PlayerRelation -> Oracle.Filter.Number -> Grammar SlotName.SlotName
targetCard relation number =
  let -- Several cards out of any one graveyard come from the same one.
      (together, place) = case (relation, number) of
        (PlayerRelation.You, _) -> (Nothing, " from your graveyard")
        (PlayerRelation.Opponent, Oracle.Filter.Singular) -> (Nothing, " from an opponent's graveyard")
        (PlayerRelation.Opponent, Oracle.Filter.Plural) -> (Just Together.InOneZone, " from an opponent's graveyard")
        (_, Oracle.Filter.Singular) -> (Nothing, " from a graveyard")
        (_, Oracle.Filter.Plural) -> (Just Together.InOneZone, " from a single graveyard")
      -- CR 201.2b.
      distinct = Monad.guard (relation == PlayerRelation.You && number == Oracle.Filter.Plural) *> [targetCardFrom relation (Just (Together.Differing DifferentIn.Names)) (" with different names" <> place) number]
      -- Of a type the caster chooses with the targets (CR 601.2c).
      akin = Monad.guard (relation == PlayerRelation.You && number == Oracle.Filter.Plural) *> [targetCardFrom relation (Just ofChosenType) (typeOfChoice <> place) number]
   in Grammar.choice (targetCardFrom relation together place number : distinct <> akin)

-- | Targets all of one creature type, and the words for it.
ofChosenType :: Together.Together
ofChosenType = Together.OfChosenSubtype SubtypeFamily.CreatureType

typeOfChoice :: String
typeOfChoice = " of the creature type of your choice"

-- | "X target creatures of the creature type of your choice" (CR 601.2c).
targetsAkin :: Grammar SlotName.SlotName
targetsAkin =
  let plain = targeting [Filter.HasCardType CardType.Creature] (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
   in naming Oracle.Filter.Plural . announced $
        Grammar.partial
          (\t -> Just t {TargetSlot.together = Just ofChosenType})
          (\t -> Monad.guard (TargetSlot.together t == Just ofChosenType) *> Just t {TargetSlot.together = Nothing})
          (Grammar.after (countedSlot Oracle.Filter.Plural (single plain) (Grammar.choice [])) typeOfChoice)

-- | "Up to three other target creatures from the battlefield and/or creature cards
-- from graveyards", one slot holding either (CR 115.2).
targetStrewn :: Oracle.Filter.Number -> Grammar SlotName.SlotName
targetStrewn number =
  let creatures = Filter.And [Filter.HasCardType CardType.Creature, Filter.Not Filter.IsSource]
      pool = Pool.CardsInGraveyardAnd GraveyardPartner.BattlefieldCreatures (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer))
      words_ = case number of
        Oracle.Filter.Singular -> "creature from the battlefield or creature card from a graveyard"
        Oracle.Filter.Plural -> "creatures from the battlefield and/or creature cards from graveyards"
   in Grammar.mentioning " from the battlefield " . Grammar.admitting (\s _ -> Scope.permanent s) . naming number . announced $
        countedSlot number (Grammar.choice []) (single (Grammar.exactly words_ (pool, Just creatures)))

-- | "Target creature you own", which goes to your hand.
owned :: Oracle.Filter.Number -> Grammar SlotName.SlotName
owned number =
  let g = targetPermanent number
      yours s slot = Foldable.any (Foldable.elem (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)) . foldMap Noun.conjuncts . TargetSlot.filter) (Map.lookup slot (Scope.slots s))
   in g
        { Grammar.parse = \s t -> Attempt.among (filter (\(slot, after, _) -> yours after slot)) (Grammar.parse g s t),
          Grammar.render = \s slot -> Monad.guard (yours s slot) *> Grammar.render g s slot
        }

-- | A target card in such graveyards, with the words saying where.
targetCardFrom :: PlayerRelation.PlayerRelation -> Maybe Together.Together -> String -> Oracle.Filter.Number -> Grammar SlotName.SlotName
targetCardFrom relation = targetCardIn (ZoneScope.Scoped (PlayerScope.Related relation))

-- | A target card in the graveyard of the player "that player" names.
targetCardOfTheirs :: Oracle.Filter.Number -> Grammar SlotName.SlotName
targetCardOfTheirs number =
  let named s = Grammar.choice (foldMap (\slot -> [targetCardIn (ZoneScope.InSlot slot) Nothing " from that player's graveyard" number]) (Scope.person s) <> foldMap (\slot -> [targetCardIn (ZoneScope.InSlot slot) Nothing " from defending player's graveyard" number]) (Scope.defending s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}

-- | A target card in the graveyards given, after which it is "that card".
targetCardIn :: ZoneScope.ZoneScope -> Maybe Together.Together -> String -> Oracle.Filter.Number -> Grammar SlotName.SlotName
targetCardIn graveyards together place number =
  let phrase = Noun.phrase Noun.Card number
      grouped t = if TargetSlot.together t == together then Just t {TargetSlot.together = Nothing} else Nothing
      capped g = Grammar.embed (\(t, cap) -> t {TargetSlot.total = cap}) (\t -> Just (t {TargetSlot.total = Nothing}, TargetSlot.total t)) (Grammar.both g (if number == Oracle.Filter.Plural then totalled else Grammar.exactly "" Nothing))
      arrived = Grammar.embed (\(t, f) -> t {TargetSlot.filter = fmap Noun.conjunction (Noun.arriving (foldMap Noun.conjuncts (TargetSlot.filter t)) f)}) (\t -> fmap (\(fs, f) -> (t {TargetSlot.filter = if Foldable.null fs then Nothing else Just (Noun.conjunction fs)}, f)) (Noun.arrived (foldMap Noun.conjuncts (TargetSlot.filter t))))
      pooling = single . Grammar.partials [pooled (Pool.CardsInGraveyard graveyards) []]
      -- "Target artifact card in your graveyard with lesser mana value".
      later is g = Grammar.partial (\(fs, qs) -> if Foldable.null qs then Nothing else Just (fs <> qs)) (Just . List.partition (not . is)) (Grammar.both (Grammar.after g place) (Noun.qualifiers Noun.Card number))
      described g = Grammar.choice [arrived (Grammar.both (Grammar.after (capped (pooling g)) place) (Noun.putThere number)), Grammar.admitting (const (const (place == " in your graveyard"))) (Scope.rarely (Grammar.choice [pooling (later Noun.isQualifier g), pooling (later (\f -> Noun.isQualifier f || Oracle.Filter.isDisjunction f) g) {Grammar.parse = \_ t -> Attempt.at t []}]))]
   in noting (\slot s -> s {Scope.called = [Text.pack "card"], Scope.interred = Just (slot, graveyards == ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You))}) . naming number . announced . Grammar.embed (\t -> t {TargetSlot.together = together}) grouped $ countedSlot number (described phrase) (described (otherwise_ True phrase))

-- | A target card exiled by another ability of the source, " exiled with ~"
-- (CR 607.2a).
targetCardExiled :: Oracle.Filter.Number -> Grammar SlotName.SlotName
targetCardExiled = targetCardAway [Filter.IsExiledWithSource ExiledPile.OwnAbilities] (" exiled with " <> self)

-- | "Target nonland card in exile that was put there from your graveyard this
-- turn" (CR 400.7).
targetCardUnearthed :: Grammar SlotName.SlotName
targetCardUnearthed =
  let thence = Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Exile, EnteredZone.from = Set.singleton Zone.Graveyard, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}
      -- A graveyard holds its owner's cards alone (CR 400.3).
      yours = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
   in Grammar.mentioning " card in exile that was put there " (targetCardAway [thence, yours] " in exile that was put there from your graveyard this turn" Oracle.Filter.Singular)

-- | A target card in exile, with what else is so of it and the words for that.
targetCardAway :: [Noun.Conjunct] -> String -> Oracle.Filter.Number -> Grammar SlotName.SlotName
targetCardAway linked place number =
  let phrase = Noun.phrase Noun.Card number
      with t = t {TargetSlot.filter = Just (Noun.conjunction (foldMap Noun.conjuncts (TargetSlot.filter t) <> linked))}
      without t = do
        fs <- fmap Noun.conjuncts (TargetSlot.filter t)
        Monad.guard (Foldable.all (\f -> Foldable.elem f fs) linked)
        let rest = fs List.\\ linked
        Just t {TargetSlot.filter = if Foldable.null rest then Nothing else Just (Noun.conjunction rest)}
      described g = Grammar.embed with without (Grammar.after (single (Grammar.partials [pooled Pool.CardsInExile []] g)) place)
   in noting (\_ s -> s {Scope.called = [Text.pack "card"]}) . naming number . announced $ countedSlot number (described phrase) (described (other phrase))

-- | The most several objects may come to together: "with total mana value 3 or
-- less" (CR 601.2c).
totalled :: Grammar (Maybe TotalCap.TotalCap)
totalled =
  let cap (m, n) = Just TotalCap.MkTotalCap {TotalCap.weight = Quantity.Measure m, TotalCap.most = n}
      match c = case c of
        Just t | Quantity.Measure m <- TotalCap.weight t -> Just (m, TotalCap.most t)
        _ -> Nothing
   in Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed cap match (Grammar.before " with total " (Grammar.after (Grammar.both (Grammar.after Noun.characteristic " ") Number.amount) " or less"))]

-- | A target player (CR 115.1).
targetPlayer :: Grammar SlotName.SlotName
targetPlayer =
  let opponent = Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent)
      -- "Another target player", than the one targeted last.
      besides =
        let named s = Grammar.choice (foldMap (\slot -> [Grammar.exactly "another target player" (TargetSlot.required Pool.Players (Just (Filter.Not (Filter.IsBound slot))))]) (Monad.mfilter (\slot -> Foldable.elem slot (Scope.targeted s)) (Scope.person s)))
         in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["another "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}
      upToOne f = (TargetSlot.required Pool.Players f) {TargetSlot.count = SlotCount.Printed (TargetCount.upTo 1)}
   in noting (\slot s -> s {Scope.person = Just slot}) $
        announced
          ( Grammar.choice
              [ Grammar.exactly "target player" (TargetSlot.required Pool.Players Nothing),
                Grammar.exactly "target opponent" (TargetSlot.required Pool.Players (Just opponent)),
                Grammar.exactly "target player who lost life this turn" (TargetSlot.required Pool.Players (Just Filter.LostLifeThisTurn)),
                Grammar.exactly "target player who attacked this turn" (TargetSlot.required Pool.Players (Just Past.attacked)),
                Grammar.exactly ("target player other than " <> self <> "'s owner") (TargetSlot.required Pool.Players (Just (Filter.Not (Filter.IsPlayer (ControllerRelation.NamedBySource SourcePlayer.Owner))))),
                besides,
                Grammar.exactly "up to one target player" (upToOne Nothing),
                Grammar.exactly "up to one target opponent" (upToOne (Just opponent))
              ]
          )

-- | "An opponent" or "target opponent", who chooses among cards.
anOpponent :: Grammar PlayerRef.PlayerRef
anOpponent =
  Grammar.choice
    [ Grammar.exactly "an opponent" (PlayerRef.Relative PlayerRelation.Opponent),
      Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing) targetPlayer
    ]

-- | Target players in number, each of whom an instruction is to: "any number of
-- target opponents".
targetPlayers :: Grammar SlotName.SlotName
targetPlayers =
  let opponent = Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent)
      nouns :: Grammar (Pool.Pool, Maybe Noun.Conjunct)
      nouns = Grammar.choice [Grammar.exactly "players" (Pool.Players, Nothing), Grammar.exactly "opponents" (Pool.Players, Just opponent)]
      among = announced . flip (countedSlot Oracle.Filter.Plural) (Grammar.choice []) . single
      -- "Any number of target players other than that player", who is still that
      -- player after it.
      besides =
        let named s = Grammar.choice (foldMap (\slot -> [among (Grammar.exactly "players other than that player" (Pool.Players, Just (Filter.Not (Filter.IsBound slot))))]) (Scope.person s))
         in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}
   in Grammar.choice [noting (\_ s -> s {Scope.person = Nothing, Scope.whom = Nothing}) (among nouns), Grammar.mentioning " other than that player" besides]

-- | What damage alone may target (CR 115.4).
targetDamaged :: Grammar SlotName.SlotName
targetDamaged =
  let opponent = Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent)
   in naming Oracle.Filter.Singular $
        announced
          ( Grammar.choice
              [ Grammar.exactly "target opponent or planeswalker" (TargetSlot.required Pool.AnyTarget (Just opponentOrPlaneswalker)),
                Grammar.exactly "target opponent, creature an opponent controls, or planeswalker an opponent controls" (TargetSlot.required Pool.AnyTarget (Just (Filter.Or [opponent, Filter.And [Filter.Or [Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Planeswalker], Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)]]))),
                Grammar.exactly "any target chosen at random" (TargetSlot.required Pool.AnyTarget Nothing) {TargetSlot.selection = TargetSelection.AtRandom},
                Grammar.exactly "any target" (TargetSlot.required Pool.AnyTarget Nothing),
                Grammar.exactly "any target that was dealt damage this turn" (TargetSlot.required Pool.AnyTarget (Just (Past.damaged Nothing Nothing False))),
                Grammar.embed (TargetSlot.required Pool.AnyTarget . Just . Filter.Not) (\t -> case TargetSlot.filter t of Just (Filter.Not f) -> Just f; _ -> Nothing) (let noun = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular) in Grammar.choice [Grammar.before "any target that isn't a " noun, Scope.rarely (Grammar.before "any target that isn't an " noun)]),
                Grammar.exactly "target player or planeswalker" (TargetSlot.required Pool.PlayersAndPlaneswalkers Nothing)
              ]
          )

-- | A suspended card (CR 702.62b), or one you own.
suspended, suspendedOfYours :: Noun.Conjunct
suspended = Filter.And [Filter.IsInZone Zone.Exile, Filter.HasKeywordFamily KeywordFamily.Suspend, timed]
suspendedOfYours = Filter.And [Filter.IsInZone Zone.Exile, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You), Filter.HasKeywordFamily KeywordFamily.Suspend, timed]

-- | With a time counter on it.
timed :: Noun.Conjunct
timed = Filter.HasCounters Comparison.AtLeast (Operand.Literal 1) CounterKind.Time

-- | "Target permanent or suspended card", "target permanent you control or
-- suspended card you own".
targetPermanentOrSuspended :: Grammar SlotName.SlotName
targetPermanentOrSuspended =
  let slot fs f = TargetSlot.required (Pool.PermanentsAnd PermanentPartner.ExiledCards) (Just (Filter.Or [Noun.conjunction (Filter.IsInZone Zone.Battlefield : fs), f]))
   in naming Oracle.Filter.Singular . announced $
        Grammar.choice
          [ Grammar.exactly "target permanent or suspended card" (slot [] suspended),
            Grammar.exactly "target permanent with a time counter on it or suspended card" (slot [timed] suspended),
            Grammar.exactly "target nonland permanent or suspended card" (slot [Filter.Not (Filter.HasCardType CardType.Land)] suspended),
            Grammar.exactly "target permanent you control or suspended card you own" (slot [Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)] suspendedOfYours)
          ]

-- | "Each suspended card you own", "each permanent and each suspended card".
eachSuspended :: Grammar ObjectRef.ObjectRef
eachSuspended =
  let cards = Grammar.embed ObjectRef.EachCard (\r -> case r of ObjectRef.EachCard f -> Just f; _ -> Nothing) (Grammar.spelled [(Text.pack "each suspended card you own", suspendedOfYours), (Text.pack "each suspended card", suspended)])
      joined =
        Grammar.partial
          (\(a, b) -> Just (ObjectRef.AllOf (a :| [b])))
          (\r -> case r of ObjectRef.AllOf (a :| [b]) -> Just (a, b); _ -> Nothing)
          (Grammar.both (every "each " Oracle.Filter.Singular) (Grammar.before " and " cards))
   in Grammar.mentioning "each suspended card" . forgetting $ Grammar.choice [cards, joined]

-- | "Target permanent or player".
targetPermanentOrPlayer :: Grammar SlotName.SlotName
targetPermanentOrPlayer = announced (Grammar.exactly "target permanent or player" (TargetSlot.required (Pool.PermanentsAnd PermanentPartner.Players) Nothing))

-- | "Another target permanent or opponent", "up to one target permanent or
-- opponent".
targetPermanentOrOpponent :: Grammar SlotName.SlotName
targetPermanentOrOpponent =
  let either_ = Filter.Or [Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent), Filter.Not (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.AnyPlayer))]
      slot f = TargetSlot.required (Pool.PermanentsAnd PermanentPartner.Players) (Just f)
   in announced $
        Grammar.choice
          [ Grammar.exactly "another target permanent or opponent" (slot (Filter.And [Filter.Not Filter.IsSource, either_])),
            Grammar.exactly "up to one target permanent or opponent" (slot either_) {TargetSlot.count = SlotCount.Printed (TargetCount.upTo 1)}
          ]

-- | "For each opponent, tap up to one target creature that player controls", or
-- "for each player, ...": the slots the words announce once for each of them (CR
-- 601.2c), all of whose targets are "them" afterward.
apiece :: Grammar a -> Grammar a
apiece g = Grammar.choice [apieceOf PlayerRelation.Opponent "opponent" g, apieceOf PlayerRelation.AnyPlayer "player" g]

apieceOf :: PlayerRelation.PlayerRelation -> String -> Grammar a -> Grammar a
apieceOf relation noun g =
  let each = PlayerSlot.MkPlayerSlot {PlayerSlot.players = relation, PlayerSlot.slot = SlotName.MkSlotName (Text.pack "eachPlayer")}
      entered s = s {Scope.apiece = Just each, Scope.person = Just (PlayerSlot.slot each), Scope.whom = Nothing}
      left s after = after {Scope.apiece = Nothing, Scope.person = Scope.person s, Scope.whom = Nothing, Scope.plural = True, Scope.trailing = False}
      -- Without a target it would be said of each opponent some other way.
      targets s after = Foldable.length (Scope.targeted after) > Foldable.length (Scope.targeted s)
      body = Grammar.before ("for each " <> noun <> ", ") g
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens body,
          Grammar.parse = \s t -> do
            (a, after, rest) <- Grammar.parse body (entered s) t
            Monad.guard (targets s after)
            pure (a, left s after, rest),
          Grammar.render = \s a -> do
            (t, after) <- Grammar.render body (entered s) a
            Monad.guard (targets s after)
            pure (t, left s after)
        }

-- | "Any other target", after which "it" is still what was named before.
targetOther :: Grammar SlotName.SlotName
targetOther =
  announced . single $
    Grammar.partial
      (\fs -> Just (Pool.AnyTarget, Just (Noun.conjunction fs)))
      (\(pool, f) -> Monad.guard (pool == Pool.AnyTarget) *> fmap Noun.conjuncts f)
      (Grammar.before "any other target" (other (Grammar.exactly "" [])))

-- | An opponent or a planeswalker.
opponentOrPlaneswalker :: Noun.Conjunct
opponentOrPlaneswalker = Filter.Or [Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent), Filter.HasCardType CardType.Planeswalker]

-- | The targets an amount is divided among (CR 601.2d): "one or two targets",
-- "any number of target creatures".
targetDivided :: Quantity.Quantity -> Grammar SlotName.SlotName
targetDivided total =
  let divided = Grammar.embed (\slot -> slot {TargetSlot.divided = Just total}) (\slot -> if TargetSlot.dividedBound slot == DivisionBound.Exactly then Just slot {TargetSlot.divided = Nothing} else Nothing)
      among least most = (TargetSlot.required Pool.AnyTarget Nothing) {TargetSlot.count = SlotCount.Printed TargetCount.MkTargetCount {TargetCount.least = least, TargetCount.most = most}}
      unrestricted =
        Grammar.spelled
          ( (Text.pack "any number of targets", among 0 Nothing)
              : fmap (\n -> (Prose.listing "or" (fmap Prose.cardinal [1 .. n]) <> Text.pack " targets", among 1 (Just (Integer.toNaturalSaturating n)))) [2 .. 5]
          )
      creature = [Filter.HasCardType CardType.Creature]
      permanents :: Grammar [Noun.Conjunct] -> Grammar (Pool.Pool, Maybe Noun.Conjunct)
      permanents = Grammar.partials [pooled Pool.Creatures creature, pooled Pool.Permanents []]
      phrase = Noun.phrase Noun.Permanent Oracle.Filter.Plural
   in naming Oracle.Filter.Plural (announced (divided (Grammar.choice [unrestricted, counted Oracle.Filter.Plural (permanents phrase) (permanents (other phrase))])))

-- | The object a slot holds. What grants an ability is the object it was then, and
-- no other it has since become (CR 400.7), which a filter asks.
inSlot :: Grammar SlotName.SlotName -> Grammar ObjectRef.ObjectRef
inSlot =
  Grammar.embed
    (\slot -> if slot == Target.grantingSlot then ObjectRef.EachMatching (Filter.IsBound slot) else ObjectRef.InSlot slot)
    (\r -> case r of ObjectRef.InSlot slot -> Just slot; ObjectRef.EachMatching (Filter.IsBound slot) -> Just slot; _ -> Nothing)

gathering :: ObjectRef.ObjectRef -> Scope.Scope -> Scope.Scope
gathering r s = case r of
  ObjectRef.EachMatching f -> bearing (Noun.conjuncts f) s {Scope.gathered = Just f}
  _ -> s

-- | The permanents a description last took in, by the words given.
gathered :: [String] -> Grammar ObjectRef.ObjectRef
gathered literals =
  let asked f = Foldable.elem (Filter.HasCardType CardType.Creature) (Noun.conjuncts f)
      phrasings f = fmap Text.pack (filter (\w -> not (List.isSuffixOf "those creatures" w) || asked f) literals)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = \s t -> do
            f <- foldMap pure (Scope.gathered s)
            ((), after, rest) <- Grammar.parse (Grammar.choice (fmap (Grammar.word . Text.unpack) (phrasings f))) s t
            pure (ObjectRef.EachMatching f, after, rest),
          Grammar.render = \s r -> do
            f <- foldMap pure (Scope.gathered s)
            Monad.guard (r == ObjectRef.EachMatching f)
            fmap (\w -> (w, s)) (phrasings f)
        }

-- | Every permanent of a description, after the words given: "all ", "each ".
every :: String -> Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
every determiner number =
  noting gathering $
    let phrase = Noun.phrase Noun.Permanent number
        -- "Creatures target player controls".
        held g =
          Grammar.partial
            (\(fs, slot) -> Just (fs <> [Filter.HeldByBound Holder.Controller slot]))
            (\fs -> case List.unsnoc fs of Just (rest, Filter.HeldByBound Holder.Controller slot) -> Just (rest, slot); _ -> Nothing)
            (Grammar.both (Grammar.after g " ") (Grammar.after targetPlayer " controls"))
        -- "Each other creature that player controls", of the one target's
        -- controller, where no player was named.
        fellow g =
          Grammar.partial
            (\(fs, slot) -> Just (fs <> [Filter.ControllerRelatesToBound PlayerRelation.You Hop.Itself slot]))
            (\fs -> case List.unsnoc fs of Just (rest, Filter.ControllerRelatesToBound PlayerRelation.You Hop.Itself slot) -> Just (rest, slot); _ -> Nothing)
            (Grammar.both g controllers)
        controllers =
          let named s = Grammar.choice (foldMap (\slot -> Monad.guard (Maybe.isNothing (Scope.person s) && not (Scope.plural s) && Foldable.elem slot (Scope.targeted s)) *> [Grammar.exactly " that player controls" slot]) (take 1 (Scope.antecedent s)))
           in Grammar.MkGrammar {Grammar.opens = Grammar.starting [" that player controls"], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}
        -- "Destroy each artifact, creature, and enchantment with mana value X".
        together = Monad.guard (number == Oracle.Filter.Singular && determiner == "each ") *> [Grammar.before determiner (Noun.together Noun.Permanent)]
        -- "Destroy all Equipment attached to target creature".
        borne g =
          Grammar.partial
            (\(fs, slot) -> Just (fs <> [Filter.IsAttachedTo (Anchor.Bound Nothing slot)]))
            (\fs -> case List.unsnoc fs of Just (rest, Filter.IsAttachedTo (Anchor.Bound Nothing slot)) -> Just (rest, slot); _ -> Nothing)
            (Grammar.mentioning " attached to " (Grammar.both g (Grammar.before " attached to " (targetPermanent Oracle.Filter.Singular))))
        -- "Tap all creatures blocking target attacking creature".
        engaged g =
          let near (words_, of_) =
                Grammar.partial
                  (\(fs, slot) -> Just (fs <> [of_ slot]))
                  (\fs -> do (rest, f) <- List.unsnoc fs; slot <- Foldable.find ((== f) . of_) (slotsOf f); Just (rest, slot))
                  (Grammar.mentioning (words_ <> "target ") (Grammar.both g (Grammar.before words_ (targetPermanent Oracle.Filter.Singular))))
              slotsOf f = case f of
                Filter.IsBlocking (Just (Filter.IsBound slot)) -> [slot]
                Filter.Or fs -> foldMap slotsOf fs
                _ -> []
           in Grammar.choice (fmap near [(" blocking ", Engaged.blockers), (" blocking or blocked by ", \slot -> Filter.Or [Engaged.blockers slot, Engaged.attackers slot])])
        -- What is attached to an object that may have left by then (CR 608.2h), as
        -- you have not.
        make f = case List.partition (Maybe.isJust . hostOf) (Noun.conjuncts f) of
          ([g], fs) | Just slot <- hostOf g -> ObjectRef.AttachedToBound AttachedToBound.MkAttachedToBound {AttachedToBound.slot = slot, AttachedToBound.filter = Noun.conjunction fs, AttachedToBound.zone = Zone.Battlefield}
          _ -> ObjectRef.EachMatching f
        hostOf g = case g of
          Filter.IsAttachedTo (Anchor.Bound Nothing slot) | slot /= Target.youSlot -> Just slot
          _ -> Nothing
     in Grammar.embed
          make
          (\r -> case r of ObjectRef.EachMatching f -> Just f; ObjectRef.AttachedToBound a -> Just (Noun.conjunction (Noun.conjuncts (AttachedToBound.filter a) <> [Filter.IsAttachedTo (Anchor.Bound Nothing (AttachedToBound.slot a))])); _ -> Nothing)
          ( (Noun.workedOut . Noun.filtered)
              ( Grammar.choice $
                  [ Grammar.before (determiner <> "other ") (other phrase),
                    Grammar.mentioning " that player controls" (Grammar.before (determiner <> "other ") (fellow (other phrase))),
                    Grammar.before determiner phrase,
                    Grammar.before determiner (held phrase),
                    Grammar.before determiner (targetedPlayers phrase),
                    Grammar.before determiner (borne phrase),
                    Grammar.before determiner (engaged phrase)
                  ]
                    <> together
              )
          )

-- | "Creatures target player controls", whose player is a target of the
-- instruction's own (CR 115.1).
targetedPlayers :: Grammar [Noun.Conjunct] -> Grammar [Noun.Conjunct]
targetedPlayers g =
  Grammar.partial
    (\(fs, slot) -> Monad.guard (not (Foldable.any Noun.isHeld fs)) *> Just (fs <> [Filter.HeldByBound Holder.Controller slot]))
    (\fs -> case List.unsnoc fs of Just (rest, Filter.HeldByBound Holder.Controller slot) -> Just (rest, slot); _ -> Nothing)
    (Grammar.both g (Grammar.before " " (Grammar.after targetPlayer " controls")))

-- | The permanent the source is attached to (CR 303.4b, CR 301.5a).
host :: Grammar ObjectRef.ObjectRef
host =
  let nouns = fmap Text.pack ["creature", "permanent", "land", "artifact", "enchantment", "planeswalker", "Plains", "Island", "Swamp", "Mountain", "Forest"]
      phrasings = (<>) <$> fmap Text.pack ["enchanted ", "equipped ", "fortified "] <*> nouns
      ref = ObjectRef.EachMatching Filter.IsHostOfSource
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting (fmap Text.unpack phrasings),
          Grammar.parse = Grammar.parse (Grammar.spelled (fmap (\w -> (w, ref)) phrasings)),
          Grammar.render = \s r -> Monad.guard (r == ref) *> fmap (\w -> (w, s)) (Scope.host s >>= \w -> filter ((== Text.toLower w) . Text.toLower) phrasings)
        }

-- | 'host' as an instruction names it, after which "it" is that ('lodged').
hosting :: Grammar ObjectRef.ObjectRef
hosting = noting (const lodging) (forgetting host)

-- | The scope once the source's host has been named.
lodging :: Scope.Scope -> Scope.Scope
lodging s = s {Scope.housed = True, Scope.antecedent = [], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False}

-- | Words for the source's host once it has been named, given what each is before
-- and after: "it", "that creature".
lodged :: (Eq a) => (String -> String) -> [String] -> a -> Grammar a
lodged around pronouns_ a =
  let here s = Scope.housed s && Foldable.null (Scope.antecedent s) && Maybe.isNothing (Scope.gathered s)
      nouns s = ListUtils.nubOrd (fmap (Text.unpack . Text.unwords . (Text.pack "that" :) . drop 1 . Text.words) (Scope.host s))
      named s = Grammar.choice (fmap (\w -> Grammar.exactly w a) (Monad.guard (here s) *> (pronouns_ <> fmap around (nouns s))))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting (pronouns_ <> [around "that "]), Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s b -> Grammar.render (named s) s b}

-- | The source's host once named, as an instruction's object or subject.
tenant :: (Eq a) => a -> Grammar a
tenant = lodged id ["it"]

-- | "Each permanent with the most votes or tied for most votes", of the objects
-- voted on (CR 701.38b).
polled :: Grammar ObjectRef.ObjectRef
polled =
  let named s = case Scope.poll s of
        Just (Scope.Objects slot nouns) -> Grammar.choice (fmap (\w -> Grammar.exactly ("each " <> Text.unpack w <> " with the most votes or tied for most votes") (ObjectRef.InSlot slot)) nouns)
        _ -> Grammar.choice []
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["each "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s r -> Grammar.render (named s) s r}

-- | One permanent, or each of several in the singular, as a verb's object.
object :: Grammar ObjectRef.ObjectRef
object =
  Grammar.choice
    [ inSlot (Grammar.choice [again source (pronoun "it"), that, pronouns "them", pronouns "those creatures", thoseTokens, targetPermanent Oracle.Filter.Singular, targetPermanent Oracle.Filter.Plural]),
      jointly,
      hosting,
      tenant (ObjectRef.EachMatching Filter.IsHostOfSource),
      designated
    ]

-- | "The chosen creature", which the source chose as it entered (CR 607.2d).
designated :: Grammar ObjectRef.ObjectRef
designated = Grammar.partial (Just . ObjectRef.EachMatching) (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing) Noun.chosenObject

-- | What each counter an instruction puts goes on: each of several is said so.
bearer :: Grammar ObjectRef.ObjectRef
bearer =
  Grammar.choice
    [ jointly,
      namesakes,
      inSlot (Grammar.choice [again source (pronoun "it"), that, pronouns "each of them", Scope.rarely (pronouns "each of those creatures"), Scope.rarely eachOfThose, targetPermanent Oracle.Filter.Singular, Grammar.before "each of " (targetPermanent Oracle.Filter.Plural)]),
      gathered ["each of them", "each of those creatures"],
      hosting,
      tenant (ObjectRef.EachMatching Filter.IsHostOfSource),
      every "each " Oracle.Filter.Singular
    ]

-- | Several targets one verb takes at once (CR 608.2f): "target creature and
-- target land", "~ and another target creature". No pronoun is read after them.
targetsJoined :: Grammar ObjectRef.ObjectRef
targetsJoined =
  let targets = Grammar.choice (fmap targetPermanent [Oracle.Filter.Singular, Oracle.Filter.Plural])
      listed = Grammar.listedBy ["and", "and/or"] (inSlot (Grammar.choice [source, targets]))
      targeted r = case r of
        ObjectRef.InSlot slot -> slot /= Target.selfSlot
        _ -> False
      make rs = case rs of
        a : b : rest | Foldable.all targeted (b : rest) -> Just (ObjectRef.AllOf (a :| (b : rest)))
        _ -> Nothing
   in forgetting (Grammar.partial make (\r -> case r of ObjectRef.AllOf (a :| rest) -> Monad.mfilter ((== Just r) . make) (Just (a : rest)); _ -> Nothing) listed)

-- | "The chosen creatures" and "the rest", of what a player other than you chose
-- among (CR 608.2d).
elected :: Grammar ObjectRef.ObjectRef
elected =
  let nouns e = ListUtils.nubOrd (Foldable.concatMap Noun.callings (Scope.electing e) <> [Text.pack "permanent"])
      said e w = "the chosen " <> Text.unpack w <> (if Scope.manifold e then "s" else "")
      -- One slot holds what each of them chose of a kind.
      picked e = case Scope.elected e of
        [slot] -> Foldable.concatMap (\w -> fmap (\t -> Grammar.exactly t (ObjectRef.InSlot slot)) (said e w : (Monad.guard (Scope.manifold e) *> ["those " <> Text.unpack w <> "s", "each " <> Text.unpack w <> " chosen this way"]))) (nouns e)
        slots -> nouns e >>= \w -> fmap (\t -> Grammar.exactly t (ObjectRef.EachMatching (Filter.Or (fmap Filter.IsBound slots)))) (fmap (<> (Text.unpack w <> "s")) ["those ", "the chosen "] <> ["each " <> Text.unpack w <> " chosen this way"])
      -- "All nonland permanents not chosen this way".
      left e =
        let unchosen = fmap (Filter.Not . Filter.IsBound) (Scope.elected e)
            passed = Noun.conjuncts (Scope.passed e)
         in Grammar.partial
              (\f -> Monad.guard (List.sort (Noun.conjuncts f <> unchosen) == List.sort passed) *> Just (ObjectRef.EachMatching (Scope.passed e)))
              (\r -> Monad.guard (r == ObjectRef.EachMatching (Scope.passed e)) *> Just (Noun.conjunction (filter (\f -> Foldable.notElem f unchosen) passed)))
              (Grammar.before "all " (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)) " not chosen this way"))
      named s = Grammar.choice (foldMap (\e -> [Grammar.exactly "the rest" (ObjectRef.EachMatching (Scope.passed e)), left e] <> picked e) (Scope.election s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the ", "those ", "all ", "each "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s r -> Grammar.render (named s) s r}

-- | "Each creature that had a +1/+1 counter put on it this way".
laden :: Grammar SlotName.SlotName
laden =
  let named s = Grammar.choice (foldMap (\(slot, counter) -> [Grammar.exactly ("each creature that had " <> Text.unpack counter <> " put on it this way") slot]) (Scope.laden s))
      heeded slot s = s {Scope.unread = Set.delete slot (Scope.unread s)}
   in noting heeded Grammar.MkGrammar {Grammar.opens = Grammar.starting ["each "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}

-- | The permanents an instruction to all of them names.
objects :: Grammar ObjectRef.ObjectRef
objects = Grammar.choice [object, elected, inSlot laden, polled, targetsJoined, namesakes, burdened, entangled, gathered ["them", "those creatures"], every "all " Oracle.Filter.Plural, every "each " Oracle.Filter.Singular]

-- | "Target creature and all Auras attached to it", which go together (CR
-- 608.2f).
burdened :: Grammar ObjectRef.ObjectRef
burdened =
  let targets = Grammar.choice (fmap targetPermanent [Oracle.Filter.Singular, Oracle.Filter.Plural])
      on r = case r of
        ObjectRef.AttachedToBound a -> Just (AttachedToBound.slot a)
        _ -> Nothing
   in forgetting . Grammar.mentioning " attached to " $
        Grammar.partial
          (\(slot, r) -> Monad.guard (on r == Just slot) *> Just (ObjectRef.AllOf (ObjectRef.InSlot slot :| [r])))
          (\r -> case r of ObjectRef.AllOf (ObjectRef.InSlot slot :| [a]) | on a == Just slot -> Just (slot, a); _ -> Nothing)
          (Grammar.both targets (Grammar.before " and " (every "all " Oracle.Filter.Plural)))

-- | "It and all creatures it blocked this turn", which go together (CR 608.2f).
entangled :: Grammar ObjectRef.ObjectRef
entangled =
  let -- Whether they are described by what the first of them fought.
      by slot f = Engaged.fighting f == Just (if slot == Target.selfSlot then Filter.IsSource else Filter.IsBound slot)
      foes slot r = case r of
        ObjectRef.EachMatching f -> Foldable.any (by slot) (Noun.conjuncts f)
        _ -> False
   in forgetting . Grammar.mentioning " it blocked this " $
        Grammar.partial
          (\(slot, r) -> Monad.guard (foes slot r) *> Just (ObjectRef.AllOf (ObjectRef.InSlot slot :| [r])))
          (\r -> case r of ObjectRef.AllOf (ObjectRef.InSlot slot :| [a]) | foes slot a -> Just (slot, a); _ -> Nothing)
          (Grammar.both (again source (pronoun "it")) (Grammar.before " and " (every "all " Oracle.Filter.Plural)))

-- | What a sentence says something of, with its number, which its verb agrees
-- with: "target creature" gets, "creatures you control" get.
subject :: Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
subject number = case number of
  Oracle.Filter.Singular ->
    Grammar.choice
      [ inSlot (Grammar.choice [again source (pronoun "it"), that, targetPermanent number]),
        jointly,
        hosting,
        tenant (ObjectRef.EachMatching Filter.IsHostOfSource),
        designated,
        every "each " number,
        inSlot (pronouns "each of them")
      ]
  Oracle.Filter.Plural ->
    Grammar.choice
      [ sourceAndTarget,
        namesakes,
        inSlot (Grammar.after (Grammar.choice [targetPermanent number, pronouns "they"]) " each"),
        inSlot (Grammar.choice [pronouns "they", pronouns "those creatures", thoseTokens, targetPermanent number]),
        gathered ["they", "those creatures"],
        Grammar.admitting (const (\r -> case r of ObjectRef.EachMatching f -> Foldable.any Noun.isHeld (Noun.conjuncts f); _ -> False)) (every "" number),
        every "all " number,
        every "" number
      ]

-- | "~ and up to one other target creature each", "target creature you control
-- and target creature an opponent controls each".
sourceAndTarget :: Grammar ObjectRef.ObjectRef
sourceAndTarget =
  Grammar.partial
    (\(a, b) -> Just (ObjectRef.AllOf (ObjectRef.InSlot a :| [ObjectRef.InSlot b])))
    (\r -> case r of ObjectRef.AllOf (ObjectRef.InSlot a :| [ObjectRef.InSlot b]) -> Just (a, b); _ -> Nothing)
    (Grammar.after (Grammar.both (Grammar.after (Grammar.choice [source, targetPermanent Oracle.Filter.Singular]) " and ") (targetPermanent Oracle.Filter.Singular)) " each")

-- | "The player or planeswalker it's attacking" (CR 508.1b).
pursued :: Grammar ObjectRef.ObjectRef
pursued =
  let attacker = Grammar.choice [Grammar.after (pronoun "it") "'s attacking", Grammar.after that " is attacking", Grammar.after source " is attacking"]
   in Grammar.embed (\slot -> ObjectRef.AttackedBy (AttackedBy.MkAttackedBy slot False)) (\r -> case r of ObjectRef.AttackedBy (AttackedBy.MkAttackedBy slot False) -> Just slot; _ -> Nothing) (Grammar.before "the player or planeswalker " attacker)

-- | What damage is dealt to (CR 120.1).
damaged :: Grammar ObjectRef.ObjectRef
damaged =
  let players relation = ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative relation) Nothing Nothing)
      among = Grammar.embed (\p -> ObjectRef.Players (PlayersWho.MkPlayersWho p Nothing Nothing)) (\r -> case r of ObjectRef.Players who -> Just (PlayersWho.players who); _ -> Nothing)
   in Grammar.choice
        [ inSlot targetDamaged,
          inSlot targetOther,
          inSlot (Grammar.choice [targetPlayer, pronoun "it", that, targetPermanent Oracle.Filter.Singular, thatPlayer, secondPlayer, defender, Scope.rarely (they "them")]),
          jointly,
          tenant (ObjectRef.EachMatching Filter.IsHostOfSource),
          Grammar.embed (\p -> ObjectRef.Players (PlayersWho.MkPlayersWho p Nothing Nothing)) (\r -> case r of ObjectRef.Players who -> Just (PlayersWho.players who); _ -> Nothing) (Grammar.choice [choosing, whomever, noting (\p t -> t {Scope.whom = Just p}) holder]),
          inSlot (Grammar.before "each of " (targetPermanent Oracle.Filter.Plural)),
          inSlot (pronouns "each of those creatures"),
          eachOf,
          eachAlso,
          pursued,
          noting (\_ s -> s {Scope.whom = Just (PlayerRef.Relative PlayerRelation.Opponent)}) (Grammar.exactly "each opponent" (players PlayerRelation.Opponent)),
          Grammar.exactly "each player" (players PlayerRelation.AnyPlayer),
          among allied,
          among otherPlayers,
          among otherOpponents,
          Grammar.exactly "you" (ObjectRef.InSlot Target.youSlot),
          inSlot (Grammar.exactly self Target.selfSlot),
          every "each " Oracle.Filter.Singular
        ]

-- | "Each other player": other than the one named last, or than you.
otherPlayers :: Grammar PlayerRef.PlayerRef
otherPlayers = besidesPerson "each other player" (maybe (PlayerRef.Relative PlayerRelation.AnotherPlayer) PlayerRef.EachPlayerExcept)

-- | "Each other opponent", likewise. You are no opponent of yours.
otherOpponents :: Grammar PlayerRef.PlayerRef
otherOpponents =
  let except = maybe (PlayerRef.Relative PlayerRelation.Opponent) PlayerRef.EachOpponentExcept
   in Grammar.admitting (\s _ -> Maybe.isJust (Scope.person s)) (Grammar.choice [besidesPerson "each other opponent" except, Scope.rarely (besidesPerson "each of your other opponents" except)])

besidesPerson :: String -> (Maybe SlotName.SlotName -> PlayerRef.PlayerRef) -> Grammar PlayerRef.PlayerRef
besidesPerson literal make =
  let named s = Grammar.exactly literal (make (Scope.person s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [literal], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s p -> Grammar.render (named s) s p}

-- | "Each opponent and each creature and planeswalker they control".
theirs :: Grammar [ObjectRef.ObjectRef]
theirs =
  let opponents = ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.Opponent) Nothing Nothing)
      held = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
   in Grammar.partial
        (\f -> Just [opponents, ObjectRef.EachMatching (Noun.conjunction (Noun.conjuncts f <> [held]))])
        ( \refs -> case refs of
            [a, ObjectRef.EachMatching f] | a == opponents, Foldable.elem held (Noun.conjuncts f) -> Just (Noun.conjunction (List.delete held (Noun.conjuncts f)))
            _ -> Nothing
        )
        (Grammar.before "each opponent and each " (Grammar.after (Grammar.choice [Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular), andAlso]) " they control"))

-- | "Creature and planeswalker", after "each".
andAlso :: Grammar Noun.Conjunct
andAlso =
  let one = Noun.nounWord Oracle.Filter.Singular
   in Grammar.partial (\(a, b) -> Just (Filter.Or [a, b])) (\f -> case f of Filter.Or [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both (Grammar.after one " and ") one)

-- | "Each creature and planeswalker your opponents control".
eachAlso :: Grammar ObjectRef.ObjectRef
eachAlso =
  let held = Filter.HeldBy Holder.Controller . ControllerRelation.Related
      whose :: Grammar [Noun.Conjunct]
      whose = Grammar.choice [Grammar.exactly "" [], Grammar.exactly " your opponents control" [held PlayerRelation.Opponent], Grammar.exactly " you control" [held PlayerRelation.You]]
   in Grammar.partial
        (\(f, hs) -> Just (ObjectRef.EachMatching (Noun.conjunction (f : hs))))
        (\r -> case r of ObjectRef.EachMatching g | f@(Filter.Or _) : hs <- Noun.conjuncts g -> Just (f, hs); _ -> Nothing)
        (Grammar.both (Grammar.before "each " andAlso) whose)

-- | "Each creature and each planeswalker", which deals no double damage to what
-- is both.
eachOf :: Grammar ObjectRef.ObjectRef
eachOf =
  let g = Grammar.before "each " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular))
   in Grammar.embed
        (\(a, b) -> ObjectRef.EachMatching (Filter.Or [a, b]))
        (\r -> case r of ObjectRef.EachMatching (Filter.Or [a, b]) -> Just (a, b); _ -> Nothing)
        (Grammar.both g (Grammar.before " and " g))

-- | "That player", the one named last or whom the event befell. "That opponent"
-- is written only of a text wanted, since nothing here knows them for one.
thatPlayer :: Grammar SlotName.SlotName
thatPlayer = Grammar.choice [thatPerson, aggressor, firstPlayer, speaker]

-- | "The player", after "if that player chooses self".
speaker :: Grammar SlotName.SlotName
speaker =
  let worded = Foldable.any (\c -> case c of Scope.Word _ -> True; _ -> False) . Scope.choices
   in Scope.rarely (Grammar.admitting (\s _ -> worded s) (they "the player"))

-- | "The first player", who chose the target.
firstPlayer :: Grammar SlotName.SlotName
firstPlayer = ranking "the first player" fst

-- | "The second player", who is the target.
secondPlayer :: Grammar SlotName.SlotName
secondPlayer = ranking "the second player" snd

-- | One of the two, whom "their" is of after it.
ranking :: String -> ((SlotName.SlotName, SlotName.SlotName) -> SlotName.SlotName) -> Grammar SlotName.SlotName
ranking literal which =
  let named s = Grammar.choice (foldMap (pure . Grammar.exactly literal . which) (Scope.ranked s))
   in noting (\slot s -> s {Scope.person = Just slot}) Grammar.MkGrammar {Grammar.opens = Grammar.verbatim literal, Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot}

-- | "That attacking player", where another was attacked (CR 508.3).
aggressor :: Grammar SlotName.SlotName
aggressor =
  let named s = foldMap (\slot -> [Grammar.exactly "that attacking player" slot, Scope.rarely (Grammar.exactly "the attacking player" slot)]) (Scope.aggressor s)
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that ", "the "], Grammar.parse = \s t -> Grammar.parse (Grammar.choice (named s)) s t, Grammar.render = \s slot -> Grammar.render (Grammar.choice (named s)) s slot}

thatPerson :: Grammar SlotName.SlotName
thatPerson =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.starting ["that "],
      Grammar.parse = \s t -> do
        slot <- foldMap pure (Scope.person s)
        ((), after, rest) <- Grammar.parse (Grammar.choice (fmap Grammar.word ["that player", "that opponent"])) s t
        pure (slot, after, rest),
      Grammar.render = \s slot -> Monad.guard (Scope.person s == Just slot) *> ((Text.pack "that player", s) : (Monad.guard (Maybe.isJust (Scope.wanted s)) *> [(Text.pack "that opponent", s)]))
    }

-- | "They" or "their", said of the player named last.
they :: String -> Grammar SlotName.SlotName
they literal =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.starting [literal],
      Grammar.parse = \s t -> do
        slot <- foldMap pure (Scope.person s)
        ((), after, rest) <- Grammar.parse (Grammar.word literal) s t
        pure (slot, after, rest),
      Grammar.render = \s slot -> Monad.guard (Scope.person s == Just slot) *> [(Text.pack literal, s)]
    }

-- | An object that has left as it last existed (CR 603.10a).
lastKnown :: Grammar SlotName.SlotName -> Grammar SlotName.SlotName
lastKnown g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.opens g,
      Grammar.parse = \s t -> fmap (\(slot, after, rest) -> (if Foldable.elem slot arrivals then Maybe.fromMaybe slot (Scope.departed s) else slot, after, rest)) (Grammar.parse g s t),
      Grammar.render = \s slot -> Foldable.concatMap (Grammar.render g s) ((Monad.guard (Scope.departed s == Just slot) *> arrivals) <> [slot])
    }

-- | What an object that left became: of the event's, or of the source's host.
arrivals :: [SlotName.SlotName]
arrivals = [Target.becameSlot, Trigger.departedCard]

-- | Whether the event was the source's host leaving the battlefield.
widowed :: Scope.Scope -> Bool
widowed = Foldable.elem Trigger.departedCard . Scope.befallen

-- | An Aura by name once its host has died, the card it became (CR 400.7f).
remains :: Grammar SlotName.SlotName
remains = Grammar.admitting (\s _ -> widowed s && Set.member (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)) (Scope.kinds s)) (Grammar.exactly self Target.becameSlot)

-- | "The sacrificed creature", "the exiled card", which paid the cost and is
-- then what "it" means (CR 608.2c).
victim :: Grammar SlotName.SlotName
victim =
  noting (\slot s -> s {Scope.antecedent = [slot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False}) $
    let spent s = Grammar.choice (fmap (\noun -> Grammar.exactly ("the sacrificed " <> Text.unpack noun) Target.sacrificedSlot) (Scope.victim s) <> (Monad.guard (Scope.discarding s) *> [Grammar.exactly "the discarded card" Target.discardedSlot]) <> fmap (\(w, slot) -> Grammar.exactly (Text.unpack w) slot) (filter (\(_, slot) -> slot /= Target.sacrificedSlot && not (Scope.discarding s && slot == Target.discardedSlot)) (Scope.yielded s)))
     in Grammar.MkGrammar
          { Grammar.opens = Grammar.starting ["the sacrificed ", "the discarded ", "the exiled ", "the revealed ", "the tapped "],
            Grammar.parse = \s t -> Grammar.parse (spent s) s t,
            Grammar.render = \s slot -> Grammar.render (spent s) s slot
          }

-- | "Its controller", "that creature's owner": who holds an object named already
-- (CR 108.3, CR 109.4).
holder :: Grammar PlayerRef.PlayerRef
holder =
  let roles = Grammar.spelled [(Text.pack "controller", Holder.Controller), (Text.pack "owner", Holder.Owner)]
      gone = Grammar.admitting (\s _ -> Maybe.isJust (Scope.departed s)) (pronoun "the creature's")
      whose = lastKnown (Grammar.choice [pronoun "its", possessed that, Scope.rarely gone])
   in Grammar.choice
        [ Grammar.partial
            (\(slot, role) -> Monad.guard (slot /= Target.selfSlot) *> Just (PlayerRef.HolderOfBound role Hop.Itself slot))
            (\p -> case p of PlayerRef.HolderOfBound role Hop.Itself slot -> Just (slot, role); _ -> Nothing)
            (Grammar.both (Grammar.after whose " ") roles),
          -- Of a permanent someone else controls or may activate: "~'s owner".
          Grammar.partial
            (Just . (\role -> PlayerRef.HolderOfBound role Hop.Itself Target.selfSlot))
            (\p -> case p of PlayerRef.HolderOfBound role Hop.Itself slot | slot == Target.selfSlot -> Just role; _ -> Nothing)
            (Grammar.before (self <> "'s ") roles),
          -- Of the source's host, while the source is on it. What an instruction
          -- says of that player the data asks of the host it has named
          -- (docs/decisions/whether-an-aura-whose-host-left-first-still-reads-that-hosts-controller.md).
          Grammar.partial
            (\((), role) -> Just (PlayerRef.HolderOfBound role Hop.Host Target.selfSlot))
            (\p -> case p of PlayerRef.HolderOfBound role Hop.Host slot | slot == Target.selfSlot -> Just ((), role); _ -> Nothing)
            (Grammar.both (Grammar.after (lodged (<> "'s") ["its"] ()) " ") roles),
          Grammar.partial
            (\(ref, role) -> case ref of ObjectRef.AllOf refs -> fmap (PlayerRef.HoldersOfBound role Hop.Itself) (traverse (\r -> case r of ObjectRef.InSlot slot -> Just slot; _ -> Nothing) refs); _ -> Nothing)
            (\p -> case p of PlayerRef.HoldersOfBound role Hop.Itself slots -> Just (ObjectRef.AllOf (fmap ObjectRef.InSlot slots), role); _ -> Nothing)
            (Grammar.both (Grammar.after (jointlyAs (\w -> if w == "it" then "its" else w <> "'s")) " ") roles)
        ]

-- | "Its controller's".
possessor :: Grammar PlayerRef.PlayerRef
possessor = possessed holder

-- | "That player", known only as who held an object.
whomever :: Grammar PlayerRef.PlayerRef
whomever = whomeverAs "that player"

-- | 'whomever', in the words given.
whomeverAs :: String -> Grammar PlayerRef.PlayerRef
whomeverAs words_ =
  let named p = case p of
        PlayerRef.Relative _ -> Nothing
        _ -> Just words_
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.verbatim words_,
          Grammar.parse = \s t -> do
            p <- foldMap pure (Scope.whom s)
            literal <- foldMap pure (named p)
            ((), after, rest) <- Grammar.parse (Grammar.word literal) s t
            pure (p, after, rest),
          Grammar.render = \s p -> Monad.guard (Scope.whom s == Just p) *> foldMap (\literal -> [(Text.pack literal, s)]) (named p)
        }

-- | "The chosen player", whom the source chose as it entered (CR 607.2d).
chosenPlayer :: PlayerRef.PlayerRef
chosenPlayer = PlayerRef.ChosenPlayerOfBound Target.selfSlot (PlayerChoice.ChosenPlayer ChoiceOrdinal.First)

-- | The chosen player by name, whom "that player" is after it.
choosing :: Grammar PlayerRef.PlayerRef
choosing = noting (\p s -> s {Scope.whom = Just p, Scope.person = Nothing}) (Noun.having (Set.member Scope.Player) (Grammar.exactly "the chosen player" chosenPlayer))

-- | "Their", of the chosen player where that is whom "that player" names.
chosenTheir :: Grammar PlayerRef.PlayerRef
chosenTheir = Grammar.admitting (\s _ -> Scope.whom s == Just chosenPlayer) (Grammar.exactly "their" chosenPlayer)

-- | "They", the player named last (or who held the object named last), or
-- "those players each", the opponents just dealt damage; either takes a plural
-- verb.
severally :: Grammar PlayerRef.PlayerRef
severally =
  let opponents = PlayerRef.Relative PlayerRelation.Opponent
   in Grammar.choice
        [ Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot s -> Just s; _ -> Nothing) (they "they "),
          Grammar.admitting (\s _ -> Maybe.isNothing (Scope.person s)) (whomeverAs "they "),
          Grammar.embed PlayerRef.EachInSlot (\p -> case p of PlayerRef.EachInSlot s -> Just s; _ -> Nothing) (Grammar.after targetPlayers " each "),
          Grammar.admitting (\s _ -> Scope.whom s == Just opponents) (Grammar.exactly "those players each " opponents),
          -- "You and target opponent each".
          Grammar.embed
            (\slot -> PlayerRef.Together (you :| [PlayerRef.InSlot slot]))
            (\p -> case p of PlayerRef.Together (_ :| [PlayerRef.InSlot slot]) -> Just slot; _ -> Nothing)
            (Grammar.before "you and " (Grammar.after (Grammar.choice [targetPlayer, thatPlayer, defender]) " each "))
        ]

-- | "Defending player" (CR 508.5).
defender :: Grammar SlotName.SlotName
defender =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.starting ["defending player"],
      Grammar.parse = \s t -> do
        slot <- foldMap pure (Scope.defending s)
        ((), after, rest) <- Grammar.parse (Grammar.word "defending player") s t
        pure (slot, after {Scope.person = Just slot}, rest),
      Grammar.render = \s slot -> Monad.guard (Scope.defending s == Just slot) *> [(Text.pack "defending player", s {Scope.person = Just slot})]
    }

-- | What was exiled last, by the words given.
banished :: Bool -> [String] -> Grammar SlotName.SlotName
banished several_ literals =
  let held s = foldMap (\(slot, number) -> Monad.guard (number == several_) *> [slot]) (Scope.exiled s)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting literals,
          Grammar.parse = \s t -> do
            slot <- Attempt.each (held s)
            ((), after, rest) <- Grammar.parse (Grammar.choice (fmap Grammar.word literals)) s t
            pure (slot, reading slot after, rest),
          Grammar.render = \s slot -> Monad.guard (Foldable.elem slot (held s)) *> fmap (\w -> (Text.pack w, reading slot s)) literals
        }

-- | "The exiled card", taken from among others, some time ago.
culled :: Grammar SlotName.SlotName
culled =
  let worded s = Grammar.choice (foldMap (\(slot, many) -> [Grammar.exactly (if many then "the exiled cards" else "the exiled card") slot]) (Monad.guard (Maybe.isNothing (Scope.exiled s)) *> Scope.culled s))
   in noting reading Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the exiled card"], Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s slot -> Grammar.render (worded s) s slot}

-- | "Target creature and all other creatures with the same name as that
-- creature", "and each other creature that shares a color with it", which the
-- target is one of (CR 201.2).
namesakes :: Grammar ObjectRef.ObjectRef
namesakes =
  let -- What they share with the target.
      isAlike slot f = case f of
        Filter.Shares _ a -> a == Anchor.Bound Nothing slot
        _ -> False
      alike slot = List.partition (isAlike slot)
      -- What the target is as well is asked of both.
      asked s slot = foldMap (\t -> foldMap Noun.conjuncts (TargetSlot.filter t) <> (Monad.guard (TargetSlot.pool t == Pool.Creatures) *> [Filter.HasCardType CardType.Creature])) (Map.lookup slot (Scope.slots s))
      make s slot fs =
        let (shared, rest) = alike slot fs
         in if Foldable.all (\f -> Foldable.elem f (asked s slot)) rest
              then ObjectRef.EachMatching (Noun.conjunction (rest <> [Filter.Or (Filter.IsBound slot : shared)]))
              else ObjectRef.EachMatching (Filter.Or [Filter.IsBound slot, Noun.conjunction fs])
      others slot = Grammar.choice [Grammar.before " and all other " (alike_ slot Oracle.Filter.Plural), Grammar.before " and each other " (alike_ slot Oracle.Filter.Singular), Scope.rarely (Grammar.before " and other " (alike_ slot Oracle.Filter.Plural)), tokens slot]
      -- "And all tokens", none of which the target need be.
      tokens slot = Grammar.admitting (const (Foldable.elem Filter.IsToken)) (Grammar.before " and all " (fellow slot Oracle.Filter.Plural))
      alike_ slot number = Grammar.choice [Noun.phrase Noun.Permanent number, fellow slot number]
      -- "Creatures its controller controls with the same name as that creature".
      fellow slot number =
        let fellows = Filter.ControllerRelatesToBound PlayerRelation.You Hop.Itself slot
         in Grammar.partial
              (\((fs, ()), qs) -> Just (fs <> qs <> [fellows]))
              (\fs -> Monad.guard (Foldable.elem fellows fs) *> (let (qs, ks) = List.partition Noun.isQualifier (List.delete fellows fs) in Just ((ks, ()), qs)))
              (Grammar.both (Grammar.both (Noun.phrase Noun.Permanent number) (Grammar.choice [Grammar.word " that player controls", Scope.rarely (Grammar.word " its controller controls")])) (Noun.qualifiers Noun.Permanent number))
      target = Grammar.choice [targetPermanent Oracle.Filter.Singular, Grammar.admitting (const (/= Target.selfSlot)) that]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens target,
          Grammar.parse = \s t -> do
            (slot, named, rest) <- Grammar.parse target s t
            (fs, after, end) <- Grammar.parse (others slot) named rest
            Monad.guard (Foldable.any (isAlike slot) fs)
            let r = make after slot fs
            pure (r, gathering r after, end),
          Grammar.render = \s r -> do
            (slot, fs) <- case r of
              ObjectRef.EachMatching (Filter.Or [Filter.IsBound slot, f]) -> [(slot, Noun.conjuncts f)]
              ObjectRef.EachMatching f -> do
                c <- Noun.conjuncts f
                case c of
                  Filter.Or [Filter.IsBound slot, g] -> [(slot, List.delete c (Noun.conjuncts f) <> [g])]
                  _ -> []
              _ -> []
            (w, named) <- Grammar.render target s slot
            Monad.guard (Foldable.any (isAlike slot) fs)
            fmap (Bifunctor.bimap (w <>) (gathering r)) (Grammar.render (others slot) named fs)
        }

-- | "That creature", whichever of two events befell, or "the blocking creature",
-- the one that blocked.
jointly :: Grammar ObjectRef.ObjectRef
jointly =
  let -- The source's host and whichever creature it fought.
      both_ = ObjectRef.AllOf (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "thatBlockingOrBlockedCreature")) :| fmap ObjectRef.InSlot [Trigger.thatAttacker, Trigger.thatBlocker])
   in Grammar.choice [jointlyAs id, Grammar.admitting (\s _ -> Foldable.null (Scope.antecedent s) && Scope.joint s == [Trigger.thatAttacker, Trigger.thatBlocker]) (Grammar.exactly "both creatures" both_)]

-- | "That creature", the object named last or the one the source fought.
fought :: Grammar SlotName.SlotName
fought = Grammar.choice [that, Grammar.partial (\r -> case r of ObjectRef.InSlot slot -> Just slot; _ -> Nothing) (Just . ObjectRef.InSlot) (jointlyAs id)]

-- | 'jointly', given what its words are where they are possessive.
jointlyAs :: (String -> String) -> Grammar ObjectRef.ObjectRef
jointlyAs worded_ =
  let ref s = case fmap ObjectRef.InSlot (Scope.joint s) of
        a : b : rest -> [ObjectRef.AllOf (a :| (b : rest))]
        one -> one
      -- "It", where nothing else is.
      lone s = Foldable.length (Scope.joint s) > 1 && Foldable.null (Scope.antecedent s) && Maybe.isNothing (Scope.gathered s)
      called s = fmap (Text.pack . worded_) ("that creature" : (Monad.guard (lone s) *> ["it"]) <> (Monad.guard (Scope.joint s == [Trigger.thatBlocker]) *> ["the blocking creature"]) <> (Monad.guard (Foldable.length (Scope.joint s) > 1) *> ("the other creature" : fmap (("that " <>) . Text.unpack) (filter (/= Text.pack "creature") (Scope.called s)))))
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting (fmap worded_ ["that ", "the blocking creature", "the other creature", "it"]),
          Grammar.parse = \s t -> do
            r <- Attempt.each (ref s)
            rest <- foldMap (\literal -> Attempt.strip literal t) (called s)
            pure (r, s, rest),
          Grammar.render = \s r -> Monad.guard (Foldable.elem r (ref s)) *> fmap (\literal -> (literal, s)) (called s)
        }

-- | "Target player's".
possessed :: Grammar a -> Grammar a
possessed g = Grammar.after g "'s"

-- | You, whom an instruction may leave unsaid (CR 109.5).
you :: PlayerRef.PlayerRef
you = PlayerRef.Relative PlayerRelation.You

-- | Any player but you, whose verb is in the third person.
player :: Grammar PlayerRef.PlayerRef
player =
  Grammar.choice
    [ Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot s -> Just s; _ -> Nothing) (Grammar.choice [targetPlayer, thatPlayer, defender]),
      holder,
      whomever,
      exiler,
      choosing,
      -- "They" after these are not whoever was named before.
      noting (\_ s -> s {Scope.person = Nothing}) $
        Grammar.choice
          [ Grammar.exactly "enchanted player" (PlayerRef.PlayerHostOfBound Target.selfSlot),
            Grammar.exactly "each opponent" (PlayerRef.Relative PlayerRelation.Opponent),
            Scope.rarely (Grammar.exactly "each of your opponents" (PlayerRef.Relative PlayerRelation.Opponent)),
            Grammar.exactly "each player" (PlayerRef.Relative PlayerRelation.AnyPlayer),
            allied,
            voters,
            otherPlayers,
            otherOpponents,
            Grammar.embed PlayerRef.EachPlayerExcept (\p -> case p of PlayerRef.EachPlayerExcept s -> Just s; _ -> Nothing) (Grammar.before "each player other than " targetPlayer)
          ]
    ]

-- | "The exiled card's owner", of what another ability of the source exiled, said
-- as it leaves (CR 607.2a).
exiler :: Grammar PlayerRef.PlayerRef
exiler =
  noting (\_ s -> s {Scope.whom = Just (PlayerRef.OwnersOfExiledBy ExiledPile.OwnAbilities Target.selfSlot), Scope.person = Nothing}) $
    Grammar.admitting (\s _ -> Scope.permanent s && not (Scope.quoted s) && Scope.departed s == Just Target.selfSlot) (Grammar.exactly "the exiled card's owner" (PlayerRef.OwnersOfExiledBy ExiledPile.OwnAbilities Target.selfSlot))

-- | "Each friend" or "each foe", as each player was chosen to be.
allied :: Grammar PlayerRef.PlayerRef
allied =
  let named s = Grammar.choice (foldMap (\slot -> [Grammar.exactly "each friend" (PlayerRef.EachInSlot slot), Grammar.exactly "each foe" (PlayerRef.EachPlayerExcept slot)]) (Scope.friends s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["each "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s p -> Grammar.render (named s) s p}

-- | "Each opponent who voted for a choice you voted for", of the vote that
-- finished.
voters :: Grammar PlayerRef.PlayerRef
voters =
  let with = PlayerRef.EachInSlot Target.votedWithYouSlot
      agreed = "each opponent who voted for a choice you voted for"
   in Grammar.admitting (\s _ -> Scope.poll s == Just Scope.Finished) . Grammar.choice $
        [ Grammar.exactly agreed with,
          Grammar.exactly "each opponent who voted for a choice you didn't vote for" (PlayerRef.EachInSlot Target.votedOtherwiseSlot),
          Grammar.exactly ("you and " <> agreed) (PlayerRef.Together (you :| [with]))
        ]

-- | A separator after which a subject is said again.
apart :: String -> Grammar ()
apart = noting (\_ s -> s {Scope.trailing = False}) . Grammar.word

-- | An instruction whose objects later words may name, read both without a slot
-- for them and with one, where more is said.
-- 'Parun.Oracle.Syntax.Sentence.moded' drops the readings with a slot no words
-- read.
filling :: String -> (e -> Maybe SlotName.SlotName) -> (Maybe SlotName.SlotName -> e -> e) -> (SlotName.SlotName -> e -> Scope.Scope -> Scope.Scope) -> Grammar e -> Grammar e
filling name get set named g =
  let numbered = fmap (SlotName.MkSlotName . Text.pack) (name : fmap (\n -> name <> show n) [2 :: Integer ..])
      filled slot e s = named slot e s {Scope.filled = Set.insert slot (Scope.filled s)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (e, after, rest) <- Grammar.parse g s t
            let bound = do
                  Monad.guard (Text.length rest > 1 && Maybe.isNothing (get e))
                  slot <- take 1 (filter (\n -> Set.notMember n (Scope.filled after)) numbered)
                  let final = filled slot e after
                  [(set (Just slot) e, final {Scope.unread = Set.insert slot (Scope.unread final)}, rest)]
            Attempt.each ((e, after, rest) : bound),
          Grammar.render = \s e -> case get e of
            Nothing -> Grammar.render g s e
            Just slot -> fmap (fmap (filled slot e)) (Grammar.render g s (set Nothing e))
        }

-- | 'filling' of such instructions alone.
fillingSuch :: (e -> Bool) -> String -> (e -> Maybe SlotName.SlotName) -> (Maybe SlotName.SlotName -> e -> e) -> (SlotName.SlotName -> e -> Scope.Scope -> Scope.Scope) -> Grammar e -> Grammar e
fillingSuch such name get set named g =
  let whole = filling name (\e -> if such e then get e else Just (SlotName.MkSlotName Text.empty)) set named g
   in whole {Grammar.render = \s e -> Grammar.render (if such e then whole else g) s e}

-- | 'filling', where a later word asks by one of these phrases. Looking ahead for
-- them only saves reading every such instruction twice.
foretold :: [String] -> String -> (e -> Maybe SlotName.SlotName) -> (Maybe SlotName.SlotName -> e -> e) -> (SlotName.SlotName -> e -> Scope.Scope -> Scope.Scope) -> Grammar e -> Grammar e
foretold phrases name get set named g =
  let whole = filling name get set named g
      asked t = Foldable.any (\w -> Text.isInfixOf (Text.pack w) t) phrases
   in whole {Grammar.parse = \s t -> Grammar.parse (if asked t then whole else g) s t}
