{-# LANGUAGE Safe #-}

-- What an instruction is about: the source, target slots (CR 115), everything
-- of a description, and players.
module Parun.Oracle.Syntax.Reference where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Together as Together
import qualified Parun.Types.ZoneScope as ZoneScope

type Grammar = Grammar.Grammar Scope.Scope

-- | The word standing for the card's name, "this creature" and the like: what
-- 'Parun.Oracle.Normalise.selfReferences' leaves.
self :: String
self = "~"

-- | A slot's words, after which "it" names that slot.
naming :: Oracle.Filter.Number -> Grammar SlotName.SlotName -> Grammar SlotName.SlotName
naming number = noting (\slot s -> s {Scope.antecedent = [slot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = number == Oracle.Filter.Plural})

-- | Words after which no pronoun names anything.
forgetting :: Grammar a -> Grammar a
forgetting g =
  let forget s = s {Scope.antecedent = [], Scope.called = [], Scope.gathered = Nothing}
   in Grammar.MkGrammar
        { Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, forget after, rest)) (Grammar.parse g s t),
          Grammar.render = \s a -> fmap (fmap forget) (Grammar.render g s a)
        }

-- | Words after which the scope is changed as given.
noting :: (a -> Scope.Scope -> Scope.Scope) -> Grammar a -> Grammar a
noting named g =
  Grammar.MkGrammar
    { Grammar.parse = \s t -> fmap (\(slot, after, rest) -> (slot, named slot after, rest)) (Grammar.parse g s t),
      Grammar.render = \s slot -> fmap (fmap (named slot)) (Grammar.render g s slot)
    }

-- | The source by name.
source :: Grammar SlotName.SlotName
source = naming Oracle.Filter.Singular (Grammar.exactly self Target.selfSlot)

-- | "It", or another word for the object named last (CR 608.2c).
pronoun :: String -> Grammar SlotName.SlotName
pronoun = anaphor Oracle.Filter.Singular

-- | "That creature", or "that" and what the object was described as.
that :: Grammar SlotName.SlotName
that =
  let named s = fmap (\noun -> pronoun ("that " <> Text.unpack noun)) (ListUtils.nubOrd (Text.pack "creature" : Scope.called s))
   in Grammar.MkGrammar
        { Grammar.parse = \s t -> Foldable.concatMap (\g -> Grammar.parse g s t) (named s),
          Grammar.render = \s slot -> Foldable.concatMap (\g -> Grammar.render g s slot) (named s)
        }

-- | "Them", or another word for the objects named last.
pronouns :: String -> Grammar SlotName.SlotName
pronouns = anaphor Oracle.Filter.Plural

anaphor :: Oracle.Filter.Number -> String -> Grammar SlotName.SlotName
anaphor number literal =
  Grammar.MkGrammar
    { Grammar.parse = \s t -> do
        Monad.guard (Scope.plural s == (number == Oracle.Filter.Plural) && (number == Oracle.Filter.Singular || Maybe.isNothing (Scope.gathered s)))
        slot <- Scope.antecedent s
        ((), after, rest) <- Grammar.parse (Grammar.word literal) s t
        pure (slot, after, rest),
      Grammar.render = \s slot -> Monad.guard (Foldable.elem slot (Scope.antecedent s) && Scope.plural s == (number == Oracle.Filter.Plural) && (number == Oracle.Filter.Singular || Maybe.isNothing (Scope.gathered s))) *> [(Text.pack literal, s)]
    }

-- | Words announcing a target slot (CR 601.2c). Each slot is announced once, and
-- takes the next name the scope supplies.
announced :: Grammar TargetSlot.TargetSlot -> Grammar SlotName.SlotName
announced g =
  Grammar.MkGrammar
    { Grammar.parse = \s t -> do
        (slot, after, rest) <- Grammar.parse g s t
        (name, names) <- foldMap pure (List.uncons (Scope.supply after))
        pure (name, after {Scope.slots = Map.insert name slot (Scope.slots after), Scope.supply = names}, rest),
      Grammar.render = \s name -> do
        slot <- foldMap pure (Map.lookup name (Scope.slots s))
        Grammar.render g s {Scope.slots = Map.delete name (Scope.slots s)} slot
    }

