{-# LANGUAGE Safe #-}

-- What an ability's words have named so far, which later words may refer back
-- to (CR 608.2c) and which its target slots are read off (CR 601.2c).
module Parun.Oracle.Syntax.Scope where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TargetSlot as TargetSlot

-- | What a permanent chose as it entered, which "the chosen ..." names in its
-- other abilities (CR 607.2d).
data Choice
  = Color
  | -- | Up to several of them, "a chosen color".
    Colors
  | Subtype SubtypeFamily.SubtypeFamily
  | CardType
  | CardName
  | Player
  | Number
  | -- | A permanent, "the chosen creature".
    Object
  | -- | Odd or even, "the chosen quality" of a number.
    Parity
  | -- | A letter, which a name may begin with.
    Letter
  | -- | One of these by each player, "a type chosen this way" (CR 608.2d).
    Every SubtypeFamily.SubtypeFamily
  | -- | One of the words given, in order, each naming abilities (CR 614.12c).
    Word [Text.Text]
  deriving (Eq, Ord, Show)

-- | What was done with the cards of a pile, which the words after say was done
-- "this way".
data Act
  = Looked
  | Revealed
  | Exiled
  | Milled
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | What the rest of a card's text has of the cards it exiles face down (CR
-- 406.3): nothing to say you may not look at them, or that you may not.
data Veil
  = Bare
  | Unseen
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | Cards of a library looked at (CR 701.20e), revealed or exiled, which "the
-- rest" are, some being taken from among them.
data Pile = MkPile
  { cards :: SlotName.SlotName,
    act :: Act,
    whose :: PlayerRef.PlayerRef,
    -- | How many are left, where the words say.
    left :: Maybe Integer,
    -- | Whether any has been taken, so that there is a rest.
    parted :: Bool,
    -- | What the cards went on until one was found of, "that card" then being
    -- the one, or what all were taken of.
    sought :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Whether that is said of several cards.
    several :: Bool,
    -- | What holds the cards revealed out of it to be put into a hand.
    taken :: Maybe SlotName.SlotName,
    -- | Whether an instruction that may not have been carried out made the pile,
    -- so that what more is said of it is said of having done so.
    contingent :: Bool,
    -- | Whether it was exiled face down, so that what is asked of a card in it is
    -- as it was before that
    -- (docs/decisions/whether-a-card-exiled-face-down-still-has-its-mana-value.md).
    veiled :: Bool
  }
  deriving (Eq, Ord, Show)

-- | What an instruction did, which later words say was done "this way".
data Deed = MkDeed
  { -- | The words for having done it: "destroyed".
    participles :: [Text.Text],
    -- | What holds what it was done to.
    done :: SlotName.SlotName,
    -- | Whether that is asked of as it was before it moved.
    reading :: BoundReading.BoundReading,
    -- | Whether they are cards, not permanents.
    carded :: Bool,
    -- | What the instruction said each of them was.
    already :: [Filter.Filter Keyword.Keyword],
    -- | What the words for it say of each besides: that it was put into a
    -- graveyard.
    besides :: [Filter.Filter Keyword.Keyword],
    -- | The one thing it was done to, which "it" is.
    subject :: Maybe SlotName.SlotName,
    -- | Who did it, where the words said.
    by :: Maybe PlayerRef.PlayerRef,
    -- | Whether they are cards out of a graveyard, whose power is what it last
    -- was there.
    exhumed :: Bool
  }
  deriving (Eq, Ord, Show)

-- | A hand revealed or looked at (CR 701.20a), which "it" is after "you choose a
-- card from".
data Hand = MkHand
  { -- | What holds its cards.
    shownIn :: SlotName.SlotName,
    -- | Whose it is.
    holder :: PlayerRef.PlayerRef,
    -- | Whether it was all of them, "it", or some, "them".
    entire :: Bool,
    -- | Whether it was looked at, after which "choose" needs no "you".
    lookedAt :: Bool
  }
  deriving (Eq, Ord, Show)

-- | What a player other than you chose among permanents, or each of several did
-- (CR 608.2d).
data Election = MkElection
  { -- | What holds it.
    elected :: [SlotName.SlotName],
    -- | What each was chosen as.
    electing :: [Filter.Filter Keyword.Keyword],
    -- | "The rest", those not chosen.
    passed :: Filter.Filter Keyword.Keyword,
    -- | Whether that is several.
    manifold :: Bool
  }
  deriving (Eq, Ord, Show)