-- | A target slot of the pool and filter given, with how many it takes before the
-- word "target": "target", "up to two target".
counted :: Oracle.Filter.Number -> Grammar (Pool.Pool, Maybe Noun.Conjunct) -> Grammar (Pool.Pool, Maybe Noun.Conjunct) -> Grammar TargetSlot.TargetSlot
counted number plain others =
  let slot (count, (pool, f)) = (TargetSlot.required pool f) {TargetSlot.count = SlotCount.Printed count}
      match t = case TargetSlot.count t of
        SlotCount.Printed count -> Just (count, (TargetSlot.pool t, TargetSlot.filter t))
        _ -> Nothing
      several =
        Grammar.embed
          (\n -> TargetCount.MkTargetCount {TargetCount.least = Integer.toNaturalSaturating n, TargetCount.most = Just (Integer.toNaturalSaturating n)})
          (fmap toInteger . TargetCount.most)
          Number.several
      upTo = Grammar.before "up to " (Grammar.embed (TargetCount.upTo . Integer.toNaturalSaturating) (fmap toInteger . TargetCount.most) Number.several)
      described counts = Grammar.choice [Grammar.both (Grammar.after counts " target ") plain, Grammar.both (Grammar.after counts " other target ") others]
   in Grammar.embed slot match $ case number of
        Oracle.Filter.Singular ->
          Grammar.choice
            [ Grammar.both (Grammar.exactly "target " TargetCount.one) plain,
              Grammar.both (Grammar.exactly "another target " TargetCount.one) others,
              described (Grammar.exactly "up to one" (TargetCount.upTo 1))
            ]
        Oracle.Filter.Plural ->
          Grammar.choice
            [ described several,
              described upTo,
              described (Grammar.exactly "any number of" TargetCount.anyNumber)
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
        Just (pool, if Foldable.null rest then Nothing else Just (Noun.conjunction rest))
      match (p, f) = Monad.guard (p == pool) *> Just (implied <> foldMap Noun.conjuncts f)
   in (make, match)

-- | Creatures by a creature type alone, "target Goblin". What has one but is no
-- creature is a kindred permanent (CR 308.1), so some cards write this pool.
creatures :: Pooling
creatures =
  let typed f = case f of
        Filter.Or fs -> Foldable.all typed fs
        Filter.HasSubtype s -> Maybe.isJust (Subtype.creatureTypeWord s)
        _ -> False
      creature = Filter.HasCardType CardType.Creature
      whole p = Monad.mfilter (\fs -> Foldable.any typed fs && Foldable.notElem creature fs) (Just p)
   in ( fmap (\fs -> (Pool.Creatures, Just (Noun.conjunction fs))) . whole,
        \(p, f) -> Monad.guard (p == Pool.Creatures) *> whole (foldMap Noun.conjuncts f)
      )

-- | The conjuncts with "other" among them, whose word a determiner says: other
-- than the target named last, or than the source or what became of it.
other :: Grammar [Noun.Conjunct] -> Grammar [Noun.Conjunct]
other g =
  let others s =
        let bound = filter (/= Target.selfSlot) (Scope.antecedent s)
            -- What the source has become is another object (CR 400.7).
            unmoved = Foldable.notElem Target.selfSlot (Scope.antecedent s) || Foldable.null bound
            itself = Monad.guard (Scope.permanent s && unmoved && Foldable.all (\slot -> Foldable.elem slot [Target.becameSlot, Trigger.attackingCreature]) bound) *> [Filter.IsSource]
         in fmap Filter.Not (fmap Filter.IsBound bound <> itself)
   in Grammar.MkGrammar
        { Grammar.parse = \s t -> do
            isOther <- others s
            (fs, after, rest) <- Grammar.parse g s t
            pure (isOther : fs, after, rest),
          Grammar.render = \s fs -> do
            isOther <- filter (\f -> Foldable.elem f fs) (others s)
            Grammar.render g s (List.delete isOther fs)
        }

-- | A target permanent.
targetPermanent :: Oracle.Filter.Number -> Grammar SlotName.SlotName
targetPermanent number =
  let creature = [Filter.HasCardType CardType.Creature]
      described = Grammar.partials [pooled Pool.Creatures creature, pooled Pool.Permanents [], creatures]
      phrase = Noun.phrase Noun.Permanent number
   in naming number (announced (counted number (described phrase) (described (other phrase))))

-- | What an Aura enchants (CR 702.5a), a target slot without "target".
enchantable :: Grammar TargetSlot.TargetSlot
enchantable =
  let creature = [Filter.HasCardType CardType.Creature]
      g = Noun.phrase Noun.Permanent Oracle.Filter.Singular
   in Grammar.embed
        (uncurry TargetSlot.required)
        (\t -> Just (TargetSlot.pool t, TargetSlot.filter t))
        ( Grammar.choice
            [ Grammar.partials [pooled Pool.Creatures creature, pooled Pool.Permanents [], creatures] g,
              Grammar.exactly "player" (Pool.Players, Nothing)
            ]
        )

-- | A target spell (CR 115.1a).
targetSpell :: Grammar SlotName.SlotName
targetSpell =
  let phrase = Noun.phrase Noun.Spell Oracle.Filter.Singular
      described = Grammar.partials [pooled Pool.Spells []]
   in naming Oracle.Filter.Singular . announced $ counted Oracle.Filter.Singular (described phrase) (described (other phrase))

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
   in targetCardFrom relation together place number

-- | A target card in such graveyards, with the words saying where.
targetCardFrom :: PlayerRelation.PlayerRelation -> Maybe Together.Together -> String -> Oracle.Filter.Number -> Grammar SlotName.SlotName
targetCardFrom relation together place number =
  let phrase = Noun.phrase Noun.Card number
      grouped t = if TargetSlot.together t == together then Just t {TargetSlot.together = Nothing} else Nothing
      described g = Grammar.after (Grammar.partials [pooled (Pool.CardsInGraveyard (ZoneScope.Scoped (PlayerScope.Related relation))) []] g) place
   in naming number . announced . Grammar.embed (\t -> t {TargetSlot.together = together}) grouped $ counted number (described phrase) (described (other phrase))

-- | A target player (CR 115.1).
targetPlayer :: Grammar SlotName.SlotName
targetPlayer =
  let opponent = Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent)
   in noting (\slot s -> s {Scope.person = Just slot}) $
        announced
          ( Grammar.choice
              [ Grammar.exactly "target player" (TargetSlot.required Pool.Players Nothing),
                Grammar.exactly "target opponent" (TargetSlot.required Pool.Players (Just opponent))
              ]
          )