-- | Whether the slot of an X the sentence does not define holds a number (CR
-- 107.3).
data Known
  = -- | Nothing told of one.
    Unknown
  | -- | The one paid as the ability resolves, after its targets were chosen.
    Paid
  | -- | The one announced, for the source or the ability (CR 601.2b, CR 107.3m).
    Announced
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | What chance decided last, each in the slot holding what came of it.
data Chance
  = -- | A clash, won or not (CR 701.30d).
    Clash SlotName.SlotName
  | -- | A coin, the flip won or not (CR 705.2).
    Coin SlotName.SlotName
  | -- | Several coins, how many of the flips were won.
    Coins SlotName.SlotName
  | -- | A die, by its result (CR 706.2).
    Die SlotName.SlotName
  | -- | Two dice, one result chosen, and the other (CR 706.4).
    Dice SlotName.SlotName SlotName.SlotName
  | -- | Two dice, each result on its own (CR 706.4).
    Pair SlotName.SlotName SlotName.SlotName
  | -- | Several dice, how many different results came up (CR 706.4).
    Different SlotName.SlotName
  deriving (Eq, Ord, Show)

-- | What was voted on last (CR 701.38b), whose votes the words after ask for.
data Poll
  = -- | Words, each a slot holding its votes.
    Words [SlotName.SlotName]
  | -- | Objects, those with the most votes in the slot, and what each is called.
    Objects SlotName.SlotName [Text.Text]
  | -- | Players, whose votes the slot holds.
    Players SlotName.SlotName
  | -- | Whatever the vote was that the ability triggered on the end of.
    Finished
  deriving (Eq, Ord, Show)

-- | The grammar of numbers, which descriptions both hold and are held by. Any two
-- are one.
newtype Amounts = MkAmounts (Grammar.Grammar Scope Quantity.Quantity)

instance Eq Amounts where
  _ == _ = True

instance Ord Amounts where
  compare _ _ = EQ

instance Show Amounts where
  show _ = "MkAmounts"

data Scope = MkScope
  { -- | Whether to read, after what the words mean, the other ways card data has
    -- of writing it, some of which are not quite the same.
    lax :: Bool,
    -- | Parsing, the target slots announced so far. Rendering, those not yet
    -- announced.
    slots :: Map.Map SlotName.SlotName TargetSlot.TargetSlot,
    -- | Parsing, the names the next target slots take, in the order the text
    -- announces them. They mean nothing and are never printed.
    supply :: [SlotName.SlotName],
    -- | What "it" may name: the object named last, which a trigger's own source
    -- is under two names.
    antecedent :: [SlotName.SlotName],
    -- | The object a trigger's event befell, which "that creature" names again
    -- once the source has been named, never being the source.
    befallen :: [SlotName.SlotName],
    -- | What the object that left was as it last existed (CR 603.10a), whose
    -- power and controller are asked, not those of the card it became.
    departed :: Maybe SlotName.SlotName,
    -- | Whether an X was announced (CR 601.2b), so that no one chooses it later.
    announced :: Bool,
    -- | Whether an X that nothing defines has a number by now.
    known :: Known,
    -- | What "that" may call the antecedent besides a creature, by how it was
    -- described: "that Hero".
    called :: [Text.Text],
    -- | What "that" may call a slot by a description of two kinds: "that creature
    -- or planeswalker".
    titles :: Map.Map SlotName.SlotName Text.Text,
    -- | What a trigger's event says its object is: its card types and subtypes.
    kindred :: [Filter.Filter Keyword.Keyword],
    -- | The permanents a description last took in, which are "them" until
    -- another object is named.
    gathered :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Whether the permanent the source is attached to was named, which "it" and
    -- "that creature" are for as long as nothing else is the antecedent.
    housed :: Bool,
    -- | Whether the antecedent is several objects, which are "them".
    plural :: Bool,
    -- | Whom "that player" names: the player named last.
    person :: Maybe SlotName.SlotName,
    -- | Whom "that player" names where no slot holds them: who controlled or
    -- owned the object named last.
    whom :: Maybe PlayerRef.PlayerRef,
    -- | Whom "defending player" names: the player an attack was declared on.
    defending :: Maybe SlotName.SlotName,
    -- | Whom "that attacking player" names: the player whose attack it was.
    aggressor :: Maybe SlotName.SlotName,
    -- | The creatures "that creature" may be, whichever of a trigger's events
    -- befell (CR 603.1b): the one the source blocked or the one that blocked it.
    joint :: [SlotName.SlotName],
    -- | What each of two targets chosen together is called: "the creature you
    -- control" and "the creature you don't control".
    worded :: [([Text.Text], SlotName.SlotName)],
    -- | What an instruction was done to, by the words for that: "the card
    -- returned this way".
    gone :: [([Text.Text], SlotName.SlotName)],
    -- | What counters were put on by an instruction, and one of them with its
    -- article: "a +1/+1 counter".
    laden :: Maybe (SlotName.SlotName, Text.Text),
    -- | What an "if" asked whether there was one of among what one thing was done
    -- to, which "that card's" and "its" then are of.
    sifted :: Maybe (Count.Count Quantity.Quantity),
    -- | The target slots announced so far, in order.
    targeted :: [SlotName.SlotName],
    -- | Those of them that hold a spell.
    spells :: [SlotName.SlotName],
    -- | What the sentence says X is (CR 107.3i). Nothing where it says nothing,
    -- so that X is the one announced.
    defined :: Maybe Quantity.Quantity,
    -- | Whether the last instruction changed the object named last, so that "and"
    -- may go on to say more of it with no subject.
    trailing :: Bool,
    -- | Whether an activation cost is being read, whose number announced is X, as
    -- the engine has it of an activated ability alone.
    activating :: Bool,
    -- | Whether another ability of the card is about the tokens this one creates,
    -- which the link between them says and no sentence does (CR 607.2c).
    tokened :: Bool,
    -- | Whether a triggered ability is speaking, whose first "if" is its own (CR
    -- 603.4).
    responding :: Bool,
    -- | Whether the source was the last said to deal damage, or named by an "if" of
    -- the spell it is, so that "it" dealing damage is it whatever else was named:
    -- "if ~ was kicked, it deals 2 damage".
    spoken :: Bool,
    -- | Whether a sentence before this one said what its X is, which another X is
    -- then too, so that it is none announced.
    spent :: Bool,
    -- | Whether "add {G} or {W}" is a mode for each kind, not a choice made as
    -- the mana is added.
    modes :: Bool,
    -- | Which kind of mana to take of an "or" of so many, one mode for each.
    picked :: Maybe (Natural.Natural, Natural.Natural),
    -- | Rendering, the mana each mode of such an "or" adds.
    offered :: [[ManaProduction.ManaProduction]],
    -- | Whether a permanent's own ability is speaking, whose "other" is any but
    -- it. A spell has no other.
    permanent :: Bool,
    -- | Rendering, what the words call the permanent the source is attached to:
    -- "enchanted creature". None for a source that attaches to nothing.
    host :: [Text.Text],
    -- | What the source is, by its type line: a creature "dies" (CR 700.4), and
    -- "~ or another Ally", said of an Ally, is any of them.
    kinds :: Set.Set (Filter.Filter Keyword.Keyword),
    -- | The source's text from after each "named" or its like, its own case kept, which names
    -- are read out of.
    cited :: [Text.Text],
    -- | The keywords printed above the source's backup ability (CR 702.165a).
    above :: Set.Set Keyword.Keyword,
    -- | The keywords the source has whose cost its other words ask about by their
    -- name alone (CR 607.2i): multikicker and teamwork.
    offers :: Set.Set Keyword.Keyword,
    -- | Whether the source has overload, so that what it says is said again with
    -- "each" for "target" (CR 702.96a).
    overloaded :: Bool,
    -- | What an optional additional cost, once paid, leaves bound for "~'s
    -- additional cost was paid" to ask of (CR 607.2i).
    extra :: Maybe SlotName.SlotName,
    -- | The mana the source may be cast for in place of its mana cost, which "the
    -- {1}{B} cost was paid" asks of (CR 118.9).
    substitute :: Maybe ManaCost.ManaCost,
    -- | What the one permanent sacrificed to pay the cost may be called: "the
    -- sacrificed creature". None where the cost sacrifices none, or several.
    victim :: [Text.Text],
    -- | Whether what was paid discarded one card, "the discarded card" (CR
    -- 608.2h).
    discarding :: Bool,
    -- | What else a cost was paid with, by its words: "the revealed card".
    yielded :: [(Text.Text, SlotName.SlotName)],
    -- | Whether what was paid exiled a card, which "the exiled card" then is (CR
    -- 400.7j).
    banishing :: Bool,
    -- | Whether it is said of an opening hand, before the first turn (CR 103.6).
    opening :: Bool,
    -- | Whether you may look at what the source exiles face down.
    veil :: Veil,
    -- | What the source chose as it entered, but for a choice of several.
    choices :: Set.Set Choice,
    -- | What this ability has had chosen as it resolves (CR 608.2d), which "that
    -- color" names. Of 'choices' too, for as long as the ability is read.
    settled :: Set.Set Choice,
    -- | The hand revealed or looked at last.
    hand :: Maybe Hand,
    -- | What a sentence says is of your choice before anything chooses it (CR
    -- 608.2d): "creatures of the creature type of your choice".
    demanded :: Maybe Choice,
    -- | The one card revealed or chosen from a hand last, which "that card" is
    -- whatever else has been named since, and whose hand it is in.
    exposed :: Maybe (SlotName.SlotName, PlayerRef.PlayerRef),
    -- | What chance decided last.
    chance :: Maybe Chance,
    -- | What "that much" and "that many" are: the amount of the event that
    -- triggered, or how many an instruction moved or said.
    much :: Maybe Quantity.Quantity,
    -- | What an instruction or a cost before is asked the number of: "card
    -- discarded", in both numbers, which "this way" follows. What is not
    -- counted, life, has no plural.
    tallies :: [((Text.Text, Text.Text), Quantity.Quantity)],
    -- | What "the difference" is, after a condition that one number is less than
    -- another.
    difference :: Maybe Quantity.Quantity,
    -- | Which way every half is rounded (CR 107.1a), where a sentence after them
    -- says it of each: "round up each time".
    rounding :: Maybe Rounding.Rounding,
    -- | What the amount of the event that triggered is of, by the words for one of
    -- it, for the number of it and for the whole amount: "1 life you lost".
    brought :: [(Counted, Text.Text)],
    -- | What the instructions before did, the last first.
    deeds :: [Deed],
    -- | What X is where the event that triggered says so and nothing later does:
    -- the X of the spell it cast (CR 107.3e).
    variable :: Maybe Quantity.Quantity,
    -- | The cards looked at last.
    pile :: Maybe Pile,
    -- | The cards exiled face down, and whether they are several.
    hidden :: Maybe (SlotName.SlotName, Bool),
    -- | Whether the sentence before looked at them only if a cost was paid, so
    -- that the next instruction, being of them, is of that sentence.
    lent :: Bool,
    -- | What was voted on last.
    poll :: Maybe Poll,
    -- | The cards "revealed this way".
    shown :: Maybe SlotName.SlotName,
    -- | What the object named last is, which a quoted ability said to be its own
    -- is an ability of.
    bearer :: Set.Set (Filter.Filter Keyword.Keyword),
    -- | In a quoted ability, the object granting it, which it calls by name (CR
    -- 201.5a). None in one a token is created with.
    granter :: Maybe SlotName.SlotName,
    -- | In a quoted ability, the card the words around it exiled, which is "the
    -- exiled card" in it.
    outcast :: Maybe SlotName.SlotName,
    -- | What reads and writes a number, if anything does.
    amounts :: Amounts,
    -- | Whether a number may be worked out before the instruction read.
    reckoning :: Bool,
    -- | The numbers worked out so, and the slots they are in, the last first.
    reckoned :: [(SlotName.SlotName, Quantity.Quantity)],
    -- | In a target slot's description, what a number in it is, which the slot holds
    -- (CR 601.2c), if it holds anything. None outside one.
    limit :: Maybe (Maybe Quantity.Quantity),
    -- | The players a target slot is announced once for each of (CR 601.2c): "for
    -- each opponent".
    apiece :: Maybe PlayerSlot.PlayerSlot,
    -- | The target card put onto the battlefield last, which "that card" and "its"
    -- still name and "it" does not (CR 400.7).
    risen :: Maybe SlotName.SlotName,
    -- | What was exiled last, in the slot holding it since, and whether it is
    -- several: "that card", where "it" is what it was before.
    exiled :: Maybe (SlotName.SlotName, Bool),
    -- | What was exiled out of the cards looked at or off a library last, which
    -- "the exiled card" is whatever has been done with the rest since, and
    -- whether it is several.
    culled :: Maybe (SlotName.SlotName, Bool),
    -- | The names in the source's spellbook, which its text does not say.
    spellbook :: [CardName.CardName],
    -- | The cards the source specializes into, which its text does not say.
    forms :: Map.Map Color.Color CardName.CardName,
    -- | The slot of the cards sought or conjured last, not onto the battlefield.
    loosed :: Maybe SlotName.SlotName,
    -- | What an instruction moved without holding it since, so that the slot is of
    -- what it was before (CR 400.7).
    moved :: Set.Set SlotName.SlotName,
    -- | What a meld card's text melds a pair into (CR 713.1b), which the text
    -- only names.
    melded :: Maybe Card.Card,
    -- | The permanent a condition asked for with the source, as a meld pair.
    paired :: Maybe (Filter.Filter Keyword.Keyword),
    -- | The slot of the card in a graveyard targeted last, and whether that is
    -- yours.
    interred :: Maybe (SlotName.SlotName, Bool),
    -- | The slot of what was exiled last where the instruction bound no name to
    -- it since, so that no words after may say what became of it.
    adrift :: Maybe SlotName.SlotName,
    -- | The slot of what was put onto the battlefield last.
    arrived :: Maybe SlotName.SlotName,
    -- | Whether an instruction made a token, than which "other tokens" are.
    minted :: Bool,
    -- | The slots the instructions so far put objects in.
    filled :: Set.Set SlotName.SlotName,
    -- | Those no words have read yet. An ability that leaves one unread is read
    -- without it.
    unread :: Set.Set SlotName.SlotName,
    -- | Those that only an ability of its own, "when" that was done "this way",
    -- asks of (CR 603.12), so that the clause filling them need not.
    awaited :: Set.Set SlotName.SlotName,
    -- | The source's name, which card data calls an emblem of its by, though it
    -- has none (CR 114.3).
    title :: Text.Text,
    -- | The slot of the player or planeswalker targeted last.
    struck :: Maybe SlotName.SlotName,
    -- | The slot of how much of the damage an instruction dealt was excess (CR
    -- 120.10).
    excess :: Maybe SlotName.SlotName,
    -- | The slot of the number a boon's words call "the noted number".
    noted :: Maybe SlotName.SlotName,
    -- | Whether the words are quoted, so that a quotation in them is in other
    -- marks.
    quoted :: Bool,
    -- | The slot of the creature targeted last.
    creature :: Maybe SlotName.SlotName,
    -- | The counters an "if" asked the number of last, and what they are on:
    -- "those counters".
    numbered :: Maybe (SlotName.SlotName, CounterKind.CounterKind Keyword.Keyword),
    -- | What a permanent is one of that a condition says there is exactly one of.
    lone :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Whom "they control" names in what a player chooses, and after it.
    chooser :: Maybe SlotName.SlotName,
    -- | "The first player" and "the second player", the one who chose a target and
    -- the one targeted.
    ranked :: Maybe (SlotName.SlotName, SlotName.SlotName),
    -- | Two targets one player controls, whom "that player" and "their controller"
    -- then are.
    fellows :: Maybe (SlotName.SlotName, SlotName.SlotName),
    -- | The slot of the players chosen as friends, "each foe" being any other.
    friends :: Maybe SlotName.SlotName,
    -- | What a player other than you chose last.
    election :: Maybe Election,
    -- | Rendering, the text in lower case where only a wording in it is wanted.
    wanted :: Maybe Text.Text,
    -- | Rendering, the text in lower case where a wording with a clause it does not
    -- hold is of no use, though it may be one.
    aimed :: Maybe Text.Text,
    -- | A phrase of the phrase book to read as though it were not in it, which
    -- tells whether anything needs it.
    forgone :: Maybe Text.Text
  }
  deriving (Eq, Ord, Show)