-- | What damage alone may target (CR 115.4).
targetDamaged :: Grammar SlotName.SlotName
targetDamaged =
  naming Oracle.Filter.Singular $
    announced
      ( Grammar.choice
          [ Grammar.exactly "any target" (TargetSlot.required Pool.AnyTarget Nothing),
            Grammar.exactly "target player or planeswalker" (TargetSlot.required Pool.PlayersAndPlaneswalkers Nothing)
          ]
      )

inSlot :: Grammar SlotName.SlotName -> Grammar ObjectRef.ObjectRef
inSlot = Grammar.embed ObjectRef.InSlot (\r -> case r of ObjectRef.InSlot s -> Just s; _ -> Nothing)

gathering :: ObjectRef.ObjectRef -> Scope.Scope -> Scope.Scope
gathering r s = case r of
  ObjectRef.EachMatching f -> s {Scope.gathered = Just f}
  _ -> s

-- | The permanents a description last took in, by the words given.
gathered :: [String] -> Grammar ObjectRef.ObjectRef
gathered literals =
  let asked f = Foldable.elem (Filter.HasCardType CardType.Creature) (Noun.conjuncts f)
      phrasings f = fmap Text.pack (filter (\w -> w /= "those creatures" || asked f) literals)
   in Grammar.MkGrammar
        { Grammar.parse = \s t -> do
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
     in Grammar.embed
          ObjectRef.EachMatching
          (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing)
          ( Noun.filtered
              ( Grammar.choice
                  [ Grammar.before (determiner <> "other ") (other phrase),
                    Grammar.before determiner phrase
                  ]
              )
          )

-- | The permanent the source is attached to (CR 303.4b, CR 301.5a).
host :: Grammar ObjectRef.ObjectRef
host =
  let nouns = fmap Text.pack ["creature", "permanent", "land", "artifact", "enchantment", "planeswalker"]
      phrasings = (<>) <$> fmap Text.pack ["enchanted ", "equipped ", "fortified "] <*> nouns
      ref = ObjectRef.EachMatching Filter.IsHostOfSource
   in Grammar.MkGrammar
        { Grammar.parse = Grammar.parse (Grammar.spelled (fmap (\w -> (w, ref)) phrasings)),
          Grammar.render = \s r -> Monad.guard (r == ref) *> fmap (\w -> (w, s)) (filter (\w -> Foldable.elem w phrasings) (Scope.host s))
        }

-- | One permanent, or each of several in the singular, as a verb's object.
object :: Grammar ObjectRef.ObjectRef
object =
  Grammar.choice
    [ inSlot (Grammar.choice [source, pronoun "it", that, pronouns "them", pronouns "those creatures", targetPermanent Oracle.Filter.Singular, targetPermanent Oracle.Filter.Plural]),
      host
    ]

-- | What each counter an instruction puts goes on: each of several is said so.
bearer :: Grammar ObjectRef.ObjectRef
bearer =
  Grammar.choice
    [ inSlot (Grammar.choice [source, pronoun "it", that, pronouns "each of them", targetPermanent Oracle.Filter.Singular, Grammar.before "each of " (targetPermanent Oracle.Filter.Plural)]),
      host,
      every "each " Oracle.Filter.Singular
    ]

-- | The permanents an instruction to all of them names.
objects :: Grammar ObjectRef.ObjectRef
objects = Grammar.choice [object, gathered ["them", "those creatures"], every "all " Oracle.Filter.Plural, every "each " Oracle.Filter.Singular]

-- | What a sentence says something of, with its number, which its verb agrees
-- with: "target creature" gets, "creatures you control" get.
subject :: Oracle.Filter.Number -> Grammar ObjectRef.ObjectRef
subject number = case number of
  Oracle.Filter.Singular ->
    Grammar.choice
      [ inSlot (Grammar.choice [source, pronoun "it", that, targetPermanent number]),
        host,
        every "each " number,
        inSlot (pronouns "each of them")
      ]
  Oracle.Filter.Plural ->
    Grammar.choice
      [ inSlot (Grammar.after (Grammar.choice [targetPermanent number, pronouns "they"]) " each"),
        inSlot (Grammar.choice [pronouns "they", pronouns "those creatures"]),
        gathered ["they", "those creatures"],
        every "" number,
        every "all " number
      ]

-- | What damage is dealt to (CR 120.1).
damaged :: Grammar ObjectRef.ObjectRef
damaged =
  let players relation = ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative relation) Nothing Nothing)
   in Grammar.choice
        [ inSlot targetDamaged,
          inSlot (Grammar.choice [targetPlayer, pronoun "it", that, targetPermanent Oracle.Filter.Singular, thatPlayer]),
          eachOf,
          Grammar.exactly "each opponent" (players PlayerRelation.Opponent),
          Grammar.exactly "each player" (players PlayerRelation.AnyPlayer),
          Grammar.exactly "you" (ObjectRef.InSlot Target.youSlot),
          every "each " Oracle.Filter.Singular
        ]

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
-- is read and not written, since nothing here knows them for one.
thatPlayer :: Grammar SlotName.SlotName
thatPlayer =
  Grammar.MkGrammar
    { Grammar.parse = \s t -> do
        slot <- foldMap pure (Scope.person s)
        ((), after, rest) <- Grammar.parse (Grammar.choice (fmap Grammar.word ["that player", "that opponent"])) s t
        pure (slot, after, rest),
      Grammar.render = \s slot -> Monad.guard (Scope.person s == Just slot) *> [(Text.pack "that player", s)]
    }

-- | You, whom an instruction may leave unsaid (CR 109.5).
you :: PlayerRef.PlayerRef
you = PlayerRef.Relative PlayerRelation.You

-- | Any player but you, whose verb is in the third person.
player :: Grammar PlayerRef.PlayerRef
player =
  Grammar.choice
    [ Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot s -> Just s; _ -> Nothing) (Grammar.choice [targetPlayer, thatPlayer]),
      Grammar.exactly "each opponent" (PlayerRef.Relative PlayerRelation.Opponent),
      Grammar.exactly "each player" (PlayerRef.Relative PlayerRelation.AnyPlayer)
    ]