-- | What was done "this way": what the instructions before did, what a pile was
-- made of, and the permanent sacrificed to pay the cost.
wrought :: Scope -> [Deed]
wrought s =
  let bound verb isCarded slot = MkDeed {participles = [Text.pack verb], done = slot, reading = BoundReading.AsBound, carded = isCarded, already = [], besides = [], subject = Nothing, by = Nothing, exhumed = False}
      heaped p = Monad.guard (act p == Exiled && Foldable.notElem (cards p) (fmap done (deeds s))) *> [bound "exiled" True (cards p)]
   in deeds s <> foldMap heaped (pile s) <> (Monad.guard (not (Foldable.null (victim s))) *> [(bound "sacrificed" False Target.sacrificedSlot) {by = Just (PlayerRef.Relative PlayerRelation.You)}])

-- | Words that have spoken of the slots a number is read off.
heeding :: Quantity.Quantity -> Scope -> Scope
heeding q s =
  let slot = case q of
        Quantity.InSlot name -> Set.singleton name
        Quantity.BoundCount name -> Set.singleton name
        Quantity.Count c | Scope.Type.OverBound _ name <- Count.scope c -> Set.singleton name
        Quantity.Count c | Scope.Type.OverPlayers (PlayerRef.InSlot name) <- Count.scope c -> Set.singleton name
        _ -> Set.empty
   in s {unread = Set.difference (unread s) slot}

-- | How an amount is asked for: "for each", "the number of", "the amount of".
data Counted
  = One
  | Many
  | Whole
  deriving (Eq, Ord, Show)

-- | A number the words after may ask for: "that many", or by what it is of.
tallying :: Bool -> (String, String) -> Quantity.Quantity -> Scope -> Scope
tallying said (one, many) q s = s {tallies = ((Text.pack one, Text.pack many), q) : tallies s, much = if said then Just q else much s}

-- | The slots of a card moved and spoken of after ("it perpetually gets
-- +1/+1").
handedSlots :: [SlotName.SlotName]
handedSlots = fmap (SlotName.MkSlotName . Text.pack . ("handed" <>)) ("" : fmap show [2 :: Integer .. 9])

isHanded :: SlotName.SlotName -> Bool
isHanded slot = Foldable.elem slot handedSlots

-- | The scope of a source nothing is known of, before it says anything.
empty :: Scope
empty = MkScope {spellbook = [], forms = Map.empty, loosed = Nothing, moved = Set.empty, culled = Nothing, chooser = Nothing, ranked = Nothing, fellows = Nothing, friends = Nothing, election = Nothing, lax = False, lone = Nothing, numbered = Nothing, creature = Nothing, slots = Map.empty, supply = fmap (SlotName.MkSlotName . Text.pack . ("target" <>)) ("" : fmap show [2 :: Integer .. 9]), antecedent = [], befallen = [], departed = Nothing, announced = False, called = [], titles = Map.empty, kindred = [], gathered = Nothing, housed = False, plural = False, person = Nothing, whom = Nothing, defending = Nothing, aggressor = Nothing, joint = [], worded = [], gone = [], sifted = Nothing, targeted = [], spells = [], defined = Nothing, spent = False, trailing = False, activating = False, tokened = False, responding = False, spoken = False, modes = False, picked = Nothing, offered = [], permanent = False, host = [], kinds = Set.empty, cited = [], above = Set.empty, offers = Set.empty, overloaded = False, laden = Nothing, extra = Nothing, substitute = Nothing, victim = [], banishing = False, opening = False, discarding = False, yielded = [], veil = Bare, choices = Set.empty, settled = Set.empty, hand = Nothing, demanded = Nothing, exposed = Nothing, chance = Nothing, much = Nothing, difference = Nothing, rounding = Nothing, tallies = [], brought = [], deeds = [], pile = Nothing, hidden = Nothing, poll = Nothing, shown = Nothing, bearer = Set.empty, granter = Nothing, outcast = Nothing, title = Text.empty, struck = Nothing, excess = Nothing, noted = Nothing, quoted = False, exiled = Nothing, melded = Nothing, paired = Nothing, interred = Nothing, adrift = Nothing, arrived = Nothing, minted = False, filled = Set.empty, unread = Set.empty, awaited = Set.empty, variable = Nothing, lent = False, wanted = Nothing, aimed = Nothing, known = Unknown, amounts = MkAmounts (Grammar.choice []), reckoning = False, reckoned = [], limit = Nothing, apiece = Nothing, risen = Nothing, forgone = Nothing}

-- | A grammar read, and written only of a text wanted: for words another says
-- better. It stands last in a 'Grammar.choice'.
rarely :: Grammar.Grammar Scope a -> Grammar.Grammar Scope a
rarely g = g {Grammar.render = \s a -> Monad.guard (Maybe.isJust (wanted s)) *> Grammar.render g s a}
